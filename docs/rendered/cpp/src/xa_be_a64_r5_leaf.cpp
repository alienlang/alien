// [Alien pure view (cpp) | 116 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

[[nodiscard]] AlVal xa_r5a_dup_s4(auto vreg, auto c, auto acc);
[[nodiscard]] AlVal xa_r5a_s4_dot4(auto acc, auto dst, auto r0, auto c0, auto r1, auto c1, auto r2, auto c2, auto r3, auto c3);
[[nodiscard]] AlVal xa_r5a_idct_pass_onto(auto acc, auto pfx, auto in_off, auto out_off, auto bias, auto shift);
[[nodiscard]] AlVal xa_be_a64_pp_gap1_safe(auto xs, auto safe_min);
[[nodiscard]] AlVal xa_be_a64_lh_jmp_tgt(auto ins);
[[nodiscard]] AlVal xa_be_a64_lh_find_free(int64_t r, int64_t busy_m, auto tail, auto jtail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p);
[[nodiscard]] AlVal xa_be_a64_ab_rec_fdef(int64_t r, int64_t d, int64_t i, auto fdef);

/// Parse unsigned decimal integer in `s[i..e)`.
[[nodiscard]] AlVal xa_sba_du(auto s, auto i, auto e, auto acc) {
  if (i >= e) {
    return acc;
  } else {
    return xa_sba_du(
      s,
      al_fx_add(i, int64_t{1}),
      e,
      al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(al_at(s, i), int64_t{48}))
    );
  }
}

/// Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`.
// local
[[nodiscard]] AlVal xa_sba_tok(auto s, auto i, auto nx) {
  const auto b0 = al_at(s, i);
  if ((b0 >= int64_t{48}) && (b0 <= int64_t{57})) {
    return xa_sba_du(s, i, nx, int64_t{0});
  } else if ((b0 == int64_t{45}) &&
    (al_fx_add(i, int64_t{1}) < nx) &&
    (al_at(s, al_fx_add(i, int64_t{1})) >= int64_t{48}) &&
    (al_at(s, al_fx_add(i, int64_t{1})) <= int64_t{57})) {
    return al_fx_sub(int64_t{0}, xa_sba_du(s, al_fx_add(i, int64_t{1}), nx, int64_t{0}));
  } else if (b0 == int64_t{46}) {
    return al_sub(s, i, nx);
  } else if (b0 == int64_t{58}) {
    return al_sub(s, al_fx_add(i, int64_t{1}), nx);
  } else if (b0 == int64_t{34}) {
    return al_sub(s, al_fx_add(i, int64_t{1}), al_fx_sub(nx, int64_t{1}));
  } else {
    return al_sym(al_sub(s, i, nx));
  }
}

/// Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list.
// local
[[nodiscard]] AlVal xa_sba_ins(auto s, auto i, auto e, auto acc) {
  if (i >= e) {
    return al_reverse(acc);
  } else {
    const auto sp = al_string_find(s, " ", i);
    const auto nx = al_if(((sp < int64_t{0}) || (sp > e)), [&]() { return e; }, [&]() { return sp; });
    return xa_sba_ins(s, al_fx_add(nx, int64_t{1}), e, al_cons(xa_sba_tok(s, i, nx), acc));
  }
}

/// Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`.
// local
[[nodiscard]] AlVal xa_sba_slp(auto s, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto sc = al_string_find(s, ";", i);
    const auto e = al_if((sc < int64_t{0}), [&]() { return n; }, [&]() { return sc; });
    const auto ins = xa_sba_ins(s, i, e, nullptr);
    const auto op = al_head(ins);
    const auto r = al_tail(ins);
    return xa_sba_slp(
      s,
      al_fx_add(e, int64_t{1}),
      n,
      al_cons([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("r2"))) {
          return xa_r4a_r2(al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("r3"))) {
          return xa_r4a_r3(al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r), al_nth(int64_t{3}, r));
        } else if (al_equal(xar_case_k, al_sym("a"))) {
          return al_cons(al_sym("v-add"), al_cons(al_sym("s4"), r));
        } else if (al_equal(xar_case_k, al_sym("s"))) {
          return al_cons(al_sym("v-sub"), al_cons(al_sym("s4"), r));
        } else if (al_equal(xar_case_k, al_sym("m"))) {
          return al_cons(al_sym("v-mul"), al_cons(al_sym("s4"), r));
        } else if (al_equal(xar_case_k, al_sym("u"))) {
          return al_cons(al_sym("v-ushr"), al_cons(al_sym("s4"), r));
        } else if (al_equal(xar_case_k, al_sym("o"))) {
          return al_cons(al_sym("v-orr"), al_cons(al_sym("b16"), r));
        } else if (al_equal(xar_case_k, al_sym("e"))) {
          return al_cons(al_sym("v-eor"), al_cons(al_sym("b16"), r));
        } else if (al_equal(xar_case_k, al_sym("n"))) {
          return al_cons(al_sym("v-and"), al_cons(al_sym("b16"), r));
        } else if (al_equal(xar_case_k, al_sym("l"))) {
          return al_cons(al_sym("lbl"), r);
        } else if (al_equal(xar_case_k, al_sym("bc"))) {
          return al_list(al_sym("bcond"), al_str(al_head(r)), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("sx"))) {
          return al_cons(al_sym("str-x"), r);
        } else if (al_equal(xar_case_k, al_sym("lx"))) {
          return al_cons(al_sym("ldr-x"), r);
        } else if (al_equal(xar_case_k, al_sym("sw"))) {
          return al_cons(al_sym("str-w"), r);
        } else if (al_equal(xar_case_k, al_sym("lw"))) {
          return al_cons(al_sym("ldr-w"), r);
        } else if (al_equal(xar_case_k, al_sym("lb"))) {
          return al_cons(al_sym("ldr-b"), r);
        } else if (al_equal(xar_case_k, al_sym("ai"))) {
          return al_cons(al_sym("add-i"), r);
        } else if (al_equal(xar_case_k, al_sym("si"))) {
          return al_cons(al_sym("sub-i"), r);
        } else if (al_equal(xar_case_k, al_sym("ar"))) {
          return al_cons(al_sym("add-r"), r);
        } else if (al_equal(xar_case_k, al_sym("sr"))) {
          return al_cons(al_sym("sub-r"), r);
        } else if (al_equal(xar_case_k, al_sym("al"))) {
          return al_cons(al_sym("add-r-lsl"), r);
        } else if (al_equal(xar_case_k, al_sym("ci"))) {
          return al_cons(al_sym("cmp-i"), r);
        } else if (al_equal(xar_case_k, al_sym("cr"))) {
          return al_cons(al_sym("cmp-r"), r);
        } else if (al_equal(xar_case_k, al_sym("mz"))) {
          return al_cons(al_sym("movz"), r);
        } else if (al_equal(xar_case_k, al_sym("mr"))) {
          return al_cons(al_sym("mov-rr"), r);
        } else if (al_equal(xar_case_k, al_sym("ub"))) {
          return al_cons(al_sym("ubfm"), r);
        } else if (al_equal(xar_case_k, al_sym("sb"))) {
          return al_cons(al_sym("sbfm"), r);
        } else if (al_equal(xar_case_k, al_sym("ru"))) {
          return al_cons(al_sym("raw-u32"), r);
        } else if (al_equal(xar_case_k, al_sym("lq"))) {
          return al_cons(al_sym("ldr-q"), r);
        } else if (al_equal(xar_case_k, al_sym("sq"))) {
          return al_cons(al_sym("str-q"), r);
        } else if (al_equal(xar_case_k, al_sym("cz"))) {
          return al_cons(al_sym("cbz"), r);
        } else if (al_equal(xar_case_k, al_sym("nz"))) {
          return al_cons(al_sym("cbnz"), r);
        } else if (al_equal(xar_case_k, al_sym("lv"))) {
          return al_cons(al_sym("lslv"), r);
        } else if (al_equal(xar_case_k, al_sym("or"))) {
          return al_cons(al_sym("orr-r"), r);
        } else if (al_equal(xar_case_k, al_sym("q0"))) {
          return xa_r4a_r2(int64_t{3175088128LL}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q1"))) {
          return xa_r4a_r2(int64_t{789095424}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q2"))) {
          return xa_r4a_r2(int64_t{773924864}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q3"))) {
          return xa_r4a_r2(int64_t{1308756992}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q4"))) {
          return xa_r4a_r2(int64_t{4248829952LL}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q5"))) {
          return xa_r4a_r2(int64_t{1862837248}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q6"))) {
          return xa_r4a_r2(int64_t{1847666688}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q7"))) {
          return xa_r4a_r2(int64_t{1019282432}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q8"))) {
          return xa_r4a_r2(int64_t{1308691456}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("q9"))) {
          return xa_r4a_r2(int64_t{1308888064}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qa"))) {
          return xa_r4a_r2(int64_t{1015088128}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qb"))) {
          return xa_r4a_r2(int64_t{252748800}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qc"))) {
          return xa_r4a_r2(int64_t{1326490624}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qd"))) {
          return xa_r4a_r2(int64_t{3170893824LL}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qe"))) {
          return xa_r4a_r2(int64_t{1309162496}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("qf"))) {
          return xa_r4a_r2(int64_t{4244635648LL}, al_head(r), al_head(al_tail(r)));
        } else if (al_equal(xar_case_k, al_sym("p0"))) {
          return xa_r4a_r3(int64_t{1319146496}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p1"))) {
          return xa_r4a_r3(int64_t{1314954240}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p2"))) {
          return xa_r4a_r3(int64_t{1847591936}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p3"))) {
          return xa_r4a_r3(int64_t{1847620608}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p4"))) {
          return xa_r4a_r3(int64_t{1317021696}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p5"))) {
          return xa_r4a_r3(int64_t{1317038080}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p6"))) {
          return xa_r4a_r3(int64_t{1319115776}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else if (al_equal(xar_case_k, al_sym("p7"))) {
          return xa_r4a_r3(int64_t{1319148544}, al_head(r), al_head(al_tail(r)), al_nth(int64_t{2}, r));
        } else {
          return ins;
        }
      }(), acc)
    );
  }
}

/// Emit semicolon-delimited AArch64 instruction string `s` onto `acc`.
[[nodiscard]] AlVal xa_sba_s(auto s, auto acc) {
  if (al_equal(s, "")) {
    return acc;
  } else {
    return xa_sba_slp(s, int64_t{0}, al_len(s), acc);
  }
}

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
// local
[[nodiscard]] AlVal xa_r5a_png_st_px(auto l23, auto lnext, auto lloop, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ci 5 4", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "ne", l23), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("sw 12 1 0", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("b"), lnext), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("lbl"), l23), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("str-h 12 1 0;ci 5 2", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("bcond"), "eq", lnext), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s("ub 13 12 16 23;str-b 13 1 2", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(al_sym("lbl"), lnext), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", _x_th_10);
  return al_cons(al_list(al_sym("bcond"), "ls", lloop), _x_th_11);
}

/// Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
// local
[[nodiscard]] AlVal xa_r5a_png_bpp1_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  return xa_sba_s(
    "l .Lq0m;cz 4 .Lqc;ci 0 1;bc eq .LqC;ci 0 6;bc eq .LqC;ci 0 3;bc eq .Lq0n;ci 0 5;bc eq .Lq0o;ci 0 4;bc ne .Lqc;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lq0p;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lq0q;sr 10 31 10;l .Lq0q;ci 11 0;bc ge .Lq0r;sr 11 31 11;l .Lq0r;ci 12 0;bc ge .Lq0s;sr 12 31 12;l .Lq0s;mr 13 6;cr 11 10;bc ge .Lq0t;mr 10 11;mr 13 9;l .Lq0t;cr 12 10;bc ge .Lq0u;mr 13 7;l .Lq0u;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;nz 8 .Lq0p;mr 0 4;b .Lq4;l .LqC;mz 6 0 0;mr 7 4;l .Lq0v;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0v;mr 0 4;b .Lq4;l .Lq0n;mz 6 0 0;mr 7 4;l .Lq0w;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 7 7 1;nz 7 .Lq0w;mr 0 4;b .Lq4;l .Lq0o;mz 6 0 0;mr 7 4;l .Lq0x;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0x;mr 0 4;b .Lq4",
    _x_th_1
  );
}

/// Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
/// Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
// local
[[nodiscard]] AlVal xa_r5a_png_ext_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  return xa_sba_s(
    "l .Lq0y;mz 10 0 0;l .Lq0z;cz 15 .Lq0A;lb 6 2 0;nz 6 .LqE;ai 2 2 1;l .Lq0A;mr 9 4;l .Lq0B;ci 9 5;bc lo .LqF;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lq0B;l .LqF;cz 9 .Lq0C;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .LqF;l .Lq0C;ci 15 1;bc le .Lq0D;si 15 15 1;b .Lq0z;l .Lq0D;sb 10 10 0 31;ci 10 0;bc lt .LqE;mr 0 4;b .Lqk;l .LqE;mz 0 1 0;sr 0 31 0;b .Lqk;l .Lq0E;mr 9 4;l .Lq0F;ci 9 4;bc lo .LqG;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lq0F;l .LqG;cz 9 .Lq0G;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .LqG;l .Lq0G;mr 0 4;b .Lqk;l .Lq0H;ci 5 0;bc eq .Lq0I;ci 5 3;bc ne .Lq0J;l .Lq0I;mr 7 1;mr 9 4;l .Lq0K;ci 9 4;bc lo .LqH;q7 0 2;qa 0 1;si 9 9 4;b .Lq0K;l .LqH;cz 9 .Lq0L;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .LqH;l .Lq0L;ci 5 3;bc ne .LqI;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lq0M;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lql;ub 12 11 0 3;ci 12 10;bc hi .Lql;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lql;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lql;ub 11 11 8 15;orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;or 12 12 15;str-rw 12 7 9 1;l .Lql;si 9 9 1;ci 9 0;bc ge .Lq0M;l .LqI;mr 0 4;b .Lqk;l .Lq0J;mr 9 4;l .Lq0N;cz 9 .LqI;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lq0O;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lq0O;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lq0N",
    _x_th_1
  );
}

/// Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
/// Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
// local
[[nodiscard]] AlVal xa_r5a_inf_lit_step(auto mlbl, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hs", mlbl), _x_th_2);
  return xa_sba_s(
    "ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12",
    _x_th_3
  );
}

/// Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
/// 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
/// Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
// local
[[nodiscard]] AlVal xa_r5a_inflate_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lq5q;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cz 12 .Lq0P;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lq0P;mz 17 256 1;mz 16 512 1;l .Lq5;cr 5 6;bc hi .Lq0;cr 7 8;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_inf_lit_step(".Lq0Q", _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_inf_lit_step(".LqK", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_inf_lit_step(".LqK", _x_th_4);
  return xa_sba_s(
    "b .Lq5;l .LqK;mz 12 2048 1;cr 11 12;bc lo .Lq0;ci 10 44;bc hs .LqL;cr 5 6;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12;b .LqL;l .Lq0Q;mz 12 2048 1;cr 11 12;bc lo .Lq0;l .LqL;mz 12 8192 1;cr 11 12;bc lo .LqM;ub 12 11 0 3;ci 12 1;bc lo .Lq0;ci 12 4;bc hi .Lq0;ub 13 11 4 15;mz 14 1 0;lv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lq0;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .LqM;sr 12 11 17;cr 12 17;bc hs .Lq0;ub 12 11 0 3;ci 12 12;bc lo .Lq0;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lq5;l .LqM;mz 12 4096 1;cr 11 12;bc hs .Lq0;ub 12 11 0 3;cz 12 .Lq0;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13;mz 0 1 0;lv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lq0;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lq0;ub 13 12 0 3;cz 13 .Lq0;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lq0;mz 13 1 0;lv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cz 12 .Lq0;sr 13 7 1;cr 12 13;bc hi .Lq0;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lq0R;q7 0 13;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0S;si 11 11 16;q7 0 13;qa 0 14;ci 11 16;bc gt .Lq0S;b .Lq5;l .Lq0R;ci 12 1;bc ne .Lq0T;lb 15 13 0;q8 0 15;b .LqN;l .Lq0T;ci 12 2;bc ne .Lq0U;ldr-h 15 13 0;q3 0 15;b .LqN;l .Lq0U;ci 12 4;bc ne .Lq0V;lw 15 13 0;q9 0 15;l .LqN;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0W;si 11 11 16;qa 0 14;ci 11 16;bc gt .Lq0W;b .Lq5;l .Lq0V;ci 12 3;bc ne .Lq0X;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lq0Y;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lq0Y;b .Lq5;l .Lq0X;ci 12 8;bc lo .LqP;l .Lq0Z;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lq0Z;b .Lq5;l .LqP;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .LqP;b .Lq5;l .Lq0;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lq10",
    _x_th_5
  );
}

/// Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`).
// local
[[nodiscard]] AlVal xa_r5a_dup_s4_full(auto vd, auto c, auto acc) {
  const auto u = (c & int64_t{4294967295LL});
  const auto lo = (u & int64_t{65535});
  const auto hi = al_shr(u, int64_t{16});
  const auto a0 = al_if((hi == int64_t{0}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, lo, int64_t{0}), acc); }, [&]() { return al_cons(al_list(al_sym("movk"), int64_t{14}, hi, int64_t{1}), al_cons(al_list(al_sym("movz"), int64_t{14}, lo, int64_t{0}), acc)); });
  return al_cons(xa_r4a_r2(int64_t{1308888064}, vd, int64_t{14}), a0);
}

/// Hoist exact 16-bit JPEG BT.601 constants into v20..v23 (.8h): 13172 (R), -7471 (B), -22554 (G cb), 18734 (G cr).
// local
[[nodiscard]] AlVal xa_r5a_hoist_jpeg_ycc(auto acc) {
  return xa_sba_s(
    "mz 14 13172 0;q3 20 14;movn 14 7470 0;q3 21 14;movn 14 22553 0;q3 22 14;mz 14 18734 0;q3 23 14",
    acc
  );
}

/// Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16/s16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
/// When sub128 is true (JPEG), uses hoisted v26.8b=3, v25.8h=3, v27.8h=-2040/-2041, v24.8h=-1/+1 and post-indexes r0,r1 by +8.
// local
[[nodiscard]] AlVal xa_r5a_fancy_ch(auto r0, auto r1, auto v_lo, auto v_hi, auto sub128, auto acc) {
  if (al_truthy(sub128)) {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(int64_t{4232060928LL}, int64_t{0}, r0), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(int64_t{4232060928LL}, int64_t{1}, r1), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s("r3 773898240 30 0 26;r3 773853184 30 30 1", _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(int64_t{4232086528LL}, int64_t{0}, r0), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(int64_t{4232086528LL}, int64_t{1}, r1), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
      "r3 773898240 28 0 26;r3 773853184 28 28 1;v-ext 29 28 30 2;ru 1847486429;v-mov 31 27;r3 1314952192 31 29 25;v-add h8 28 31 28;r2 1327236096 28 28;v-add h8 30 31 30;v-add h8 30 30 24;r2 1327236096 30 30",
      _x_th_6
    );
    [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1312831488}, v_lo, int64_t{28}, int64_t{30}), _x_th_7);
    return al_cons(xa_r4a_r3(int64_t{1312847872}, v_hi, int64_t{28}, int64_t{30}), _x_th_8);
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-d"), int64_t{0}, r0, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-d"), int64_t{1}, r1, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s("q1 0 0;q1 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1", _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("add-i"), int64_t{14}, r0, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("add-i"), int64_t{15}, r1, int64_t{2}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
      "ldr-d 0 14 0;ldr-d 1 15 0;q1 0 0;q1 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30;r2 1864107008 30 30",
      _x_th_6
    );
    [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1312831488}, v_lo, int64_t{28}, int64_t{30}), _x_th_7);
    return al_cons(xa_r4a_r3(int64_t{1312847872}, v_hi, int64_t{28}, int64_t{30}), _x_th_8);
  }
}

/// Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (.8h), bit-exact across all 256^3 triples!
/// Uses 8-wide sqrdmulh.8h for R/B and smull/smlal+rshrn #16 for G; hoisted .8h: v20=13172, v21=-7471, v22=-22554, v23=18734.
// local
[[nodiscard]] AlVal xa_r5a_jpeg_ycc8(auto vy, auto vcb, auto vcr, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r3(int64_t{1851831296}, int64_t{28}, vcr, int64_t{20}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{28}, int64_t{28}, vcr), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{28}, int64_t{28}, vy), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r3(int64_t{1851831296}, int64_t{30}, vcb, int64_t{21}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{30}, int64_t{30}, vcb), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{30}, int64_t{30}, vcb), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{30}, int64_t{30}, vy), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r4a_r3(int64_t{241221632}, int64_t{2}, vcb, int64_t{22}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r3(int64_t{241205248}, int64_t{2}, vcr, int64_t{23}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s("r2 252742656 29 2", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r3(int64_t{1314963456}, int64_t{2}, vcb, int64_t{22}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r3(int64_t{1314947072}, int64_t{2}, vcr, int64_t{23}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_sba_s("r2 1326484480 29 2", _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(al_list(al_sym("v-sub"), al_sym("h8"), int64_t{29}, int64_t{29}, vcr), _x_th_14);
  return al_cons(al_list(al_sym("v-add"), al_sym("h8"), int64_t{29}, int64_t{29}, vy), _x_th_15);
}

/// Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
/// Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
// local
[[nodiscard]] AlVal xa_r5a_vp8_yuv8(auto vy, auto vu, auto vv, auto acc) {
  const auto half = [=](auto a, auto is_hi) -> AlVal {
    const auto uop = (al_truthy(is_hi) ? int64_t{1863361536} : int64_t{789619712});
    const auto nop = (al_truthy(is_hi) ? int64_t{1314998272} : int64_t{241256448});
    [[maybe_unused]] const auto _x_th_1 = a;
    [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(uop, int64_t{2}, vy), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_sba_s("p7 2 2 20;r2 1329071104 2 2", _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(uop, int64_t{3}, vu), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(uop, int64_t{31}, vv), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
      "p7 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16",
      _x_th_5
    );
    [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r2(nop, int64_t{28}, int64_t{16}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s(
      "p7 16 3 22;r2 1329071104 16 16;p7 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16",
      _x_th_7
    );
    [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r4a_r2(nop, int64_t{29}, int64_t{16}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_sba_s(
      "p7 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16",
      _x_th_9
    );
    return al_cons(xa_r4a_r2(nop, int64_t{30}, int64_t{16}), _x_th_10);
  };
  return half(half(acc, nullptr), true);
}

/// Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
/// Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
// local
[[nodiscard]] AlVal xa_r5a_vp8_yuv8_h8(auto vy, auto vu, auto vv, auto is_hi, auto acc) {
  const auto qop = (al_truthy(is_hi) ? int64_t{1847666688} : int64_t{773924864});
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(int64_t{1326928896}, int64_t{28}, vy), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(int64_t{1326928896}, int64_t{29}, vu), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{1326928896}, int64_t{30}, vv), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_s(
    "r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31",
    _x_th_4
  );
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(qop, int64_t{16}, int64_t{31}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
    "r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31",
    _x_th_6
  );
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r2(qop, int64_t{17}, int64_t{31}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s(
    "r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31",
    _x_th_8
  );
  return al_cons(xa_r4a_r2(qop, int64_t{18}, int64_t{31}), _x_th_9);
}

/// Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
/// bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
/// Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
[[nodiscard]] AlVal xa_r5a_color_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lq11;ci 4 20;bc lo .Lq2;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lq12;ci 5 12;bc eq .Lq13;ci 5 15;bc eq .Lq14;ci 5 14;bc eq .Lq15;b .Lq2;l .Lq13;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq16;l .Lq12;mr 9 3;ci 7 1;bc ne .Lq17;ar 9 3 8;b .LqQ;l .Lq17;ci 7 2;bc ne .LqQ;sr 9 3 8;l .LqQ;al 10 3 8 3;al 11 9 8 3;l .Lq16;ai 1 1 6;ai 2 2 2;mr 12 6",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_hoist_jpeg_ycc(_x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
    "mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;movn 13 0 0;ci 7 3;bc ne .Lq18;movn 14 2040 0;mz 13 1 0;l .Lq18;q3 27 14;q3 24 13;l .Lq19",
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_fancy_ch(int64_t{3}, int64_t{9}, int64_t{4}, int64_t{5}, true, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_fancy_ch(int64_t{10}, int64_t{11}, int64_t{6}, int64_t{7}, true, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("q7 0 2;q5 1 0;q1 0 0", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s(
    "q6 16 28;q6 17 29;q6 18 30;ru 1285505072;si 12 12 16;nz 12 .Lq19;mr 0 6;b .Lq9;l .Lq15;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq1a;l .Lq14;mr 9 3;ci 7 1;bc ne .Lq1b;ar 9 3 8;b .LqR;l .Lq1b;ci 7 2;bc ne .LqR;sr 9 3 8;l .LqR;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lq1a;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lq1c;ci 7 3;bc eq .Lq1d",
    _x_th_10
  );
  [[maybe_unused]] const auto _x_th_12 = xa_r5a_fancy_ch(int64_t{3}, int64_t{9}, int64_t{4}, int64_t{5}, nullptr, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_fancy_ch(int64_t{10}, int64_t{11}, int64_t{6}, int64_t{7}, nullptr, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_sba_s(
    "b .Lq1e;l .Lq1d;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;q5 5 4;q1 4 4;q5 7 6;q1 6 6;l .Lq1e;q7 0 2;q5 1 0;q1 0 0",
    _x_th_13
  );
  [[maybe_unused]] const auto _x_th_15 = xa_r5a_vp8_yuv8_h8(int64_t{0}, int64_t{4}, int64_t{6}, nullptr, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_r5a_vp8_yuv8_h8(int64_t{1}, int64_t{5}, int64_t{7}, true, _x_th_15);
  return xa_sba_s(
    "ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq1c;mr 0 6;b .Lq9",
    _x_th_16
  );
}

/// Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
/// Uses hoisted SWAR 0xFF constants x12=0x01010101, x13=0x80808080 and calls shared `.Lqm`. Clobbers x0, x1, x2, x6 (and x30 on slow path).
// local
[[nodiscard]] AlVal xa_r5a_jdec_refill_ex(auto pfx, auto send_off, auto acc) {
  const auto lok = al_cat(pfx, "_ok");
  const auto lsl = al_cat(pfx, "_sl");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ci 25 29", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hs", lok), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s("cr 22 23", _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("bcond"), "hi", lsl), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
      "lw 0 22 0;ru 1522534400;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13",
      _x_th_5
    );
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("cbnz"), int64_t{6}, lsl), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s("mz 1 32 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 32;ai 22 22 4", _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(al_sym("b"), lok), _x_th_8);
    return al_cons(al_list(al_sym("lbl"), lsl), _x_th_9);
  }();
  const auto a1 = al_if((send_off >= int64_t{0}), [&]() { return al_cons(al_list(al_sym("ldr-x"), int64_t{2}, int64_t{31}, send_off), a0); }, [&]() { return xa_sba_s("mr 2 21", a0); });
  [[maybe_unused]] const auto _x_th_1 = a1;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("bl .Lqm", _x_th_1);
  return al_cons(al_list(al_sym("lbl"), lok), _x_th_2);
}

/// Emit inline 48-bit (6-byte) 64-bit-SWAR JPEG refill for `.Lq1f` (`x23 = send - 8`, `x12 = 0x0101..01`, `x13 = 0x8080..80`).
/// Callers trigger at `bc <= 12` so `bc_new <= 60` (lossless 61-bit fixnum; 6B loaded via 8B `ldr x0`, strictly within `x22 <= send - 8`).
// local
[[nodiscard]] AlVal xa_r5a_jdec_refill_48_body(auto lsl, auto lok, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("cr 22 23", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hi", lsl), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
    "lx 0 22 0;ru 3670019072;ub 0 0 16 63;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13",
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("cbnz"), int64_t{6}, lsl), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s("mz 1 16 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 48;ai 22 22 6", _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("b"), lok), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("lbl"), lsl), _x_th_7);
  return xa_sba_s("lx 2 31 536;bl .Lqm", _x_th_8);
}

/// Emit inline 48-bit SWAR JPEG refill for `.Lq1f` (send_ptr at [sp+536], triggers when `bc <= 12` so `bc_new <= 60`).
// local
[[nodiscard]] AlVal xa_r5a_jdec_refill(auto pfx, auto acc) {
  const auto lok = al_cat(pfx, "_ok");
  const auto lsl = al_cat(pfx, "_sl");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ci 25 12", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hi", lok), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_jdec_refill_48_body(lsl, lok, _x_th_3);
  return al_cons(al_list(al_sym("lbl"), lok), _x_th_4);
}

/// Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC).
/// Refills when `bc < 16` (48-bit SWAR if `bc <= 12`, byte-wise `.Lqm` otherwise, preserving `bc <= 60`) and computes `slow_ptr` from `x21` + `[sp+624]`.
// local
[[nodiscard]] AlVal xa_r5a_jdec_slow(auto tbl_off, auto pfx, auto lgot, auto acc) {
  const auto llp = al_cat(pfx, "_lp");
  const auto lnx = al_cat(pfx, "_nx");
  const auto lok = al_cat(pfx, "_rok");
  const auto lsl = al_cat(pfx, "_rsl");
  const auto lcy = al_cat(pfx, "_cy");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ci 25 16", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hs", lok), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("ci 25 12", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("bcond"), "hi", lsl), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_jdec_refill_48_body(lsl, lok, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("lbl"), lok), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_s("add-i12 11 21 4;lx 2 31 624", _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(al_sym("cbz"), int64_t{2}, lcy), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_sba_s("ai 11 11 1024", _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(al_list(al_sym("lbl"), lcy), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(al_list(al_sym("add-i"), int64_t{11}, int64_t{11}, (int64_t{512} + tbl_off)), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_sba_s("mz 6 1 0", _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(al_list(al_sym("lbl"), llp), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_sba_s(
    "ci 6 16;bc hi .Lq1;cr 6 25;bc hi .Lq1;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;neg-r 1 6;lsrv 0 24 1;cr 0 9",
    _x_th_14
  );
  [[maybe_unused]] const auto _x_th_16 = al_cons(al_list(al_sym("bcond"), "ge", lnx), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_sba_s(
    "lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq1;ci 0 255;bc hi .Lq1;ar 0 11 0;lb 0 0 128",
    _x_th_16
  );
  [[maybe_unused]] const auto _x_th_18 = al_cons(al_list(al_sym("b"), lgot), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(al_list(al_sym("lbl"), lnx), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_sba_s("ai 6 6 1", _x_th_19);
  return al_cons(al_list(al_sym("b"), llp), _x_th_20);
}

/// Emit compact `bs == 1` (1/8 thumbnail) AC skip loop (`x16 = k - 64`) so full/1/2/1/4 AC hot path never checks `x14 == 1`.
// local
[[nodiscard]] AlVal xa_r5a_jdec_ac_skip1(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("l .Lq6k", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_jdec_refill(".Lq6l", _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
    "ci 25 10;bc lo .Lq6m;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq6n;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;b .Lq6o;l .Lq6m",
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_jdec_slow(int64_t{512}, ".Lq6p", ".Lq6q", _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
    "l .Lq6n;cz 0 .Lq6m;ub 0 0 6 31;l .Lq6q;cz 0 .Lqp;ci 0 240;bc ne .Lq6r;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .Lq6k;l .Lq6r;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1",
    _x_th_5
  );
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_jdec_refill(".Lq6s", _x_th_6);
  return xa_sba_s(
    "cr 9 25;bc hi .Lq1;lv 24 24 9;sr 25 25 9;l .Lq6o;adds-i 16 16 1;bc lt .Lq6k;b .Lqp",
    _x_th_7
  );
}

/// Emit AArch64 Baseline JPEG DC + AC Huffman decode into s16[64] at [x8+0..127] (entry: x14=bs, x15=qzz, x10=htab_dc).
/// Sets x17=sparsity mask (bit 6=row>=4, bit 3=col>=4, bit 0=any AC stored), x27=dc0, x16=k-64; 26-insn hot AC loop with 48-bit refill.
// local
[[nodiscard]] AlVal xa_r5a_jdec_huff(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("mz 17 0 0", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_jdec_refill(".Lq5r", _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
    "ci 25 10;bc lo .LqS;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1h;ub 0 0 10 31;si 0 0 2048;b .LqT;l .LqS",
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_jdec_slow(int64_t{0}, ".Lq5s", ".Lq1i", _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
    "l .Lq1h;cz 0 .LqS;ub 0 0 6 31;l .Lq1i;ci 0 11;bc hi .Lq1;cz 0 .LqT;mr 9 0",
    _x_th_5
  );
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_jdec_refill(".Lq5t", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_s(
    "cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;l .LqT;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;ldr-h 2 15 2;sb 2 2 0 15;mul 27 0 2;str-h 27 8 0;ai 15 15 256;movn 16 62 0;add-i12 10 10 1;ci 14 1;bc eq .Lq6k;l .LqU;ci 25 12;bc ls .Lq6f;l .Lq6g;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1k;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;ub 0 0 10 31;si 0 0 2048;l .Lq1l;ldr-rw 2 15 16 1;ub 6 2 0 15;sb 2 2 16 31;mul 0 0 2;ai 11 0 1024;ci 11 2047;bc hi .Lq1;str-rh 0 8 6 0;or 17 17 6;orr-bm 17 17 0 0;adds-i 16 16 1;bc lt .LqU;b .Lqp;l .Lq6f",
    _x_th_7
  );
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_jdec_refill_48_body(".Lq6i", ".Lq6g", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_sba_s("ci 25 10;bc hs .Lq6g;l .LqV", _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_r5a_jdec_slow(int64_t{512}, ".Lq5v", ".Lq1m", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_sba_s(
    "l .Lq1k;cz 0 .LqV;ub 0 0 6 31;l .Lq1m;cz 0 .Lqp;ci 0 240;bc ne .Lq1n;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .LqU;l .Lq1n;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1",
    _x_th_11
  );
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_jdec_refill(".Lq5w", _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_sba_s(
    "cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;b .Lq1l",
    _x_th_13
  );
  [[maybe_unused]] const auto _x_th_15 = xa_r5a_jdec_ac_skip1(_x_th_14);
  return xa_sba_s("l .Lqp", _x_th_15);
}

/// Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
[[nodiscard]] AlVal xa_r5a_idct4_pass_onto(auto acc, auto pfx, auto ncol_b, auto bias, auto shift) {
  const auto sshr_base = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, shift), int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("mz 6 0 0", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
      "ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 5 7 160;lq 6 7 192;lq 7 7 224",
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4(int64_t{28}, int64_t{16384}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s("m 16 0 28", _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4(int64_t{28}, int64_t{15137}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s("m 18 2 28", _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_r5a_dup_s4(int64_t{28}, int64_t{-6270}, _x_th_8);
    return xa_sba_s("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", _x_th_9);
  }();
  const auto a1 = xa_r5a_s4_dot4(
    a0,
    int64_t{24},
    int64_t{7},
    int64_t{-1730},
    int64_t{5},
    int64_t{11893},
    int64_t{3},
    int64_t{-17799},
    int64_t{1},
    int64_t{8697}
  );
  const auto a2 = xa_r5a_s4_dot4(
    a1,
    int64_t{25},
    int64_t{7},
    int64_t{-4176},
    int64_t{5},
    int64_t{-4926},
    int64_t{3},
    int64_t{7373},
    int64_t{1},
    int64_t{20995}
  );
  const auto a3 = [&]() -> AlVal {
    const auto b0 = al_if((bias <= int64_t{65535}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, bias, int64_t{0}), a2); }, [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, al_shr(bias, int64_t{16}), int64_t{1}), a2); });
    [[maybe_unused]] const auto _x_th_1 = b0;
    return xa_sba_s("q9 28 14;a 20 20 28;a 22 22 28", _x_th_1);
  }();
  [[maybe_unused]] const auto _x_th_1 = a3;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 25", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("sq 0 7 0;a 0 22 24", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s("sq 0 7 32;s 0 22 24", _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_s("sq 0 7 64;s 0 20 25", _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_sba_s("sq 0 7 96;ai 6 6 16", _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(al_list(al_sym("cmp-i"), int64_t{6}, ncol_b), _x_th_10);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_11);
}

/// Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
[[nodiscard]] AlVal xa_r5a_idct2_pass_onto(auto acc, auto pfx, auto ncol_b, auto bias, auto shift) {
  const auto sshr_base = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, shift), int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("mz 6 0 0", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
      "ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 3 7 96;lq 5 7 160;lq 7 7 224",
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4(int64_t{28}, int64_t{32768}, _x_th_4);
    return xa_sba_s("m 20 0 28", _x_th_5);
  }();
  const auto a1 = xa_r5a_s4_dot4(
    a0,
    int64_t{24},
    int64_t{7},
    int64_t{-5906},
    int64_t{5},
    int64_t{6967},
    int64_t{3},
    int64_t{-10426},
    int64_t{1},
    int64_t{29692}
  );
  const auto a2 = [&]() -> AlVal {
    const auto b0 = al_if((bias <= int64_t{65535}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, bias, int64_t{0}), a1); }, [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, al_shr(bias, int64_t{16}), int64_t{1}), a1); });
    [[maybe_unused]] const auto _x_th_1 = b0;
    return xa_sba_s("q9 28 14;a 20 20 28", _x_th_1);
  }();
  [[maybe_unused]] const auto _x_th_1 = a2;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 24", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("sq 0 7 0;s 0 20 24", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s("sq 0 7 32;ai 6 6 16", _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("cmp-i"), int64_t{6}, ncol_b), _x_th_6);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_7);
}

/// Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
/// Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
// local
[[nodiscard]] AlVal xa_r5a_jenc_put64(auto pfx, auto acc) {
  const auto lfl = al_cat(pfx, "_fl");
  const auto lnf = al_cat(pfx, "_nf");
  const auto lsl = al_cat(pfx, "_sl");
  const auto llp = al_cat(pfx, "_lp");
  const auto lff = al_cat(pfx, "_ff");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ar 2 25 1;ci 2 64", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "hs", lfl), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("lv 24 24 1;or 24 24 0;mr 25 2", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("b"), lnf), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("lbl"), lfl), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
    "si 2 2 64;mz 6 64 0;sr 6 6 25;lv 24 24 6;lsrv 6 0 2;or 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7",
    _x_th_6
  );
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("cbnz"), int64_t{6}, lsl), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s("sx 0 22 0;ai 22 22 8", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(al_sym("b"), lff), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(al_list(al_sym("lbl"), lsl), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_sba_s("mz 6 8 0", _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(al_list(al_sym("lbl"), llp), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_sba_s("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(al_list(al_sym("bcond"), "ne", al_cat(pfx, "_n0")), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_sba_s("str-b 31 22 0;ai 22 22 1", _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(al_list(al_sym("lbl"), al_cat(pfx, "_n0")), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_sba_s("ub 0 0 8 63;si 6 6 1", _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(al_list(al_sym("cbnz"), int64_t{6}, llp), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(al_list(al_sym("lbl"), lff), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_sba_s("mr 25 2", _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(al_list(al_sym("cbz"), int64_t{2}, al_cat(pfx, "_zr")), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_sba_s("mz 6 64 0;sr 6 6 2;lv 24 15 6;lsrv 24 24 6", _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(al_list(al_sym("b"), lnf), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(al_list(al_sym("lbl"), al_cat(pfx, "_zr")), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_sba_s("mz 24 0 0", _x_th_25);
  return al_cons(al_list(al_sym("lbl"), lnf), _x_th_26);
}

/// Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
/// Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
// local
[[nodiscard]] AlVal xa_r5a_jenc_huff(auto acc) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    return xa_sba_s(
      "mz 0 0 0;ub 11 27 0 0;cz 11 .Lq1q;ldr-h 0 31 512;sb 0 0 0 15;l .Lq1q;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lq1r;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lq1s;l .Lq1r;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lq1s;mz 11 0 0;cz 7 .Lq1t;mz 11 16 0;l .Lq1t;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;or 0 0 2;mr 15 0",
      _x_th_1
    );
  }();
  const auto a1 = xa_r5a_jenc_put64(".Lq5x", a0);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    return xa_sba_s(
      "lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cz 7 .Lq1u;ai 10 10 2048;l .Lq1u;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq1v;l .Lq1w;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lq1x;ci 9 16;bc lo .Lq1y;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0",
      _x_th_1
    );
  }();
  const auto a3 = xa_r5a_jenc_put64(".Lq5y", a2);
  const auto a4 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a3;
    return xa_sba_s(
      "b .Lq1x;l .Lq1y;ai 6 14 1023;ci 6 2046;bc hi .Lqn;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;or 0 0 2;mr 15 0",
      _x_th_1
    );
  }();
  const auto a5 = xa_r5a_jenc_put64(".Lq5z", a4);
  const auto a6 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a5;
    return xa_sba_s("nz 27 .Lq1w;l .Lq1v;ci 13 63;bc ge .Lqq;lw 0 10 0;lw 1 10 4;mr 15 0", _x_th_1);
  }();
  return xa_r5a_jenc_put64(".Lq5A", a6);
}

/// Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore.
// local
[[nodiscard]] AlVal xa_r5a_jenc_row_epilogue(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lqq;lx 5 31 1024;cz 5 .LqW;ci 5 4;bc eq .LqW;mz 0 3 0;ci 5 12;bc eq .LqX;ci 5 13;bc eq .LqX;mz 0 6 0;l .LqX;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lq1z;l .LqW;ai 26 26 1;b .Lq1A;l .Lqn;mz 0 2 0;sw 0 19 24;l .LqY;lx 0 31 1048;nz 0 .Lq1B;l .LqZ;ci 25 8;bc lo .Lq1C;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .LqZ;str-b 31 22 0;ai 22 22 1;b .LqZ;l .Lq1C;mz 0 1 0;lv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lq1B;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_ldst_d8(al_sym("ldr-d"), int64_t{1200}, int64_t{0}, _x_th_2);
  return xa_sba_s("ai 31 31 1280;mz 0 1 0;b .Lq00", _x_th_3);
}

/// NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels!
// local
[[nodiscard]] AlVal xa_r5a_png_unfilter_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lq1D;ci 5 1;bc eq .Lq0m;ci 4 4;bc lo .Lqc;ci 5 2;bc eq .Lq01;ci 5 3;bc eq .Lq01;ci 5 4;bc ne .Lqc;l .Lq01;ci 0 4;bc eq .Lq1E;ci 0 1;bc eq .Lq02;ci 0 6;bc eq .Lq02;ci 0 3;bc eq .Lq1F;ci 0 5;bc eq .Lq1G;b .Lqc;l .Lq1D;ci 4 16;bc lo .Lqc;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lq1H;q7 0 2;q7 1 3;v-add b16 0 0 1;qa 0 1;si 6 6 16;nz 6 .Lq1H;b .Lq4;l .Lq02;v-movi0 0;mz 6 0 0;l .Lq1I;q0 1 2;v-add b16 0 0 1;v-umov-s 12 0 0",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_png_st_px(".Lq5B", ".Lq5C", ".Lq1I", _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
      "mr 0 6;b .Lq4;l .Lq1F;v-movi0 0;mz 6 0 0;l .Lq1J;q0 1 2;q0 2 3;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_png_st_px(".Lq5D", ".Lq5E", ".Lq1J", _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
      "mr 0 6;b .Lq4;l .Lq1G;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lq1K;q0 1 2;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
      _x_th_5
    );
    [[maybe_unused]] const auto _x_th_7 = xa_r5a_png_st_px(".Lq5F", ".Lq5G", ".Lq1K", _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s(
      "mr 0 6;b .Lq4;l .Lq1E;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lq1L;q0 2 2;q0 3 3;q1 16 2;q1 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;q1 0 20;v-mov 1 17;v-umov-s 12 20 0",
      _x_th_7
    );
    [[maybe_unused]] const auto _x_th_9 = xa_r5a_png_st_px(".Lq5H", ".Lq5I", ".Lq1L", _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_sba_s("mr 0 6;b .Lq4", _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_r5a_png_bpp1_onto(_x_th_10);
    return xa_sba_s("l .Lqc;mz 0 0 0;l .Lq4;sx 31 28 224;ret", _x_th_11);
  }());
}

/// Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels.
// local
[[nodiscard]] AlVal xa_r5a_media_ext_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lq0H;ci 0 7;bc eq .Lq0y;ci 0 8;bc eq .Lq0E;b .Lq1M",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_png_ext_onto(_x_th_2);
    return xa_sba_s("l .Lq1M;mz 0 0 0;l .Lqk;sx 31 28 224;ret", _x_th_3);
  }());
}

// local
[[nodiscard]] AlVal xa_r5a_inflate_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_inflate_onto(_x_th_2);
    return xa_sba_s("l .Lq10;sx 31 28 224;ret", _x_th_3);
  }());
}

/// Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_ext_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  return xa_sba_s(
    "l .Lq1N;mr 0 3;si 8 1 4;q0 0 8;l .Lq1O;ai 8 2 8;q0 1 8;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 1;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1O;b .Lq3;l .Lq1P;mr 0 3;si 8 1 4;q0 0 8;l .Lq1Q;q0 1 2;q0 3 1;p2 0 0 1;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1Q;b .Lq3;l .Lq1R;mr 0 3;si 8 1 4;q0 0 8;l .Lq1S;q0 1 2;ai 8 2 4;q0 2 8;ai 8 2 8;q0 4 8;q0 3 1;p2 0 0 1;p2 2 2 4;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1S;b .Lq3;l .Lq1T;mr 0 3;si 8 1 4;q0 0 8;l .Lq1U;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;q1 0 0;q1 1 1;q1 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1U;b .Lq3;l .Lq1V;mr 0 3;si 8 1 4;q0 0 8;l .Lq1W;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 2;q1 0 0;q1 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1W;b .Lq3",
    _x_th_1
  );
}

/// Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
/// NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_xform_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    return xa_sba_s("si 31 31 16", _x_th_1);
  }();
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a0;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 0 0 0 7;ci 0 0;bc eq .Lq1X;ci 0 14;bc eq .Lq1Y;ci 0 11;bc eq .Lq1Z;ci 0 1;bc eq .Lq20;ci 0 7;bc eq .Lq21;ci 0 5;bc eq .Lq1N;ci 0 6;bc eq .Lq1P;ci 0 10;bc eq .Lq1R;ci 0 12;bc eq .Lq1T;ci 0 13;bc eq .Lq1V;ci 0 2;bc eq .Lq22;ci 0 3;bc eq .Lq23;ci 0 4;bc eq .Lqr;ci 0 8;bc eq .Lq03;ci 0 9;bc eq .Lq24;b .Lqi;l .Lq22;ai 2 2 4;b .Lqr;l .Lq23;ai 2 2 8;b .Lqr;l .Lq24;ai 2 2 4;b .Lq03;l .Lq1X;ci 3 4;bc lo .Lqi;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;lq 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq25;lq 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq25;b .Lq3;l .Lq1Y;ci 3 4;bc lo .Lqi;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;q9 3 5;lb 5 2 1;sb 5 5 0 7;ub 5 5 0 15;q9 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;q9 5 5;mz 5 255 1;q9 6 5;mz 5 255 0;q9 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq26;lq 0 1 0;r2 1326973952 1 0;p1 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;p1 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;p1 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq26;b .Lq3;l .Lqr;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq27;lq 0 1 0;q7 1 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq27;b .Lq3;l .Lq03;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq28;lq 0 1 0;lq 1 2 0;ldur-q 2 2 4;p2 1 1 2;v-add b16 0 0 1;qa 0 1;ai 2 2 16;si 7 7 4;nz 7 .Lq28;b .Lq3;l .Lq1Z;mr 0 3;si 8 1 4;q0 0 8;l .Lq29;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p3 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;p3 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lq2a;v-mov 0 2;l .Lq2a;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq29;b .Lq3;l .Lq20;mr 0 3;si 8 1 4;q0 0 8;l .Lq2b;q0 1 1;v-add b16 0 0 1;qd 0 1;ai 1 1 4;si 3 3 1;nz 3 .Lq2b;b .Lq3;l .Lq21;mr 0 3;si 8 1 4;q0 0 8;l .Lq2c;ai 8 2 4;q0 1 8;q0 2 1;p2 0 0 1;v-add b16 0 0 2;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq2c;b .Lq3",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_vp8l_ext_onto(_x_th_2);
    return xa_sba_s("l .Lqi;mz 0 0 0;l .Lq3;ai 31 31 16;sx 31 28 224;ret", _x_th_3);
  }());
}

/// Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
/// Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
// local
[[nodiscard]] AlVal xa_r5a_idct8x8_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    return xa_sba_s(
      "si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lq2d;lx 7 5 0;ai 9 7 1024;or 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;nz 6 .Lq2d;ub 8 8 11 63;nz 8 .Lq2e",
      _x_th_1
    );
  }();
  const auto a1 = xa_r5a_idct_pass_onto(a0, ".Lq5J", int64_t{256}, int64_t{0}, int64_t{1024}, int64_t{11});
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    return xa_sba_s(
      "mz 6 0 0;l .Lq2f;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2f",
      _x_th_1
    );
  }();
  const auto a3 = xa_r5a_idct_pass_onto(
    a2,
    ".Lq5K",
    int64_t{256},
    int64_t{0},
    int64_t{131072},
    int64_t{18}
  );
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a3;
    return xa_sba_s(
      "ub 1 1 62 61;mz 6 0 0;l .Lq2g;mz 7 0 0;l .Lq2h;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lq2i;mz 10 0 0;l .Lq2i;ci 10 255;bc le .Lq2j;mz 10 255 0;l .Lq2j;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2h;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lq2g;mz 0 1 0;b .Lq2k;l .Lq2e;mz 0 0 0;l .Lq2k;ai 31 31 512;sx 31 28 224;ret",
      _x_th_1
    );
  }());
}

/// Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
// local
[[nodiscard]] AlVal xa_r5a_dup_s4(auto vreg, auto c, auto acc) {
  const auto a0 = al_if((c >= int64_t{0}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, c, int64_t{0}), acc); }, [&]() { return al_cons(al_list(al_sym("movn"), int64_t{14}, ((int64_t{0} - c) - int64_t{1}), int64_t{0}), acc); });
  return al_cons(xa_r4a_r2(int64_t{1308888064}, vreg, int64_t{14}), a0);
}

/// Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
// local
[[nodiscard]] AlVal xa_r5a_s4_dot4(auto acc, auto dst, auto r0, auto c0, auto r1, auto c1, auto r2, auto c2, auto r3, auto c3) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{28}, c0, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-mul"), al_sym("s4"), dst, r0, int64_t{28}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4(int64_t{28}, c1, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r1, int64_t{28}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4(int64_t{28}, c2, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r2, int64_t{28}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4(int64_t{28}, c3, _x_th_7);
  return al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r3, int64_t{28}), _x_th_8);
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
/// Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
// local
[[nodiscard]] AlVal xa_r5a_idct_pass_onto(auto acc, auto pfx, auto in_off, auto out_off, auto bias, auto shift) {
  const auto sshr_base = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, shift), int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("mz 6 0 0", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, in_off), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_sba_s(
      "ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 4;s 17 0 4",
      _x_th_4
    );
    [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4(int64_t{28}, int64_t{8192}, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_sba_s("m 16 16 28;m 17 17 28", _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4(int64_t{28}, int64_t{4433}, _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_sba_s("m 18 2 28;m 19 6 28", _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_r5a_dup_s4(int64_t{28}, int64_t{-10704}, _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_sba_s("v-mla s4 18 6 28", _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_r5a_dup_s4(int64_t{28}, int64_t{10703}, _x_th_11);
    return xa_sba_s("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", _x_th_12);
  }();
  const auto a1 = xa_r5a_s4_dot4(
    a0,
    int64_t{24},
    int64_t{7},
    int64_t{-11363},
    int64_t{5},
    int64_t{9633},
    int64_t{3},
    int64_t{-6436},
    int64_t{1},
    int64_t{2260}
  );
  const auto a2 = xa_r5a_s4_dot4(
    a1,
    int64_t{25},
    int64_t{7},
    int64_t{9633},
    int64_t{5},
    int64_t{2261},
    int64_t{3},
    int64_t{-11362},
    int64_t{1},
    int64_t{6437}
  );
  const auto a3 = xa_r5a_s4_dot4(
    a2,
    int64_t{26},
    int64_t{7},
    int64_t{-6436},
    int64_t{5},
    int64_t{-11362},
    int64_t{3},
    int64_t{-2259},
    int64_t{1},
    int64_t{9633}
  );
  const auto a4 = xa_r5a_s4_dot4(
    a3,
    int64_t{27},
    int64_t{7},
    int64_t{2260},
    int64_t{5},
    int64_t{6437},
    int64_t{3},
    int64_t{9633},
    int64_t{1},
    int64_t{11363}
  );
  const auto a5 = [&]() -> AlVal {
    const auto b0 = al_if((bias <= int64_t{65535}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, bias, int64_t{0}), a4); }, [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, al_shr(bias, int64_t{16}), int64_t{1}), a4); });
    [[maybe_unused]] const auto _x_th_1 = b0;
    return xa_sba_s("q9 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", _x_th_1);
  }();
  [[maybe_unused]] const auto _x_th_1 = a5;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, out_off), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_sba_s("ar 7 7 6;a 0 20 27", _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_s("sq 0 7 0;s 0 20 27", _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("sq 0 7 224;a 0 22 26", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s("sq 0 7 32;s 0 22 26", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s("sq 0 7 192;a 0 23 25", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_sba_s("sq 0 7 64;s 0 23 25", _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_sba_s("sq 0 7 160;a 0 21 24", _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_sba_s("sq 0 7 96;s 0 21 24", _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_sba_s("sq 0 7 128;ai 6 6 16;ci 6 32", _x_th_18);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_19);
}

/// Emit one NEON 8-col hoisted-s4 FDCT pass using pre-hoisted constants v8..v15, v29..v31 (zero per-block dup-s4!).
// local
[[nodiscard]] AlVal xa_r5a_fdct_hoisted_onto(auto acc, auto pfx, auto in_off, auto out_off, auto p2) {
  const auto bias = (al_truthy(p2) ? int64_t{16384} : int64_t{1024});
  const auto sh = (al_truthy(p2) ? int64_t{15} : int64_t{11});
  const auto sshr_ac = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, sh), int64_t{16}));
  const auto sshr_2 = (int64_t{1327498240} | al_shl(int64_t{30}, int64_t{16}));
  const auto shl_2 = (int64_t{1327518720} | al_shl(int64_t{2}, int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{28}, bias, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_sba_s("mz 6 0 0", _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, in_off), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
      "ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18",
      _x_th_5
    );
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, out_off), _x_th_6);
    return xa_sba_s("ar 7 7 6;a 4 0 2;s 5 0 2", _x_th_7);
  }();
  const auto a1 = [&]() -> AlVal {
    if (al_truthy(p2)) {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{27}, int64_t{2}, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_sba_s("a 4 4 27;a 5 5 27", _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(sshr_2, int64_t{4}, int64_t{4}), _x_th_3);
      return al_cons(xa_r4a_r2(sshr_2, int64_t{5}, int64_t{5}), _x_th_4);
    } else {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(shl_2, int64_t{4}, int64_t{4}), _x_th_1);
      return al_cons(xa_r4a_r2(shl_2, int64_t{5}, int64_t{5}), _x_th_2);
    }
  }();
  [[maybe_unused]] const auto _x_th_1 = a1;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "sq 4 7 0;sq 5 7 128;m 4 3 8;v-mla s4 4 1 10;a 4 4 28;m 5 1 8;v-mla s4 5 3 9;a 5 5 28",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(sshr_ac, int64_t{4}, int64_t{4}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(sshr_ac, int64_t{5}, int64_t{5}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_s(
    "sq 4 7 64;sq 5 7 192;m 24 23 11;v-mla s4 24 22 12;v-mla s4 24 21 13;v-mla s4 24 20 14;a 24 24 28;m 25 23 12;v-mla s4 25 22 15;v-mla s4 25 21 29;v-mla s4 25 20 30;a 25 25 28;m 26 23 13;v-mla s4 26 22 29;v-mla s4 26 21 31;v-mla s4 26 20 12;a 26 26 28;m 27 23 14;v-mla s4 27 22 30;v-mla s4 27 21 12;r3 1856017408 27 20 11;a 27 27 28",
    _x_th_4
  );
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(sshr_ac, int64_t{24}, int64_t{24}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("sq 24 7 224", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r2(sshr_ac, int64_t{25}, int64_t{25}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s("sq 25 7 160", _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(sshr_ac, int64_t{26}, int64_t{26}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s("sq 26 7 96", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(sshr_ac, int64_t{27}, int64_t{27}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_sba_s("sq 27 7 32;ai 6 6 16;ci 6 32", _x_th_12);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_13);
}

/// Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (hoisted s4 FDCT, zero divides).
// local
[[nodiscard]] AlVal xa_r5a_fdct8x8_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("si 31 31 576", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_ldst_d8(al_sym("str-d"), int64_t{512}, int64_t{0}, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_r5a_idct8_load_k(_x_th_3);
    return xa_sba_s(
      "mz 6 0 0;l .Lq2l;mz 7 0 0;l .Lq2m;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2m;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lq2l",
      _x_th_4
    );
  }();
  const auto a1 = xa_r5a_fdct_hoisted_onto(a0, ".Lq5L", int64_t{256}, int64_t{0}, nullptr);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    return xa_sba_s(
      "mz 6 0 0;l .Lq2n;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2n",
      _x_th_1
    );
  }();
  const auto a3 = xa_r5a_fdct_hoisted_onto(a2, ".Lq5M", int64_t{256}, int64_t{0}, true);
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a3;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lq2o;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lq2p;sr 9 31 9;mz 11 1 0;l .Lq2p;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cz 11 .Lq2q;sr 9 31 9;l .Lq2q;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lq2r;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;nz 10 .Lq2s;ar 7 7 13;b .Lqs;l .Lq2s;ar 7 7 12;b .Lqs;l .Lq2r;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;nz 8 .Lq2t;sr 13 13 10;ar 7 7 13;b .Lqs;l .Lq2t;sr 12 12 10;ar 7 7 12;l .Lqs;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cz 9 .Lq04;cr 7 15;bc le .Lq04;mr 15 7;l .Lq04;ai 6 6 1;ci 6 64;bc lo .Lq2o;sx 15 0 0",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_ldst_d8(al_sym("ldr-d"), int64_t{512}, int64_t{0}, _x_th_2);
    return xa_sba_s("ai 31 31 576;mz 0 1 0;sx 31 28 224;ret", _x_th_3);
  }());
}

/// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
// local
[[nodiscard]] AlVal xa_r5a_lpf_apply(auto r, auto d, auto add_p, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-eor"), al_sym("b16"), r, r, int64_t{29}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r3((al_truthy(add_p) ? int64_t{1310723072} : int64_t{1310731264}), r, r, d), _x_th_2);
  return al_cons(al_list(al_sym("v-eor"), al_sym("b16"), r, r, int64_t{29}), _x_th_3);
}

/// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
[[nodiscard]] AlVal xa_r5a_lpf_mb_delta(auto fac, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("movz"), int64_t{14}, fac, int64_t{0}), _x_th_1);
  return xa_sba_s(
    "q3 28 14;p1 20 18 28;p1 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28",
    _x_th_2
  );
}

/// Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
// local
[[nodiscard]] AlVal xa_r5a_lpf_tr8x8(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  return xa_sba_s(
    "r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;p4 16 0 4;p5 20 0 4;p4 17 1 5;p5 21 1 5;p4 18 2 6;p5 22 2 6;p4 19 3 7;p5 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23",
    _x_th_1
  );
}

/// Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
// local
[[nodiscard]] AlVal xa_r5a_lpf_mask8(auto eight_only, auto l8, auto acc) {
  if (al_truthy(eight_only)) {
    return al_cons(xa_r4a_r3(int64_t{1321216000}, int64_t{25}, int64_t{25}, int64_t{30}), acc);
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ci 4 16", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "eq", l8), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s("r3 1321216000 25 25 30", _x_th_3);
    return al_cons(al_list(al_sym("lbl"), l8), _x_th_4);
  }
}

/// Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
/// Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
// local
[[nodiscard]] AlVal xa_r5a_lpf_core(auto pfx, auto lskip, auto eight_only, auto acc) {
  const auto l8 = al_cat(pfx, "_8");
  const auto lin = al_cat(pfx, "_in");
  const auto ldone = al_cat(pfx, "_dn");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "v-movi0 30;mz 14 128 0;q8 29 14;p3 16 2 3;p3 17 4 5;r3 1847616512 18 16 17;q8 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;p3 16 1 2;r3 1847616512 18 18 16;p3 16 5 6;r3 1847616512 18 18 16;p3 16 0 1;r3 1847616512 18 18 16;p3 16 6 7;r3 1847616512 18 18 16;q8 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;p3 16 3 4;p3 17 2 5;ai 14 6 1;q3 28 14;q1 18 16;q1 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;q5 18 16;q5 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_lpf_mask8(eight_only, l8, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("r2 1848682496 28 25;v-umov-s 14 28 0", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("cbz"), int64_t{14}, lskip), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s(
    "r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;q3 28 14;q1 16 4;q1 20 3;v-sub h8 16 16 20;p1 16 16 28;q5 17 4;q5 20 3;v-sub h8 17 17 20;p1 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;q8 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;q8 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23",
    _x_th_5
  );
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("cbz"), int64_t{10}, lin), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_s(
    "r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;q3 21 14",
    _x_th_7
  );
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_lpf_mb_delta(int64_t{27}, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_sba_s("v-mov 28 24;v-bsl b16 28 23 20", _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_r5a_lpf_apply(int64_t{3}, int64_t{28}, true, _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_lpf_apply(int64_t{4}, int64_t{28}, nullptr, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(al_list(al_sym("cbz"), int64_t{12}, ldone), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_r5a_lpf_mb_delta(int64_t{18}, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_r5a_lpf_apply(int64_t{2}, int64_t{20}, true, _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_r5a_lpf_apply(int64_t{5}, int64_t{20}, nullptr, _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_r5a_lpf_mb_delta(int64_t{9}, _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_r5a_lpf_apply(int64_t{1}, int64_t{20}, true, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_r5a_lpf_apply(int64_t{6}, int64_t{20}, nullptr, _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(al_list(al_sym("b"), ldone), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(al_list(al_sym("lbl"), lin), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_sba_s(
    "r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;q8 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;q8 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21",
    _x_th_22
  );
  [[maybe_unused]] const auto _x_th_24 = xa_r5a_lpf_apply(int64_t{3}, int64_t{28}, true, _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_r5a_lpf_apply(int64_t{4}, int64_t{28}, nullptr, _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(al_list(al_sym("cbz"), int64_t{12}, ldone), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = xa_sba_s(
    "mz 14 1 0;q3 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19",
    _x_th_27
  );
  [[maybe_unused]] const auto _x_th_29 = xa_r5a_lpf_apply(int64_t{2}, int64_t{20}, true, _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = xa_r5a_lpf_apply(int64_t{5}, int64_t{20}, nullptr, _x_th_29);
  return al_cons(al_list(al_sym("lbl"), ldone), _x_th_30);
}

/// Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
// local
[[nodiscard]] AlVal xa_r5a_lpf_vst_loop(auto r, auto kind, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    const auto a0 = al_cons(xa_r4a_r2(int64_t{1309162496}, int64_t{14}, r), acc);
    return xa_r5a_lpf_vst_loop(
      (r + int64_t{1}),
      kind,
      [&]() -> AlVal {
        if (kind == int64_t{0}) {
          [[maybe_unused]] const auto _x_th_1 = a0;
          return xa_sba_s("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", _x_th_1);
        } else if (kind == int64_t{1}) {
          [[maybe_unused]] const auto _x_th_1 = a0;
          return xa_sba_s("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", _x_th_1);
        } else {
          [[maybe_unused]] const auto _x_th_1 = a0;
          return xa_sba_s(
            "ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2",
            _x_th_1
          );
        }
      }()
    );
  }
}

/// Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!).
// local
[[nodiscard]] AlVal xa_r5a_vp8_lpf_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 15 0 16 19;nz 15 .Lq2u;l .Lq5N;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lq2v;mz 10 1 0;l .Lq2v;ub 9 0 0 0;nz 9 .Lq05;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2w;lq 0 7 0;ar 7 7 2;lq 1 7 0;ar 7 7 2;lq 2 7 0;ar 7 7 2;lq 3 7 0;ar 7 7 2;lq 4 7 0;ar 7 7 2;lq 5 7 0;ar 7 7 2;lq 6 7 0;ar 7 7 2;lq 7 7 0;b .Lq2x;l .Lq2w;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7;l .Lq2x",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_lpf_core(".Lq5O", ".Lq6", nullptr, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
      "sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2y;cz 12 .Lq2z;cz 10 .Lq2A;sq 1 7 0;l .Lq2A;ar 7 7 2;sq 2 7 0;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;ar 7 7 2;sq 5 7 0;cz 10 .Lq6;ar 7 7 2;sq 6 7 0;b .Lq6;l .Lq2z;ar 7 7 2;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;b .Lq6;l .Lq2y;cz 12 .Lq2B;cz 10 .Lq2C;qf 1 7;l .Lq2C;ar 7 7 2;qf 2 7;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;ar 7 7 2;qf 5 7;cz 10 .Lq6;ar 7 7 2;qf 6 7;b .Lq6;l .Lq2B;ar 7 7 2;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;b .Lq6;l .Lq05;ub 11 4 3 63;l .Lq2D;si 7 1 4;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7",
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_lpf_tr8x8(_x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_r5a_lpf_core(".Lq05", ".Lqt", true, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_r5a_lpf_tr8x8(_x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s("mr 7 1;cz 12 .Lq2E;cz 10 .Lq2F", _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{2}, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_sba_s("b .Lqt;l .Lq2F", _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{1}, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = xa_sba_s("b .Lqt;l .Lq2E", _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{0}, _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = xa_sba_s(
      "l .Lqt;si 11 11 1;cz 11 .Lq6;ub 14 2 61 60;ar 1 1 14;b .Lq2D;l .Lq6;mr 0 4;sx 31 28 224;ret;l .Lq2u;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit",
      _x_th_13
    );
    [[maybe_unused]] const auto _x_th_15 = xa_r5a_vp8_res_onto(_x_th_14);
    [[maybe_unused]] const auto _x_th_16 = xa_r5a_vp8_p0_row_onto(_x_th_15);
    [[maybe_unused]] const auto _x_th_17 = xa_r5a_vp8_lpf_plane_onto(_x_th_16);
    return xa_sba_s("l .Lr5l_exit;sx 31 28 224;ret", _x_th_17);
  }());
}

/// Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0.
// local
[[nodiscard]] AlVal xa_be_a64_g1_load_sz(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x"))) {
    return int64_t{8};
  } else if (al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x"))) {
    return int64_t{4};
  } else if (al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursh-x"))) {
    return int64_t{2};
  } else if (al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldursb-x"))) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`.
// local
[[nodiscard]] AlVal xa_be_a64_g1_x16_mid_ok_p(auto ins, auto b, auto o0) {
  const auto op = al_head(ins);
  if (!(al_equal(al_nth(int64_t{1}, ins), int64_t{16}))) {
    return nullptr;
  } else {
    const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
    const auto use = (ud & int64_t{536870911});
    if (!((use & int64_t{131072}) == int64_t{0})) {
      return nullptr;
    } else {
      const auto lsz = xa_be_a64_g1_load_sz(op);
      if (lsz > int64_t{0}) {
        const auto lb = al_nth(int64_t{2}, ins);
        const auto lo = al_nth(int64_t{3}, ins);
        return (((lb == int64_t{29}) && (b == int64_t{28})) ||
          ((lb == int64_t{28}) && (b == int64_t{29})) ||
          ((lb == b) && ((al_fx_add(lo, lsz) <= o0) || (al_fx_add(o0, int64_t{8}) <= lo))));
      } else if (al_truthy([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("bic-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("orn-r")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("madd")) || al_equal(xar_case_k, al_sym("msub")) || al_equal(xar_case_k, al_sym("lslv")) || al_equal(xar_case_k, al_sym("lsrv")) || al_equal(xar_case_k, al_sym("asrv")) || al_equal(xar_case_k, al_sym("ror-i32")) || al_equal(xar_case_k, al_sym("ror-i64")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
        return true;
      } else {
        return nullptr;
      }
    }
  }
}

/// Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil.
[[nodiscard]] AlVal xa_be_a64_pair_gap1_store(auto xs, auto x17_ok) {
  if (!(al_is_pair(xs) && al_is_pair(al_tail(xs)) && al_is_pair(al_tail(al_tail(xs))))) {
    return nullptr;
  } else {
    const auto i0 = al_nth(int64_t{0}, xs);
    const auto i1 = al_nth(int64_t{1}, xs);
    const auto i2 = al_nth(int64_t{2}, xs);
    const auto tail = al_tail(al_tail(al_tail(xs)));
    const auto m0 = xa_be_a64_peep_mem_info(i0);
    const auto m2 = xa_be_a64_peep_mem_info(i2);
    if (!((!al_is_null(m0)) &&
      (!al_is_null(m2)) &&
      al_eq(al_nth(int64_t{0}, m0), al_sym("x")) &&
      al_eq(al_nth(int64_t{0}, m2), al_sym("x")) &&
      (!(al_truthy(al_nth(int64_t{1}, m0)))) &&
      (!(al_truthy(al_nth(int64_t{1}, m2)))) &&
      (al_nth(int64_t{3}, m0) == al_nth(int64_t{3}, m2)))) {
      return nullptr;
    } else {
      const auto r0 = al_nth(int64_t{2}, m0);
      const auto r2 = al_nth(int64_t{2}, m2);
      const auto b = al_nth(int64_t{3}, m0);
      const auto o0 = al_nth(int64_t{4}, m0);
      const auto o2 = al_nth(int64_t{4}, m2);
      const auto fwd = (o2 == al_fx_add(o0, int64_t{8}));
      const auto rev = ((!al_truthy(fwd)) && (o0 == al_fx_add(o2, int64_t{8})));
      const auto lo = al_if(al_truthy(fwd), [&]() { return o0; }, [&]() { return o2; });
      const auto ok_align = al_and(
        al_or(fwd, [&]() -> AlVal { return rev; }),
        [&]() -> AlVal {
          return ((lo & int64_t{7}) == int64_t{0});
        }
      );
      const auto q = al_if(al_truthy(ok_align), [&]() { return al_div(lo, int64_t{8}); }, [&]() { return int64_t{999}; });
      const auto ok_base = al_and(
        ok_align,
        [&]() -> AlVal {
          return ((q >= int64_t{-64}) &&
            (q <= int64_t{63}) &&
            (!(b == int64_t{16})) &&
            (!(b == int64_t{17})) &&
            ((!(b == int64_t{28})) || (lo >= int64_t{232})) &&
            (!((b == int64_t{29}) && (lo >= int64_t{-16}) && (lo <= int64_t{8}))));
        }
      );
      if (!al_truthy(ok_base)) {
        return nullptr;
      } else if ((r0 == int64_t{16}) &&
        (r2 == int64_t{16}) &&
        al_truthy(xa_be_a64_g1_x16_mid_ok_p(i1, b, o0)) &&
        ((al_truthy(x17_ok) &&
            al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail, int64_t{17}, int64_t{24}))) ||
          (al_is_pair(tail) &&
            al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail, int64_t{17}, int64_t{24})))) &&
        al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail, int64_t{16}, int64_t{24}))) {
        const auto i1n = al_cons(al_head(i1), al_cons(int64_t{17}, al_tail(al_tail(i1))));
        const auto rlo = (al_truthy(fwd) ? int64_t{16} : int64_t{17});
        const auto rhi = (al_truthy(fwd) ? int64_t{17} : int64_t{16});
        return al_cons(tail, al_list(i1n, al_list(al_sym("stp-off"), rlo, rhi, b, q)));
      } else if ((!(r0 == r2)) &&
        (r2 < int64_t{29}) &&
        (!(r2 == b)) &&
        al_equal(al_nth(int64_t{1}, i1), r2) &&
        (al_truthy(xa_be_a64_peep_pure_reg_mid_p(i1)) ||
          al_truthy([&]() -> AlVal {
            const auto lsz = xa_be_a64_g1_load_sz(al_head(i1));
            return al_and(
              (lsz > int64_t{0}),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto lb = al_nth(int64_t{2}, i1);
                  const auto lo1 = al_nth(int64_t{3}, i1);
                  return (((lb == int64_t{29}) && (b == int64_t{28})) ||
                    ((lb == int64_t{28}) && (b == int64_t{29})) ||
                    ((lb == b) && ((al_fx_add(lo1, lsz) <= o0) || (al_fx_add(o0, int64_t{8}) <= lo1))));
                }();
              }
            );
          }()))) {
        const auto rlo = al_if(al_truthy(fwd), [&]() { return r0; }, [&]() { return r2; });
        const auto rhi = al_if(al_truthy(fwd), [&]() { return r2; }, [&]() { return r0; });
        return al_cons(tail, al_list(i1, al_list(al_sym("stp-off"), rlo, rhi, b, q)));
      } else if ((b == int64_t{29}) &&
        al_eq(al_head(i1), al_sym("ldp-off")) &&
        (al_nth(int64_t{3}, i1) == int64_t{29}) &&
        al_truthy([&]() -> AlVal {
          const auto ra = al_nth(int64_t{1}, i1);
          const auto rb = al_nth(int64_t{2}, i1);
          const auto lo1 = al_fx_mul(al_nth(int64_t{4}, i1), int64_t{8});
          return ((!(ra == int64_t{29})) &&
            (!(rb == int64_t{29})) &&
            (!(ra == r2)) &&
            (!(rb == r2)) &&
            ((al_fx_add(lo1, int64_t{16}) <= lo) || (al_fx_add(lo, int64_t{16}) <= lo1)));
        }())) {
        const auto rlo = al_if(al_truthy(fwd), [&]() { return r0; }, [&]() { return r2; });
        const auto rhi = al_if(al_truthy(fwd), [&]() { return r2; }, [&]() { return r0; });
        return al_cons(tail, al_list(al_list(al_sym("stp-off"), rlo, rhi, int64_t{29}, q), i1));
      } else {
        return nullptr;
      }
    }
  }
}

/// Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs.
// local
[[nodiscard]] AlVal xa_be_a64_pp_re_pair_loop(auto xs, auto fp_only, auto safe_min, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_is_null(al_tail(xs))) {
    return al_reverse(al_cons(al_head(xs), acc));
  } else {
    const auto i0 = al_head(xs);
    const auto i1 = al_head(al_tail(xs));
    const auto m0 = al_if(al_truthy(fp_only), [&]() { return xa_be_a64_peep_mem_info(i0); }, [&]() { return nullptr; });
    const auto p = al_if((al_truthy(fp_only) && (al_is_null(m0) || (!(al_nth(int64_t{3}, m0) == int64_t{29})))), [&]() { return nullptr; }, [&]() { return xa_be_a64_peep_try_pair_ldst(i0, i1); });
    if (!al_is_null(p)) {
      return xa_be_a64_pp_re_pair_loop(al_tail(al_tail(xs)), fp_only, safe_min, al_cons(p, acc));
    } else {
      const auto g1 = [&]() -> AlVal {
        if (al_is_null(al_tail(al_tail(xs)))) {
          return nullptr;
        } else {
          return al_or(
            al_if(al_truthy(fp_only), [&]() { return nullptr; }, [&]() { return xa_be_a64_pp_gap1_safe(xs, safe_min); }),
            [&]() -> AlVal {
              return xa_be_a64_pp_gap1_load(xs, fp_only, safe_min);
            }
          );
        }
      }();
      if (!al_is_null(g1)) {
        return xa_be_a64_pp_re_pair_loop(
          al_head(g1),
          fp_only,
          safe_min,
          xa_rev_prepend(al_tail(g1), acc)
        );
      } else {
        return xa_be_a64_pp_re_pair_loop(al_tail(xs), fp_only, safe_min, al_cons(i0, acc));
      }
    }
  }
}

/// Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
/// storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_gap1_safe(auto xs, auto safe_min) {
  const auto i0 = al_nth(int64_t{0}, xs);
  const auto i1 = al_nth(int64_t{1}, xs);
  const auto i2 = al_nth(int64_t{2}, xs);
  const auto tail = al_tail(al_tail(al_tail(xs)));
  const auto m0 = xa_be_a64_peep_mem_info(i0);
  const auto m2 = xa_be_a64_peep_mem_info(i2);
  const auto lsz = xa_be_a64_g1_load_sz(al_head(i1));
  if (!((!al_is_null(m0)) &&
    (!al_is_null(m2)) &&
    (lsz > int64_t{0}) &&
    al_eq(al_nth(int64_t{0}, m0), al_sym("x")) &&
    al_eq(al_nth(int64_t{0}, m2), al_sym("x")) &&
    (!(al_truthy(al_nth(int64_t{1}, m0)))) &&
    (!(al_truthy(al_nth(int64_t{1}, m2)))) &&
    (al_nth(int64_t{3}, m0) == al_nth(int64_t{3}, m2)))) {
    return nullptr;
  } else {
    const auto r0 = al_nth(int64_t{2}, m0);
    const auto r2 = al_nth(int64_t{2}, m2);
    const auto b = al_nth(int64_t{3}, m0);
    const auto o0 = al_nth(int64_t{4}, m0);
    const auto o2 = al_nth(int64_t{4}, m2);
    const auto fwd = (o2 == al_fx_add(o0, int64_t{8}));
    const auto rev = ((!al_truthy(fwd)) && (o0 == al_fx_add(o2, int64_t{8})));
    const auto lo = al_if(al_truthy(fwd), [&]() { return o0; }, [&]() { return o2; });
    const auto ok_align = al_and(
      al_or(fwd, [&]() -> AlVal { return rev; }),
      [&]() -> AlVal {
        return ((lo & int64_t{7}) == int64_t{0});
      }
    );
    const auto q = al_if(al_truthy(ok_align), [&]() { return al_div(lo, int64_t{8}); }, [&]() { return int64_t{999}; });
    const auto lb = al_nth(int64_t{2}, i1);
    const auto lo1 = al_nth(int64_t{3}, i1);
    const auto disj_a = ((b < int64_t{29}) &&
      (lb == int64_t{29}) &&
      (lo1 >= safe_min) &&
      (lo1 < int64_t{-8}) &&
      ((!(b == int64_t{28})) || (lo >= int64_t{232})));
    const auto disj_b = ((b == int64_t{29}) &&
      (lo >= safe_min) &&
      (lo < int64_t{-16}) &&
      (lb < int64_t{29}) &&
      (!(lb == int64_t{16})) &&
      (!(lb == int64_t{17})));
    const auto ok_base = al_and(
      ok_align,
      [&]() -> AlVal {
        return al_and(
          (q >= int64_t{-64}),
          [&]() -> AlVal {
            return al_and(
              (q <= int64_t{63}),
              [&]() -> AlVal {
                return al_and(
                  (!(b == int64_t{16})),
                  [&]() -> AlVal {
                    return al_and(
                      (!(b == int64_t{17})),
                      [&]() -> AlVal {
                        return al_or(disj_a, [&]() -> AlVal { return disj_b; });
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
    if (!al_truthy(ok_base)) {
      return nullptr;
    } else if ((r0 == int64_t{16}) &&
      (r2 == int64_t{16}) &&
      al_equal(al_nth(int64_t{1}, i1), int64_t{16}) &&
      (!(lb == int64_t{17})) &&
      al_is_pair(tail) &&
      al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail, int64_t{17}, int64_t{24})) &&
      al_truthy(xa_be_a64_peep_gpr_dead_in_p(tail, int64_t{16}, int64_t{24}))) {
      const auto i1n = al_cons(al_head(i1), al_cons(int64_t{17}, al_tail(al_tail(i1))));
      const auto rlo = (al_truthy(fwd) ? int64_t{16} : int64_t{17});
      const auto rhi = (al_truthy(fwd) ? int64_t{17} : int64_t{16});
      return al_cons(tail, al_list(i1n, al_list(al_sym("stp-off"), rlo, rhi, b, q)));
    } else if ((!(r0 == r2)) &&
      (r2 < int64_t{29}) &&
      (!(r2 == b)) &&
      al_equal(al_nth(int64_t{1}, i1), r2)) {
      const auto rlo = al_if(al_truthy(fwd), [&]() { return r0; }, [&]() { return r2; });
      const auto rhi = al_if(al_truthy(fwd), [&]() { return r2; }, [&]() { return r0; });
      return al_cons(tail, al_list(i1, al_list(al_sym("stp-off"), rlo, rhi, b, q)));
    } else {
      return nullptr;
    }
  }
}

/// Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules.
[[nodiscard]] AlVal xa_be_a64_pp_re_pair(auto xs, auto fp_only, auto safe_min) {
  return xa_be_a64_pp_re_pair_loop(xs, fp_only, safe_min, nullptr);
}

/// True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_retgt_ok_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsr")) || al_equal(xar_case_k, al_sym("add-r-asr")) || al_equal(xar_case_k, al_sym("sub-r-lsl")) || al_equal(xar_case_k, al_sym("sub-r-lsr")) || al_equal(xar_case_k, al_sym("sub-r-asr")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("bic-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("orn-r")) || al_equal(xar_case_k, al_sym("and-r-lsl")) || al_equal(xar_case_k, al_sym("and-r-lsr")) || al_equal(xar_case_k, al_sym("and-r-asr")) || al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("orr-r-lsr")) || al_equal(xar_case_k, al_sym("orr-r-asr")) || al_equal(xar_case_k, al_sym("eor-r-lsl")) || al_equal(xar_case_k, al_sym("eor-r-lsr")) || al_equal(xar_case_k, al_sym("eor-r-asr")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("smulh")) || al_equal(xar_case_k, al_sym("umulh")) || al_equal(xar_case_k, al_sym("sdiv")) || al_equal(xar_case_k, al_sym("udiv")) || al_equal(xar_case_k, al_sym("udiv32")) || al_equal(xar_case_k, al_sym("madd")) || al_equal(xar_case_k, al_sym("msub")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("lslv")) || al_equal(xar_case_k, al_sym("lsrv")) || al_equal(xar_case_k, al_sym("asrv")) || al_equal(xar_case_k, al_sym("rorv")) || al_equal(xar_case_k, al_sym("rorv32")) || al_equal(xar_case_k, al_sym("ror-i32")) || al_equal(xar_case_k, al_sym("ror-i64")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("rbit")) || al_equal(xar_case_k, al_sym("clz")) || al_equal(xar_case_k, al_sym("rev")) || al_equal(xar_case_k, al_sym("rev32")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("csinc")) || al_equal(xar_case_k, al_sym("csinv")) || al_equal(xar_case_k, al_sym("csneg")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("fmov-xs")) || al_equal(xar_case_k, al_sym("fcvtzs-xd")) || al_equal(xar_case_k, al_sym("v-umov-b")) || al_equal(xar_case_k, al_sym("v-umov-h")) || al_equal(xar_case_k, al_sym("v-umov-s")) || al_equal(xar_case_k, al_sym("v-umov-d")) || al_equal(xar_case_k, al_sym("v-smov-b")) || al_equal(xar_case_k, al_sym("v-smov-h")) || al_equal(xar_case_k, al_sym("v-smov-s")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx"))) {
    return true;
  } else {
    return nullptr;
  }
}

/// Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_fold_bm(auto ins, auto i1, auto tail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  const auto op = al_head(ins);
  const auto r = al_nth(int64_t{1}, ins);
  const auto immr = al_nth(int64_t{3}, ins);
  const auto imms = al_nth(int64_t{4}, ins);
  const auto bm0 = al_eq(op, al_sym("orr-bm0"));
  const auto op1 = al_head(i1);
  if ((al_eq(op1, al_sym("and-r")) || al_eq(op1, al_sym("orr-r")) || al_eq(op1, al_sym("eor-r"))) &&
    (al_nth(int64_t{1}, i1) < int64_t{31}) &&
    (al_nth(int64_t{2}, i1) < int64_t{31}) &&
    (al_nth(int64_t{3}, i1) < int64_t{31})) {
    const auto d = al_nth(int64_t{1}, i1);
    const auto a = al_nth(int64_t{2}, i1);
    const auto b = al_nth(int64_t{3}, i1);
    const auto other = [&]() -> AlVal {
      if ((b == r) && (!(a == r))) {
        return a;
      } else if ((a == r) && (!(b == r))) {
        return b;
      } else {
        return int64_t{-1};
      }
    }();
    if ((other >= int64_t{0}) &&
      ((d == r) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          r,
          tail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        )))) {
      const auto nop = [&]() -> AlVal {
        const auto xar_case_k = op1;
        if (al_equal(xar_case_k, al_sym("and-r"))) {
          if (al_truthy(bm0)) {
            return al_sym("and-bm0");
          } else {
            return al_sym("and-bm");
          }
        } else if (al_equal(xar_case_k, al_sym("orr-r"))) {
          if (al_truthy(bm0)) {
            return al_sym("orr-bm0");
          } else {
            return al_sym("orr-bm");
          }
        } else {
          if (al_truthy(bm0)) {
            return al_sym("eor-bm0");
          } else {
            return al_sym("eor-bm");
          }
        }
      }();
      return al_cons(al_list(nop, d, other, immr, imms), tail);
    } else {
      return nullptr;
    }
  } else if (al_eq(op1, al_sym("tst-r")) &&
    (al_nth(int64_t{1}, i1) < int64_t{31}) &&
    (al_nth(int64_t{2}, i1) < int64_t{31})) {
    const auto a = al_nth(int64_t{1}, i1);
    const auto b = al_nth(int64_t{2}, i1);
    const auto other = [&]() -> AlVal {
      if ((b == r) && (!(a == r))) {
        return a;
      } else if ((a == r) && (!(b == r))) {
        return b;
      } else {
        return int64_t{-1};
      }
    }();
    if ((other >= int64_t{0}) &&
      al_truthy(xa_be_a64_pp_dead_after_p(
        r,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      ))) {
      return al_cons(al_list((al_truthy(bm0) ? al_sym("tst-bm0") : al_sym("tst-bm")), other, immr, imms), tail);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_fold_shift(auto ins, auto i1, auto tail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  const auto d = al_nth(int64_t{1}, ins);
  const auto rn = al_nth(int64_t{2}, ins);
  const auto op1 = al_head(i1);
  const auto sk = xa_be_a64_peep_shift_kind(ins);
  if (al_is_null(sk) || (!(rn < int64_t{31})) || (!(d < int64_t{31}))) {
    return nullptr;
  } else if (al_eq(al_head(ins), al_sym("ubfm")) &&
    al_eq(op1, al_sym("ubfm")) &&
    al_is_pair(tail) &&
    al_eq(al_head(al_head(tail)), al_sym("orr-r")) &&
    (al_nth(int64_t{2}, i1) == rn) &&
    (!(d == rn)) &&
    (!(al_nth(int64_t{1}, i1) == rn)) &&
    (!(d == al_nth(int64_t{1}, i1)))) {
    const auto t2 = al_nth(int64_t{1}, i1);
    const auto i2 = al_head(tail);
    const auto tail2 = al_tail(tail);
    const auto dst = al_nth(int64_t{1}, i2);
    const auto a = al_nth(int64_t{2}, i2);
    const auto b = al_nth(int64_t{3}, i2);
    const auto s = [&]() -> AlVal {
      if ((al_nth(int64_t{4}, ins) == int64_t{63}) &&
        (al_nth(int64_t{3}, ins) > int64_t{0}) &&
        (al_nth(int64_t{3}, i1) == al_nth(int64_t{3}, ins)) &&
        (al_nth(int64_t{4}, i1) == al_fx_sub(al_nth(int64_t{3}, ins), int64_t{1}))) {
        return al_nth(int64_t{3}, ins);
      } else if ((al_nth(int64_t{4}, i1) == int64_t{63}) &&
        (al_nth(int64_t{3}, i1) > int64_t{0}) &&
        (al_nth(int64_t{3}, ins) == al_nth(int64_t{3}, i1)) &&
        (al_nth(int64_t{4}, ins) == al_fx_sub(al_nth(int64_t{3}, i1), int64_t{1}))) {
        return al_nth(int64_t{3}, i1);
      } else {
        return int64_t{0};
      }
    }();
    if ((s > int64_t{0}) &&
      (dst < int64_t{31}) &&
      (((a == d) && (b == t2)) || ((a == t2) && (b == d))) &&
      ((dst == d) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          d,
          tail2,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        ))) &&
      ((dst == t2) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          t2,
          tail2,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        )))) {
      return al_cons(al_list(al_sym("ror-i64"), dst, rn, s), tail2);
    } else {
      return nullptr;
    }
  } else if ((al_eq(al_head(sk), al_sym("lsr")) || al_eq(al_head(sk), al_sym("asr"))) &&
    al_eq(op1, al_sym("and-bm")) &&
    al_equal(al_nth(int64_t{2}, i1), d) &&
    al_equal(al_nth(int64_t{3}, i1), int64_t{0}) &&
    (al_fx_add(al_tail(sk), al_nth(int64_t{4}, i1)) <= int64_t{63}) &&
    (al_nth(int64_t{1}, i1) < int64_t{31}) &&
    (al_equal(al_nth(int64_t{1}, i1), d) ||
      al_truthy(xa_be_a64_pp_dead_after_p(
        d,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      )))) {
    return al_cons(al_list(
      al_sym("ubfm"),
      al_nth(int64_t{1}, i1),
      rn,
      al_tail(sk),
      al_fx_add(al_tail(sk), al_nth(int64_t{4}, i1))
    ), tail);
  } else if (al_eq(al_head(sk), al_sym("asr")) &&
    al_eq(op1, al_sym("sbfm")) &&
    al_equal(al_nth(int64_t{2}, i1), d) &&
    al_equal(al_nth(int64_t{3}, i1), int64_t{0}) &&
    (al_fx_add(al_tail(sk), al_nth(int64_t{4}, i1)) <= int64_t{63}) &&
    (al_nth(int64_t{1}, i1) < int64_t{31}) &&
    (al_equal(al_nth(int64_t{1}, i1), d) ||
      al_truthy(xa_be_a64_pp_dead_after_p(
        d,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      )))) {
    return al_cons(al_list(
      al_sym("sbfm"),
      al_nth(int64_t{1}, i1),
      rn,
      al_tail(sk),
      al_fx_add(al_tail(sk), al_nth(int64_t{4}, i1))
    ), tail);
  } else if (al_eq(op1, al_sym("cmp-r")) &&
    al_equal(al_nth(int64_t{2}, i1), d) &&
    (!(al_equal(al_nth(int64_t{1}, i1), d))) &&
    (al_nth(int64_t{1}, i1) < int64_t{31}) &&
    al_truthy(xa_be_a64_pp_dead_after_p(
      d,
      tail,
      lbl_m,
      lin_m,
      call_use_m,
      single_ret_p,
      single_ret_p,
      raw_mv_p,
      int64_t{32}
    ))) {
    return al_cons(al_list(
      [&]() -> AlVal {
        const auto xar_case_k = al_head(sk);
        if (al_equal(xar_case_k, al_sym("lsl"))) {
          return al_sym("cmp-r-lsl");
        } else if (al_equal(xar_case_k, al_sym("lsr"))) {
          return al_sym("cmp-r-lsr");
        } else {
          return al_sym("cmp-r-asr");
        }
      }(),
      al_nth(int64_t{1}, i1),
      rn,
      al_tail(sk)
    ), tail);
  } else if (al_eq(op1, al_sym("tst-r")) &&
    al_truthy(xa_be_a64_pp_dead_after_p(
      d,
      tail,
      lbl_m,
      lin_m,
      call_use_m,
      single_ret_p,
      single_ret_p,
      raw_mv_p,
      int64_t{32}
    ))) {
    const auto a = al_nth(int64_t{1}, i1);
    const auto b = al_nth(int64_t{2}, i1);
    const auto top = [&]() -> AlVal {
      const auto xar_case_k = al_head(sk);
      if (al_equal(xar_case_k, al_sym("lsl"))) {
        return al_sym("tst-r-lsl");
      } else if (al_equal(xar_case_k, al_sym("lsr"))) {
        return al_sym("tst-r-lsr");
      } else {
        return al_sym("tst-r-asr");
      }
    }();
    if (al_equal(b, d) && (!(al_equal(a, d))) && (a < int64_t{31})) {
      return al_cons(al_list(top, a, rn, al_tail(sk)), tail);
    } else if (al_equal(a, d) && (!(al_equal(b, d))) && (b < int64_t{31})) {
      return al_cons(al_list(top, b, rn, al_tail(sk)), tail);
    } else {
      return nullptr;
    }
  } else {
    const auto mop = xa_be_a64_peep_sh_op(op1, al_head(sk));
    if (al_is_null(mop) ||
      (!(al_nth(int64_t{1}, i1) < int64_t{31})) ||
      (!(al_equal(al_nth(int64_t{1}, i1), d) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          d,
          tail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        ))))) {
      return nullptr;
    } else {
      const auto dst = al_nth(int64_t{1}, i1);
      const auto a = al_nth(int64_t{2}, i1);
      const auto b = al_nth(int64_t{3}, i1);
      if (al_equal(b, d) && (!(al_equal(a, d))) && (a < int64_t{31})) {
        return al_cons(al_list(mop, dst, a, rn, al_tail(sk)), tail);
      } else if ((!(al_eq(op1, al_sym("sub-r")))) &&
        al_equal(a, d) &&
        (!(al_equal(b, d))) &&
        (b < int64_t{31})) {
        return al_cons(al_list(mop, dst, b, rn, al_tail(sk)), tail);
      } else {
        return nullptr;
      }
    }
  }
}

/// True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_noflag_mid_p(auto ins, auto r) {
  const auto op = al_head(ins);
  return al_and(
    [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r"))) {
        return true;
      } else {
        return nullptr;
      }
    }(),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
        const auto rb = al_shl(int64_t{1}, r);
        return (((ud & rb) == int64_t{0}) &&
          ((al_shr(ud, int64_t{29}) & rb) == int64_t{0}) &&
          (!(al_eq(op, al_sym("movk")) && al_equal(al_nth(int64_t{1}, ins), r))));
      }();
    }
  );
}

/// Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil.
// local
[[nodiscard]] AlVal xa_be_a64_pp_fold_cset_gap(auto r, auto cc, auto xs, auto mids, int64_t rem, auto lbl_m, auto lin_m, auto flag_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  if (al_is_null(xs) || al_is_null(al_tail(xs))) {
    return nullptr;
  } else {
    const auto i0 = al_head(xs);
    const auto i1 = al_head(al_tail(xs));
    const auto tail = al_tail(al_tail(xs));
    if (al_is_pair(mids) &&
      al_eq(al_head(i0), al_sym("cmp-i")) &&
      al_equal(al_nth(int64_t{1}, i0), r) &&
      al_equal(al_nth(int64_t{2}, i0), int64_t{0}) &&
      al_eq(al_head(i1), al_sym("csel")) &&
      (!(al_equal(al_nth(int64_t{2}, i1), r))) &&
      (!(al_equal(al_nth(int64_t{3}, i1), r))) &&
      (al_equal(al_nth(int64_t{4}, i1), "ne") ||
        al_equal(al_nth(int64_t{4}, i1), "eq") ||
        al_equal(al_nth(int64_t{4}, i1), "e")) &&
      (al_equal(al_nth(int64_t{1}, i1), r) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          r,
          tail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        ))) &&
      (!al_is_null(flag_m)) &&
      al_truthy(xa_be_a64_peep_flags_dead_next_p(tail, flag_m, int64_t{16}))) {
      const auto eff = al_if(al_equal(al_nth(int64_t{4}, i1), "ne"), [&]() { return cc; }, [&]() { return xa_be_a64_invert_cc(cc); });
      return al_cons(xa_append_fast(
        al_reverse(mids),
        al_list(
          al_list(
            al_sym("csel"),
            al_nth(int64_t{1}, i1),
            al_nth(int64_t{2}, i1),
            al_nth(int64_t{3}, i1),
            eff
          )
        )
      ), tail);
    } else if ((rem > int64_t{0}) && al_truthy(xa_be_a64_pp_noflag_mid_p(i0, r))) {
      return xa_be_a64_pp_fold_cset_gap(
        r,
        cc,
        al_tail(xs),
        al_cons(i0, mids),
        al_fx_sub(rem, int64_t{1}),
        lbl_m,
        lin_m,
        flag_m,
        call_use_m,
        single_ret_p,
        raw_mv_p
      );
    } else {
      return nullptr;
    }
  }
}

/// Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`.
[[nodiscard]] AlVal xa_be_a64_pp_fold_shift_pub(auto ins, auto i1, auto tail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  return xa_be_a64_pp_fold_shift(ins, i1, tail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
}

/// Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`.
// local
[[nodiscard]] AlVal xa_be_a64_pp_fold_mov_ldrx(auto r, auto s, auto i1, auto tail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  return xa_be_a64_pp_fold_mov_memrx(
    r,
    s,
    i1,
    tail,
    lbl_m,
    lin_m,
    call_use_m,
    single_ret_p,
    raw_mv_p
  );
}

/// CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx.
[[nodiscard]] AlVal xa_be_a64_pp_ext_rule(auto ins, auto r1, auto lbl_m, auto lin_m, auto flag_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  if (al_is_null(r1)) {
    return nullptr;
  } else {
    const auto op = al_head(ins);
    const auto i1 = al_head(r1);
    const auto tail = al_tail(r1);
    if ((al_eq(op, al_sym("orr-bm")) || al_eq(op, al_sym("orr-bm0"))) &&
      al_equal(al_nth(int64_t{2}, ins), int64_t{31}) &&
      (al_nth(int64_t{1}, ins) < int64_t{31}) &&
      (!(al_is_null(xa_be_a64_pp_fold_bm(ins, i1, tail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p))))) {
      return xa_be_a64_pp_fold_bm(ins, i1, tail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
    } else if ((al_eq(op, al_sym("ubfm")) || al_eq(op, al_sym("sbfm"))) &&
      (!(al_is_null(xa_be_a64_pp_fold_shift(ins, i1, tail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p))))) {
      return xa_be_a64_pp_fold_shift(ins, i1, tail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
    } else if (al_eq(op, al_sym("mul")) &&
      (al_eq(al_head(i1), al_sym("add-r")) || al_eq(al_head(i1), al_sym("sub-r"))) &&
      (al_nth(int64_t{1}, ins) < int64_t{31}) &&
      (al_nth(int64_t{2}, ins) < int64_t{31}) &&
      (al_nth(int64_t{3}, ins) < int64_t{31}) &&
      (al_nth(int64_t{1}, i1) < int64_t{31}) &&
      (al_nth(int64_t{2}, i1) < int64_t{31}) &&
      (al_nth(int64_t{3}, i1) < int64_t{31}) &&
      (al_equal(al_nth(int64_t{1}, i1), al_nth(int64_t{1}, ins)) ||
        al_truthy(xa_be_a64_pp_dead_after_p(
          al_nth(int64_t{1}, ins),
          tail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          single_ret_p,
          raw_mv_p,
          int64_t{32}
        )))) {
      const auto d = al_nth(int64_t{1}, ins);
      const auto ma = al_nth(int64_t{2}, ins);
      const auto mb = al_nth(int64_t{3}, ins);
      const auto dst = al_nth(int64_t{1}, i1);
      const auto x = al_nth(int64_t{2}, i1);
      const auto y = al_nth(int64_t{3}, i1);
      if (al_eq(al_head(i1), al_sym("add-r")) && (x == d) && (!(y == d))) {
        return al_cons(al_list(al_sym("madd"), dst, ma, mb, y), tail);
      } else if (al_eq(al_head(i1), al_sym("add-r")) && (y == d) && (!(x == d))) {
        return al_cons(al_list(al_sym("madd"), dst, ma, mb, x), tail);
      } else if (al_eq(al_head(i1), al_sym("sub-r")) && (y == d) && (!(x == d))) {
        return al_cons(al_list(al_sym("msub"), dst, ma, mb, x), tail);
      } else {
        return nullptr;
      }
    } else if (al_eq(op, al_sym("tst-bm")) &&
      al_equal(al_nth(int64_t{3}, ins), int64_t{0}) &&
      (al_nth(int64_t{1}, ins) < int64_t{31}) &&
      al_eq(al_head(i1), al_sym("bcond")) &&
      (al_equal(al_nth(int64_t{1}, i1), "eq") ||
        al_equal(al_nth(int64_t{1}, i1), "e") ||
        al_equal(al_nth(int64_t{1}, i1), "ne")) &&
      (!al_is_null(flag_m)) &&
      al_truthy(xa_be_a64_peep_flags_dead_both_p(tail, al_nth(int64_t{2}, i1), flag_m))) {
      const auto bit = (al_fx_sub(int64_t{64}, al_nth(int64_t{2}, ins)) & int64_t{63});
      return al_cons(al_list(
        (al_equal(al_nth(int64_t{1}, i1), "ne") ? al_sym("tbnz") : al_sym("tbz")),
        al_nth(int64_t{1}, ins),
        bit,
        al_nth(int64_t{2}, i1)
      ), tail);
    } else if (al_eq(al_head(i1), al_sym("mov-rr")) &&
      al_truthy(xa_be_a64_pp_retgt_ok_op_p(op)) &&
      (al_nth(int64_t{1}, ins) < int64_t{29}) &&
      (al_nth(int64_t{1}, i1) < int64_t{29}) &&
      (al_nth(int64_t{2}, i1) == al_nth(int64_t{1}, ins)) &&
      (!(al_nth(int64_t{1}, i1) == al_nth(int64_t{1}, ins))) &&
      al_truthy(xa_be_a64_pp_dead_after_p(
        al_nth(int64_t{1}, ins),
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      ))) {
      return al_cons(al_cons(op, al_cons(al_nth(int64_t{1}, i1), al_tail(al_tail(ins)))), tail);
    } else if (al_eq(op, al_sym("mov-rr")) &&
      (al_nth(int64_t{1}, ins) < int64_t{29}) &&
      (al_nth(int64_t{2}, ins) < int64_t{29}) &&
      (!(al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins))) &&
      (!(al_is_null(xa_be_a64_pp_fold_mov_ldrx(
        al_nth(int64_t{1}, ins),
        al_nth(int64_t{2}, ins),
        i1,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p
      ))))) {
      return xa_be_a64_pp_fold_mov_ldrx(
        al_nth(int64_t{1}, ins),
        al_nth(int64_t{2}, ins),
        i1,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p
      );
    } else {
      return xa_be_a64_pp_ext_rule_w2(
        ins,
        i1,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p
      );
    }
  }
}

/// Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil.
[[nodiscard]] AlVal xa_be_a64_pp_try_cset_gap(auto ins, auto r1, auto lbl_m, auto lin_m, auto flag_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  if (al_eq(al_head(ins), al_sym("cset")) &&
    (al_nth(int64_t{1}, ins) < int64_t{29}) &&
    (xa_be_a64_cc_code(al_nth(int64_t{2}, ins)) < int64_t{14})) {
    return xa_be_a64_pp_fold_cset_gap(
      al_nth(int64_t{1}, ins),
      al_nth(int64_t{2}, ins),
      r1,
      nullptr,
      int64_t{3},
      lbl_m,
      lin_m,
      flag_m,
      call_use_m,
      single_ret_p,
      raw_mv_p
    );
  } else {
    return nullptr;
  }
}

/// Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`.
// local
[[nodiscard]] AlVal xa_be_a64_vcse_kill(auto ks, auto dm, auto vm) {
  if (al_is_null(ks)) {
    return vm;
  } else {
    const auto k = al_head(ks);
    const auto e = al_get(vm, k);
    const auto hit = al_or(
      (!((dm & al_shl(int64_t{1}, k)) == int64_t{0})),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(e),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto t0 = al_head(e);
              return ((al_eq(t0, al_sym("add-i")) ||
                  al_eq(t0, al_sym("sub-i")) ||
                  al_eq(t0, al_sym("sbfm")) ||
                  al_eq(t0, al_sym("ubfm"))) &&
                (!((dm & al_shl(int64_t{1}, al_nth(int64_t{1}, e))) == int64_t{0})));
            }();
          }
        );
      }
    );
    return xa_be_a64_vcse_kill(
      al_tail(ks),
      dm,
      al_if(al_truthy(hit), [&]() { return al_del(vm, k); }, [&]() { return vm; })
    );
  }
}

/// Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil.
// local
[[nodiscard]] AlVal xa_be_a64_vcse_expr(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i"))) {
    if ((al_nth(int64_t{1}, ins) < int64_t{29}) &&
      (al_nth(int64_t{2}, ins) < int64_t{29}) &&
      (!(al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins)))) {
      return al_list(op, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
    } else {
      return nullptr;
    }
  } else if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn"))) {
    if (al_nth(int64_t{1}, ins) < int64_t{29}) {
      return al_list(op, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
    } else {
      return nullptr;
    }
  } else if (al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0"))) {
    if ((al_nth(int64_t{1}, ins) < int64_t{29}) && al_equal(al_nth(int64_t{2}, ins), int64_t{31})) {
      return al_list(op, al_nth(int64_t{3}, ins), al_nth(int64_t{4}, ins));
    } else {
      return nullptr;
    }
  } else if (al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("ubfm"))) {
    if ((al_nth(int64_t{1}, ins) < int64_t{29}) &&
      (al_nth(int64_t{2}, ins) < int64_t{29}) &&
      (!(al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins)))) {
      return al_list(op, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins), al_nth(int64_t{4}, ins));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant.
// local
[[nodiscard]] AlVal xa_be_a64_vcse_bm_fold(auto ins, auto vm) {
  const auto op = al_head(ins);
  if ((al_eq(op, al_sym("and-r")) || al_eq(op, al_sym("orr-r")) || al_eq(op, al_sym("eor-r"))) &&
    (al_nth(int64_t{1}, ins) < int64_t{31}) &&
    (al_nth(int64_t{2}, ins) < int64_t{31}) &&
    (al_nth(int64_t{3}, ins) < int64_t{31})) {
    const auto d = al_nth(int64_t{1}, ins);
    const auto a = al_nth(int64_t{2}, ins);
    const auto b = al_nth(int64_t{3}, ins);
    const auto eb = al_if(al_has(vm, b), [&]() { return al_get(vm, b); }, [&]() { return nullptr; });
    const auto ea = [&]() -> AlVal {
      if ((al_is_null(eb) ||
          (!(al_eq(al_head(eb), al_sym("orr-bm")) || al_eq(al_head(eb), al_sym("orr-bm0"))))) &&
        al_has(vm, a)) {
        return al_get(vm, a);
      } else {
        return nullptr;
      }
    }();
    const auto use_b = (al_is_pair(eb) &&
      (al_eq(al_head(eb), al_sym("orr-bm")) || al_eq(al_head(eb), al_sym("orr-bm0"))) &&
      (!(a == b)));
    const auto use_a = ((!al_truthy(use_b)) &&
      al_is_pair(ea) &&
      (al_eq(al_head(ea), al_sym("orr-bm")) || al_eq(al_head(ea), al_sym("orr-bm0"))) &&
      (!(a == b)));
    if (al_truthy(use_b)) {
      const auto bm0 = al_eq(al_head(eb), al_sym("orr-bm0"));
      return al_list(
        [&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("and-r"))) {
            if (al_truthy(bm0)) {
              return al_sym("and-bm0");
            } else {
              return al_sym("and-bm");
            }
          } else if (al_equal(xar_case_k, al_sym("orr-r"))) {
            if (al_truthy(bm0)) {
              return al_sym("orr-bm0");
            } else {
              return al_sym("orr-bm");
            }
          } else {
            if (al_truthy(bm0)) {
              return al_sym("eor-bm0");
            } else {
              return al_sym("eor-bm");
            }
          }
        }(),
        d,
        a,
        al_nth(int64_t{1}, eb),
        al_nth(int64_t{2}, eb)
      );
    } else if (al_truthy(use_a)) {
      const auto bm0 = al_eq(al_head(ea), al_sym("orr-bm0"));
      return al_list(
        [&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("and-r"))) {
            if (al_truthy(bm0)) {
              return al_sym("and-bm0");
            } else {
              return al_sym("and-bm");
            }
          } else if (al_equal(xar_case_k, al_sym("orr-r"))) {
            if (al_truthy(bm0)) {
              return al_sym("orr-bm0");
            } else {
              return al_sym("orr-bm");
            }
          } else {
            if (al_truthy(bm0)) {
              return al_sym("eor-bm0");
            } else {
              return al_sym("eor-bm");
            }
          }
        }(),
        d,
        b,
        al_nth(int64_t{1}, ea),
        al_nth(int64_t{2}, ea)
      );
    } else {
      return nullptr;
    }
  } else if (al_eq(op, al_sym("tst-r")) &&
    (al_nth(int64_t{1}, ins) < int64_t{31}) &&
    (al_nth(int64_t{2}, ins) < int64_t{31})) {
    const auto a = al_nth(int64_t{1}, ins);
    const auto b = al_nth(int64_t{2}, ins);
    const auto eb = al_if(al_has(vm, b), [&]() { return al_get(vm, b); }, [&]() { return nullptr; });
    const auto ea = [&]() -> AlVal {
      if ((al_is_null(eb) ||
          (!(al_eq(al_head(eb), al_sym("orr-bm")) || al_eq(al_head(eb), al_sym("orr-bm0"))))) &&
        al_has(vm, a)) {
        return al_get(vm, a);
      } else {
        return nullptr;
      }
    }();
    if (al_is_pair(eb) &&
      (al_eq(al_head(eb), al_sym("orr-bm")) || al_eq(al_head(eb), al_sym("orr-bm0"))) &&
      (!(a == b))) {
      return al_list(
        (al_eq(al_head(eb), al_sym("orr-bm0")) ? al_sym("tst-bm0") : al_sym("tst-bm")),
        a,
        al_nth(int64_t{1}, eb),
        al_nth(int64_t{2}, eb)
      );
    } else if (al_is_pair(ea) &&
      (al_eq(al_head(ea), al_sym("orr-bm")) || al_eq(al_head(ea), al_sym("orr-bm0"))) &&
      (!(a == b))) {
      return al_list(
        (al_eq(al_head(ea), al_sym("orr-bm0")) ? al_sym("tst-bm0") : al_sym("tst-bm")),
        b,
        al_nth(int64_t{1}, ea),
        al_nth(int64_t{2}, ea)
      );
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Intersect two available-expression maps (`'top` is the lattice identity element).
// local
[[nodiscard]] AlVal xa_be_a64_acse_meet_keys(auto ks, auto m1, auto m2, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto v = al_get(m1, k);
    return xa_be_a64_acse_meet_keys(
      al_tail(ks),
      m1,
      m2,
      al_if((al_has(m2, k) && al_equal(al_get(m2, k), v)), [&]() { return al_put(acc, k, v); }, [&]() { return acc; })
    );
  }
}

/// Lattice meet `m1 ^ m2` for forward available-expression dataflow.
// local
[[nodiscard]] AlVal xa_be_a64_acse_meet(auto m1, auto m2) {
  if (al_eq(m1, al_sym("top"))) {
    return m2;
  } else if (al_eq(m2, al_sym("top"))) {
    return m1;
  } else if ((al_len(m1) == int64_t{0}) || (al_len(m2) == int64_t{0})) {
    return AlMap{};
  } else {
    return xa_be_a64_acse_meet_keys(al_map_keys(m1), m1, m2, AlMap{});
  }
}

/// True when two available-expression maps have identical key/value bindings.
// local
[[nodiscard]] AlVal xa_be_a64_acse_eq_keys(auto ks, auto m1, auto m2) {
  if (al_is_null(ks)) {
    return true;
  } else if (al_has(m2, al_head(ks)) && al_equal(al_get(m1, al_head(ks)), al_get(m2, al_head(ks)))) {
    return xa_be_a64_acse_eq_keys(al_tail(ks), m1, m2);
  } else {
    return nullptr;
  }
}

/// Compare two available-expression states (`'top` or map) for fixpoint convergence.
// local
[[nodiscard]] AlVal xa_be_a64_acse_state_eq_p(auto a, auto b) {
  if (al_eq(a, b)) {
    return true;
  } else if (al_eq(a, al_sym("top")) || al_eq(b, al_sym("top"))) {
    return nullptr;
  } else if (!(al_len(a) == al_len(b))) {
    return nullptr;
  } else {
    return xa_be_a64_acse_eq_keys(al_map_keys(a), a, b);
  }
}

/// Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`.
// local
[[nodiscard]] AlVal xa_be_a64_acse_split(auto xs, int64_t bid, auto cur_rev, auto lbl_m, auto blks_rev) {
  if (al_is_null(xs)) {
    const auto all = al_if(al_is_pair(cur_rev), [&]() { return al_cons(al_list(al_reverse(cur_rev), nullptr, nullptr), blks_rev); }, [&]() { return blks_rev; });
    return al_cons(xa_air_list_to_vec(al_reverse(all)), lbl_m);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if (al_eq(op, al_sym("br"))) {
      return nullptr;
    } else if (al_eq(op, al_sym("lbl"))) {
      if (al_is_null(cur_rev)) {
        return xa_be_a64_acse_split(
          r1,
          bid,
          al_list(ins),
          al_put(lbl_m, al_head(al_tail(ins)), bid),
          blks_rev
        );
      } else {
        const auto nb = al_fx_add(bid, int64_t{1});
        return xa_be_a64_acse_split(
          r1,
          nb,
          al_list(ins),
          al_put(lbl_m, al_head(al_tail(ins)), nb),
          al_cons(al_list(al_reverse(cur_rev), nullptr, true), blks_rev)
        );
      }
    } else if (al_eq(op, al_sym("b")) || al_eq(op, al_sym("b-far"))) {
      return xa_be_a64_acse_split(
        r1,
        al_fx_add(bid, int64_t{1}),
        nullptr,
        lbl_m,
        al_cons(al_list(al_reverse(al_cons(ins, cur_rev)), al_list(al_head(al_tail(ins))), nullptr), blks_rev)
      );
    } else if (al_eq(op, al_sym("ret")) || al_eq(op, al_sym("brk"))) {
      return xa_be_a64_acse_split(
        r1,
        al_fx_add(bid, int64_t{1}),
        nullptr,
        lbl_m,
        al_cons(al_list(al_reverse(al_cons(ins, cur_rev)), nullptr, nullptr), blks_rev)
      );
    } else if (al_truthy([&]() -> AlVal {
      const auto tgt = xa_be_a64_lh_jmp_tgt(ins);
      return (!al_is_null(tgt));
    }())) {
      return xa_be_a64_acse_split(
        r1,
        al_fx_add(bid, int64_t{1}),
        nullptr,
        lbl_m,
        al_cons(al_list(al_reverse(al_cons(ins, cur_rev)), al_list(xa_be_a64_lh_jmp_tgt(ins)), true), blks_rev)
      );
    } else {
      return xa_be_a64_acse_split(r1, bid, al_cons(ins, cur_rev), lbl_m, blks_rev);
    }
  }
}

/// Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`.
// local
[[nodiscard]] AlVal xa_be_a64_acse_xfer(auto insns, auto vm) {
  if (al_is_null(insns)) {
    return vm;
  } else {
    const auto ins = al_head(insns);
    const auto op = al_head(ins);
    const auto r1 = al_tail(insns);
    if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr")) || al_eq(op, al_sym("svc"))) {
      return xa_be_a64_acse_xfer(r1, AlMap{});
    } else if (al_truthy([&]() -> AlVal {
      const auto e = xa_be_a64_vcse_expr(ins);
      return (!al_is_null(e));
    }())) {
      const auto e = xa_be_a64_vcse_expr(ins);
      const auto d = al_nth(int64_t{1}, ins);
      if (al_has(vm, d) && al_equal(al_get(vm, d), e)) {
        return xa_be_a64_acse_xfer(r1, vm);
      } else {
        return xa_be_a64_acse_xfer(
          r1,
          al_put(xa_be_a64_vcse_kill(al_map_keys(vm), al_shl(int64_t{1}, d), vm), d, e)
        );
      }
    } else {
      const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
      const auto dm0 = al_shr(ud, int64_t{29});
      const auto dm = al_if((al_eq(op, al_sym("movk")) && (al_nth(int64_t{1}, ins) < int64_t{29})), [&]() { return (dm0 | al_shl(int64_t{1}, al_nth(int64_t{1}, ins))); }, [&]() { return dm0; });
      const auto vm1 = [&]() -> AlVal {
        if (ud == int64_t{536870911}) {
          return AlMap{};
        } else if (dm == int64_t{0}) {
          return vm;
        } else {
          return xa_be_a64_vcse_kill(al_map_keys(vm), dm, vm);
        }
      }();
      return xa_be_a64_acse_xfer(r1, vm1);
    }
  }
}

/// Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline).
// local
[[nodiscard]] AlVal xa_be_a64_acse_prop_edge(int64_t tbid, int64_t nb, auto out_vm, auto in_m, auto chg) {
  if ((tbid < int64_t{0}) || (tbid >= nb)) {
    return al_cons(chg, in_m);
  } else {
    const auto safe_vm = al_if((al_len(out_vm) == int64_t{0}), [&]() { return out_vm; }, [&]() { return xa_be_a64_vcse_kill(al_map_keys(out_vm), int64_t{196608}, out_vm); });
    const auto old = al_if(al_has(in_m, tbid), [&]() { return al_get(in_m, tbid); }, [&]() { return al_sym("top"); });
    const auto nw = xa_be_a64_acse_meet(old, safe_vm);
    if (al_truthy(xa_be_a64_acse_state_eq_p(old, nw))) {
      return al_cons(chg, in_m);
    } else {
      return al_cons(true, al_put(in_m, tbid, nw));
    }
  }
}

/// One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`.
// local
[[nodiscard]] AlVal xa_be_a64_acse_sweep(auto bvec, int64_t i, int64_t nb, auto lbl_m, auto in_m, auto chg) {
  if (i >= nb) {
    return al_cons(chg, in_m);
  } else {
    const auto st = al_if(al_has(in_m, i), [&]() { return al_get(in_m, i); }, [&]() { return al_sym("top"); });
    if (al_eq(st, al_sym("top"))) {
      return xa_be_a64_acse_sweep(bvec, al_fx_add(i, int64_t{1}), nb, lbl_m, in_m, chg);
    } else {
      const auto blk = al_vec_ref(bvec, i);
      const auto out_vm = xa_be_a64_acse_xfer(al_nth(int64_t{0}, blk), st);
      const auto succs = al_nth(int64_t{1}, blk);
      const auto ft_p = al_nth(int64_t{2}, blk);
      const auto r1 = [&]() -> AlVal {
        if (al_is_pair(succs) && al_has(lbl_m, al_head(succs))) {
          return xa_be_a64_acse_prop_edge(
            al_narrow<int64_t>(al_get(lbl_m, al_head(succs))),
            nb,
            out_vm,
            in_m,
            chg
          );
        } else {
          return al_cons(chg, in_m);
        }
      }();
      const auto r2 = al_if(al_truthy(ft_p), [&]() { return xa_be_a64_acse_prop_edge(al_fx_add(i, int64_t{1}), nb, out_vm, al_tail(r1), al_head(r1)); }, [&]() { return r1; });
      return xa_be_a64_acse_sweep(
        bvec,
        al_fx_add(i, int64_t{1}),
        nb,
        lbl_m,
        al_tail(r2),
        al_head(r2)
      );
    }
  }
}

/// Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged.
// local
[[nodiscard]] AlVal xa_be_a64_acse_solve(auto bvec, int64_t nb, auto lbl_m, auto in_m, int64_t rem) {
  if (rem <= int64_t{0}) {
    return nullptr;
  } else {
    const auto r = xa_be_a64_acse_sweep(bvec, int64_t{0}, nb, lbl_m, in_m, nullptr);
    if (!al_truthy(al_head(r))) {
      return al_tail(r);
    } else {
      return xa_be_a64_acse_solve(bvec, nb, lbl_m, al_tail(r), al_fx_sub(rem, int64_t{1}));
    }
  }
}

/// Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`.
// local
[[nodiscard]] AlVal xa_be_a64_acse_rw_blk(auto insns, auto vm, auto acc) {
  if (al_is_null(insns)) {
    return acc;
  } else {
    const auto ins = al_head(insns);
    const auto op = al_head(ins);
    const auto r1 = al_tail(insns);
    if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr")) || al_eq(op, al_sym("svc"))) {
      return xa_be_a64_acse_rw_blk(r1, AlMap{}, al_cons(ins, acc));
    } else if (al_truthy([&]() -> AlVal {
      const auto e = xa_be_a64_vcse_expr(ins);
      return (!al_is_null(e));
    }())) {
      const auto e = xa_be_a64_vcse_expr(ins);
      const auto d = al_nth(int64_t{1}, ins);
      if (al_has(vm, d) && al_equal(al_get(vm, d), e)) {
        return xa_be_a64_acse_rw_blk(r1, vm, acc);
      } else {
        return xa_be_a64_acse_rw_blk(
          r1,
          al_put(xa_be_a64_vcse_kill(al_map_keys(vm), al_shl(int64_t{1}, d), vm), d, e),
          al_cons(ins, acc)
        );
      }
    } else if (al_truthy([&]() -> AlVal {
      const auto bf = xa_be_a64_vcse_bm_fold(ins, vm);
      return (!al_is_null(bf));
    }())) {
      const auto bf = xa_be_a64_vcse_bm_fold(ins, vm);
      const auto dm = al_shr(xa_be_a64_peep_live_ud(bf, int64_t{0}, int64_t{0}, nullptr), int64_t{29});
      const auto vm1 = al_if((dm == int64_t{0}), [&]() { return vm; }, [&]() { return xa_be_a64_vcse_kill(al_map_keys(vm), dm, vm); });
      return xa_be_a64_acse_rw_blk(r1, vm1, al_cons(bf, acc));
    } else {
      const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
      const auto dm0 = al_shr(ud, int64_t{29});
      const auto dm = al_if((al_eq(op, al_sym("movk")) && (al_nth(int64_t{1}, ins) < int64_t{29})), [&]() { return (dm0 | al_shl(int64_t{1}, al_nth(int64_t{1}, ins))); }, [&]() { return dm0; });
      const auto vm1 = [&]() -> AlVal {
        if (ud == int64_t{536870911}) {
          return AlMap{};
        } else if (dm == int64_t{0}) {
          return vm;
        } else {
          return xa_be_a64_vcse_kill(al_map_keys(vm), dm, vm);
        }
      }();
      return xa_be_a64_acse_rw_blk(r1, vm1, al_cons(ins, acc));
    }
  }
}

/// Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`.
// local
[[nodiscard]] AlVal xa_be_a64_acse_rw_all(auto bvec, int64_t i, int64_t nb, auto in_m, auto acc) {
  if (i >= nb) {
    return al_reverse(acc);
  } else {
    const auto blk = al_vec_ref(bvec, i);
    const auto st = al_if(al_has(in_m, i), [&]() { return al_get(in_m, i); }, [&]() { return al_sym("top"); });
    const auto vm = al_if(al_eq(st, al_sym("top")), [&]() { return AlMap{}; }, [&]() { return st; });
    return xa_be_a64_acse_rw_all(
      bvec,
      al_fx_add(i, int64_t{1}),
      nb,
      in_m,
      xa_be_a64_acse_rw_blk(al_nth(int64_t{0}, blk), vm, acc)
    );
  }
}

/// Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers).
// local
[[nodiscard]] AlVal xa_be_a64_acse_seed_adr(auto xs, auto lbl_m, auto in_m) {
  if (al_is_null(xs)) {
    return in_m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto in1 = [&]() -> AlVal {
      if ((al_eq(op, al_sym("adr-lbl")) || al_eq(op, al_sym("adr-lbl-add"))) &&
        al_has(lbl_m, al_nth(int64_t{2}, ins))) {
        return al_put(in_m, al_get(lbl_m, al_nth(int64_t{2}, ins)), AlMap{});
      } else {
        return in_m;
      }
    }();
    return xa_be_a64_acse_seed_adr(al_tail(xs), lbl_m, in1);
  }
}

/// CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
/// Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
[[nodiscard]] AlVal xa_be_a64_pp_val_cse(auto xs) {
  const auto sp = xa_be_a64_acse_split(xs, int64_t{0}, nullptr, AlMap{}, nullptr);
  if (al_is_null(sp)) {
    return xs;
  } else {
    const auto bvec = al_head(sp);
    const auto lbl_m = al_tail(sp);
    const auto nb = al_len(bvec);
    if ((nb == int64_t{0}) || (nb > int64_t{800})) {
      return xs;
    } else {
      const auto in0 = xa_be_a64_acse_seed_adr(xs, lbl_m, al_put(AlMap{}, int64_t{0}, AlMap{}));
      const auto in_m = xa_be_a64_acse_solve(bvec, nb, lbl_m, in0, int64_t{8});
      if (al_is_null(in_m)) {
        return xs;
      } else {
        return xa_be_a64_acse_rw_all(bvec, int64_t{0}, nb, in_m, nullptr);
      }
    }
  }
}

/// Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists.
// local
[[nodiscard]] AlVal xa_be_a64_pp_ref_lbls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("br"))) {
      return nullptr;
    } else {
      const auto tgt = [&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
          return al_head(al_tail(ins));
        } else if (al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x"))) {
          return al_nth(int64_t{2}, ins);
        } else if (al_equal(xar_case_k, al_sym("adr-str-x"))) {
          return al_nth(int64_t{3}, ins);
        } else {
          return xa_be_a64_lh_jmp_tgt(ins);
        }
      }();
      return xa_be_a64_pp_ref_lbls(
        al_tail(xs),
        al_if(al_is_null(tgt), [&]() { return m; }, [&]() { return al_put(m, tgt, true); })
      );
    }
  }
}

/// Delete every `[x29, off]` entry in `fm` whose current mapped register equals `r`.
// local
[[nodiscard]] AlVal xa_be_a64_fp_kill_offs(auto offs, int64_t r, auto fm) {
  if (al_is_null(offs)) {
    return fm;
  } else {
    const auto o = al_head(offs);
    const auto cur = al_get(fm, o);
    return xa_be_a64_fp_kill_offs(
      al_tail(offs),
      r,
      al_if((al_is_int(cur) && (cur == r)), [&]() { return al_del(fm, o); }, [&]() { return fm; })
    );
  }
}

/// Remove all `[x29, off] -> r` entries from state `st` (`st[0..28]` reverse lists, `st[29]` forward map) in O(k).
// local
// !unique: st: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_be_a64_fp_kill_reg(int64_t r, std::vector<AlVal> st) {
  const auto offs = al_vec_ref(st, r);
  if (al_is_null(offs)) {
    return st;
  } else {
    const auto fm1 = xa_be_a64_fp_kill_offs(offs, r, al_at_c<29>(st));
    return al_vec_set(al_vec_set(st, r, nullptr), int64_t{29}, fm1);
  }
}

/// Kill all `[x29, off] -> reg` entries whose reg bit is set in `mask`, clearing only matching reverse buckets.
// local
// !unique: st: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_be_a64_fp_kill_mask(int64_t mask, int64_t r, std::vector<AlVal> st) {
  if (mask == int64_t{0}) {
    return st;
  } else if ((mask & int64_t{1}) == int64_t{0}) {
    return xa_be_a64_fp_kill_mask(al_shr(mask, int64_t{1}), al_fx_add(r, int64_t{1}), st);
  } else {
    return xa_be_a64_fp_kill_mask(
      al_shr(mask, int64_t{1}),
      al_fx_add(r, int64_t{1}),
      xa_be_a64_fp_kill_reg(r, st)
    );
  }
}

/// Reset active reverse-index buckets indicated by `mask` and clear forward map `st[29]` in place.
// local
// !unique: st: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_be_a64_fp_clear_st(int64_t mask, int64_t r, std::vector<AlVal> st) {
  if (mask == int64_t{0}) {
    if (al_len(al_at_c<29>(st)) == int64_t{0}) {
      return st;
    } else {
      return al_vec_set(st, int64_t{29}, AlMap{});
    }
  } else if ((mask & int64_t{1}) == int64_t{0}) {
    return xa_be_a64_fp_clear_st(al_shr(mask, int64_t{1}), al_fx_add(r, int64_t{1}), st);
  } else {
    return xa_be_a64_fp_clear_st(
      al_shr(mask, int64_t{1}),
      al_fx_add(r, int64_t{1}),
      al_vec_set(st, r, nullptr)
    );
  }
}

/// Record `[x29, off] -> r` in forward map `st[29]` and reverse bucket `st[r]` unless already mapped to `r`.
// local
// !unique: st: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_be_a64_fp_put(int64_t off, int64_t r, std::vector<AlVal> st) {
  const auto fm = al_at_c<29>(st);
  const auto cur = al_get(fm, off);
  if (al_is_int(cur) && (cur == r)) {
    return st;
  } else {
    const auto offs = al_vec_ref(st, r);
    return al_vec_set(al_vec_set(st, r, al_cons(off, offs)), int64_t{29}, al_put(fm, off, r));
  }
}

/// Delete `[x29, off]` from forward map `st[29]` (stale reverse entries self-clean on register kill).
// local
// !unique: st: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xa_be_a64_fp_del(int64_t off, std::vector<AlVal> st) {
  const auto fm = al_at_c<29>(st);
  if (al_has(fm, off)) {
    return al_vec_set(st, int64_t{29}, al_del(fm, off));
  } else {
    return st;
  }
}

/// Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`).
// local
// !unique: st: !vec
[[nodiscard]] AlVal xa_be_a64_pp_fwd_fp_loop(auto xs, auto refl, auto safe_min, std::vector<AlVal> st, int64_t rm_mask, auto acc, auto chg) {
  if (al_is_null(xs)) {
    if (al_truthy(chg)) {
      return al_reverse(acc);
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if (al_eq(op, al_sym("lbl")) &&
      (!al_is_null(refl)) &&
      (!(al_has(refl, al_head(al_tail(ins)))))) {
      return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, al_cons(ins, acc), chg);
    } else if (al_eq(op, al_sym("lbl")) ||
      al_eq(op, al_sym("bl")) ||
      al_eq(op, al_sym("blr")) ||
      al_eq(op, al_sym("svc")) ||
      al_eq(op, al_sym("b")) ||
      al_eq(op, al_sym("b-far")) ||
      al_eq(op, al_sym("ret")) ||
      al_eq(op, al_sym("br")) ||
      al_eq(op, al_sym("brk"))) {
      return xa_be_a64_pp_fwd_fp_loop(
        r1,
        refl,
        safe_min,
        xa_be_a64_fp_clear_st(rm_mask, int64_t{0}, st),
        int64_t{0},
        al_cons(ins, acc),
        chg
      );
    } else if ((al_eq(op, al_sym("ldur-x")) || al_eq(op, al_sym("ldr-x"))) &&
      (al_nth(int64_t{2}, ins) == int64_t{29}) &&
      (al_nth(int64_t{3}, ins) >= safe_min) &&
      (al_nth(int64_t{3}, ins) < int64_t{-8}) &&
      (al_nth(int64_t{1}, ins) < int64_t{29})) {
      const auto rd = al_nth(int64_t{1}, ins);
      const auto off = al_nth(int64_t{3}, ins);
      const auto fm = al_at_c<29>(st);
      const auto hit = al_if(al_has(fm, off), [&]() { return al_get(fm, off); }, [&]() { return int64_t{-1}; });
      if (hit == rd) {
        return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, acc, true);
      } else if (hit >= int64_t{0}) {
        const auto bit = al_shl(int64_t{1}, rd);
        const std::vector<AlVal> st1 = al_if(((rm_mask & bit) == int64_t{0}), [&]() { return st; }, [&]() { return xa_be_a64_fp_kill_reg(rd, st); }); // !unique
        const auto rm1 = (rm_mask & (int64_t{-1} ^ bit));
        return xa_be_a64_pp_fwd_fp_loop(
          r1,
          refl,
          safe_min,
          st1,
          rm1,
          al_cons(al_list(al_sym("mov-rr"), rd, hit), acc),
          true
        );
      } else {
        const auto bit = al_shl(int64_t{1}, rd);
        const std::vector<AlVal> st1 = al_if(((rm_mask & bit) == int64_t{0}), [&]() { return st; }, [&]() { return xa_be_a64_fp_kill_reg(rd, st); }); // !unique
        const auto rm1 = (rm_mask & (int64_t{-1} ^ bit));
        const auto keep = ((!(rd == int64_t{16})) && (!(rd == int64_t{17})));
        return xa_be_a64_pp_fwd_fp_loop(
          r1,
          refl,
          safe_min,
          al_if(al_truthy(keep), [&]() { return xa_be_a64_fp_put(off, rd, st1); }, [&]() { return st1; }),
          al_if(al_truthy(keep), [&]() { return (rm1 | bit); }, [&]() { return rm1; }),
          al_cons(ins, acc),
          chg
        );
      }
    } else if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
      (al_nth(int64_t{2}, ins) == int64_t{29})) {
      const auto rv = al_nth(int64_t{1}, ins);
      const auto off = al_nth(int64_t{3}, ins);
      if (!((off & int64_t{7}) == int64_t{0})) {
        return xa_be_a64_pp_fwd_fp_loop(
          r1,
          refl,
          safe_min,
          xa_be_a64_fp_clear_st(rm_mask, int64_t{0}, st),
          int64_t{0},
          al_cons(ins, acc),
          chg
        );
      } else {
        const std::vector<AlVal> st1 = xa_be_a64_fp_del(off, st); // !unique
        const auto ok = ((off >= safe_min) &&
          (off < int64_t{-8}) &&
          (rv < int64_t{29}) &&
          (!(rv == int64_t{16})) &&
          (!(rv == int64_t{17})));
        return xa_be_a64_pp_fwd_fp_loop(
          r1,
          refl,
          safe_min,
          al_if(al_truthy(ok), [&]() { return xa_be_a64_fp_put(off, rv, st1); }, [&]() { return st1; }),
          al_if(al_truthy(ok), [&]() { return (rm_mask | al_shl(int64_t{1}, rv)); }, [&]() { return rm_mask; }),
          al_cons(ins, acc),
          chg
        );
      }
    } else if (al_eq(op, al_sym("stp-off")) && (al_nth(int64_t{3}, ins) == int64_t{29})) {
      const auto rt1 = al_nth(int64_t{1}, ins);
      const auto rt2 = al_nth(int64_t{2}, ins);
      const auto o1 = al_fx_mul(al_nth(int64_t{4}, ins), int64_t{8});
      const auto o2 = al_fx_add(o1, int64_t{8});
      const std::vector<AlVal> st1 = xa_be_a64_fp_del(o2, xa_be_a64_fp_del(o1, st)); // !unique
      const auto ok1 = ((o1 >= safe_min) &&
        (o1 < int64_t{-8}) &&
        (rt1 < int64_t{29}) &&
        (!(rt1 == int64_t{16})) &&
        (!(rt1 == int64_t{17})));
      const auto ok2 = ((o2 >= safe_min) &&
        (o2 < int64_t{-8}) &&
        (rt2 < int64_t{29}) &&
        (!(rt2 == int64_t{16})) &&
        (!(rt2 == int64_t{17})));
      const std::vector<AlVal> st2 = al_if(al_truthy(ok1), [&]() { return xa_be_a64_fp_put(o1, rt1, st1); }, [&]() { return st1; }); // !unique
      const auto rm2 = al_if(al_truthy(ok1), [&]() { return (rm_mask | al_shl(int64_t{1}, rt1)); }, [&]() { return rm_mask; });
      return xa_be_a64_pp_fwd_fp_loop(
        r1,
        refl,
        safe_min,
        al_if(al_truthy(ok2), [&]() { return xa_be_a64_fp_put(o2, rt2, st2); }, [&]() { return st2; }),
        al_if(al_truthy(ok2), [&]() { return (rm2 | al_shl(int64_t{1}, rt2)); }, [&]() { return rm2; }),
        al_cons(ins, acc),
        chg
      );
    } else if (al_eq(op, al_sym("ldp-off")) && (al_nth(int64_t{3}, ins) == int64_t{29})) {
      const auto rt1 = al_nth(int64_t{1}, ins);
      const auto rt2 = al_nth(int64_t{2}, ins);
      const auto o1 = al_fx_mul(al_nth(int64_t{4}, ins), int64_t{8});
      const auto o2 = al_fx_add(o1, int64_t{8});
      const auto dm = (al_if((rt1 < int64_t{29}), [&]() { return al_shl(int64_t{1}, rt1); }, [&]() { return int64_t{0}; }) | al_if((rt2 < int64_t{29}), [&]() { return al_shl(int64_t{1}, rt2); }, [&]() { return int64_t{0}; }));
      const auto clr = ((rt1 == int64_t{29}) || (rt2 == int64_t{29}));
      const auto hit = al_if(al_truthy(clr), [&]() { return int64_t{0}; }, [&]() { return (rm_mask & dm); });
      const std::vector<AlVal> st1 = [&]() -> AlVal {
        if (al_truthy(clr)) {
          return xa_be_a64_fp_clear_st(rm_mask, int64_t{0}, st);
        } else if (hit == int64_t{0}) {
          return st;
        } else {
          return xa_be_a64_fp_kill_mask(hit, int64_t{0}, st);
        }
      }(); // !unique
      const auto rm1 = al_if(al_truthy(clr), [&]() { return int64_t{0}; }, [&]() { return (rm_mask & (int64_t{-1} ^ hit)); });
      const auto ok1 = ((o1 >= safe_min) &&
        (o1 < int64_t{-8}) &&
        (rt1 < int64_t{29}) &&
        (!(rt1 == int64_t{16})) &&
        (!(rt1 == int64_t{17})));
      const auto ok2 = ((o2 >= safe_min) &&
        (o2 < int64_t{-8}) &&
        (rt2 < int64_t{29}) &&
        (!(rt2 == int64_t{16})) &&
        (!(rt2 == int64_t{17})));
      const std::vector<AlVal> st2 = al_if(al_truthy(ok1), [&]() { return xa_be_a64_fp_put(o1, rt1, st1); }, [&]() { return st1; }); // !unique
      const auto rm2 = al_if(al_truthy(ok1), [&]() { return (rm1 | al_shl(int64_t{1}, rt1)); }, [&]() { return rm1; });
      return xa_be_a64_pp_fwd_fp_loop(
        r1,
        refl,
        safe_min,
        al_if(al_truthy(ok2), [&]() { return xa_be_a64_fp_put(o2, rt2, st2); }, [&]() { return st2; }),
        al_if(al_truthy(ok2), [&]() { return (rm2 | al_shl(int64_t{1}, rt2)); }, [&]() { return rm2; }),
        al_cons(ins, acc),
        chg
      );
    } else if (rm_mask == int64_t{0}) {
      return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, int64_t{0}, al_cons(ins, acc), chg);
    } else if ((al_truthy([&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("str-rh")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("str-rs")) || al_equal(xar_case_k, al_sym("str-rq")) || al_equal(xar_case_k, al_sym("stlr-x")) || al_equal(xar_case_k, al_sym("stlr-w")) || al_equal(xar_case_k, al_sym("stlr-h")) || al_equal(xar_case_k, al_sym("stlr-b"))) {
            return true;
          } else {
            return nullptr;
          }
        }()) &&
        ((al_nth(int64_t{2}, ins) == int64_t{29}) || (al_nth(int64_t{2}, ins) == int64_t{31}))) ||
      (al_truthy([&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("ldp-post"))) {
            return true;
          } else {
            return nullptr;
          }
        }()) &&
        ((al_nth(int64_t{3}, ins) == int64_t{29}) || (al_nth(int64_t{3}, ins) == int64_t{31}))) ||
      al_truthy([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("stlxr-x")) || al_equal(xar_case_k, al_sym("stlxr-w")) || al_equal(xar_case_k, al_sym("stlxr-h")) || al_equal(xar_case_k, al_sym("stlxr-b")) || al_equal(xar_case_k, al_sym("casal-x")) || al_equal(xar_case_k, al_sym("casal-w")) || al_equal(xar_case_k, al_sym("casal-h")) || al_equal(xar_case_k, al_sym("casal-b")) || al_equal(xar_case_k, al_sym("ldaddal-x")) || al_equal(xar_case_k, al_sym("ldaddal-w")) || al_equal(xar_case_k, al_sym("ldaddal-h")) || al_equal(xar_case_k, al_sym("ldaddal-b")) || al_equal(xar_case_k, al_sym("swpal-x")) || al_equal(xar_case_k, al_sym("swpal-w")) || al_equal(xar_case_k, al_sym("swpal-h")) || al_equal(xar_case_k, al_sym("swpal-b")) || al_equal(xar_case_k, al_sym("ldsetal-x")) || al_equal(xar_case_k, al_sym("ldsetal-w")) || al_equal(xar_case_k, al_sym("ldclral-x")) || al_equal(xar_case_k, al_sym("ldclral-w")) || al_equal(xar_case_k, al_sym("adr-str-x"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
      return xa_be_a64_pp_fwd_fp_loop(
        r1,
        refl,
        safe_min,
        xa_be_a64_fp_clear_st(rm_mask, int64_t{0}, st),
        int64_t{0},
        al_cons(ins, acc),
        chg
      );
    } else {
      const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
      const auto dm0 = al_shr(ud, int64_t{29});
      const auto dm = al_if((al_eq(op, al_sym("movk")) && (al_nth(int64_t{1}, ins) < int64_t{29})), [&]() { return (dm0 | al_shl(int64_t{1}, al_nth(int64_t{1}, ins))); }, [&]() { return dm0; });
      const auto clr = al_or(
        (ud == int64_t{536870911}),
        [&]() -> AlVal {
          return al_and(
            al_or(
              al_eq(op, al_sym("movk")),
              [&]() -> AlVal {
                return xa_be_a64_peep_single_gpr_def_p(op);
              }
            ),
            [&]() -> AlVal {
              return al_equal(al_nth(int64_t{1}, ins), int64_t{29});
            }
          );
        }
      );
      const auto hit = al_if(al_truthy(clr), [&]() { return int64_t{0}; }, [&]() { return (rm_mask & dm); });
      const std::vector<AlVal> st1 = [&]() -> AlVal {
        if (al_truthy(clr)) {
          return xa_be_a64_fp_clear_st(rm_mask, int64_t{0}, st);
        } else if (hit == int64_t{0}) {
          return st;
        } else {
          return xa_be_a64_fp_kill_mask(hit, int64_t{0}, st);
        }
      }(); // !unique
      const auto rm1 = al_if(al_truthy(clr), [&]() { return int64_t{0}; }, [&]() { return (rm_mask & (int64_t{-1} ^ hit)); });
      return xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st1, rm1, al_cons(ins, acc), chg);
    }
  }
}

/// Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged).
[[nodiscard]] AlVal xa_be_a64_pp_fwd_fp_reloads(auto xs, auto safe_min) {
  if (safe_min >= int64_t{-8}) {
    return xs;
  } else {
    const auto r = xa_be_a64_pp_fwd_fp_loop(
      xs,
      xa_be_a64_pp_ref_lbls(xs, AlMap{}),
      safe_min,
      al_vec_set(xa_air_mk_vec_fill(int64_t{30}, nullptr), int64_t{29}, AlMap{}),
      int64_t{0},
      nullptr,
      nullptr
    );
    if (al_is_null(r)) {
      return xs;
    } else {
      return r;
    }
  }
}

/// True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`.
[[nodiscard]] AlVal xa_be_a64_lh_regoff_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("str-rh")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("str-rs")) || al_equal(xar_case_k, al_sym("str-rq"))) {
    return true;
  } else {
    return nullptr;
  }
}

/// True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`).
[[nodiscard]] AlVal xa_be_a64_lh_regoff_st_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("str-rh")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("str-rs")) || al_equal(xar_case_k, al_sym("str-rq"))) {
    return true;
  } else {
    return nullptr;
  }
}

/// Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
/// Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
[[nodiscard]] AlVal xa_be_a64_lh_jmp_tgt(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
    return al_head(al_tail(ins));
  } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz-far"))) {
    return al_nth(int64_t{2}, ins);
  } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
    return al_nth(int64_t{3}, ins);
  } else {
    return nullptr;
  }
}

/// Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_index(auto v, int64_t i, int64_t n, auto lpos, auto jcnt) {
  if (i >= n) {
    return al_cons(lpos, jcnt);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("lbl"))) {
      return xa_be_a64_lh_index(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        al_put(lpos, al_head(al_tail(ins)), i),
        jcnt
      );
    } else {
      const auto tgt = xa_be_a64_lh_jmp_tgt(ins);
      if (!al_is_null(tgt)) {
        return xa_be_a64_lh_index(
          v,
          al_fx_add(i, int64_t{1}),
          n,
          lpos,
          al_put(jcnt, tgt, al_fx_add(al_if(al_has(jcnt, tgt), [&]() { return al_get(jcnt, tgt); }, [&]() { return int64_t{0}; }), int64_t{1}))
        );
      } else {
        return xa_be_a64_lh_index(v, al_fx_add(i, int64_t{1}), n, lpos, jcnt);
      }
    }
  }
}

/// Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live.
[[nodiscard]] AlVal xa_be_a64_lh_live_at(auto lbl, auto lbl_m, auto lin_m) {
  if (!(al_has(lbl_m, lbl))) {
    return int64_t{536870911};
  } else {
    const auto bid = al_get(lbl_m, lbl);
    if (!al_is_map(lin_m)) {
      if ((bid >= int64_t{0}) && (bid < al_len(lin_m))) {
        return al_vec_ref(lin_m, bid);
      } else {
        return int64_t{536870911};
      }
    } else if (al_has(lin_m, bid)) {
      return al_get(lin_m, bid);
    } else {
      return int64_t{536870911};
    }
  }
}

/// Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting.
[[nodiscard]] AlVal xa_be_a64_lh_index_pub(auto v, auto i, auto n, auto lpos, auto jcnt) {
  return xa_be_a64_lh_index(v, al_narrow<int64_t>(i), al_narrow<int64_t>(n), lpos, jcnt);
}

/// Partition `[h..be]` into basic blocks and return `(cons p2b cyc-blks)` where `cyc-blks` is the set of block ids
/// in `[h..be]` that can reach any branch targeting `hlbl`, or nil if `[h..be]` exceeds 64 blocks.
// local
[[nodiscard]] AlVal xa_be_a64_lh_split_slice(auto v, int64_t i, int64_t be, int64_t bid, int64_t bstart, auto p2b, auto bends) {
  if (bid > int64_t{64}) {
    return nullptr;
  } else if (i > be) {
    if (bstart <= be) {
      return al_cons(p2b, al_put(bends, bid, al_cons(bstart, be)));
    } else {
      return al_cons(p2b, bends);
    }
  } else {
    const auto op = al_head(al_vec_ref(v, i));
    const auto is_lbl = al_eq(op, al_sym("lbl"));
    const auto is_end = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }();
    if (al_truthy(is_lbl) && (i > bstart)) {
      return xa_be_a64_lh_split_slice(
        v,
        i,
        be,
        al_fx_add(bid, int64_t{1}),
        i,
        p2b,
        al_put(bends, bid, al_cons(bstart, al_fx_sub(i, int64_t{1})))
      );
    } else if (al_truthy(is_end)) {
      return xa_be_a64_lh_split_slice(
        v,
        al_fx_add(i, int64_t{1}),
        be,
        al_fx_add(bid, int64_t{1}),
        al_fx_add(i, int64_t{1}),
        al_put(p2b, i, bid),
        al_put(bends, bid, al_cons(bstart, i))
      );
    } else {
      return xa_be_a64_lh_split_slice(
        v,
        al_fx_add(i, int64_t{1}),
        be,
        bid,
        bstart,
        al_put(p2b, i, bid),
        bends
      );
    }
  }
}

/// Build reverse intra-slice CFG edges `preds-m` (`tbid -> list of pred bids`) and seed worklist of blocks targeting `hlbl`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_slice_preds(auto v, int64_t bid, int64_t nb, int64_t h, int64_t be, auto hlbl, auto lpos, auto p2b, auto bends, auto preds_m, auto wl) {
  if (bid >= nb) {
    return al_cons(preds_m, wl);
  } else {
    const auto rg = al_get(bends, bid);
    const auto e = al_tail(rg);
    const auto ins = al_vec_ref(v, e);
    const auto op = al_head(ins);
    const auto uncond = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }();
    const auto p1 = al_if(((!al_truthy(uncond)) && (al_fx_add(bid, int64_t{1}) < nb)), [&]() { return al_put(preds_m, al_fx_add(bid, int64_t{1}), al_cons(bid, al_if(al_has(preds_m, al_fx_add(bid, int64_t{1})), [&]() { return al_get(preds_m, al_fx_add(bid, int64_t{1})); }, [&]() { return nullptr; }))); }, [&]() { return preds_m; });
    const auto tgt = xa_be_a64_lh_jmp_tgt(ins);
    const auto tpos = al_if(((!al_is_null(tgt)) && al_has(lpos, tgt)), [&]() { return al_get(lpos, tgt); }, [&]() { return int64_t{-1}; });
    const auto in_t = ((tpos >= h) && (tpos <= be));
    const auto p2 = [&]() -> AlVal {
      if (al_truthy(in_t)) {
        const auto tb = al_get(p2b, tpos);
        return al_put(p1, tb, al_cons(bid, al_if(al_has(p1, tb), [&]() { return al_get(p1, tb); }, [&]() { return nullptr; })));
      } else {
        return p1;
      }
    }();
    const auto wl1 = al_if(al_equal(tgt, hlbl), [&]() { return al_cons(bid, wl); }, [&]() { return wl; });
    return xa_be_a64_lh_slice_preds(
      v,
      al_fx_add(bid, int64_t{1}),
      nb,
      h,
      be,
      hlbl,
      lpos,
      p2b,
      bends,
      p2,
      wl1
    );
  }
}

/// Backward BFS over intra-slice predecessors returning set of block ids that can reach a backedge to `hlbl`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_cyc_bfs(auto wl, auto preds_m, auto seen) {
  if (al_is_null(wl)) {
    return seen;
  } else {
    const auto b = al_head(wl);
    if (al_has(seen, b)) {
      return xa_be_a64_lh_cyc_bfs(al_tail(wl), preds_m, seen);
    } else {
      return xa_be_a64_lh_cyc_bfs(
        xa_append_fast(
          al_if(al_has(preds_m, b), [&]() { return al_get(preds_m, b); }, [&]() { return nullptr; }),
          al_tail(wl)
        ),
        preds_m,
        al_put(seen, b, true)
      );
    }
  }
}

/// Compute `(cons p2b cyc-blks)` for `[h..be]` so early-exit-only `ret` blocks do not poison loop-cycle `def-m`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_cycle_info(auto v, int64_t h, int64_t be, auto hlbl, auto lpos) {
  const auto sp = xa_be_a64_lh_split_slice(v, h, be, int64_t{0}, h, AlMap{}, AlMap{});
  if (al_is_null(sp)) {
    return nullptr;
  } else {
    const auto p2b = al_head(sp);
    const auto bends = al_tail(sp);
    const auto nb = al_len(bends);
    const auto pr = xa_be_a64_lh_slice_preds(
      v,
      int64_t{0},
      nb,
      h,
      be,
      hlbl,
      lpos,
      p2b,
      bends,
      AlMap{},
      nullptr
    );
    return al_cons(p2b, xa_be_a64_lh_cyc_bfs(al_tail(pr), al_head(pr), AlMap{}));
  }
}

/// True when every label in `llist` receives 100% of its jumps from inside `[h..be]`, except optional `ex-lbl` which has +1.
// local
[[nodiscard]] AlVal xa_be_a64_lh_entries_ok_p(auto llist, auto jcnt, auto in_jcnt, auto ex_lbl) {
  if (al_is_null(llist)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto l = al_head(llist);
    const auto tot = al_if(al_has(jcnt, l), [&]() { return al_get(jcnt, l); }, [&]() { return int64_t{0}; });
    const auto in = al_if(al_has(in_jcnt, l), [&]() { return al_get(in_jcnt, l); }, [&]() { return int64_t{0}; });
    const auto want = al_if(((!al_is_null(ex_lbl)) && al_equal(l, ex_lbl)), [&]() { return al_fx_add(in, int64_t{1}); }, [&]() { return in; });
    return (tot == want);
  }())) {
    return xa_be_a64_lh_entries_ok_p(al_tail(llist), jcnt, in_jcnt, ex_lbl);
  } else {
    return nullptr;
  }
}

/// Find the unique jump index in `xs` outside `[h..be]`, or -1.
// local
[[nodiscard]] AlVal xa_be_a64_lh_find_out_jsrc(auto xs, int64_t h, int64_t be, int64_t found) {
  if (al_is_null(xs)) {
    return found;
  } else {
    const auto p = al_head(xs);
    if ((p >= h) && (p <= be)) {
      return xa_be_a64_lh_find_out_jsrc(al_tail(xs), h, be, found);
    } else if (found >= int64_t{0}) {
      return int64_t{-1};
    } else {
      return xa_be_a64_lh_find_out_jsrc(al_tail(xs), h, be, p);
    }
  }
}

/// Scan natural loop slice `v[h..be]`: verify call-free, allow early-exit `ret` blocks outside the cycle,
/// verify single-entry (fallthrough, rotated `b L_test`, single outside jump, or pure cold diamonds),
/// and return `(list def-m touch-m exit-live cands)` (using `all-def-m` whenever the cold-diamond fallback is taken).
// local
[[nodiscard]] AlVal xa_be_a64_lh_scan_loop(auto v, int64_t i, int64_t h, int64_t be, int64_t n, auto lpos, auto jcnt, auto jsrc, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p, auto p2b, auto cyc_m, auto ex_lbl, auto allow_cd, int64_t def_m, int64_t all_def_m, int64_t tch_m, int64_t ex_m, auto in_jcnt, auto llist, auto cands) {
  if (i > be) {
    if (!al_is_pair(cands)) {
      return nullptr;
    } else if (al_truthy(xa_be_a64_lh_entries_ok_p(llist, jcnt, in_jcnt, ex_lbl))) {
      return al_list(def_m, tch_m, ex_m, cands);
    } else if (al_truthy(allow_cd)) {
      const auto cd = xa_be_a64_lh_check_entries(
        v,
        llist,
        n,
        h,
        be,
        jcnt,
        jsrc,
        lbl_m,
        lin_m,
        int64_t{0},
        int64_t{0},
        int64_t{0}
      );
      if (al_is_null(cd)) {
        return nullptr;
      } else {
        return al_list(
          (all_def_m | al_nth(int64_t{1}, cd)),
          (tch_m | (al_nth(int64_t{0}, cd) | al_nth(int64_t{1}, cd))),
          (ex_m | al_nth(int64_t{2}, cd)),
          cands
        );
      }
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    const auto in_cyc = al_has(cyc_m, al_get(p2b, i));
    if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("svc")) || al_equal(xar_case_k, al_sym("brk")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x")) || al_equal(xar_case_k, al_sym("adr-str-x")) || al_equal(xar_case_k, al_sym("b-far"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return nullptr;
    } else if (al_eq(op, al_sym("ret"))) {
      if (al_truthy(in_cyc)) {
        return nullptr;
      } else {
        const auto rl = ((al_truthy(single_ret_p) && (!al_truthy(raw_mv_p))) ? int64_t{1} : int64_t{255});
        return xa_be_a64_lh_scan_loop(
          v,
          al_fx_add(i, int64_t{1}),
          h,
          be,
          n,
          lpos,
          jcnt,
          jsrc,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          p2b,
          cyc_m,
          ex_lbl,
          allow_cd,
          def_m,
          all_def_m,
          tch_m,
          (ex_m | rl),
          in_jcnt,
          llist,
          cands
        );
      }
    } else {
      const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
      const auto u = (ud & int64_t{536870911});
      const auto d0 = al_shr(ud, int64_t{29});
      const auto d = al_if((al_eq(op, al_sym("movk")) && (al_nth(int64_t{1}, ins) < int64_t{29})), [&]() { return (d0 | al_shl(int64_t{1}, al_nth(int64_t{1}, ins))); }, [&]() { return d0; });
      if (ud == int64_t{536870911}) {
        return nullptr;
      } else {
        const auto dm1 = al_if(al_truthy(in_cyc), [&]() { return (def_m | d); }, [&]() { return def_m; });
        const auto adm1 = (all_def_m | d);
        const auto tm1 = (tch_m | (u | d));
        const auto ll1 = al_if(al_eq(op, al_sym("lbl")), [&]() { return al_cons(al_head(al_tail(ins)), llist); }, [&]() { return llist; });
        const auto tgt = xa_be_a64_lh_jmp_tgt(ins);
        const auto tpos = al_if(((!al_is_null(tgt)) && al_has(lpos, tgt)), [&]() { return al_get(lpos, tgt); }, [&]() { return int64_t{-1}; });
        const auto in_tgt = ((tpos >= h) && (tpos <= be));
        const auto ij1 = al_if(al_truthy(in_tgt), [&]() { return al_put(in_jcnt, tgt, al_fx_add(al_if(al_has(in_jcnt, tgt), [&]() { return al_get(in_jcnt, tgt); }, [&]() { return int64_t{0}; }), int64_t{1})); }, [&]() { return in_jcnt; });
        const auto ex1 = al_if(((!al_is_null(tgt)) && (!al_truthy(in_tgt))), [&]() { return (ex_m | xa_be_a64_lh_live_at(tgt, lbl_m, lin_m)); }, [&]() { return ex_m; });
        const auto c1 = [&]() -> AlVal {
          if (al_truthy(in_cyc) &&
            (al_eq(op, al_sym("add-i")) || al_eq(op, al_sym("sub-i"))) &&
            al_equal(al_nth(int64_t{1}, ins), int64_t{16}) &&
            (al_nth(int64_t{2}, ins) < int64_t{29}) &&
            (!(al_nth(int64_t{2}, ins) == int64_t{16})) &&
            (!(al_nth(int64_t{2}, ins) == int64_t{17})) &&
            (i < be) &&
            al_truthy([&]() -> AlVal {
              const auto nx = al_vec_ref(v, al_fx_add(i, int64_t{1}));
              return al_and(
                xa_be_a64_lh_regoff_op_p(al_head(nx)),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_nth(int64_t{2}, nx), int64_t{16}),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_equal(al_nth(int64_t{3}, nx), int64_t{16}))),
                        [&]() -> AlVal {
                          return al_and(
                            ((!al_truthy(xa_be_a64_lh_regoff_st_p(al_head(nx)))) ||
                              (!(al_equal(al_nth(int64_t{1}, nx), int64_t{16})))),
                            [&]() -> AlVal {
                              return al_or(
                                al_and(
                                  [&]() -> AlVal {
                                    const auto xar_case_k = al_head(nx);
                                    if (al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx"))) {
                                      return true;
                                    } else {
                                      return nullptr;
                                    }
                                  }(),
                                  [&]() -> AlVal {
                                    return al_equal(al_nth(int64_t{1}, nx), int64_t{16});
                                  }
                                ),
                                [&]() -> AlVal {
                                  return [&]() -> AlVal {
                                    const auto p2 = al_fx_add(i, int64_t{2});
                                    const auto e2 = al_if((al_fx_add(p2, int64_t{130}) < n), [&]() { return al_fx_add(p2, int64_t{130}); }, [&]() { return n; });
                                    const auto t16 = xa_air_opt_lv_vec_to_list(v, p2, e2, nullptr);
                                    return xa_be_a64_pp_dead_after_p(
                                      int64_t{16},
                                      t16,
                                      lbl_m,
                                      lin_m,
                                      call_use_m,
                                      single_ret_p,
                                      single_ret_p,
                                      raw_mv_p,
                                      int64_t{128}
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
            }())) {
            return al_cons(al_list(i, op, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins)), cands);
          } else {
            return cands;
          }
        }();
        return xa_be_a64_lh_scan_loop(
          v,
          al_fx_add(i, int64_t{1}),
          h,
          be,
          n,
          lpos,
          jcnt,
          jsrc,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          p2b,
          cyc_m,
          ex_lbl,
          allow_cd,
          dm1,
          adm1,
          tm1,
          ex1,
          ij1,
          ll1,
          c1
        );
      }
    }
  }
}

/// Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs.
// local
[[nodiscard]] AlVal xa_be_a64_lh_assign(auto cands, auto def_m, auto h_lin, auto busy_m, auto tail, auto jtail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p, int64_t r, int64_t lim, auto km, auto pins) {
  if (al_is_null(cands) || (lim <= int64_t{0}) || (r >= int64_t{16})) {
    return al_cons(km, al_reverse(pins));
  } else {
    const auto c = al_head(cands);
    const auto op = al_nth(int64_t{1}, c);
    const auto base = al_nth(int64_t{2}, c);
    const auto disp = al_nth(int64_t{3}, c);
    const auto k = al_cat((al_eq(op, al_sym("add-i")) ? "+" : "-"), al_cat(al_str(base), al_cat(":", al_str(disp))));
    if ((!((def_m & al_shl(int64_t{1}, base)) == int64_t{0})) ||
      ((h_lin & al_shl(int64_t{1}, base)) == int64_t{0}) ||
      al_has(km, k)) {
      return xa_be_a64_lh_assign(
        al_tail(cands),
        def_m,
        h_lin,
        busy_m,
        tail,
        jtail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p,
        r,
        lim,
        km,
        pins
      );
    } else {
      const auto fr = xa_be_a64_lh_find_free(
        r,
        al_narrow<int64_t>(busy_m),
        tail,
        jtail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p
      );
      if (fr < int64_t{0}) {
        return al_cons(km, al_reverse(pins));
      } else {
        return xa_be_a64_lh_assign(
          al_tail(cands),
          def_m,
          h_lin,
          (busy_m | al_shl(int64_t{1}, fr)),
          tail,
          jtail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          al_fx_add(fr, int64_t{1}),
          al_fx_sub(lim, int64_t{1}),
          al_put(km, k, fr),
          al_cons(al_list(op, fr, base, disp), pins)
        );
      }
    }
  }
}

/// Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail` and `jtail`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_find_free(int64_t r, int64_t busy_m, auto tail, auto jtail, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  if (r >= int64_t{16}) {
    return int64_t{-1};
  } else if (((busy_m & al_shl(int64_t{1}, r)) == int64_t{0}) &&
    (al_is_null(tail) ||
      al_truthy(xa_be_a64_pp_dead_after_p(
        r,
        tail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      ))) &&
    (al_is_null(jtail) ||
      al_truthy(xa_be_a64_pp_dead_after_p(
        r,
        jtail,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        single_ret_p,
        raw_mv_p,
        int64_t{32}
      )))) {
    return r;
  } else {
    return xa_be_a64_lh_find_free(
      al_fx_add(r, int64_t{1}),
      busy_m,
      tail,
      jtail,
      lbl_m,
      lin_m,
      call_use_m,
      single_ret_p,
      raw_mv_p
    );
  }
}

/// Record `(cand-pos -> hoisted-reg)` entries in `rw-m` for all candidates whose key was assigned in `km`.
// local
[[nodiscard]] AlVal xa_be_a64_lh_record_rw(auto cands, auto km, auto rw_m) {
  if (al_is_null(cands)) {
    return rw_m;
  } else {
    const auto c = al_head(cands);
    const auto k = al_cat((al_eq(al_nth(int64_t{1}, c), al_sym("add-i")) ? "+" : "-"), al_cat(al_str(al_nth(int64_t{2}, c)), al_cat(":", al_str(al_nth(int64_t{3}, c)))));
    return xa_be_a64_lh_record_rw(
      al_tail(cands),
      km,
      al_if(al_has(km, k), [&]() { return al_put(rw_m, al_nth(int64_t{0}, c), al_get(km, k)); }, [&]() { return rw_m; })
    );
  }
}

/// Classify loop entry shape for header `i` (`(lbl lbl)`) with backedge `be`: returns `(list ins-pos entry-lbl ex-lbl allow-cd jpos)` or nil.
// local
[[nodiscard]] AlVal xa_be_a64_lh_entry_plan(auto v, int64_t i, int64_t be, int64_t min_pos, auto lbl, auto lpos, auto jsrc) {
  const auto prev = al_vec_ref(v, al_fx_sub(i, int64_t{1}));
  const auto pop = al_head(prev);
  const auto prev_uncond = [&]() -> AlVal {
    const auto xar_case_k = pop;
    if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
      return true;
    } else {
      return nullptr;
    }
  }();
  if (!al_truthy(prev_uncond)) {
    return al_list(i, lbl, nullptr, true, int64_t{-1});
  } else if (al_eq(pop, al_sym("b")) &&
    al_has(lpos, al_head(al_tail(prev))) &&
    al_truthy([&]() -> AlVal {
      const auto tp = al_get(lpos, al_head(al_tail(prev)));
      return ((tp > i) && (tp <= be));
    }()) &&
    (al_fx_sub(i, int64_t{1}) >= min_pos)) {
    return al_list(
      al_fx_sub(i, int64_t{1}),
      al_head(al_tail(prev)),
      al_head(al_tail(prev)),
      nullptr,
      int64_t{-1}
    );
  } else {
    const auto jp = al_if(al_has(jsrc, lbl), [&]() { return xa_be_a64_lh_find_out_jsrc(al_get(jsrc, lbl), i, be, int64_t{-1}); }, [&]() { return int64_t{-1}; });
    if ((jp >= min_pos) && (jp < i)) {
      return al_list(jp, lbl, lbl, nullptr, jp);
    } else {
      return nullptr;
    }
  }
}

/// Find the maximum backedge jump index `p > h` from pre-indexed jump source list `xs`, or -1 in O(deg(lbl)).
// local
[[nodiscard]] AlVal xa_be_a64_lh_max_be(auto xs, int64_t h, int64_t best) {
  if (al_is_null(xs)) {
    return best;
  } else {
    const auto p = al_head(xs);
    return xa_be_a64_lh_max_be(
      al_tail(xs),
      h,
      al_if(((p > h) && (p > best)), [&]() { return p; }, [&]() { return best; })
    );
  }
}

/// Walk AArch64 IR vector `v`, planning hoisted `(ins-pos -> pins)` and `(cand-pos -> reg)` rewrites for single-entry loops.
// local
[[nodiscard]] AlVal xa_be_a64_lh_walk(auto v, int64_t i, int64_t n, int64_t min_pos, auto lpos, auto jcnt, auto jsrc, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p, auto pre_m, auto rw_m) {
  if (i >= n) {
    return al_cons(pre_m, rw_m);
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("lbl")) && (i > int64_t{0}) && al_has(jcnt, al_head(al_tail(ins)))) {
      const auto lbl = al_head(al_tail(ins));
      const auto be = al_if(al_has(jsrc, lbl), [&]() { return xa_be_a64_lh_max_be(al_get(jsrc, lbl), i, int64_t{-1}); }, [&]() { return int64_t{-1}; });
      const auto ep = al_if((be > i), [&]() { return xa_be_a64_lh_entry_plan(v, i, be, min_pos, lbl, lpos, jsrc); }, [&]() { return nullptr; });
      const auto ci = al_if(al_is_null(ep), [&]() { return nullptr; }, [&]() { return xa_be_a64_lh_cycle_info(v, i, be, lbl, lpos); });
      const auto sc = [&]() -> AlVal {
        if (al_is_null(ci)) {
          return nullptr;
        } else {
          return xa_be_a64_lh_scan_loop(
            v,
            i,
            i,
            be,
            n,
            lpos,
            jcnt,
            jsrc,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            raw_mv_p,
            al_head(ci),
            al_tail(ci),
            al_nth(int64_t{2}, ep),
            al_nth(int64_t{3}, ep),
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            AlMap{},
            nullptr,
            nullptr
          );
        }
      }();
      if (al_is_null(sc)) {
        return xa_be_a64_lh_walk(
          v,
          al_fx_add(i, int64_t{1}),
          n,
          min_pos,
          lpos,
          jcnt,
          jsrc,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          pre_m,
          rw_m
        );
      } else {
        const auto ins_pos = al_nth(int64_t{0}, ep);
        const auto entry_lbl = al_nth(int64_t{1}, ep);
        const auto jpos = al_nth(int64_t{4}, ep);
        const auto def_m = al_nth(int64_t{0}, sc);
        const auto tch_m = al_nth(int64_t{1}, sc);
        const auto ex_m = al_nth(int64_t{2}, sc);
        const auto cands = al_nth(int64_t{3}, sc);
        const auto h_lin = xa_be_a64_lh_live_at(entry_lbl, lbl_m, lin_m);
        const auto ju = al_if((jpos >= int64_t{0}), [&]() { return (xa_be_a64_peep_live_ud(al_vec_ref(v, jpos), int64_t{0}, int64_t{0}, nullptr) & int64_t{536870911}); }, [&]() { return int64_t{0}; });
        const auto busy_m = (h_lin | (tch_m | (ex_m | ju)));
        const auto ft_p = (!(al_eq(al_head(al_vec_ref(v, be)), al_sym("b"))));
        const auto tail = [&]() -> AlVal {
          if (al_truthy(ft_p) && (al_fx_add(be, int64_t{1}) < n)) {
            return xa_air_opt_lv_vec_to_list(
              v,
              al_fx_add(be, int64_t{1}),
              al_if((al_fx_add(be, int64_t{36}) < n), [&]() { return al_fx_add(be, int64_t{36}); }, [&]() { return n; }),
              nullptr
            );
          } else {
            return nullptr;
          }
        }();
        const auto jtail = [&]() -> AlVal {
          if ((jpos >= int64_t{0}) &&
            (!(al_eq(al_head(al_vec_ref(v, jpos)), al_sym("b")))) &&
            (al_fx_add(jpos, int64_t{1}) < n)) {
            return xa_air_opt_lv_vec_to_list(
              v,
              al_fx_add(jpos, int64_t{1}),
              al_if((al_fx_add(jpos, int64_t{36}) < n), [&]() { return al_fx_add(jpos, int64_t{36}); }, [&]() { return n; }),
              nullptr
            );
          } else {
            return nullptr;
          }
        }();
        const auto as = xa_be_a64_lh_assign(
          al_reverse(cands),
          def_m,
          h_lin,
          busy_m,
          tail,
          jtail,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          int64_t{0},
          int64_t{4},
          AlMap{},
          nullptr
        );
        const auto km = al_head(as);
        const auto pins = al_tail(as);
        if (al_is_null(pins) || al_has(pre_m, ins_pos)) {
          return xa_be_a64_lh_walk(
            v,
            al_fx_add(i, int64_t{1}),
            n,
            min_pos,
            lpos,
            jcnt,
            jsrc,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            raw_mv_p,
            pre_m,
            rw_m
          );
        } else {
          return xa_be_a64_lh_walk(
            v,
            al_fx_add(be, int64_t{1}),
            n,
            al_fx_add(be, int64_t{1}),
            lpos,
            jcnt,
            jsrc,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            raw_mv_p,
            al_put(pre_m, ins_pos, pins),
            xa_be_a64_lh_record_rw(cands, km, rw_m)
          );
        }
      }
    } else {
      return xa_be_a64_lh_walk(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        min_pos,
        lpos,
        jcnt,
        jsrc,
        lbl_m,
        lin_m,
        call_use_m,
        single_ret_p,
        raw_mv_p,
        pre_m,
        rw_m
      );
    }
  }
}

/// Emit rewritten AArch64 IR inserting hoisted `pre-m[i]` insns before `v[i]` and rewriting `rw-m[i]` loads/stores.
// local
[[nodiscard]] AlVal xa_be_a64_lh_apply(auto v, int64_t i, int64_t n, auto pre_m, auto rw_m, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto acc1 = al_if(al_has(pre_m, i), [&]() { return xa_rev_prepend(al_get(pre_m, i), acc); }, [&]() { return acc; });
    if (al_has(rw_m, i) && (al_fx_add(i, int64_t{1}) < n)) {
      const auto nx = al_vec_ref(v, al_fx_add(i, int64_t{1}));
      return xa_be_a64_lh_apply(
        v,
        al_fx_add(i, int64_t{2}),
        n,
        pre_m,
        rw_m,
        al_cons(al_list(
          al_head(nx),
          al_nth(int64_t{1}, nx),
          al_get(rw_m, i),
          al_nth(int64_t{3}, nx),
          al_nth(int64_t{4}, nx)
        ), acc1)
      );
    } else {
      return xa_be_a64_lh_apply(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        pre_m,
        rw_m,
        al_cons(al_vec_ref(v, i), acc1)
      );
    }
  }
}

/// Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs.
[[nodiscard]] AlVal xa_be_a64_pp_hoist_base_off(auto ir, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  const auto v = xa_air_list_to_vec(ir);
  const auto n = al_len(v);
  if (n < int64_t{6}) {
    return ir;
  } else {
    const auto ix = xa_be_a64_lh_index(v, int64_t{0}, n, AlMap{}, AlMap{});
    const auto jsrc = xa_be_a64_cd_jsrc(v, int64_t{0}, n, AlMap{});
    const auto pl = xa_be_a64_lh_walk(
      v,
      int64_t{0},
      n,
      int64_t{0},
      al_head(ix),
      al_tail(ix),
      jsrc,
      lbl_m,
      lin_m,
      call_use_m,
      single_ret_p,
      raw_mv_p,
      AlMap{},
      AlMap{}
    );
    if (al_len(al_head(pl)) == int64_t{0}) {
      return ir;
    } else {
      return xa_be_a64_lh_apply(v, int64_t{0}, n, al_head(pl), al_tail(pl), nullptr);
    }
  }
}

/// Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
/// Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
// local
[[nodiscard]] AlVal xa_be_a64_ab_scan(auto v, int64_t i, int64_t n, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p, int64_t tch_m, auto fdef, auto luse, auto cnt_m, auto pos_m, auto cands) {
  if (i >= n) {
    if (al_is_pair(cands)) {
      return al_list(tch_m, fdef, luse, cnt_m, pos_m, cands);
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("blr")) ||
      al_eq(op, al_sym("svc")) ||
      al_eq(op, al_sym("br")) ||
      (al_eq(op, al_sym("bl")) &&
        (!al_truthy(xa_be_a64_compact_exit_trap_p(al_head(al_tail(ins))))))) {
      return nullptr;
    } else {
      const auto ud = xa_be_a64_peep_live_ud(ins, int64_t{0}, int64_t{0}, nullptr);
      const auto u = (ud & int64_t{536870911});
      const auto d0 = al_shr(ud, int64_t{29});
      const auto d = al_if((al_eq(op, al_sym("movk")) && (al_nth(int64_t{1}, ins) < int64_t{29})), [&]() { return (d0 | al_shl(int64_t{1}, al_nth(int64_t{1}, ins))); }, [&]() { return d0; });
      if (ud == int64_t{536870911}) {
        return nullptr;
      } else {
        const auto tm1 = (tch_m | (u | d));
        const auto fd1 = xa_be_a64_ab_rec_fdef(int64_t{0}, d, i, fdef);
        const auto hit = al_and(
          (al_eq(op, al_sym("add-i")) || al_eq(op, al_sym("sub-i"))),
          [&]() -> AlVal {
            return al_and(
              al_equal(al_nth(int64_t{1}, ins), int64_t{16}),
              [&]() -> AlVal {
                return al_and(
                  (al_nth(int64_t{2}, ins) >= int64_t{0}),
                  [&]() -> AlVal {
                    return al_and(
                      (al_nth(int64_t{2}, ins) < int64_t{8}),
                      [&]() -> AlVal {
                        return al_and(
                          (al_fx_add(i, int64_t{1}) < n),
                          [&]() -> AlVal {
                            return al_and(
                              [&]() -> AlVal {
                                const auto nx = al_vec_ref(v, al_fx_add(i, int64_t{1}));
                                return al_and(
                                  xa_be_a64_lh_regoff_op_p(al_head(nx)),
                                  [&]() -> AlVal {
                                    return (al_equal(al_nth(int64_t{2}, nx), int64_t{16}) &&
                                      (!(al_equal(al_nth(int64_t{3}, nx), int64_t{16}))) &&
                                      ((!al_truthy(xa_be_a64_lh_regoff_st_p(al_head(nx)))) ||
                                        (!(al_equal(al_nth(int64_t{1}, nx), int64_t{16})))));
                                  }
                                );
                              }(),
                              [&]() -> AlVal {
                                return [&]() -> AlVal {
                                  const auto p2 = al_fx_add(i, int64_t{2});
                                  const auto e2 = al_if((al_fx_add(p2, int64_t{130}) < n), [&]() { return al_fx_add(p2, int64_t{130}); }, [&]() { return n; });
                                  const auto t16 = xa_air_opt_lv_vec_to_list(v, p2, e2, nullptr);
                                  return xa_be_a64_pp_dead_after_p(
                                    int64_t{16},
                                    t16,
                                    lbl_m,
                                    lin_m,
                                    call_use_m,
                                    single_ret_p,
                                    single_ret_p,
                                    raw_mv_p,
                                    int64_t{128}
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
        const auto k = al_if(al_truthy(hit), [&]() { return al_cat((al_eq(op, al_sym("add-i")) ? "+" : "-"), al_cat(al_str(al_nth(int64_t{2}, ins)), al_cat(":", al_str(al_nth(int64_t{3}, ins))))); }, [&]() { return nullptr; });
        const auto lu1 = al_if(al_truthy(hit), [&]() { return al_put(luse, al_nth(int64_t{2}, ins), i); }, [&]() { return luse; });
        const auto cm1 = al_if(al_truthy(hit), [&]() { return al_put(cnt_m, k, al_fx_add(al_if(al_has(cnt_m, k), [&]() { return al_get(cnt_m, k); }, [&]() { return int64_t{0}; }), int64_t{1})); }, [&]() { return cnt_m; });
        const auto pm1 = al_if(al_truthy(hit), [&]() { return al_put(pos_m, i, k); }, [&]() { return pos_m; });
        const auto c1 = al_if((al_truthy(hit) && (al_get(cm1, k) == int64_t{2})), [&]() { return al_cons(al_list(k, op, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins)), cands); }, [&]() { return cands; });
        return xa_be_a64_ab_scan(
          v,
          al_fx_add(i, int64_t{1}),
          n,
          lbl_m,
          lin_m,
          call_use_m,
          single_ret_p,
          raw_mv_p,
          tm1,
          fd1,
          lu1,
          cm1,
          pm1,
          c1
        );
      }
    }
  }
}

/// Record first write index `i` for every arg register `0..7` present in def-mask `d`.
// local
[[nodiscard]] AlVal xa_be_a64_ab_rec_fdef(int64_t r, int64_t d, int64_t i, auto fdef) {
  if (r >= int64_t{8}) {
    return fdef;
  } else if ((!((d & al_shl(int64_t{1}, r)) == int64_t{0})) && (!(al_has(fdef, r)))) {
    return xa_be_a64_ab_rec_fdef(al_fx_add(r, int64_t{1}), d, i, al_put(fdef, r, i));
  } else {
    return xa_be_a64_ab_rec_fdef(al_fx_add(r, int64_t{1}), d, i, fdef);
  }
}

/// True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`.
// local
[[nodiscard]] AlVal xa_be_a64_ab_no_backedge_p(auto v, int64_t i, int64_t n, int64_t cut, auto lpos) {
  if (i >= n) {
    return true;
  } else {
    const auto tgt = xa_be_a64_lh_jmp_tgt(al_vec_ref(v, i));
    if ((!al_is_null(tgt)) && al_has(lpos, tgt) && (al_get(lpos, tgt) < cut)) {
      return nullptr;
    } else {
      return xa_be_a64_ab_no_backedge_p(v, al_fx_add(i, int64_t{1}), n, cut, lpos);
    }
  }
}

/// Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries.
// local
[[nodiscard]] AlVal xa_be_a64_ab_ins_pos(auto v, int64_t n) {
  const auto p = [&]() -> AlVal {
    if ((n >= int64_t{5}) &&
      al_eq(al_head(al_at_c<0>(v)), al_sym("lbl")) &&
      al_eq(al_head(al_at_c<1>(v)), al_sym("ldr-x")) &&
      al_equal(al_nth(int64_t{1}, al_at_c<1>(v)), int64_t{16}) &&
      al_equal(al_nth(int64_t{2}, al_at_c<1>(v)), int64_t{28}) &&
      al_eq(al_head(al_at_c<2>(v)), al_sym("cmp-sp")) &&
      al_eq(al_head(al_at_c<3>(v)), al_sym("bcond"))) {
      return int64_t{4};
    } else if ((n >= int64_t{2}) && al_eq(al_head(al_at_c<0>(v)), al_sym("lbl"))) {
      return int64_t{1};
    } else {
      return int64_t{-1};
    }
  }();
  if ((p >= int64_t{0}) &&
    (!(al_eq(al_head(al_vec_ref(v, p)), al_sym("stp-pre")))) &&
    (!(al_eq(al_head(al_vec_ref(v, p)), al_sym("sub-i"))))) {
    return p;
  } else {
    return int64_t{-1};
  }
}

/// Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`.
// local
[[nodiscard]] AlVal xa_be_a64_ab_assign(auto cands, int64_t tch_m, auto fdef, auto luse, auto v, int64_t n, auto lpos, int64_t r, auto km, auto pins) {
  if (al_is_null(cands) || (r >= int64_t{16})) {
    return al_cons(km, al_reverse(pins));
  } else if (!((tch_m & al_shl(int64_t{1}, r)) == int64_t{0})) {
    return xa_be_a64_ab_assign(
      cands,
      tch_m,
      fdef,
      luse,
      v,
      n,
      lpos,
      al_fx_add(r, int64_t{1}),
      km,
      pins
    );
  } else {
    const auto c = al_head(cands);
    const auto k = al_nth(int64_t{0}, c);
    const auto op = al_nth(int64_t{1}, c);
    const auto base = al_nth(int64_t{2}, c);
    const auto disp = al_nth(int64_t{3}, c);
    const auto fd = al_if(al_has(fdef, base), [&]() { return al_get(fdef, base); }, [&]() { return n; });
    const auto lu = al_if(al_has(luse, base), [&]() { return al_get(luse, base); }, [&]() { return int64_t{-1}; });
    const auto ok = al_and(
      (fd > lu),
      [&]() -> AlVal {
        return al_or((fd >= n), [&]() -> AlVal { return xa_be_a64_ab_no_backedge_p(v, fd, n, fd, lpos); });
      }
    );
    if (!al_truthy(ok)) {
      return xa_be_a64_ab_assign(al_tail(cands), tch_m, fdef, luse, v, n, lpos, r, km, pins);
    } else {
      return xa_be_a64_ab_assign(
        al_tail(cands),
        (tch_m | al_shl(int64_t{1}, r)),
        fdef,
        luse,
        v,
        n,
        lpos,
        al_fx_add(r, int64_t{1}),
        al_put(km, k, r),
        al_cons(al_list(op, r, base, disp), pins)
      );
    }
  }
}

/// Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses.
// local
[[nodiscard]] AlVal xa_be_a64_ab_emit(auto v, int64_t i, int64_t n, int64_t ins_pos, auto pins, auto km, auto pos_m, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto a0 = al_if((i == ins_pos), [&]() { return xa_rev_prepend(pins, acc); }, [&]() { return acc; });
    if (al_has(pos_m, i) && al_has(km, al_get(pos_m, i)) && (al_fx_add(i, int64_t{1}) < n)) {
      const auto nx = al_vec_ref(v, al_fx_add(i, int64_t{1}));
      const auto rt = al_get(km, al_get(pos_m, i));
      return xa_be_a64_ab_emit(
        v,
        al_fx_add(i, int64_t{2}),
        n,
        ins_pos,
        pins,
        km,
        pos_m,
        al_cons(al_list(
          al_head(nx),
          al_nth(int64_t{1}, nx),
          rt,
          al_nth(int64_t{3}, nx),
          al_nth(int64_t{4}, nx)
        ), a0)
      );
    } else {
      return xa_be_a64_ab_emit(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        ins_pos,
        pins,
        km,
        pos_m,
        al_cons(al_vec_ref(v, i), a0)
      );
    }
  }
}

/// Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe).
[[nodiscard]] AlVal xa_be_a64_pp_hoist_arg_base(auto ir, auto lbl_m, auto lin_m, auto call_use_m, auto single_ret_p, auto raw_mv_p) {
  const auto v = xa_air_list_to_vec(ir);
  const auto n = al_len(v);
  const auto ipos = xa_be_a64_ab_ins_pos(v, n);
  if ((n < int64_t{8}) || (ipos < int64_t{0})) {
    return ir;
  } else {
    const auto sc = xa_be_a64_ab_scan(
      v,
      int64_t{0},
      n,
      lbl_m,
      lin_m,
      call_use_m,
      single_ret_p,
      raw_mv_p,
      int64_t{0},
      AlMap{},
      AlMap{},
      AlMap{},
      AlMap{},
      nullptr
    );
    if (al_is_null(sc)) {
      return ir;
    } else {
      const auto ix = xa_be_a64_lh_index(v, int64_t{0}, n, AlMap{}, AlMap{});
      const auto as = xa_be_a64_ab_assign(
        al_reverse(al_nth(int64_t{5}, sc)),
        al_nth(int64_t{0}, sc),
        al_nth(int64_t{1}, sc),
        al_nth(int64_t{2}, sc),
        v,
        n,
        al_head(ix),
        int64_t{9},
        AlMap{},
        nullptr
      );
      const auto km = al_head(as);
      const auto pins = al_tail(as);
      if (al_is_null(pins)) {
        return ir;
      } else {
        return xa_be_a64_ab_emit(v, int64_t{0}, n, ipos, pins, km, al_nth(int64_t{4}, sc), nullptr);
      }
    }
  }
}

/// Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil.
// local
[[nodiscard]] AlVal xa_be_a64_peep_fold_csel_imm_op(auto ins, auto o0, auto csel) {
  const auto op0 = al_head(ins);
  const auto op1 = al_head(o0);
  const auto a = al_nth(int64_t{1}, ins);
  const auto v = al_nth(int64_t{2}, ins);
  const auto sh0 = al_nth(int64_t{3}, ins);
  const auto b = al_nth(int64_t{1}, o0);
  const auto v2 = al_nth(int64_t{2}, o0);
  const auto sh1 = al_nth(int64_t{3}, o0);
  const auto dst = al_nth(int64_t{1}, csel);
  const auto r1 = al_nth(int64_t{2}, csel);
  const auto r2 = al_nth(int64_t{3}, csel);
  const auto cc = al_nth(int64_t{4}, csel);
  if (!((a >= int64_t{0}) &&
    (a <= int64_t{25}) &&
    (b >= int64_t{0}) &&
    (b <= int64_t{25}) &&
    (!(a == b)) &&
    al_equal(sh0, int64_t{0}) &&
    al_equal(sh1, int64_t{0}) &&
    (xa_be_a64_cc_code(cc) < int64_t{14}))) {
    return nullptr;
  } else {
    const auto cop = [&]() -> AlVal {
      if (al_eq(op0, al_sym("movz")) &&
        al_eq(op1, al_sym("movn")) &&
        (v > int64_t{0}) &&
        (v2 == al_fx_sub(v, int64_t{1}))) {
        return al_sym("csneg");
      } else if (al_eq(op0, al_sym("movz")) && al_eq(op1, al_sym("movn")) && (v2 == v)) {
        return al_sym("csinv");
      } else if (al_eq(op0, al_sym("movz")) &&
        al_eq(op1, al_sym("movz")) &&
        (v2 == al_fx_add(v, int64_t{1}))) {
        return al_sym("csinc");
      } else if (al_eq(op0, al_sym("movn")) &&
        al_eq(op1, al_sym("movz")) &&
        (v2 == al_fx_add(v, int64_t{1}))) {
        return al_sym("csneg");
      } else if (al_eq(op0, al_sym("movn")) && al_eq(op1, al_sym("movz")) && (v2 == v)) {
        return al_sym("csinv");
      } else if (al_eq(op0, al_sym("movn")) &&
        al_eq(op1, al_sym("movn")) &&
        (v > int64_t{0}) &&
        (v2 == al_fx_sub(v, int64_t{1}))) {
        return al_sym("csinc");
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(cop)) {
      return nullptr;
    } else if (al_equal(r1, a) && al_equal(r2, b)) {
      return al_list(cop, dst, a, a, cc);
    } else if (al_equal(r1, b) && al_equal(r2, a)) {
      return al_list(cop, dst, a, a, xa_be_a64_invert_cc(cc));
    } else {
      return nullptr;
    }
  }
}

/// Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`.
[[nodiscard]] AlVal xa_be_a64_peep_fold_csel_fuse3(auto ins, auto out, auto lout) {
  const auto op = al_head(ins);
  const auto o0 = al_head(out);
  const auto o1 = al_head(al_tail(out));
  const auto tail_out = al_tail(al_tail(out));
  const auto tail_lout = al_tail(al_tail(lout));
  const auto laft = al_head(al_tail(lout));
  if (al_eq(op, al_sym("neg-r")) || al_eq(op, al_sym("mvn-r")) || al_eq(op, al_sym("add-i"))) {
    const auto d = al_nth(int64_t{1}, ins);
    if ((d >= int64_t{0}) &&
      (d <= int64_t{25}) &&
      al_truthy(xa_be_a64_peep_pure_cmp_p(al_head(o0))) &&
      al_eq(al_head(o1), al_sym("csel")) &&
      ((xa_be_a64_peep_live_ud(o0, int64_t{0}, int64_t{0}, nullptr) & xa_be_a64_peep_gbit(d)) == int64_t{0}) &&
      (al_equal(al_nth(int64_t{1}, o1), d) || ((laft & xa_be_a64_peep_gbit(d)) == int64_t{0}))) {
      const auto fused = xa_be_a64_peep_fold_csel_op(ins, o1);
      if (al_is_null(fused)) {
        return nullptr;
      } else {
        return al_list(al_sym("cselcmp"), o0, fused, tail_out, tail_lout, laft);
      }
    } else {
      return nullptr;
    }
  } else if ((al_eq(op, al_sym("movz")) || al_eq(op, al_sym("movn"))) &&
    (al_eq(al_head(o0), al_sym("movz")) || al_eq(al_head(o0), al_sym("movn")))) {
    const auto b = al_nth(int64_t{1}, o0);
    if ((b >= int64_t{0}) &&
      (b <= int64_t{25}) &&
      al_eq(al_head(o1), al_sym("csel")) &&
      (al_equal(al_nth(int64_t{1}, o1), b) || ((laft & xa_be_a64_peep_gbit(b)) == int64_t{0}))) {
      const auto fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o1);
      if (al_is_null(fused)) {
        return nullptr;
      } else {
        return al_list(al_sym("cselimm"), ins, fused, tail_out, tail_lout, laft);
      }
    } else if ((b >= int64_t{0}) &&
      (b <= int64_t{25}) &&
      al_truthy(xa_be_a64_peep_pure_cmp_p(al_head(o1))) &&
      al_is_pair(tail_out) &&
      al_eq(al_head(al_head(tail_out)), al_sym("csel")) &&
      ((xa_be_a64_peep_live_ud(o1, int64_t{0}, int64_t{0}, nullptr) & xa_be_a64_peep_gbit(b)) == int64_t{0}) &&
      al_truthy([&]() -> AlVal {
        const auto o2 = al_head(tail_out);
        const auto l_aft2 = al_head(tail_lout);
        return (al_equal(al_nth(int64_t{1}, o2), b) || ((l_aft2 & xa_be_a64_peep_gbit(b)) == int64_t{0}));
      }())) {
      const auto o2 = al_head(tail_out);
      const auto fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o2);
      if (al_is_null(fused)) {
        return nullptr;
      } else {
        const auto l_aft2 = al_head(tail_lout);
        const auto ud2 = xa_be_a64_peep_live_ud(fused, int64_t{0}, int64_t{0}, nullptr);
        const auto l_bef2 = ((l_aft2 & (int64_t{536870911} ^ al_shr(ud2, int64_t{29}))) | (ud2 & int64_t{536870911}));
        return al_list(
          al_sym("cselimm4"),
          ins,
          o1,
          al_cons(fused, al_tail(tail_out)),
          tail_lout,
          l_bef2
        );
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

