// [Alien pure view (cpp) | 146 fns, 10 structs | 0 effectful]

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
template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));
  } else { return al_div(a, b); }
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
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};
template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};
template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };
template <template <typename...> class V, typename Head, typename... Tail>
struct al_find_spec<V, Head, Tail...> {
  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;
};
template <typename T, typename U> inline const T* al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (std::is_same_v<D, T>) return &x;
  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);
  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;
  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();
  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();
  else { (void)x; return nullptr; }
}
template <template <typename...> class V, typename... Alts>
inline auto al_get_if(const std::variant<Alts...>& x) {
  using Match = typename al_find_spec<V, Alts...>::type;
  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);
  else return std::get_if<Match>(&x);
}
template <template <typename...> class V, typename U>
inline auto al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (al_is_spec_of<V, D>::value) return &x;
  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {
    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);
  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();
  else { (void)x; return static_cast<const V<>*>(nullptr); }
}

// Alien `int` is an exact integer; this C++20 view spells it as 64-bit AlInt: int arithmetic is checked and
// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.
using AlInt = int64_t;

namespace acr_tls_sansio_core {

// export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansio-stage-hrr-sent, sansio-stage-cr-done, sansio-hrr-stage-ok-p, sansio-record-len-ok-p, sansio-strip-inner-ct, sansioclientcred, make-sansioclientcred, sansioclientcred-cert-der, sansioclientcred-ed25519-seed, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansiocorectx-hs-frag-pieces, sansiocorectx-hs-frag-len, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-on-hs-record-mtls, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

// namespace r = result  (import result)
// namespace tc = acr_tls_crypto  (import acr_tls_crypto)
// namespace pqc = acr_tls_pqc  (import acr_tls_pqc)
// namespace c = crypto  (import crypto)
// namespace kem = crypto_mlkem  (import crypto_mlkem)
// namespace x509 = x509  (import x509)
// namespace xext = x509_ext  (import x509_ext)
// namespace xver = x509_verify  (import x509_verify)
// namespace xc = x509_crypto  (import x509_crypto)
// namespace xpqc = x509_pqc  (import x509_pqc)

/// Opt-in mTLS client identity (leaf X.509 DER certificate and 32-byte Ed25519 private seed).
struct SansIoClientCred {
  std::string cert_der;
  std::string ed25519_seed;
};

[[nodiscard]] inline SansIoClientCred make_sansioclientcred(std::string cert_der, std::string ed25519_seed) {
  return SansIoClientCred{std::move(cert_der), std::move(ed25519_seed)};
}

/// Client configuration projected from TlsSansIoConfig.
struct SansIoCfg {
  int64_t tls_mode;
  int64_t kex_policy;
  std::string sni;
  std::string alpn;
  std::vector<std::string> ca_ders;
  std::vector<std::string> pins;
  int64_t tx_record_limit;
};

[[nodiscard]] inline SansIoCfg make_sansiocfg(int64_t tls_mode, int64_t kex_policy, std::string sni, std::string alpn, std::vector<std::string> ca_ders, std::vector<std::string> pins, int64_t tx_record_limit) {
  return SansIoCfg{std::move(tls_mode), std::move(kex_policy), std::move(sni), std::move(alpn), std::move(ca_ders), std::move(pins), std::move(tx_record_limit)};
}

/// Authenticated server certificate and session facts produced on HANDSHAKE_DONE.
struct SansIoPeerInfo {
  std::string leaf_pubkey;
  std::string cert_verify_pubkey;
  std::vector<std::string> san_dns;
  std::vector<std::string> san_ip;
  bool san_ok;
  bool chain_ok;
  bool pin_ok;
  bool kex_hybrid;
  std::string alpn;
  int64_t not_before_ms;
  int64_t not_after_ms;
  int64_t cert_count;
  int64_t cert_chain_bytes;
  std::vector<std::pair<int64_t, int64_t>> cert_bounds;
  int64_t aead_limit;
};

[[nodiscard]] inline SansIoPeerInfo make_sansiopeerinfo(std::string leaf_pubkey, std::string cert_verify_pubkey, std::vector<std::string> san_dns, std::vector<std::string> san_ip, bool san_ok, bool chain_ok, bool pin_ok, bool kex_hybrid, std::string alpn, int64_t not_before_ms, int64_t not_after_ms, int64_t cert_count, int64_t cert_chain_bytes, std::vector<std::pair<int64_t, int64_t>> cert_bounds, int64_t aead_limit) {
  return SansIoPeerInfo{std::move(leaf_pubkey), std::move(cert_verify_pubkey), std::move(san_dns), std::move(san_ip), std::move(san_ok), std::move(chain_ok), std::move(pin_ok), std::move(kex_hybrid), std::move(alpn), std::move(not_before_ms), std::move(not_after_ms), std::move(cert_count), std::move(cert_chain_bytes), std::move(cert_bounds), std::move(aead_limit)};
}

/// Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state + structured HS fragments.
struct SansIoCoreCtx {
  int64_t ctx_id;
  int64_t epoch;
  int64_t tx_seq;
  int64_t rx_seq;
  int64_t aead_limit;
  int64_t suite_id;
  bool wiped;
  int64_t slot_handle;
  std::string hs_state;
  std::vector<std::string> hs_frag_pieces;
  int64_t hs_frag_len;
};

[[nodiscard]] inline SansIoCoreCtx make_sansiocorectx(int64_t ctx_id, int64_t epoch, int64_t tx_seq, int64_t rx_seq, int64_t aead_limit, int64_t suite_id, bool wiped, int64_t slot_handle, std::string hs_state, std::vector<std::string> hs_frag_pieces, int64_t hs_frag_len) {
  return SansIoCoreCtx{std::move(ctx_id), std::move(epoch), std::move(tx_seq), std::move(rx_seq), std::move(aead_limit), std::move(suite_id), std::move(wiped), std::move(slot_handle), std::move(hs_state), std::move(hs_frag_pieces), std::move(hs_frag_len)};
}

/// Decrypted post-handshake application/control event emitted ONLY post-AEAD.
struct SansEvNone {};

struct SansEvPlaintext {
  std::string data;
};

struct SansEvCloseNotify {};

struct SansEvKeyUpdate {
  bool update_req;
};

struct SansEvFatalAlert {
  int64_t desc;
};

using SansIoAppEv = std::variant<SansEvNone, SansEvPlaintext, SansEvCloseNotify, SansEvKeyUpdate, SansEvFatalAlert>;

/// Disjoint affine outcome for every core operation.
struct SansStepOk {
  SansIoCoreCtx ctx;
  std::string out_bytes;
  SansIoAppEv ev;
};

struct SansStepDone {
  SansIoCoreCtx ctx;
  std::string out_bytes;
  SansIoPeerInfo peer;
};

struct SansStepRetry {
  SansIoCoreCtx ctx;
  std::string code;
};

struct SansStepFatal {
  int64_t ctx_id;
  std::string code;
};

using SansIoStep = std::variant<SansStepOk, SansStepDone, SansStepRetry, SansStepFatal>;

/// Internal unpacked handshake progress blob (zero plaintext secret keys; cr-ctx is "" or "1"||req-ctx).
/// Pending encrypted HS fragments are stored as a reversed piece stack (newest first) + exact byte length.
struct HsState {
  int64_t stage;
  bool kex_hybrid;
  int64_t hs_rx_seq;
  std::string wrapped_sec;
  std::string transcript;
  std::vector<std::string> frag_pieces;
  int64_t frag_len;
  std::string alpn;
  std::vector<std::string> cert_ders;
  std::string cv_pubkey;
  std::string cr_ctx;
};

[[nodiscard]] inline HsState make_hsstate(int64_t stage, bool kex_hybrid, int64_t hs_rx_seq, std::string wrapped_sec, std::string transcript, std::vector<std::string> frag_pieces, int64_t frag_len, std::string alpn, std::vector<std::string> cert_ders, std::string cv_pubkey, std::string cr_ctx) {
  return HsState{std::move(stage), std::move(kex_hybrid), std::move(hs_rx_seq), std::move(wrapped_sec), std::move(transcript), std::move(frag_pieces), std::move(frag_len), std::move(alpn), std::move(cert_ders), std::move(cv_pubkey), std::move(cr_ctx)};
}

/// Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes).
struct SlotBag {
  int64_t ctag;
  int64_t s0;
  int64_t s1;
  int64_t s2;
  int64_t s3;
};

[[nodiscard]] inline SlotBag make_slotbag(int64_t ctag, int64_t s0, int64_t s1, int64_t s2, int64_t s3) {
  return SlotBag{std::move(ctag), std::move(s0), std::move(s1), std::move(s2), std::move(s3)};
}

/// Parsed HelloRetryRequest fields (cipher, optional selected-group or 0, optional cookie or "").
struct ParsedHrr {
  int64_t cipher;
  int64_t group;
  std::string cookie;
};

[[nodiscard]] inline ParsedHrr make_parsedhrr(int64_t cipher, int64_t group, std::string cookie) {
  return ParsedHrr{std::move(cipher), std::move(group), std::move(cookie)};
}

/// Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes).
struct ParsedSH {
  int64_t cipher;
  int64_t group;
  std::string share;
};

[[nodiscard]] inline ParsedSH make_parsedsh(int64_t cipher, int64_t group, std::string share) {
  return ParsedSH{std::move(cipher), std::move(group), std::move(share)};
}

struct SansIoClientCred;
struct SansIoCfg;
struct SansIoPeerInfo;
struct SansIoCoreCtx;
struct HsState;
struct SlotBag;
struct ParsedHrr;
struct ParsedSH;
[[nodiscard]] int64_t max_ciphertext();
[[nodiscard]] bool u16_list_has_p(std::string s, int64_t i, int64_t end, int64_t target);
[[nodiscard]] SansIoCoreCtx sansio_scrub_ctx_bang(SansIoCoreCtx ctx);

/// IANA TLS 1.3 cipher suite identifiers.
[[nodiscard]] int64_t sansio_cs_aes128_gcm() {
  return int64_t{4865};
}

/// IANA TLS_AES_256_GCM_SHA384 (0x1302).
[[nodiscard]] int64_t sansio_cs_aes256_gcm() {
  return int64_t{4866};
}

/// IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303).
[[nodiscard]] int64_t sansio_cs_chacha20() {
  return int64_t{4867};
}

/// OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305).
[[nodiscard]] int64_t sansio_suite_gcm() {
  return int64_t{1};
}

/// OsNet cipher-suite-id for ChaCha20-Poly1305.
[[nodiscard]] int64_t sansio_suite_chacha() {
  return int64_t{2};
}

/// Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20).
[[nodiscard]] int64_t sansio_limit_gcm() {
  return int64_t{8388608};
}

/// Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1).
[[nodiscard]] int64_t sansio_limit_chacha() {
  return int64_t{281474976710655LL};
}

/// Handshake progression stages encoded in hs-state.
[[nodiscard]] int64_t sansio_stage_ch_sent() {
  return int64_t{1};
}

/// ServerHello verified; handshake secrets installed in SecretSlots.
[[nodiscard]] int64_t sansio_stage_sh_done() {
  return int64_t{2};
}

/// EncryptedExtensions verified.
[[nodiscard]] int64_t sansio_stage_ee_done() {
  return int64_t{3};
}

/// Server Certificate message parsed.
[[nodiscard]] int64_t sansio_stage_cert_done() {
  return int64_t{4};
}

/// Server CertificateVerify signature verified against leaf key.
[[nodiscard]] int64_t sansio_stage_cv_done() {
  return int64_t{5};
}

/// Handshake complete; application SecretSlots installed.
[[nodiscard]] int64_t sansio_stage_ready() {
  return int64_t{6};
}

/// HelloRetryRequest processed and ClientHello2 emitted (forbids any second HRR per RFC 8446 Section 4.1.4).
[[nodiscard]] int64_t sansio_stage_hrr_sent() {
  return int64_t{7};
}

/// Server CertificateRequest (mTLS, type 13) received after EncryptedExtensions.
[[nodiscard]] int64_t sansio_stage_cr_done() {
  return int64_t{8};
}

/// Pure guard (Lean-extracted): HelloRetryRequest is permitted ONLY in stage CH_SENT (single-HRR invariant).
[[nodiscard]] bool sansio_hrr_stage_ok_p(int64_t stage) {
  return (stage == sansio_stage_ch_sent());
}

/// Pure guard (Lean-extracted): TLS 1.3 outer record length rlen and u16 header length wlen lie within RFC 8446 bounds.
[[nodiscard]] bool sansio_record_len_ok_p(int64_t rlen, int64_t wlen) {
  return ((rlen >= int64_t{22}) &&
    (rlen <= int64_t{16645}) &&
    (al_fx_add(int64_t{5}, wlen) == rlen) &&
    (wlen <= max_ciphertext()));
}

/// Hard resource caps aligned with RFC 8446 and os_net_tls_native.
// local
[[nodiscard]] int64_t max_plaintext() {
  return int64_t{16384};
}

// local
[[nodiscard]] int64_t max_ciphertext() {
  return int64_t{16640};
}

// local
[[nodiscard]] int64_t max_transcript() {
  return int64_t{24576};
}

// local
[[nodiscard]] int64_t max_hs_frag() {
  return int64_t{16384};
}

// local
[[nodiscard]] int64_t max_cert_chain_bytes() {
  return int64_t{12288};
}

// local
[[nodiscard]] int64_t max_classical_certs() {
  return int64_t{4};
}

// local
[[nodiscard]] int64_t max_pqc_certs() {
  return int64_t{2};
}

/// TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem).
// local
[[nodiscard]] int64_t grp_x25519() {
  return int64_t{29};
}

// local
[[nodiscard]] int64_t grp_x25519_mlkem768() {
  return int64_t{4588};
}

/// Append a 16-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u16_be(Strbuf sb, int64_t v) {
  const Strbuf s1 = strbuf_push_byte_bang(sb, (al_shr(v, int64_t{8}) & int64_t{255})); // !unique
  return strbuf_push_byte_bang(s1, (v & int64_t{255}));
}

/// Append a 24-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u24_be(Strbuf sb, int64_t v) {
  const Strbuf s1 = strbuf_push_byte_bang(sb, (al_shr(v, int64_t{16}) & int64_t{255})); // !unique
  const Strbuf s2 = strbuf_push_byte_bang(s1, (al_shr(v, int64_t{8}) & int64_t{255})); // !unique
  return strbuf_push_byte_bang(s2, (v & int64_t{255}));
}

/// Append a 32-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u32_be(Strbuf sb, int64_t v) {
  const Strbuf s1 = strbuf_push_byte_bang(sb, (al_shr(v, int64_t{24}) & int64_t{255})); // !unique
  const Strbuf s2 = strbuf_push_byte_bang(s1, (al_shr(v, int64_t{16}) & int64_t{255})); // !unique
  const Strbuf s3 = strbuf_push_byte_bang(s2, (al_shr(v, int64_t{8}) & int64_t{255})); // !unique
  return strbuf_push_byte_bang(s3, (v & int64_t{255}));
}

/// Append a 16-bit little-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u16_le(Strbuf sb, int64_t v) {
  const Strbuf s1 = strbuf_push_byte_bang(sb, (v & int64_t{255})); // !unique
  return strbuf_push_byte_bang(s1, (al_shr(v, int64_t{8}) & int64_t{255}));
}

/// Append a 64-bit little-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u64_le(Strbuf sb, int64_t v) {
  const Strbuf s1 = strbuf_push_byte_bang(sb, (v & int64_t{255})); // !unique
  const Strbuf s2 = strbuf_push_byte_bang(s1, (al_shr(v, int64_t{8}) & int64_t{255})); // !unique
  const Strbuf s3 = strbuf_push_byte_bang(s2, (al_shr(v, int64_t{16}) & int64_t{255})); // !unique
  const Strbuf s4 = strbuf_push_byte_bang(s3, (al_shr(v, int64_t{24}) & int64_t{255})); // !unique
  const Strbuf s5 = strbuf_push_byte_bang(s4, (al_shr(v, int64_t{32}) & int64_t{255})); // !unique
  const Strbuf s6 = strbuf_push_byte_bang(s5, (al_shr(v, int64_t{40}) & int64_t{255})); // !unique
  const Strbuf s7 = strbuf_push_byte_bang(s6, (al_shr(v, int64_t{48}) & int64_t{255})); // !unique
  return strbuf_push_byte_bang(s7, (al_shr(v, int64_t{56}) & int64_t{255}));
}

/// Decode an unsigned 32-bit big-endian integer from s at offset i.
// local
[[nodiscard]] int64_t u32_be_at(std::string s, int64_t i) {
  return (al_shl(al_at(s, i), int64_t{24}) | (al_shl(al_at(s, al_fx_add(i, int64_t{1})), int64_t{16}) | (al_shl(al_at(s, al_fx_add(i, int64_t{2})), int64_t{8}) | al_at(s, al_fx_add(i, int64_t{3})))));
}

/// Append a 32-bit length-prefixed byte string to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_lv32(Strbuf sb, std::string s) {
  const Strbuf s1 = push_u32_be(sb, al_len(s)); // !unique
  return strbuf_push_str_bang(s1, s);
}

/// Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off).
// local
[[nodiscard]] std::optional<std::pair<std::string, int64_t>> read_lv32(std::string blob, int64_t off) {
  const auto n = al_len(blob);
  if (al_fx_add(off, int64_t{4}) > n) {
    return std::nullopt;
  } else {
    const auto l = u32_be_at(blob, off);
    const auto st = al_fx_add(off, int64_t{4});
    const auto en = al_fx_add(st, l);
    if ((l < int64_t{0}) || (en > n)) {
      return std::nullopt;
    } else {
      return al_cons(al_sub(blob, st, en), en);
    }
  }
}

/// Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf push_u64_be(Strbuf sb, int64_t v) {
  return push_u32_be(push_u32_be(sb, al_shr(v, int64_t{32})), v);
}

/// Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i.
// local
[[nodiscard]] int64_t u64_be_at(std::string s, int64_t i) {
  const auto hi = u32_be_at(s, i);
  const auto lo = u32_be_at(s, al_fx_add(i, int64_t{4}));
  return (al_shl(hi, int64_t{32}) | lo);
}

/// Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles).
// local
[[nodiscard]] std::string encode_slot_bag(int64_t tag_byte, SlotBag b) {
  const Strbuf sb = strbuf_new(int64_t{34}); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, tag_byte); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, (b.ctag & int64_t{3})); // !unique
  const Strbuf sb_4 = push_u64_be(sb_3, b.s0); // !unique
  const Strbuf sb_5 = push_u64_be(sb_4, b.s1); // !unique
  const Strbuf sb_6 = push_u64_be(sb_5, b.s2); // !unique
  const Strbuf sb_7 = push_u64_be(sb_6, b.s3); // !unique
  return strbuf_to_str(sb_7);
}

/// Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H').
// local
[[nodiscard]] std::optional<SlotBag> decode_slot_bag(std::string s, int64_t want_tag) {
  if (al_len(s) < int64_t{34}) {
    return std::nullopt;
  } else {
    const auto tb = al_at_c<0>(s);
    const auto ct = al_at_c<1>(s);
    if ((ct > int64_t{3}) ||
      ((want_tag == int64_t{0}) && (!((tb == int64_t{82}) || (tb == int64_t{72})))) ||
      ((want_tag > int64_t{0}) && (!(tb == want_tag)))) {
      return std::nullopt;
    } else {
      return make_slotbag(
        ct,
        u64_be_at(s, int64_t{2}),
        u64_be_at(s, int64_t{10}),
        u64_be_at(s, int64_t{18}),
        u64_be_at(s, int64_t{26})
      );
    }
  }
}

/// Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0.
// local
[[nodiscard]] int64_t ctag_to_cipher(int64_t ctag) {
  if (ctag == int64_t{1}) {
    return sansio_cs_aes128_gcm();
  } else if (ctag == int64_t{2}) {
    return sansio_cs_aes256_gcm();
  } else if (ctag == int64_t{3}) {
    return sansio_cs_chacha20();
  } else {
    return int64_t{0};
  }
}

/// Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0.
// local
[[nodiscard]] int64_t cipher_to_ctag(int64_t cipher) {
  if (cipher == sansio_cs_aes128_gcm()) {
    return int64_t{1};
  } else if (cipher == sansio_cs_aes256_gcm()) {
    return int64_t{2};
  } else if (cipher == sansio_cs_chacha20()) {
    return int64_t{3};
  } else {
    return int64_t{0};
  }
}

/// Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384).
// local
[[nodiscard]] int64_t cipher_to_halg(int64_t cipher) {
  if (cipher == sansio_cs_aes256_gcm()) {
    return int64_t{2};
  } else {
    return int64_t{1};
  }
}

/// Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20).
// local
[[nodiscard]] int64_t cipher_to_suite_id(int64_t cipher) {
  if (cipher == sansio_cs_chacha20()) {
    return sansio_suite_chacha();
  } else {
    return sansio_suite_gcm();
  }
}

/// Map IANA cipher suite ID to its per-key AEAD sequence ceiling.
// local
[[nodiscard]] int64_t cipher_to_aead_limit(int64_t cipher) {
  if (cipher == sansio_cs_chacha20()) {
    return sansio_limit_chacha();
  } else {
    return sansio_limit_gcm();
  }
}

/// Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped).
// local
[[nodiscard]] bool wipe_slot_bag_bang(SlotBag b) {
  return al_truthy(pqc::tls_slot_wipe_all_bang(b.s0, b.s1, b.s2, b.s3));
}

/// Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle).
[[nodiscard]] bool sansio_wipe_ctx_slots_bang(SansIoCoreCtx ctx) {
  const auto sh = ctx.slot_handle;
  const auto bag = decode_slot_bag(ctx.hs_state, int64_t{0});
  [[maybe_unused]] const auto _w1 = ((!al_is_null(bag)) ? wipe_slot_bag_bang((*bag)) : true);
  [[maybe_unused]] const auto _w2 = al_if((sh > int64_t{0}), [&]() { return secret_slot_wipe_bang(sh); }, [&]() { return nullptr; });
  return true;
}

/// Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid).
// local
[[nodiscard]] int64_t ready_slot_cipher(int64_t suite_id, int64_t pair_len) {
  if ((suite_id == sansio_suite_gcm()) && (pair_len == int64_t{64})) {
    return sansio_cs_aes128_gcm();
  } else if ((suite_id == sansio_suite_gcm()) && (pair_len == int64_t{96})) {
    return sansio_cs_aes256_gcm();
  } else if ((suite_id == sansio_suite_chacha()) && (pair_len == int64_t{64})) {
    return sansio_cs_chacha20();
  } else {
    return int64_t{0};
  }
}

/// Resolve cipher tag (1=AES-128-GCM, 2=AES-256-GCM, 3=ChaCha20) for a live post-Ready ctx, else 0.
// local
[[nodiscard]] int64_t ready_slot_stag(SansIoCoreCtx ctx) {
  const auto sh = ctx.slot_handle;
  if (al_truthy(ctx.wiped) ||
    (ctx.epoch < int64_t{1}) ||
    (!(al_equal(ctx.hs_state, ""))) ||
    (!al_is_null(ctx.hs_frag_pieces)) ||
    (!(ctx.hs_frag_len == int64_t{0})) ||
    (sh <= int64_t{0}) ||
    (!al_truthy(secret_slot_live_p(sh)))) {
    return int64_t{0};
  } else {
    return cipher_to_ctag(ready_slot_cipher(ctx.suite_id, secret_slot_len(sh)));
  }
}

/// True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live.
[[nodiscard]] bool sansio_ctx_slots_live_p(SansIoCoreCtx ctx) {
  return (ready_slot_stag(ctx) > int64_t{0});
}

/// Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH).
[[nodiscard]] std::string sansio_build_record(int64_t rec_type, int64_t ver_lo, std::string payload) {
  const auto plen = al_len(payload);
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{5}, plen)); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, (rec_type & int64_t{255})); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, int64_t{3}); // !unique
  const Strbuf sb_4 = strbuf_push_byte_bang(sb_3, (ver_lo & int64_t{255})); // !unique
  const Strbuf sb_5 = push_u16_be(sb_4, plen); // !unique
  const Strbuf sb_6 = strbuf_push_str_bang(sb_5, payload); // !unique
  return strbuf_to_str(sb_6);
}

/// Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12.
[[nodiscard]] std::string sansio_hkdf_label(int64_t out_len, std::string label, std::string context) {
  const auto full = al_cat("tls13 ", label);
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_fx_add(al_len(full), al_len(context)))); // !unique
  const Strbuf sb_2 = push_u16_be(sb, out_len); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, al_len(full)); // !unique
  const Strbuf sb_4 = strbuf_push_str_bang(sb_3, full); // !unique
  const Strbuf sb_5 = strbuf_push_byte_bang(sb_4, al_len(context)); // !unique
  const Strbuf sb_6 = strbuf_push_str_bang(sb_5, context); // !unique
  return strbuf_to_str(sb_6);
}

/// Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)).
[[nodiscard]] std::string sansio_tls_nonce(std::string iv, int64_t seq) {
  const Strbuf sb = strbuf_new(int64_t{12}); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, al_at_c<0>(iv)); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, al_at_c<1>(iv)); // !unique
  const Strbuf sb_4 = strbuf_push_byte_bang(sb_3, al_at_c<2>(iv)); // !unique
  const Strbuf sb_5 = strbuf_push_byte_bang(sb_4, al_at_c<3>(iv)); // !unique
  const Strbuf sb_6 = strbuf_push_byte_bang(
    sb_5,
    (al_at_c<4>(iv) ^ (al_shr(seq, int64_t{56}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_7 = strbuf_push_byte_bang(
    sb_6,
    (al_at_c<5>(iv) ^ (al_shr(seq, int64_t{48}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_8 = strbuf_push_byte_bang(
    sb_7,
    (al_at_c<6>(iv) ^ (al_shr(seq, int64_t{40}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_9 = strbuf_push_byte_bang(
    sb_8,
    (al_at_c<7>(iv) ^ (al_shr(seq, int64_t{32}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_10 = strbuf_push_byte_bang(
    sb_9,
    (al_at_c<8>(iv) ^ (al_shr(seq, int64_t{24}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_11 = strbuf_push_byte_bang(
    sb_10,
    (al_at_c<9>(iv) ^ (al_shr(seq, int64_t{16}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_12 = strbuf_push_byte_bang(
    sb_11,
    (al_at_c<10>(iv) ^ (al_shr(seq, int64_t{8}) & int64_t{255}))
  ); // !unique
  const Strbuf sb_13 = strbuf_push_byte_bang(sb_12, (al_at_c<11>(iv) ^ (seq & int64_t{255}))); // !unique
  return strbuf_to_str(sb_13);
}

/// Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
/// Branchless constant-time scan over inner[0..i] tracking the rightmost non-zero byte (ict) and its index (pos).
// local
[[nodiscard]] std::pair<int64_t, int64_t> strip_inner_ct_loop(std::string inner, int64_t i, int64_t found, int64_t ict, int64_t pos) {
  if (i < int64_t{0}) {
    return std::pair<int64_t, int64_t>{ict, pos};
  } else {
    const auto b = al_at(inner, i);
    const auto nz_m = al_shr((b | al_fx_sub(int64_t{0}, b)), int64_t{60});
    const auto take = ((found ^ int64_t{-1}) & nz_m);
    const auto nfound = (found | take);
    const auto nict = ((take & b) | ((take ^ int64_t{-1}) & ict));
    const auto npos = ((take & i) | ((take ^ int64_t{-1}) & pos));
    return strip_inner_ct_loop(inner, al_fx_sub(i, int64_t{1}), nfound, nict, npos);
  }
}

/// Strictly constant-time RFC 8446 Section 5.4 trailing-zero strip returning (ict . body-len),
/// or (0 . 0) for empty/all-zero inner plaintext (zero secret-dependent branches; CT-taint audited).
[[nodiscard]] std::pair<int64_t, int64_t> sansio_strip_inner_ct(std::string inner) {
  const auto n = al_len(inner);
  if (n <= int64_t{0}) {
    return std::pair<int64_t, int64_t>{int64_t{0}, int64_t{0}};
  } else {
    return strip_inner_ct_loop(inner, al_fx_sub(n, int64_t{1}), int64_t{0}, int64_t{0}, int64_t{0});
  }
}

/// Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero.
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> strip_inner(std::string inner) {
  const auto p = sansio_strip_inner_ct(inner);
  if (al_head(p) == int64_t{0}) {
    return std::nullopt;
  } else {
    return al_cons(al_head(p), al_sub(inner, int64_t{0}, al_tail(p)));
  }
}

/// Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure).
// local
[[nodiscard]] int64_t seed_to_ctx_id(std::string seed32) {
  const auto d = al_sha256(al_cat("AOS-TLS13-CTXID-V1", seed32));
  const auto lo = u32_be_at(d, int64_t{0});
  const auto hi = (u32_be_at(d, int64_t{4}) & int64_t{1048575});
  const auto v = (al_shl(hi, int64_t{32}) | lo);
  if (v <= int64_t{0}) {
    return int64_t{1};
  } else {
    return v;
  }
}

/// Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ...
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string encode_der_list_loop(std::vector<std::string> ders, Strbuf sb) {
  if (al_list_empty(ders)) {
    return strbuf_to_str(sb);
  } else {
    return encode_der_list_loop(al_tail(ders), push_lv32(sb, al_head(ders)));
  }
}

/// Serialize list of certificate DER blobs into one length-prefixed binary blob.
// local
[[nodiscard]] std::string encode_der_list(std::vector<std::string> ders) {
  return encode_der_list_loop(ders, push_u16_be(strbuf_new(int64_t{64}), al_len(ders)));
}

/// Decode count length-prefixed DER blobs from blob starting at off.
// local
[[nodiscard]] r::Result<std::vector<std::string>, std::string> decode_der_list_loop(std::string blob, int64_t off, int64_t rem, std::vector<std::string> acc) {
  if (rem <= int64_t{0}) {
    if (off == al_len(blob)) {
      return r::ok(al_reverse(acc));
    } else {
      return r::err("ERR_STATE");
    }
  } else {
    const auto pr = read_lv32(blob, off);
    if (al_is_null(pr)) {
      return r::err("ERR_STATE");
    } else {
      return decode_der_list_loop(
        blob,
        al_tail(pr),
        al_fx_sub(rem, int64_t{1}),
        al_cons(al_head(pr), acc)
      );
    }
  }
}

/// Decode an encoded DER certificate list blob.
// local
[[nodiscard]] r::Result<std::vector<std::string>, std::string> decode_der_list(std::string blob) {
  if (al_len(blob) < int64_t{2}) {
    return r::err("ERR_STATE");
  } else {
    return decode_der_list_loop(blob, int64_t{2}, tc::u16_be_at(blob, int64_t{0}), {});
  }
}

/// Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake;
/// live pending fragments stay structured on SansIoCoreCtx.hs-frag-pieces (embedded frag-buf stays empty).
// local
[[nodiscard]] std::string encode_hs_state(HsState hs) {
  const auto cd_blob = encode_der_list(hs.cert_ders);
  const Strbuf sb = strbuf_new(int64_t{256}); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, hs.stage); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, (al_truthy(hs.kex_hybrid) ? int64_t{1} : int64_t{0})); // !unique
  const Strbuf sb_4 = push_u32_be(sb_3, hs.hs_rx_seq); // !unique
  const Strbuf sb_5 = push_lv32(sb_4, hs.wrapped_sec); // !unique
  const Strbuf sb_6 = push_lv32(sb_5, hs.transcript); // !unique
  const Strbuf sb_7 = push_u32_be(sb_6, int64_t{0}); // !unique
  const Strbuf sb_8 = push_lv32(sb_7, hs.alpn); // !unique
  const Strbuf sb_9 = push_lv32(sb_8, cd_blob); // !unique
  const Strbuf sb_10 = push_lv32(sb_9, hs.cv_pubkey); // !unique
  const Strbuf sb_11 = push_lv32(sb_10, hs.cr_ctx); // !unique
  return strbuf_to_str(sb_11);
}

/// Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string.
// local
[[nodiscard]] std::string encode_hs_blob(SlotBag bag, HsState hs) {
  return al_cat(encode_slot_bag(int64_t{72}, bag), encode_hs_state(hs));
}

/// Decode opaque binary HsState string; returns nil on any truncation or framing error.
// local
[[nodiscard]] std::optional<HsState> decode_hs_state(std::string s) {
  if (al_len(s) < int64_t{6}) {
    return std::nullopt;
  } else {
    const auto stage = al_at_c<0>(s);
    const auto hyb = (al_at_c<1>(s) == int64_t{1});
    const auto rx_seq = u32_be_at(s, int64_t{2});
    const auto p1 = read_lv32(s, int64_t{6});
    const auto p2 = al_if(al_is_null(p1), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p1)); });
    const auto p3 = al_if(al_is_null(p2), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p2)); });
    const auto p4 = al_if(al_is_null(p3), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p3)); });
    const auto p5 = al_if(al_is_null(p4), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p4)); });
    const auto p6 = al_if(al_is_null(p5), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p5)); });
    const auto p7 = al_if(al_is_null(p6), [&]() { return nullptr; }, [&]() { return read_lv32(s, al_tail(p6)); });
    if (al_is_null(p1) ||
      al_is_null(p2) ||
      al_is_null(p3) ||
      al_is_null(p4) ||
      al_is_null(p5) ||
      al_is_null(p6) ||
      al_is_null(p7) ||
      (!(al_tail(p7) == al_len(s)))) {
      return std::nullopt;
    } else {
      (void)(decode_der_list(al_head(p5)));
      if (false) {
        return std::nullopt;
      }
      if (false) {
        const auto fl = al_len(al_head(p3));
        return make_hsstate(
          stage,
          hyb,
          rx_seq,
          al_head(p1),
          al_head(p2),
          al_if((fl == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_list(al_head(p3)); }),
          fl,
          al_head(p4),
          ders,
          al_head(p6),
          al_head(p7)
        );
      }
      return std::nullopt;
    }
  }
}

/// Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error.
// local
[[nodiscard]] std::optional<std::pair<SlotBag, HsState>> decode_hs_blob(std::string s) {
  const auto bag = decode_slot_bag(s, int64_t{72});
  if (al_is_null(bag)) {
    return std::nullopt;
  } else {
    const auto hs = decode_hs_state(al_sub(s, int64_t{34}, al_len(s)));
    if (al_is_null(hs)) {
      return std::nullopt;
    } else {
      return al_cons(bag, hs);
    }
  }
}

/// Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body.
// local
[[nodiscard]] std::string hs_msg(int64_t typ, std::string body) {
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_len(body))); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, (typ & int64_t{255})); // !unique
  const Strbuf sb_3 = push_u24_be(sb_2, al_len(body)); // !unique
  const Strbuf sb_4 = strbuf_push_str_bang(sb_3, body); // !unique
  return strbuf_to_str(sb_4);
}

/// Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body).
// local
[[nodiscard]] std::string tls_ext(int64_t typ, std::string body) {
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_len(body))); // !unique
  const Strbuf sb_2 = push_u16_be(sb, typ); // !unique
  const Strbuf sb_3 = push_u16_be(sb_2, al_len(body)); // !unique
  const Strbuf sb_4 = strbuf_push_str_bang(sb_3, body); // !unique
  return strbuf_to_str(sb_4);
}

/// True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3).
// local
[[nodiscard]] bool sni_is_dns_p(std::string sni) {
  if (al_len(sni) == int64_t{0}) {
    return false;
  } else {
    (void)(xext::x509_parse_ip_bytes(sni));
    if (false) {
      return false;
    }
    if (false) {
      return true;
    }
    return false;
  }
}

/// Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal.
// local
[[nodiscard]] std::string build_sni_ext(std::string sni) {
  if (!sni_is_dns_p(sni)) {
    return "";
  } else {
    const auto hl = al_len(sni);
    const Strbuf sb = strbuf_new(al_fx_add(int64_t{5}, hl)); // !unique
    const Strbuf sb_2 = push_u16_be(sb, al_fx_add(int64_t{3}, hl)); // !unique
    const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, int64_t{0}); // !unique
    const Strbuf sb_4 = push_u16_be(sb_3, hl); // !unique
    const Strbuf sb_5 = strbuf_push_str_bang(sb_4, sni); // !unique
    return tls_ext(int64_t{0}, strbuf_to_str(sb_5));
  }
}

/// Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty.
// local
[[nodiscard]] std::string build_alpn_ext(std::string alpn) {
  const auto al = al_len(alpn);
  if ((al <= int64_t{0}) || (al > int64_t{255})) {
    return "";
  } else {
    const Strbuf sb = strbuf_new(al_fx_add(int64_t{3}, al)); // !unique
    const Strbuf sb_2 = push_u16_be(sb, al_fx_add(int64_t{1}, al)); // !unique
    const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, al); // !unique
    const Strbuf sb_4 = strbuf_push_str_bang(sb_3, alpn); // !unique
    return tls_ext(int64_t{16}, strbuf_to_str(sb_4));
  }
}

/// Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA.
// local
[[nodiscard]] std::string build_sigalgs_ext() {
  const Strbuf sb = strbuf_new(int64_t{22}); // !unique
  const Strbuf sb_2 = push_u16_be(sb, int64_t{20}); // !unique
  const Strbuf sb_3 = push_u16_be(sb_2, int64_t{2055}); // !unique
  const Strbuf sb_4 = push_u16_be(sb_3, int64_t{1027}); // !unique
  const Strbuf sb_5 = push_u16_be(sb_4, int64_t{1283}); // !unique
  const Strbuf sb_6 = push_u16_be(sb_5, int64_t{1539}); // !unique
  const Strbuf sb_7 = push_u16_be(sb_6, int64_t{2052}); // !unique
  const Strbuf sb_8 = push_u16_be(sb_7, int64_t{2053}); // !unique
  const Strbuf sb_9 = push_u16_be(sb_8, int64_t{2054}); // !unique
  const Strbuf sb_10 = push_u16_be(sb_9, int64_t{2308}); // !unique
  const Strbuf sb_11 = push_u16_be(sb_10, int64_t{2309}); // !unique
  const Strbuf sb_12 = push_u16_be(sb_11, int64_t{2310}); // !unique
  return tls_ext(int64_t{13}, strbuf_to_str(sb_12));
}

/// Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange).
// local
[[nodiscard]] std::string encode_key_share_entry(int64_t grp, std::string share) {
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_len(share))); // !unique
  const Strbuf sb_2 = push_u16_be(sb, grp); // !unique
  const Strbuf sb_3 = push_u16_be(sb_2, al_len(share)); // !unique
  const Strbuf sb_4 = strbuf_push_str_bang(sb_3, share); // !unique
  return strbuf_to_str(sb_4);
}

/// Build RFC 8446 ClientHello (CH1 when sel-grp == 0; HRR CH2 with sel-grp key share & optional cookie).
/// kex-policy: 0 = hybrid-preferred (X25519MLKEM768 + X25519), 1 = hybrid-only, 2 = classic X25519-only.
// local
[[nodiscard]] std::string build_client_hello_opts(std::string ch_rand, std::string hyb_share, std::string x_share, int64_t kex_policy, std::string sni, std::string alpn, int64_t sel_grp, std::string cookie) {
  const auto groups_body = [&]() -> AlVal {
    if (kex_policy == int64_t{1}) {
      return al_cat(tc::bytes_u16_be(int64_t{2}), tc::bytes_u16_be(grp_x25519_mlkem768()));
    } else if (kex_policy == int64_t{2}) {
      return al_cat(tc::bytes_u16_be(int64_t{2}), tc::bytes_u16_be(grp_x25519()));
    } else {
      return al_cat(tc::bytes_u16_be(int64_t{4}), al_cat(tc::bytes_u16_be(grp_x25519_mlkem768()), tc::bytes_u16_be(grp_x25519())));
    }
  }();
  const auto ks_entries = [&]() -> AlVal {
    if ((sel_grp == grp_x25519()) || (kex_policy == int64_t{2})) {
      return encode_key_share_entry(grp_x25519(), x_share);
    } else if ((sel_grp == grp_x25519_mlkem768()) || (kex_policy == int64_t{1})) {
      return encode_key_share_entry(grp_x25519_mlkem768(), hyb_share);
    } else {
      return al_cat(encode_key_share_entry(grp_x25519_mlkem768(), hyb_share), encode_key_share_entry(grp_x25519(), x_share));
    }
  }();
  const auto ks_body = al_cat(tc::bytes_u16_be(al_len(ks_entries)), ks_entries);
  const auto ck_ext = al_if((al_len(cookie) == int64_t{0}), [&]() { return ""; }, [&]() { return tls_ext(int64_t{44}, al_cat(tc::bytes_u16_be(al_len(cookie)), cookie)); });
  const auto sv_body = al_cat(al_bytes_byte(int64_t{2}), al_cat(al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{4})));
  const auto exts = al_cat(build_sni_ext(sni), al_cat(tls_ext(int64_t{43}, sv_body), al_cat(tls_ext(int64_t{10}, groups_body), al_cat(tls_ext(int64_t{51}, ks_body), al_cat(ck_ext, al_cat(build_sigalgs_ext(), build_alpn_ext(alpn)))))));
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{64}, al_len(exts))); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(sb, int64_t{3}); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(sb_2, int64_t{3}); // !unique
  const Strbuf sb_4 = strbuf_push_str_bang(sb_3, ch_rand); // !unique
  const Strbuf sb_5 = strbuf_push_byte_bang(sb_4, int64_t{0}); // !unique
  const Strbuf sb_6 = push_u16_be(sb_5, int64_t{6}); // !unique
  const Strbuf sb_7 = push_u16_be(sb_6, sansio_cs_aes128_gcm()); // !unique
  const Strbuf sb_8 = push_u16_be(sb_7, sansio_cs_aes256_gcm()); // !unique
  const Strbuf sb_9 = push_u16_be(sb_8, sansio_cs_chacha20()); // !unique
  const Strbuf sb_10 = strbuf_push_byte_bang(sb_9, int64_t{1}); // !unique
  const Strbuf sb_11 = strbuf_push_byte_bang(sb_10, int64_t{0}); // !unique
  const Strbuf sb_12 = push_u16_be(sb_11, al_len(exts)); // !unique
  const Strbuf sb_13 = strbuf_push_str_bang(sb_12, exts); // !unique
  return hs_msg(int64_t{1}, strbuf_to_str(sb_13));
}

/// Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed).
// local
[[nodiscard]] std::string build_client_hello(std::string ch_rand, std::string hyb_share, std::string x_share, int64_t kex_policy, std::string sni, std::string alpn) {
  return build_client_hello_opts(
    ch_rand,
    hyb_share,
    x_share,
    kex_policy,
    sni,
    alpn,
    int64_t{0},
    ""
  );
}

/// Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation).
// local
[[nodiscard]] std::optional<std::unordered_map<int64_t, std::string>> parse_exts_loop(std::string s, int64_t pos, int64_t end, std::unordered_map<int64_t, std::string> acc) {
  if (pos == end) {
    return acc;
  } else if (al_fx_add(pos, int64_t{4}) > end) {
    return std::nullopt;
  } else {
    const auto et = tc::u16_be_at(s, pos);
    const auto el = tc::u16_be_at(s, al_fx_add(pos, int64_t{2}));
    const auto vs = al_fx_add(pos, int64_t{4});
    const auto ve = al_fx_add(vs, el);
    if ((ve > end) || al_has(acc, et)) {
      return std::nullopt;
    } else {
      return parse_exts_loop(s, ve, end, al_put(acc, et, al_sub(s, vs, ve)));
    }
  }
}

/// Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s).
// local
[[nodiscard]] std::optional<std::unordered_map<int64_t, std::string>> parse_exts_exact(std::string s, int64_t off) {
  const auto n = al_len(s);
  if (al_fx_add(off, int64_t{2}) > n) {
    return std::nullopt;
  } else {
    const auto el = tc::u16_be_at(s, off);
    const auto st = al_fx_add(off, int64_t{2});
    const auto en = al_fx_add(st, el);
    if (!(en == n)) {
      return std::nullopt;
    } else {
      return parse_exts_loop(s, st, en, {});
    }
  }
}

/// RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel = SHA-256("HelloRetryRequest").
// local
[[nodiscard]] std::string hrr_magic_random() {
  return tc::tls_hash(int64_t{32}, "HelloRetryRequest");
}

/// True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel.
// local
[[nodiscard]] bool server_random_bad_p(std::string rnd) {
  return ((!(al_len(rnd) == int64_t{32})) ||
    al_equal(rnd, hrr_magic_random()) ||
    (al_equal(al_sub(rnd, int64_t{24}, int64_t{31}), "DOWNGRD") &&
      ((al_at_c<31>(rnd) == int64_t{0}) || (al_at_c<31>(rnd) == int64_t{1}))));
}

/// Parse and validate an RFC 8446 Section 4.1.4 HelloRetryRequest against kex-policy, or nil.
// local
[[nodiscard]] std::optional<ParsedHrr> parse_hrr(std::string msg, int64_t kex_policy) {
  const auto n = al_len(msg);
  if ((n < int64_t{42}) ||
    (!(al_at_c<0>(msg) == int64_t{2})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n)) ||
    (!(al_at_c<4>(msg) == int64_t{3})) ||
    (!(al_at_c<5>(msg) == int64_t{3}))) {
    return std::nullopt;
  } else {
    const auto rnd = al_sub(msg, int64_t{6}, int64_t{38});
    const auto sid_len = al_at_c<38>(msg);
    const auto cs_off = al_fx_add(int64_t{39}, sid_len);
    if ((!(al_equal(rnd, hrr_magic_random()))) ||
      (!(sid_len == int64_t{0})) ||
      (al_fx_add(cs_off, int64_t{3}) > n)) {
      return std::nullopt;
    } else {
      const auto cipher = tc::u16_be_at(msg, cs_off);
      const auto comp = al_at(msg, al_fx_add(cs_off, int64_t{2}));
      const auto exts = parse_exts_exact(msg, al_fx_add(cs_off, int64_t{3}));
      if ((!(comp == int64_t{0})) ||
        (cipher_to_ctag(cipher) == int64_t{0}) ||
        al_is_null(exts) ||
        (!(al_has(exts, int64_t{43})))) {
        return std::nullopt;
      } else {
        const auto sv = al_get(exts, int64_t{43});
        const auto has_ks = al_has(exts, int64_t{51});
        const auto has_ck = al_has(exts, int64_t{44});
        const auto exp_n = al_fx_add(int64_t{1}, al_fx_add((al_truthy(has_ks) ? int64_t{1} : int64_t{0}), (al_truthy(has_ck) ? int64_t{1} : int64_t{0})));
        const auto sv_ok = ((al_len(sv) == int64_t{2}) &&
          (al_at_c<0>(sv) == int64_t{3}) &&
          (al_at_c<1>(sv) == int64_t{4}));
        const auto grp = [&]() -> AlVal {
          if (al_truthy(has_ks)) {
            const auto ks = al_get(exts, int64_t{51});
            if (al_len(ks) == int64_t{2}) {
              return tc::u16_be_at(ks, int64_t{0});
            } else {
              return int64_t{-1};
            }
          } else {
            return int64_t{0};
          }
        }();
        const auto grp_ok = ((grp == int64_t{0}) ||
          ((!(kex_policy == int64_t{2})) && (grp == grp_x25519_mlkem768())) ||
          ((!(kex_policy == int64_t{1})) && (grp == grp_x25519())));
        const auto ck = [&]() -> AlVal {
          if (al_truthy(has_ck)) {
            const auto cb = al_get(exts, int64_t{44});
            if ((al_len(cb) >= int64_t{3}) &&
              (al_fx_add(int64_t{2}, tc::u16_be_at(cb, int64_t{0})) == al_len(cb))) {
              return al_sub(cb, int64_t{2}, al_len(cb));
            } else {
              return nullptr;
            }
          } else {
            return "";
          }
        }();
        if ((!al_truthy(sv_ok)) ||
          (!al_truthy(grp_ok)) ||
          al_is_null(ck) ||
          (!(al_len(exts) == exp_n)) ||
          ((!al_truthy(has_ks)) && (!al_truthy(has_ck)))) {
          return std::nullopt;
        } else {
          return make_parsedhrr(cipher, grp, ck);
        }
      }
    }
  }
}

/// Parse RFC 8446 Section 4.3.2 CertificateRequest (msg_type = 13), returning (ctx . offers-ed25519) or nil.
// local
[[nodiscard]] std::optional<std::pair<std::string, bool>> parse_cert_req(std::string msg) {
  const auto n = al_len(msg);
  if ((n < int64_t{7}) ||
    (!(al_at_c<0>(msg) == int64_t{13})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n))) {
    return std::nullopt;
  } else {
    const auto clen = al_at_c<4>(msg);
    const auto eoff = al_fx_add(int64_t{5}, clen);
    if (al_fx_add(eoff, int64_t{2}) > n) {
      return std::nullopt;
    } else {
      const auto exts = parse_exts_exact(msg, eoff);
      if (al_is_null(exts) || (!(al_has(exts, int64_t{13})))) {
        return std::nullopt;
      } else {
        const auto sa = al_get(exts, int64_t{13});
        const auto sal = al_len(sa);
        if ((sal < int64_t{4}) ||
          (!(al_fx_add(int64_t{2}, tc::u16_be_at(sa, int64_t{0})) == sal)) ||
          (!((sal & int64_t{1}) == int64_t{0}))) {
          return std::nullopt;
        } else {
          return al_cons(al_sub(msg, int64_t{5}, eoff), u16_list_has_p(sa, int64_t{2}, sal, int64_t{2055}));
        }
      }
    }
  }
}

/// True iff big-endian u16 array s[i..end) contains target.
// local
[[nodiscard]] bool u16_list_has_p(std::string s, int64_t i, int64_t end, int64_t target) {
  if (i >= end) {
    return false;
  } else if (tc::u16_be_at(s, i) == target) {
    return true;
  } else {
    return u16_list_has_p(s, al_fx_add(i, int64_t{2}), end, target);
  }
}

/// Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy.
// local
[[nodiscard]] std::optional<ParsedSH> parse_server_hello(std::string msg, int64_t kex_policy) {
  const auto n = al_len(msg);
  if ((n < int64_t{42}) ||
    (!(al_at_c<0>(msg) == int64_t{2})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n)) ||
    (!(al_at_c<4>(msg) == int64_t{3})) ||
    (!(al_at_c<5>(msg) == int64_t{3}))) {
    return std::nullopt;
  } else {
    const auto rnd = al_sub(msg, int64_t{6}, int64_t{38});
    const auto sid_len = al_at_c<38>(msg);
    const auto cs_off = al_fx_add(int64_t{39}, sid_len);
    if (server_random_bad_p(rnd) ||
      (!(sid_len == int64_t{0})) ||
      (al_fx_add(cs_off, int64_t{3}) > n)) {
      return std::nullopt;
    } else {
      const auto cipher = tc::u16_be_at(msg, cs_off);
      const auto comp = al_at(msg, al_fx_add(cs_off, int64_t{2}));
      const auto exts = parse_exts_exact(msg, al_fx_add(cs_off, int64_t{3}));
      if ((!(comp == int64_t{0})) ||
        (cipher_to_ctag(cipher) == int64_t{0}) ||
        al_is_null(exts) ||
        (!(al_len(exts) == int64_t{2})) ||
        (!(al_has(exts, int64_t{43}))) ||
        (!(al_has(exts, int64_t{51})))) {
        return std::nullopt;
      } else {
        const auto sv = al_get(exts, int64_t{43});
        const auto ks = al_get(exts, int64_t{51});
        if ((!(al_len(sv) == int64_t{2})) ||
          (!(al_at_c<0>(sv) == int64_t{3})) ||
          (!(al_at_c<1>(sv) == int64_t{4})) ||
          (al_len(ks) < int64_t{4})) {
          return std::nullopt;
        } else {
          const auto grp = tc::u16_be_at(ks, int64_t{0});
          const auto klen = tc::u16_be_at(ks, int64_t{2});
          const auto share = al_if((al_fx_add(int64_t{4}, klen) == al_len(ks)), [&]() { return al_sub(ks, int64_t{4}, al_len(ks)); }, [&]() { return ""; });
          if ((!(kex_policy == int64_t{2})) &&
            (grp == grp_x25519_mlkem768()) &&
            (klen == int64_t{1120}) &&
            (al_len(share) == int64_t{1120})) {
            return make_parsedsh(cipher, grp, share);
          } else if ((!(kex_policy == int64_t{1})) &&
            (grp == grp_x25519()) &&
            (klen == int64_t{32}) &&
            (al_len(share) == int64_t{32})) {
            return make_parsedsh(cipher, grp, share);
          } else {
            return std::nullopt;
          }
        }
      }
    }
  }
}

/// Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation.
// local
[[nodiscard]] std::optional<std::string> parse_encrypted_exts(std::string msg, std::string offered_alpn) {
  const auto n = al_len(msg);
  if ((n < int64_t{6}) ||
    (!(al_at_c<0>(msg) == int64_t{8})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n))) {
    return std::nullopt;
  } else {
    const auto exts = parse_exts_exact(msg, int64_t{4});
    if (al_is_null(exts)) {
      return std::nullopt;
    } else {
      const auto has_sni = al_has(exts, int64_t{0});
      const auto has_grp = al_has(exts, int64_t{10});
      const auto has_alpn = al_has(exts, int64_t{16});
      const auto expected_n = al_fx_add((al_truthy(has_sni) ? int64_t{1} : int64_t{0}), al_fx_add((al_truthy(has_grp) ? int64_t{1} : int64_t{0}), (al_truthy(has_alpn) ? int64_t{1} : int64_t{0})));
      const auto sni_ok = ((!al_truthy(has_sni)) || al_equal(al_get(exts, int64_t{0}), ""));
      const auto grp_ok = al_or(
        (!al_truthy(has_grp)),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto g = al_get(exts, int64_t{10});
            const auto gl = al_len(g);
            return ((gl >= int64_t{4}) &&
              ((gl & int64_t{1}) == int64_t{0}) &&
              (tc::u16_be_at(g, int64_t{0}) == al_fx_sub(gl, int64_t{2})));
          }();
        }
      );
      if ((!(al_len(exts) == expected_n)) || (!al_truthy(sni_ok)) || (!al_truthy(grp_ok))) {
        return std::nullopt;
      } else if (!al_truthy(has_alpn)) {
        return "";
      } else {
        const auto ab = al_get(exts, int64_t{16});
        const auto an = al_len(ab);
        if ((an < int64_t{4}) || (!(tc::u16_be_at(ab, int64_t{0}) == al_fx_sub(an, int64_t{2})))) {
          return std::nullopt;
        } else {
          const auto nl = al_at_c<2>(ab);
          if ((nl <= int64_t{0}) || (!(al_fx_add(int64_t{3}, nl) == an))) {
            return std::nullopt;
          } else {
            const auto sel = al_sub(ab, int64_t{3}, an);
            if ((al_len(offered_alpn) > int64_t{0}) && al_equal(sel, offered_alpn)) {
              return sel;
            } else {
              return std::nullopt;
            }
          }
        }
      }
    }
  }
}

/// Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts.
// local
[[nodiscard]] std::optional<std::vector<std::string>> parse_cert_entries(std::string s, int64_t pos, int64_t end, int64_t cnt, int64_t tot, std::vector<std::string> acc) {
  if (pos == end) {
    if (al_list_empty(acc)) {
      return std::nullopt;
    } else {
      return al_reverse(acc);
    }
  } else if ((cnt >= max_classical_certs()) || (al_fx_add(pos, int64_t{3}) > end)) {
    return std::nullopt;
  } else {
    const auto clen = tc::u24_be_at(s, pos);
    const auto cs = al_fx_add(pos, int64_t{3});
    const auto ce = al_fx_add(cs, clen);
    if ((clen <= int64_t{0}) ||
      (al_fx_add(ce, int64_t{2}) > end) ||
      (al_fx_add(tot, clen) > max_cert_chain_bytes())) {
      return std::nullopt;
    } else {
      const auto ext_len = tc::u16_be_at(s, ce);
      if (!(ext_len == int64_t{0})) {
        return std::nullopt;
      } else {
        return parse_cert_entries(
          s,
          al_fx_add(ce, int64_t{2}),
          end,
          al_fx_add(cnt, int64_t{1}),
          al_fx_add(tot, clen),
          al_cons(al_sub(s, cs, ce), acc)
        );
      }
    }
  }
}

/// Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil.
// local
[[nodiscard]] std::optional<std::vector<std::string>> parse_cert_msg(std::string msg) {
  const auto n = al_len(msg);
  if ((n < int64_t{8}) ||
    (!(al_at_c<0>(msg) == int64_t{11})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n)) ||
    (!(al_at_c<4>(msg) == int64_t{0}))) {
    return std::nullopt;
  } else {
    const auto list_len = tc::u24_be_at(msg, int64_t{5});
    if ((list_len <= int64_t{0}) || (!(al_fx_add(int64_t{8}, list_len) == n))) {
      return std::nullopt;
    } else {
      return parse_cert_entries(msg, int64_t{8}, n, int64_t{0}, int64_t{0}, {});
    }
  }
}

/// Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil.
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> parse_cert_verify_msg(std::string msg) {
  const auto n = al_len(msg);
  if ((n < int64_t{8}) ||
    (!(al_at_c<0>(msg) == int64_t{15})) ||
    (!(al_fx_add(int64_t{4}, tc::u24_be_at(msg, int64_t{1})) == n))) {
    return std::nullopt;
  } else {
    const auto scheme = tc::u16_be_at(msg, int64_t{4});
    const auto slen = tc::u16_be_at(msg, int64_t{6});
    if ((slen <= int64_t{0}) || (!(al_fx_add(int64_t{8}, slen) == n))) {
      return std::nullopt;
    } else {
      return al_cons(scheme, al_sub(msg, int64_t{8}, n));
    }
  }
}

/// Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8).
// local
[[nodiscard]] std::optional<std::string> rsa_modulus_bytes(AlInt n, int64_t bits) {
  const auto w = al_shr(al_fx_add(bits, int64_t{7}), int64_t{3});
  if (w <= int64_t{0}) {
    return std::nullopt;
  } else {
    (void)(xc::uint_to_bytes_be(n, w));
    if (false) {
      return b;
    }
    if (false) {
      return std::nullopt;
    }
    return std::nullopt;
  }
}

/// Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey.
// local
[[nodiscard]] std::optional<std::tuple<std::string, std::string, int64_t>> spki_pin_tuple(xext::X509publickey pub) {
  (void)(pub);
  if (false) {
    if (al_len(k) == int64_t{32}) {
      return std::vector<AlVal>{"ed25519", k, int64_t{0}};
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    if (al_eq(curve, al_sym("p256")) && (al_len(pt) == int64_t{65})) {
      return std::vector<AlVal>{"p256", pt, int64_t{0}};
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    if ((e < int64_t{3}) || (e > int64_t{4294967295LL})) {
      return std::nullopt;
    } else {
      const auto ei = al_int(al_f64(e));
      const auto nb = rsa_modulus_bytes(n, bits);
      if (al_is_null(nb) || ((ei & int64_t{1}) == int64_t{0})) {
        return std::nullopt;
      } else {
        return std::vector<AlVal>{"rsa", nb, ei};
      }
    }
  }
  if (false) {
    if ((e < int64_t{3}) || (e > int64_t{4294967295LL})) {
      return std::nullopt;
    } else {
      const auto ei = al_int(al_f64(e));
      const auto nb = rsa_modulus_bytes(n, bits);
      if (al_is_null(nb) || ((ei & int64_t{1}) == int64_t{0})) {
        return std::nullopt;
      } else {
        return std::vector<AlVal>{"rsa", nb, ei};
      }
    }
  }
  if (false) {
    const auto ks = [&]() -> AlVal {
      if (lvl == int64_t{44}) {
        return "mldsa44";
      } else if (lvl == int64_t{65}) {
        return "mldsa65";
      } else if (lvl == int64_t{87}) {
        return "mldsa87";
      } else {
        return "";
      }
    }();
    if ((al_len(ks) > int64_t{0}) && (al_len(k) == xpqc::mldsa_pk_len(lvl))) {
      return std::vector<AlVal>{ks, k, int64_t{0}};
    } else {
      return std::nullopt;
    }
  }
  if (false) {
    return std::nullopt;
  }
  return std::nullopt;
}

/// Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
/// SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
[[nodiscard]] r::Result<std::string, std::string> sansio_x509_pubkey_pin(xext::X509publickey pub) {
  const auto tup = spki_pin_tuple(pub);
  if (al_is_null(tup)) {
    return r::err("ERR_ARG");
  } else {
    const auto ks = al_at_c<0>(tup);
    const auto kb = al_at_c<1>(tup);
    const auto exp_ = al_at_c<2>(tup);
    const Strbuf sb = strbuf_new(al_fx_add(int64_t{23}, al_fx_add(al_len(ks), al_len(kb)))); // !unique
    const Strbuf sb_2 = strbuf_push_str_bang(sb, "AOSN1-PK-V1"); // !unique
    const Strbuf sb_3 = push_u16_le(sb_2, al_len(ks)); // !unique
    const Strbuf sb_4 = strbuf_push_str_bang(sb_3, ks); // !unique
    const Strbuf sb_5 = push_u16_le(sb_4, al_len(kb)); // !unique
    const Strbuf sb_6 = strbuf_push_str_bang(sb_5, kb); // !unique
    const Strbuf sb_7 = push_u64_le(sb_6, exp_); // !unique
    return r::ok(al_sha256(strbuf_to_str(sb_7)));
  }
}

/// Return non-empty canonical leaf public key bytes for K15 consistency checks.
// local
[[nodiscard]] std::string spki_canonical_bytes(xext::X509publickey pub) {
  (void)(pub);
  if (false) {
    return k;
  }
  if (false) {
    return pt;
  }
  if (false) {
    const auto nb = rsa_modulus_bytes(n, bits);
    if (al_is_null(nb)) {
      return "";
    } else {
      return (*nb);
    }
  }
  if (false) {
    const auto nb = rsa_modulus_bytes(n, bits);
    if (al_is_null(nb)) {
      return "";
    } else {
      return (*nb);
    }
  }
  if (false) {
    return k;
  }
  if (false) {
    return "";
  }
  return {};
}

/// Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality.
// local
[[nodiscard]] bool pin_matches_any_p(std::string pin, std::vector<std::string> pins) {
  if (al_list_empty(pins)) {
    return false;
  } else if ((al_len(pin) == int64_t{32}) &&
    (al_len(al_head(pins)) == int64_t{32}) &&
    al_truthy(tc::bytes_ct_eq(pin, al_head(pins)))) {
    return true;
  } else {
    return pin_matches_any_p(pin, al_tail(pins));
  }
}

/// Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding.
// local
[[nodiscard]] bool verify_server_cv(int64_t scheme, std::string sig, xext::X509publickey pub, std::string th_cert) {
  const auto cv_msg = al_cat("                                                                ", al_cat("TLS 1.3, server CertificateVerify", al_cat(al_bytes_byte(int64_t{0}), th_cert)));
  const auto salg = [&]() -> AlVal {
    if (scheme == int64_t{2055}) {
      return xext::make_sigalg("", al_sym("ed25519"), nullptr);
    } else if (scheme == int64_t{1027}) {
      return xext::make_sigalg("", al_sym("ecdsa-sha256"), nullptr);
    } else if (scheme == int64_t{1283}) {
      return xext::make_sigalg("", al_sym("ecdsa-sha384"), nullptr);
    } else if (scheme == int64_t{1539}) {
      return xext::make_sigalg("", al_sym("ecdsa-sha512"), nullptr);
    } else if (scheme == int64_t{2052}) {
      return xext::make_sigalg(
        "",
        al_sym("rsa-pss"),
        xext::make_pssparams(al_sym("sha256"), al_sym("sha256"), int64_t{32})
      );
    } else if (scheme == int64_t{2053}) {
      return xext::make_sigalg(
        "",
        al_sym("rsa-pss"),
        xext::make_pssparams(al_sym("sha384"), al_sym("sha384"), int64_t{48})
      );
    } else if (scheme == int64_t{2054}) {
      return xext::make_sigalg(
        "",
        al_sym("rsa-pss"),
        xext::make_pssparams(al_sym("sha512"), al_sym("sha512"), int64_t{64})
      );
    } else if (scheme == int64_t{2308}) {
      return xext::make_sigalg("", al_sym("mldsa44"), nullptr);
    } else if (scheme == int64_t{2309}) {
      return xext::make_sigalg("", al_sym("mldsa65"), nullptr);
    } else if (scheme == int64_t{2310}) {
      return xext::make_sigalg("", al_sym("mldsa87"), nullptr);
    } else {
      return nullptr;
    }
  }();
  const auto curve_ok = [&]() -> AlVal {
    (void)(pub);
    if (false) {
      if (scheme == int64_t{1027}) {
        return al_eq(curve, al_sym("p256"));
      } else if (scheme == int64_t{1283}) {
        return al_eq(curve, al_sym("p384"));
      } else if (scheme == int64_t{1539}) {
        return al_eq(curve, al_sym("p521"));
      } else {
        return nullptr;
      }
    }
    return true;
  }();
  if (al_is_null(salg) || (!al_truthy(curve_ok))) {
    return false;
  } else {
    (void)(xver::x509_verify_signature(cv_msg, salg, sig, pub, int64_t{2048}, nullptr));
    if (false) {
      return al_truthy(ok);
    }
    if (false) {
      return false;
    }
    return false;
  }
}

/// Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999.
// local
[[nodiscard]] P parse_der_certs_loop(std::vector<std::string> ders, std::vector<xext::X509cert> acc) {
  const P result = [&]() -> P {
    if (al_list_empty(ders)) {
      return al_reverse(acc);
    } else {
      (void)(x509::x509_parse_der(al_head(ders)));
      if (false) {
        return nullptr;
      }
      if (false) {
        const auto nb = xext::x509cert_not_before_unix(cert);
        const auto na = xext::x509cert_not_after_unix(cert);
        if ((nb < int64_t{0}) ||
          (na < int64_t{0}) ||
          (nb > na) ||
          (nb > int64_t{253402300799LL}) ||
          (na > int64_t{253402300799LL})) {
          return nullptr;
        } else {
          return parse_der_certs_loop(al_tail(ders), al_cons(cert, acc));
        }
      }
      return {};
    }
  }();
  al_assert((!al_list_empty(al_list(xext::x509cert))), "ensures");
  return result;
}

/// True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap).
// local
[[nodiscard]] bool any_mldsa_cert_p(std::vector<xext::X509cert> cs) {
  if (al_list_empty(cs)) {
    return false;
  } else {
    const auto is_pq = [&]() -> AlVal {
      (void)(xext::x509cert_spki(al_head(cs)));
      if (false) {
        return true;
      }
      return nullptr;
    }();
    if (al_truthy(is_pq)) {
      return true;
    } else {
      return any_mldsa_cert_p(al_tail(cs));
    }
  }
}

/// Sum raw DER byte lengths across a list of DER strings.
// local
[[nodiscard]] int64_t sum_der_bytes(std::vector<std::string> ders, int64_t acc) {
  if (al_list_empty(ders)) {
    return acc;
  } else {
    return sum_der_bytes(al_tail(ders), al_fx_add(acc, al_len(al_head(ders))));
  }
}

/// Project (not-before-ms . not-after-ms) bounds for every certificate in a list.
// local
[[nodiscard]] std::vector<std::pair<int64_t, int64_t>> certs_to_bounds_ms(std::vector<xext::X509cert> cs, std::vector<std::pair<int64_t, int64_t>> acc) {
  if (al_list_empty(cs)) {
    return al_reverse(acc);
  } else {
    const auto c0 = al_head(cs);
    const auto nb = al_fx_mul(xext::x509cert_not_before_unix(c0), int64_t{1000});
    const auto na = al_fx_mul(xext::x509cert_not_after_unix(c0), int64_t{1000});
    return certs_to_bounds_ms(al_tail(cs), al_cons(al_cons(nb, na), acc));
  }
}

/// Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds.
// local
[[nodiscard]] bool bounds_cover_interval_p(std::vector<std::pair<int64_t, int64_t>> bounds, int64_t lo_ms, int64_t hi_ms) {
  if (al_list_empty(bounds)) {
    return true;
  } else if ((lo_ms < al_head(al_head(bounds))) || (hi_ms > al_tail(al_head(bounds)))) {
    return false;
  } else {
    return bounds_cover_interval_p(al_tail(bounds), lo_ms, hi_ms);
  }
}

/// Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification.
// local
[[nodiscard]] r::Result<SansIoPeerInfo, std::string> evaluate_peer_info(SansIoCfg cfg, HsState hs, int64_t cipher, int64_t tq, int64_t lo_ms, int64_t hi_ms) {
  const auto ders = hs.cert_ders;
  const auto certs = parse_der_certs_loop(ders, {});
  if (al_list_empty(certs) || (any_mldsa_cert_p((*certs)) && (al_len(certs) > max_pqc_certs()))) {
    return r::err("ERR_NET_PROTO");
  } else {
    const auto leaf = al_head(certs);
    const auto inters = al_tail(certs);
    const auto pub = xext::x509cert_spki(leaf);
    const auto leaf_pk = spki_canonical_bytes(pub);
    const auto cv_pk = hs.cv_pubkey;
    const auto san = xext::x509extensions_san(xext::x509cert_extensions(leaf));
    const auto sni = cfg.sni;
    const auto san_ok = [&]() -> AlVal {
      if (al_len(sni) > int64_t{0}) {
        (void)(xext::x509_verify_host(leaf, sni, true));
        if (false) {
          return b;
        }
        if (false) {
          return nullptr;
        }
        return nullptr;
      } else {
        return nullptr;
      }
    }();
    const auto pin_ok = [&]() -> AlVal {
      (void)(sansio_x509_pubkey_pin(pub));
      if (false) {
        return pin_matches_any_p(lpin, cfg.pins);
      }
      if (false) {
        return nullptr;
      }
      return nullptr;
    }();
    const auto mode = cfg.tls_mode;
    const auto tot_bytes = sum_der_bytes(ders, int64_t{0});
    const auto aead_lim = cipher_to_aead_limit(cipher);
    if ((al_len(leaf_pk) == int64_t{0}) || (!(al_equal(leaf_pk, cv_pk)))) {
      return r::err("ERR_NET_PROTO");
    } else if (mode == int64_t{3}) {
      if (!al_truthy(pin_ok)) {
        return r::err("ERR_NET_PROTO");
      } else {
        const auto cbounds = certs_to_bounds_ms((*certs), {});
        return r::ok(
          make_sansiopeerinfo(
            leaf_pk,
            cv_pk,
            xext::subjectaltname_dns_names(san),
            xext::subjectaltname_ip_strings(san),
            san_ok,
            nullptr,
            true,
            hs.kex_hybrid,
            hs.alpn,
            al_fx_mul(xext::x509cert_not_before_unix(leaf), int64_t{1000}),
            al_fx_mul(xext::x509cert_not_after_unix(leaf), int64_t{1000}),
            al_len(certs),
            tot_bytes,
            cbounds,
            aead_lim
          )
        );
      }
    } else if ((mode == int64_t{1}) || (mode == int64_t{2})) {
      if ((!(tq == int64_t{3})) || (lo_ms < int64_t{0}) || (lo_ms > hi_ms)) {
        return r::err("ERR_STATE");
      } else {
        const auto roots = parse_der_certs_loop(cfg.ca_ders, {});
        if (al_list_empty(roots)) {
          return r::err("ERR_ARG");
        } else {
          const auto lo_s = al_fx_div(lo_ms, int64_t{1000});
          const auto h_opt = al_if((al_len(sni) > int64_t{0}), [&]() { return sni; }, [&]() { return nullptr; });
          const auto opts_lo = xver::verifyopts_with_min_rsa_bits(
            xver::verifyopts_with_strict_san(
              xver::verifyopts_with_eku(
                xver::verifyopts_with_hostname(xver::x509_verify_opts(lo_s), h_opt),
                xext::oid_eku_server_auth()
              ),
              true
            ),
            int64_t{2048}
          );
          const auto r_lo = xver::x509_verify_chain(leaf, inters, roots, opts_lo);
          (void)(r_lo);
          if (false) {
            return r::err("ERR_NET_PROTO");
          }
          if (false) {
            const auto vchain = xver::verifyresult_chain(vr_lo);
            const auto vbounds = certs_to_bounds_ms(vchain, {});
            if (!(bounds_cover_interval_p(vbounds, lo_ms, hi_ms))) {
              return r::err("ERR_STATE");
            } else if ((mode == int64_t{2}) && (!al_truthy(pin_ok))) {
              return r::err("ERR_NET_PROTO");
            } else if (!al_truthy(san_ok)) {
              return r::err("ERR_NET_PROTO");
            } else {
              return r::ok(
                make_sansiopeerinfo(
                  leaf_pk,
                  cv_pk,
                  xext::subjectaltname_dns_names(san),
                  xext::subjectaltname_ip_strings(san),
                  true,
                  true,
                  pin_ok,
                  hs.kex_hybrid,
                  hs.alpn,
                  al_fx_mul(xext::x509cert_not_before_unix(leaf), int64_t{1000}),
                  al_fx_mul(xext::x509cert_not_after_unix(leaf), int64_t{1000}),
                  al_len(vchain),
                  tot_bytes,
                  vbounds,
                  aead_lim
                )
              );
            }
          }
          return {};
        }
      }
    } else {
      return r::err("ERR_ARG");
    }
  }
}

/// Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot.
// local
[[nodiscard]] std::string eph_wrap_nonce() {
  return "AOS-EPH-N12!";
}

/// Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot.
// local
[[nodiscard]] std::string eph_wrap_aad() {
  return "AOS-TLS13-EPH-SEED-V1";
}

/// Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot.
// local
[[nodiscard]] std::string cf_wrap_nonce() {
  return "AOS-CFW-N12!";
}

/// Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot.
// local
[[nodiscard]] std::string cf_wrap_aad() {
  return "AOS-TLS13-CF-WRAP-V1";
}

/// Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32.
// local
[[nodiscard]] std::tuple<std::string, std::string, std::string> derive_eph_materials(std::string seed32) {
  return std::make_tuple(
    tc::hkdf_expand_label_h(int64_t{32}, seed32, "alien x25519 sk", "", int64_t{32}),
    tc::hkdf_expand_label_h(int64_t{32}, seed32, "alien mlkem seed", "", int64_t{64}),
    tc::hkdf_expand_label_h(int64_t{32}, seed32, "alien ch random", "", int64_t{32})
  );
}

/// Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
/// Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
[[nodiscard]] r::Result<std::pair<SansIoCoreCtx, std::string>, std::string> sansio_init_ch(SansIoCfg cfg, std::string seed32, int64_t out_cap) {
  if (!(al_len(seed32) == int64_t{32})) {
    return r::err("ERR_ENTROPY");
  } else {
    const auto mats = [&]() -> AlVal {
      // with-arena
      return derive_eph_materials(seed32);
    }();
    const auto x_sk = al_at_c<0>(mats);
    const auto ml_seed = al_at_c<1>(mats);
    const auto ch_rand = al_at_c<2>(mats);
    const auto kex_pol = cfg.kex_policy;
    const auto shares_r = [&]() -> AlVal {
      if (kex_pol == int64_t{2}) {
        (void)([&]() -> AlVal {
          // with-arena
          return c::x25519_base(x_sk);
        }());
        if (false) {
          return r::err("ERR_STATE");
        }
        if (false) {
          return r::ok(al_cons("", xp));
        }
        return nullptr;
      } else {
        (void)([&]() -> AlVal {
          // with-arena
          return kem::x25519_mlkem768_client_share(ml_seed, x_sk);
        }());
        if (false) {
          return r::err("ERR_STATE");
        }
        if (false) {
          return r::ok(al_cons(hs, al_sub(hs, int64_t{1184}, int64_t{1216})));
        }
        return nullptr;
      }
    }();
    (void)(shares_r);
    if (false) {
      return r::err("ERR_STATE");
    }
    if (false) {
      const auto ch_msg = build_client_hello(ch_rand, al_head(sp), al_tail(sp), kex_pol, cfg.sni, cfg.alpn);
      const auto ch_rec = sansio_build_record(int64_t{22}, int64_t{1}, ch_msg);
      if (out_cap < al_len(ch_rec)) {
        return r::err("ERR_SIZE");
      } else {
        const auto wrap_key = al_sha256(al_cat("AOS-TLS13-SANSIO-EPH-WRAP-V1", seed32));
        const auto eph_slot = secret_slot_from_bytes(wrap_key);
        const auto wrapped = al_if((eph_slot > int64_t{0}), [&]() { return secret_slot_aead_seal(int64_t{3}, eph_slot, eph_wrap_nonce(), eph_wrap_aad(), seed32); }, [&]() { return ""; });
        if ((eph_slot <= int64_t{0}) || (!(al_len(wrapped) == int64_t{48}))) {
          if (eph_slot > int64_t{0}) {
            (void)(secret_slot_wipe_bang(eph_slot));
          }
          return r::err("ERR_STATE");
        } else {
          const auto cid = seed_to_ctx_id(seed32);
          const auto bag0 = make_slotbag(int64_t{0}, eph_slot, int64_t{0}, int64_t{0}, int64_t{0});
          const auto hs0 = make_hsstate(
            sansio_stage_ch_sent(),
            nullptr,
            int64_t{0},
            wrapped,
            ch_msg,
            nullptr,
            int64_t{0},
            "",
            nullptr,
            "",
            ""
          );
          const auto ctx0 = make_sansiocorectx(
            cid,
            int64_t{0},
            int64_t{0},
            int64_t{0},
            sansio_limit_gcm(),
            sansio_suite_gcm(),
            nullptr,
            eph_slot,
            encode_hs_blob(bag0, hs0),
            nullptr,
            int64_t{0}
          );
          return r::ok(al_cons(ctx0, ch_rec));
        }
      }
    }
    return {};
  }
}

/// Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share.
// local
[[nodiscard]] r::Result<std::string, std::string> compute_kex_shared(std::string seed32, int64_t grp, std::string peer_share) {
  // with-arena
  const auto mats = derive_eph_materials(seed32);
  const auto x_sk = al_at_c<0>(mats);
  const auto ml_seed = al_at_c<1>(mats);
  if (grp == grp_x25519_mlkem768()) {
    return kem::x25519_mlkem768_client_decaps(ml_seed, x_sk, peer_share);
  } else {
    return c::x25519(x_sk, peer_share);
  }
}

/// Process an RFC 8446 Section 4.1.4 HelloRetryRequest in stage CH_SENT (rejects second HRR fail-closed),
/// emitting ClientHello2 with message_hash transcript replacement while keeping eph-slot live for SH2.
// local
[[nodiscard]] SansIoStep step_hrr(SansIoCoreCtx ctx, SansIoCfg cfg, SlotBag bag0, HsState hs, std::string sh_msg, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto eph_slot = bag0.s0;
  const auto ph = al_if(sansio_hrr_stage_ok_p(hs.stage), [&]() { return parse_hrr(sh_msg, cfg.kex_policy); }, [&]() { return nullptr; });
  if (al_is_null(ph)) {
    (void)(wipe_slot_bag_bang(bag0));
    return SansStepFatal{cid, "ERR_NET_PROTO"};
  } else {
    const auto seed_opt = secret_slot_aead_open(
      int64_t{3},
      eph_slot,
      eph_wrap_nonce(),
      eph_wrap_aad(),
      hs.wrapped_sec
    );
    if (al_is_null(seed_opt) || (!(al_len(seed_opt) == int64_t{32}))) {
      (void)(wipe_slot_bag_bang(bag0));
      return SansStepFatal{cid, "ERR_STATE"};
    } else {
      const auto mats = [&]() -> AlVal {
        // with-arena
        return derive_eph_materials(seed_opt);
      }();
      const auto x_sk = al_at_c<0>(mats);
      const auto ml_seed = al_at_c<1>(mats);
      const auto ch_rand = al_at_c<2>(mats);
      const auto cipher = ph.cipher;
      const auto grp = ph.group;
      const auto shares_r = [&]() -> AlVal {
        if ((grp == grp_x25519()) || (cfg.kex_policy == int64_t{2})) {
          (void)([&]() -> AlVal {
            // with-arena
            return c::x25519_base(x_sk);
          }());
          if (false) {
            return r::err("ERR_STATE");
          }
          if (false) {
            return r::ok(al_cons("", xp));
          }
          return nullptr;
        } else {
          (void)([&]() -> AlVal {
            // with-arena
            return kem::x25519_mlkem768_client_share(ml_seed, x_sk);
          }());
          if (false) {
            return r::err("ERR_STATE");
          }
          if (false) {
            return r::ok(al_cons(hs, al_sub(hs, int64_t{1184}, int64_t{1216})));
          }
          return nullptr;
        }
      }();
      (void)(shares_r);
      if (false) {
        (void)(wipe_slot_bag_bang(bag0));
        return SansStepFatal{cid, "ERR_STATE"};
      }
      if (false) {
        const auto hl = tc::tls_cipher_hash_len(cipher);
        const auto ch2_msg = build_client_hello_opts(
          ch_rand,
          al_head(sp),
          al_tail(sp),
          cfg.kex_policy,
          cfg.sni,
          cfg.alpn,
          grp,
          ph.cookie
        );
        const auto ch2_rec = sansio_build_record(int64_t{22}, int64_t{3}, ch2_msg);
        if (out_cap < al_len(ch2_rec)) {
          return SansStepRetry{ctx, "ERR_SIZE"};
        } else {
          const auto mh_msg = hs_msg(int64_t{254}, tc::tls_hash(hl, hs.transcript));
          const auto tr_hrr = al_cat(mh_msg, al_cat(sh_msg, ch2_msg));
          const auto hrr_pin = (al_shl(cipher, int64_t{16}) | grp);
          const auto hs1 = make_hsstate(
            sansio_stage_hrr_sent(),
            nullptr,
            hrr_pin,
            hs.wrapped_sec,
            tr_hrr,
            nullptr,
            int64_t{0},
            "",
            nullptr,
            "",
            ""
          );
          const auto ctx1 = make_sansiocorectx(
            cid,
            int64_t{0},
            int64_t{0},
            int64_t{0},
            cipher_to_aead_limit(cipher),
            cipher_to_suite_id(cipher),
            nullptr,
            eph_slot,
            encode_hs_blob(bag0, hs1),
            nullptr,
            int64_t{0}
          );
          return SansStepOk{ctx1, ch2_rec, SansEvNone{}};
        }
      }
      return {};
    }
  }
}

/// Process a plaintext ServerHello (or HelloRetryRequest) record (type 22) in stage CH_SENT or HRR_SENT.
// local
[[nodiscard]] SansIoStep step_server_hello(SansIoCoreCtx ctx, SansIoCfg cfg, SlotBag bag0, HsState hs, std::string rec, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto eph_slot = bag0.s0;
  const auto fail_bang = [=](std::string code) -> SansIoStep {
    (void)(wipe_slot_bag_bang(bag0));
    return SansStepFatal{cid, code};
  };
  if ((al_len(rec) < int64_t{5}) ||
    (!(al_at_c<0>(rec) == int64_t{22})) ||
    (!(al_at_c<1>(rec) == int64_t{3})) ||
    (!(al_at_c<2>(rec) == int64_t{3})) ||
    (!(al_fx_add(int64_t{5}, tc::u16_be_at(rec, int64_t{3})) == al_len(rec))) ||
    (eph_slot <= int64_t{0}) ||
    (!al_truthy(secret_slot_live_p(eph_slot))) ||
    (!(al_len(hs.wrapped_sec) == int64_t{48}))) {
    return fail_bang("ERR_NET_PROTO");
  } else {
    const auto sh_msg = al_sub(rec, int64_t{5}, al_len(rec));
    if ((al_len(sh_msg) >= int64_t{38}) &&
      al_equal(al_sub(sh_msg, int64_t{6}, int64_t{38}), hrr_magic_random())) {
      return step_hrr(ctx, cfg, bag0, hs, sh_msg, out_cap);
    } else {
      const auto psh = parse_server_hello(sh_msg, cfg.kex_policy);
      if (al_is_null(psh) ||
        ((hs.stage == sansio_stage_hrr_sent()) &&
          al_truthy([&]() -> AlVal {
            const auto hc = al_shr(hs.hs_rx_seq, int64_t{16});
            const auto hg = (hs.hs_rx_seq & int64_t{65535});
            return ((!(psh.cipher == hc)) || ((hg > int64_t{0}) && (!(psh.group == hg))));
          }()))) {
        return fail_bang("ERR_NET_PROTO");
      } else {
        const auto seed_opt = secret_slot_aead_open(
          int64_t{3},
          eph_slot,
          eph_wrap_nonce(),
          eph_wrap_aad(),
          hs.wrapped_sec
        );
        (void)(secret_slot_wipe_bang(eph_slot));
        if (al_is_null(seed_opt) || (!(al_len(seed_opt) == int64_t{32}))) {
          return SansStepFatal{cid, "ERR_STATE"};
        } else {
          (void)(compute_kex_shared(seed_opt, psh.group, psh.share));
          if (false) {
            return SansStepFatal{cid, "ERR_NET_PROTO"};
          }
          if (false) {
            const auto cipher = psh.cipher;
            const auto ctag = cipher_to_ctag(cipher);
            const auto hl = tc::tls_cipher_hash_len(cipher);
            const auto halg = cipher_to_halg(cipher);
            const auto kl = ((cipher == sansio_cs_aes128_gcm()) ? int64_t{16} : int64_t{32});
            const auto tr1 = al_cat(hs.transcript, sh_msg);
            const auto slots_and_wrap = [&]() -> AlVal {
              // with-arena
              const auto th_sh = tc::tls_hash(hl, tr1);
              const auto empty_h = tc::tls_hash(hl, "");
              const auto z = tc::zero_bytes(hl);
              const auto early = tc::hkdf_extract_h(hl, z, z);
              const auto d_early = tc::hkdf_expand_label_h(hl, early, "derived", empty_h, hl);
              const auto hs_sec = tc::hkdf_extract_h(hl, d_early, shared);
              const auto c_hs = tc::hkdf_expand_label_h(hl, hs_sec, "c hs traffic", th_sh, hl);
              const auto s_hs = tc::hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl);
              const auto d_hs = tc::hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl);
              const auto master = tc::hkdf_extract_h(hl, d_hs, z);
              const auto cf_wrap_k = tc::hkdf_expand_label_h(hl, c_hs, "alien cf wrap", "", int64_t{32});
              const auto s_master = secret_slot_from_bytes(master);
              const auto s_cfw = secret_slot_from_bytes(cf_wrap_k);
              const auto s_shs = secret_slot_from_bytes(s_hs);
              const auto s_shk = al_if((s_shs > int64_t{0}), [&]() { return secret_slot_hkdf_expand(halg, s_shs, sansio_hkdf_label(kl, "key", ""), kl); }, [&]() { return int64_t{0}; });
              const auto wchs = al_if((s_cfw > int64_t{0}), [&]() { return secret_slot_aead_seal(int64_t{3}, s_cfw, cf_wrap_nonce(), cf_wrap_aad(), c_hs); }, [&]() { return ""; });
              return al_cons(make_slotbag(ctag, s_master, s_cfw, s_shs, s_shk), wchs);
            }();
            const auto bag1 = al_head(slots_and_wrap);
            const auto wrapped_chs = al_tail(slots_and_wrap);
            if ((bag1.s0 <= int64_t{0}) ||
              (bag1.s1 <= int64_t{0}) ||
              (bag1.s2 <= int64_t{0}) ||
              (bag1.s3 <= int64_t{0}) ||
              (!(al_len(wrapped_chs) == al_fx_add(hl, int64_t{16})))) {
              (void)(wipe_slot_bag_bang(bag1));
              return SansStepFatal{cid, "ERR_STATE"};
            } else {
              const auto hs1 = make_hsstate(
                sansio_stage_sh_done(),
                (psh.group == grp_x25519_mlkem768()),
                int64_t{0},
                wrapped_chs,
                tr1,
                nullptr,
                int64_t{0},
                "",
                nullptr,
                "",
                ""
              );
              const auto ctx1 = make_sansiocorectx(
                cid,
                int64_t{0},
                int64_t{0},
                int64_t{0},
                cipher_to_aead_limit(cipher),
                cipher_to_suite_id(cipher),
                nullptr,
                bag1.s3,
                encode_hs_blob(bag1, hs1),
                nullptr,
                int64_t{0}
              );
              return SansStepOk{ctx1, "", SansEvNone{}};
            }
          }
          return {};
        }
      }
    }
  }
}

/// Verify server Finished verify_data in constant time directly inside SecretSlots.
// local
[[nodiscard]] bool verify_server_finished_slot(int64_t cipher, int64_t s_shs, std::string th_cv, std::string verify_data) {
  const auto hl = tc::tls_cipher_hash_len(cipher);
  const auto halg = cipher_to_halg(cipher);
  if ((!(al_len(verify_data) == hl)) ||
    (s_shs <= int64_t{0}) ||
    (!al_truthy(secret_slot_live_p(s_shs)))) {
    return false;
  } else {
    const auto fk_sl = secret_slot_hkdf_expand(halg, s_shs, sansio_hkdf_label(hl, "finished", ""), hl);
    const auto mac_sl = al_if((fk_sl > int64_t{0}), [&]() { return secret_slot_hmac_into(halg, fk_sl, th_cv); }, [&]() { return int64_t{0}; });
    const auto got_sl = al_if((mac_sl > int64_t{0}), [&]() { return secret_slot_from_bytes(verify_data); }, [&]() { return int64_t{0}; });
    const auto ok = al_if((got_sl > int64_t{0}), [&]() { return secret_slot_ct_eq(mac_sl, got_sl); }, [&]() { return nullptr; });
    [[maybe_unused]] const auto _w = pqc::tls_slot_wipe_all_bang(fk_sl, mac_sl, got_sl, int64_t{0});
    return al_truthy(ok);
  }
}

/// Build encrypted Client flight record (optional mTLS Certificate + CertificateVerify, plus Client Finished).
// local
[[nodiscard]] std::optional<std::string> build_client_flight_rec(int64_t cipher, std::string c_hs, std::string tr_sf, std::string cr_ctx, std::optional<SansIoClientCred> cred) {
  if ((!al_is_null(cred)) &&
    ((al_len(cred.cert_der) <= int64_t{0}) || (!(al_len(cred.ed25519_seed) == int64_t{32})))) {
    return std::nullopt;
  } else {
    const auto hl = tc::tls_cipher_hash_len(cipher);
    const auto mtls_p = (al_len(cr_ctx) > int64_t{0});
    const auto raw_ctx = al_if(al_truthy(mtls_p), [&]() { return al_sub(cr_ctx, int64_t{1}, al_len(cr_ctx)); }, [&]() { return ""; });
    const auto cc_msg = [&]() -> AlVal {
      if (!al_truthy(mtls_p)) {
        return "";
      } else {
        const auto entries = [&]() -> AlVal {
          if (al_is_null(cred)) {
            return "";
          } else {
            const auto d = cred.cert_der;
            const Strbuf sb = strbuf_new(al_fx_add(int64_t{5}, al_len(d))); // !unique
            const Strbuf sb_2 = push_u24_be(sb, al_len(d)); // !unique
            const Strbuf sb_3 = strbuf_push_str_bang(sb_2, d); // !unique
            const Strbuf sb_4 = push_u16_be(sb_3, int64_t{0}); // !unique
            return strbuf_to_str(sb_4);
          }
        }();
        const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_fx_add(al_len(raw_ctx), al_len(entries)))); // !unique
        const Strbuf sb_2 = strbuf_push_byte_bang(sb, al_len(raw_ctx)); // !unique
        const Strbuf sb_3 = strbuf_push_str_bang(sb_2, raw_ctx); // !unique
        const Strbuf sb_4 = push_u24_be(sb_3, al_len(entries)); // !unique
        const Strbuf sb_5 = strbuf_push_str_bang(sb_4, entries); // !unique
        return hs_msg(int64_t{11}, strbuf_to_str(sb_5));
      }
    }();
    const auto tr_cc = al_cat(tr_sf, cc_msg);
    const auto ccv_msg = [&]() -> AlVal {
      if ((!al_truthy(mtls_p)) || al_is_null(cred)) {
        return "";
      } else {
        const auto cv_in = al_cat("                                                                ", "TLS 1.3, client CertificateVerify", al_bytes_byte(int64_t{0}), tc::tls_hash(hl, tr_cc));
        (void)(c::ed25519_sign(cred.ed25519_seed, cv_in));
        if (false) {
          return "ERR";
        }
        if (false) {
          const Strbuf sb = strbuf_new(al_fx_add(int64_t{4}, al_len(sig))); // !unique
          const Strbuf sb_2 = push_u16_be(sb, int64_t{2055}); // !unique
          const Strbuf sb_3 = push_u16_be(sb_2, al_len(sig)); // !unique
          const Strbuf sb_4 = strbuf_push_str_bang(sb_3, sig); // !unique
          return hs_msg(int64_t{15}, strbuf_to_str(sb_4));
        }
        return nullptr;
      }
    }();
    if (al_equal(ccv_msg, "ERR")) {
      return std::nullopt;
    } else {
      const auto tr_fin = al_cat(tr_cc, ccv_msg);
      const auto fk = tc::hkdf_expand_label_h(hl, c_hs, "finished", "", hl);
      const auto vd = tc::tls_hmac(hl, fk, tc::tls_hash(hl, tr_fin));
      const auto flight = al_cat(cc_msg, al_cat(ccv_msg, hs_msg(int64_t{20}, vd)));
      const auto inner = al_cat(flight, al_bytes_byte(int64_t{22}));
      const auto ckey_sl = pqc::tls_slot_from_key(tc::tls_traffic_key(cipher, c_hs));
      const auto civ = tc::tls_traffic_iv(cipher, c_hs);
      const auto hdr = sansio_build_record(int64_t{23}, int64_t{3}, tc::zero_bytes(int64_t{0}));
      const auto aad = al_cat(al_sub(hdr, int64_t{0}, int64_t{3}), tc::bytes_u16_be(al_fx_add(al_len(inner), int64_t{16})));
      if ((ckey_sl <= int64_t{0}) ||
        (!(al_len(civ) == int64_t{12})) ||
        (al_len(flight) > max_plaintext())) {
        if (ckey_sl > int64_t{0}) {
          (void)(secret_slot_wipe_bang(ckey_sl));
        }
        return std::nullopt;
      } else {
        const auto ct = pqc::tls_slot_seal(cipher, ckey_sl, sansio_tls_nonce(civ, int64_t{0}), aad, inner);
        [[maybe_unused]] const auto _w = secret_slot_wipe_bang(ckey_sl);
        if (!(al_len(ct) == al_fx_add(al_len(inner), int64_t{16}))) {
          return std::nullopt;
        } else {
          return al_cat(aad, ct);
        }
      }
    }
  }
}

/// Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client flight.
// local
[[nodiscard]] SansIoStep finish_handshake(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, SlotBag bag0, HsState hs, std::string fin_msg, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto s_master = bag0.s0;
  const auto s_cfw = bag0.s1;
  const auto s_shs = bag0.s2;
  const auto ctag = bag0.ctag;
  const auto cipher = ctag_to_cipher(ctag);
  const auto hl = tc::tls_cipher_hash_len(cipher);
  const auto halg = cipher_to_halg(cipher);
  const auto fail_bang = [=](std::string code) -> SansIoStep {
    (void)(wipe_slot_bag_bang(bag0));
    return SansStepFatal{cid, code};
  };
  if ((!(al_len(fin_msg) == al_fx_add(int64_t{4}, hl))) ||
    (!(al_at_c<0>(fin_msg) == int64_t{20})) ||
    (!(tc::u24_be_at(fin_msg, int64_t{1}) == hl))) {
    return fail_bang("ERR_NET_PROTO");
  } else {
    const auto th_cv = tc::tls_hash(hl, hs.transcript);
    const auto vd = al_sub(fin_msg, int64_t{4}, al_fx_add(int64_t{4}, hl));
    if (!(verify_server_finished_slot(cipher, s_shs, th_cv, vd))) {
      return fail_bang("ERR_TLS_BAD_RECORD_MAC");
    } else {
      (void)(evaluate_peer_info(cfg, hs, cipher, tq, lo_ms, hi_ms));
      if (false) {
        return fail_bang(e);
      }
      if (false) {
        const auto cr_ctx = hs.cr_ctx;
        const auto extra = al_if((al_len(cr_ctx) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_fx_add(int64_t{16}, al_fx_add(al_len(cr_ctx), al_if(al_is_null(cred), [&]() { return int64_t{0}; }, [&]() { return al_fx_add(int64_t{76}, al_len(cred.cert_der)); }))); });
        const auto need_out = al_fx_add(al_fx_add(int64_t{26}, hl), extra);
        if (out_cap < need_out) {
          return SansStepRetry{ctx, "ERR_SIZE"};
        } else {
          const auto tr_sf = al_cat(hs.transcript, fin_msg);
          const auto th_sf = tc::tls_hash(hl, tr_sf);
          const auto chs_opt = secret_slot_aead_open(int64_t{3}, s_cfw, cf_wrap_nonce(), cf_wrap_aad(), hs.wrapped_sec);
          const auto cfin_rec = [&]() -> AlVal {
            if ((!al_is_null(chs_opt)) && (al_len(chs_opt) == hl)) {
              // with-arena
              return build_client_flight_rec(cipher, chs_opt, tr_sf, cr_ctx, cred);
            } else {
              return nullptr;
            }
          }();
          if (al_is_null(cfin_rec)) {
            return fail_bang("ERR_STATE");
          } else {
            const auto c_ap_sec = secret_slot_hkdf_expand(
              halg,
              s_master,
              sansio_hkdf_label(hl, "c ap traffic", th_sf),
              hl
            );
            const auto s_ap_sec = [&]() -> AlVal {
              if (c_ap_sec > int64_t{0}) {
                return secret_slot_hkdf_expand(
                  halg,
                  s_master,
                  sansio_hkdf_label(hl, "s ap traffic", th_sf),
                  hl
                );
              } else {
                return int64_t{0};
              }
            }();
            const auto pair_sl = al_if(((c_ap_sec > int64_t{0}) && (s_ap_sec > int64_t{0})), [&]() { return secret_slot_concat(c_ap_sec, s_ap_sec); }, [&]() { return int64_t{0}; });
            [[maybe_unused]] const auto _wt = pqc::tls_slot_wipe_all_bang(c_ap_sec, s_ap_sec, int64_t{0}, int64_t{0});
            (void)(wipe_slot_bag_bang(bag0));
            if (pair_sl <= int64_t{0}) {
              return SansStepFatal{cid, "ERR_STATE"};
            } else {
              const auto ctx_rdy = make_sansiocorectx(
                cid,
                int64_t{1},
                int64_t{0},
                int64_t{0},
                cipher_to_aead_limit(cipher),
                cipher_to_suite_id(cipher),
                nullptr,
                pair_sl,
                "",
                nullptr,
                int64_t{0}
              );
              return SansStepDone{ctx_rdy, cfin_rec, pinfo};
            }
          }
        }
      }
      return {};
    }
  }
}

/// Push fragment s onto reversed piece stack (newest first), keeping O(log N) pieces and O(N log N) copies.
// local
[[nodiscard]] std::vector<std::string> frag_piece_push(std::vector<std::string> pieces, std::string s) {
  if ((!al_list_empty(pieces)) && (al_len(al_head(pieces)) < al_fx_mul(int64_t{2}, al_len(s)))) {
    return frag_piece_push(al_tail(pieces), al_cat(al_head(pieces), s));
  } else {
    return al_cons(s, pieces);
  }
}

/// Sum byte lengths across piece stack (O(log N) <= 14 pieces) to validate hs-frag-len integrity.
// local
[[nodiscard]] int64_t frag_pieces_sum(std::vector<std::string> ps, int64_t acc) {
  if (al_list_empty(ps)) {
    return acc;
  } else {
    return frag_pieces_sum(al_tail(ps), al_fx_add(acc, al_len(al_head(ps))));
  }
}

/// Collect the first need (<= 4) bytes from oldest-first piece list into sb without flattening large fragments.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string frag_head4(std::vector<std::string> ps, int64_t need, Strbuf sb) {
  if ((need <= int64_t{0}) || al_list_empty(ps)) {
    return strbuf_to_str(sb);
  } else {
    const auto p = al_head(ps);
    const auto pl = al_len(p);
    const auto k = al_if((pl < need), [&]() { return pl; }, [&]() { return need; });
    return frag_head4(
      al_tail(ps),
      al_fx_sub(need, k),
      strbuf_push_str_bang(
        sb,
        al_if((k == pl), [&]() { return p; }, [&]() { return al_sub(p, int64_t{0}, k); })
      )
    );
  }
}

/// Read 4 + u24_be(frag[1..4]) from reversed piece stack (requires frag-len >= 4) without joining the full buffer.
// local
[[nodiscard]] int64_t frag_peek_mlen(std::vector<std::string> pieces) {
  const auto rev = al_reverse(pieces);
  const auto h = al_if((al_len(al_head(rev)) >= int64_t{4}), [&]() { return al_head(rev); }, [&]() { return frag_head4(rev, int64_t{4}, strbuf_new(int64_t{4})); });
  return al_fx_add(int64_t{4}, tc::u24_be_at(h, int64_t{1}));
}

/// Flatten reversed piece stack into one contiguous string (O(1) for 0/1 pieces, single bytes-concat otherwise).
// local
[[nodiscard]] std::string frag_join(std::vector<std::string> pieces) {
  if (al_list_empty(pieces)) {
    return "";
  } else if (al_list_empty(al_tail(pieces))) {
    return al_head(pieces);
  } else {
    return al_bytes_concat(al_reverse(pieces));
  }
}

/// True iff stage is one of the post-ServerHello encrypted handshake stages.
// local
[[nodiscard]] bool enc_hs_stage_p(int64_t st) {
  return ((st == sansio_stage_sh_done()) ||
    (st == sansio_stage_ee_done()) ||
    (st == sansio_stage_cert_done()) ||
    (st == sansio_stage_cv_done()) ||
    (st == sansio_stage_cr_done()));
}

/// Advance past one u32-be length-prefixed field in s[off..lim), returning next offset or -1 on error.
// local
[[nodiscard]] int64_t skip_lv32(std::string s, int64_t off, int64_t lim) {
  if ((off < int64_t{0}) || (al_fx_add(off, int64_t{4}) > lim)) {
    return int64_t{-1};
  } else {
    const auto l = u32_be_at(s, off);
    const auto nxt = al_fx_add(al_fx_add(off, int64_t{4}), l);
    if ((l < int64_t{0}) || (nxt > lim)) {
      return int64_t{-1};
    } else {
      return nxt;
    }
  }
}

/// Zero-alloc structural validation of an encoded DER certificate list inside s[off..lim).
// local
[[nodiscard]] bool der_list_valid_loop(std::string s, int64_t off, int64_t lim, int64_t rem) {
  if (rem <= int64_t{0}) {
    return (off == lim);
  } else {
    const auto nxt = skip_lv32(s, off, lim);
    if (nxt < int64_t{0}) {
      return false;
    } else {
      return der_list_valid_loop(s, nxt, lim, al_fx_sub(rem, int64_t{1}));
    }
  }
}

/// True iff ctx's structured hs-frag-pieces/hs-frag-len invariants hold (checked before CCS and HS fast paths).
// local
[[nodiscard]] bool ctx_frags_valid_p(SansIoCoreCtx ctx) {
  const auto ps = ctx.hs_frag_pieces;
  const auto fl = ctx.hs_frag_len;
  return ((fl >= int64_t{0}) && (fl <= max_hs_frag()) && (frag_pieces_sum(ps, int64_t{0}) == fl));
}

/// O(1) zero-alloc probe: validate full HsState framing (p1..p7 + DER list + exact end) in an encrypted HS stage
/// with empty embedded frag-buf; return blob rx-seq, or -1 if malformed/non-fast.
// local
[[nodiscard]] int64_t enc_hs_fast_seq(std::string s) {
  const auto n = al_len(s);
  if ((n < int64_t{44}) || (!enc_hs_stage_p(al_at_c<34>(s)))) {
    return int64_t{-1};
  } else {
    const auto o1 = skip_lv32(s, int64_t{40}, n);
    const auto o2 = al_if((o1 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return skip_lv32(s, o1, n); });
    const auto o3 = al_if(((o2 >= int64_t{0}) && (al_fx_add(o2, int64_t{4}) <= n) && (u32_be_at(s, o2) == int64_t{0})), [&]() { return al_fx_add(o2, int64_t{4}); }, [&]() { return int64_t{-1}; });
    const auto o4 = al_if((o3 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return skip_lv32(s, o3, n); });
    const auto o5 = al_if((o4 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return skip_lv32(s, o4, n); });
    const auto o6 = al_if((o5 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return skip_lv32(s, o5, n); });
    const auto o7 = al_if((o6 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return skip_lv32(s, o6, n); });
    const auto d5s = al_fx_add(o4, int64_t{4});
    if ((o7 == n) &&
      (al_fx_sub(o5, d5s) >= int64_t{2}) &&
      der_list_valid_loop(s, al_fx_add(d5s, int64_t{2}), o5, tc::u16_be_at(s, d5s))) {
      return u32_be_at(s, int64_t{36});
    } else {
      return int64_t{-1};
    }
  }
}

/// Decode (bag . hs) from ctx, merging live structured hs-frag-pieces/rx-seq or honoring an embedded frag-buf.
// local
[[nodiscard]] std::optional<std::pair<SlotBag, HsState>> decode_ctx_hs(SansIoCoreCtx ctx) {
  const auto cur = decode_hs_blob(ctx.hs_state);
  if (al_is_null(cur)) {
    return std::nullopt;
  } else {
    const auto bag = al_head(cur);
    const auto hs = al_tail(cur);
    const auto st = hs.stage;
    const auto cseq = ctx.rx_seq;
    const auto bseq = hs.hs_rx_seq;
    const auto cps = ctx.hs_frag_pieces;
    const auto cfl = ctx.hs_frag_len;
    const auto has_live = ((!al_is_null(cps)) || (!(cfl == int64_t{0})));
    if ((cseq < int64_t{0}) || (cfl < int64_t{0}) || (cfl > max_hs_frag())) {
      return std::nullopt;
    } else if (!enc_hs_stage_p(st)) {
      if (al_truthy(has_live)) {
        return std::nullopt;
      } else {
        return al_narrow<std::optional<std::pair<SlotBag, HsState>>>(cur);
      }
    } else if ((al_truthy(has_live) || (cseq > int64_t{0})) && (cseq < bseq)) {
      return std::nullopt;
    } else if (al_truthy(has_live) &&
      ((hs.frag_len > int64_t{0}) || (!(frag_pieces_sum(cps, int64_t{0}) == cfl)))) {
      return std::nullopt;
    } else {
      return al_cons(bag, make_hsstate(
        st,
        hs.kex_hybrid,
        al_if((cseq > bseq), [&]() { return cseq; }, [&]() { return bseq; }),
        hs.wrapped_sec,
        hs.transcript,
        al_if(al_truthy(has_live), [&]() { return cps; }, [&]() { return hs.frag_pieces; }),
        al_if(al_truthy(has_live), [&]() { return cfl; }, [&]() { return hs.frag_len; }),
        hs.alpn,
        hs.cert_ders,
        hs.cv_pubkey,
        hs.cr_ctx
      ));
    }
  }
}

/// Return ctx updated with serialized (bag, hs) metadata (empty embedded frag-buf) + structured hs-frag-pieces.
// local
[[nodiscard]] SansIoCoreCtx ctx_with_hs(SansIoCoreCtx ctx, SlotBag bag, HsState hs) {
  return make_sansiocorectx(
    ctx.ctx_id,
    int64_t{0},
    int64_t{0},
    hs.hs_rx_seq,
    ctx.aead_limit,
    ctx.suite_id,
    nullptr,
    ctx.slot_handle,
    encode_hs_blob(bag, hs),
    hs.frag_pieces,
    hs.frag_len
  );
}

/// Advance only rx-seq + structured hs-frag-pieces/hs-frag-len on partial HS records, reusing hs-state by pointer.
// local
[[nodiscard]] SansIoCoreCtx ctx_with_frags(SansIoCoreCtx ctx, int64_t rx_seq, std::vector<std::string> ps, int64_t fl) {
  return make_sansiocorectx(
    ctx.ctx_id,
    int64_t{0},
    int64_t{0},
    rx_seq,
    ctx.aead_limit,
    ctx.suite_id,
    nullptr,
    ctx.slot_handle,
    ctx.hs_state,
    ps,
    fl
  );
}

/// Wipe all live SecretSlots on ctx and return a terminal SansStepFatal with zero hot-path closure allocation.
// local
[[nodiscard]] SansIoStep fail_step(SansIoCoreCtx ctx, std::string code) {
  (void)(sansio_wipe_ctx_slots_bang(ctx));
  return SansStepFatal{ctx.ctx_id, code};
}

/// Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order (incl. optional CR).
// local
[[nodiscard]] r::Result<std::pair<HsState, r::Option<SansIoStep>>, std::string> apply_enc_hs_msg(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, SlotBag bag0, HsState hs, std::string msg, std::vector<std::string> rest_ps, int64_t rest_len, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  const auto stage = hs.stage;
  const auto typ = al_at_c<0>(msg);
  const auto tr0 = hs.transcript;
  const auto tr1 = al_cat(tr0, msg);
  if (al_len(tr1) > max_transcript()) {
    return r::err("ERR_SIZE");
  } else if ((stage == sansio_stage_sh_done()) && (typ == int64_t{8})) {
    const auto alpn = parse_encrypted_exts(msg, cfg.alpn);
    if (al_is_null(alpn)) {
      return r::err("ERR_NET_PROTO");
    } else {
      return r::ok(
        al_cons(make_hsstate(
          sansio_stage_ee_done(),
          hs.kex_hybrid,
          hs.hs_rx_seq,
          hs.wrapped_sec,
          tr1,
          rest_ps,
          rest_len,
          alpn,
          nullptr,
          "",
          ""
        ), r::none())
      );
    }
  } else if ((stage == sansio_stage_ee_done()) && (typ == int64_t{13})) {
    const auto cr = parse_cert_req(msg);
    if (al_is_null(cr) || ((!al_is_null(cred)) && (!al_truthy(al_tail(cr))))) {
      return r::err("ERR_NET_PROTO");
    } else {
      return r::ok(
        al_cons(make_hsstate(
          sansio_stage_cr_done(),
          hs.kex_hybrid,
          hs.hs_rx_seq,
          hs.wrapped_sec,
          tr1,
          rest_ps,
          rest_len,
          hs.alpn,
          nullptr,
          "",
          al_cat("1", al_head(cr))
        ), r::none())
      );
    }
  } else if (((stage == sansio_stage_ee_done()) || (stage == sansio_stage_cr_done())) &&
    (typ == int64_t{11})) {
    const auto ders = parse_cert_msg(msg);
    if (al_list_empty(ders)) {
      return r::err("ERR_NET_PROTO");
    } else {
      return r::ok(
        al_cons(make_hsstate(
          sansio_stage_cert_done(),
          hs.kex_hybrid,
          hs.hs_rx_seq,
          hs.wrapped_sec,
          tr1,
          rest_ps,
          rest_len,
          hs.alpn,
          ders,
          "",
          hs.cr_ctx
        ), r::none())
      );
    }
  } else if ((stage == sansio_stage_cert_done()) && (typ == int64_t{15})) {
    const auto cv = parse_cert_verify_msg(msg);
    const auto ders = hs.cert_ders;
    const auto hl = tc::tls_cipher_hash_len(ctag_to_cipher(bag0.ctag));
    if (al_is_null(cv) || al_is_null(ders)) {
      return r::err("ERR_NET_PROTO");
    } else {
      (void)(x509::x509_parse_der(al_head(ders)));
      if (false) {
        return r::err("ERR_NET_PROTO");
      }
      if (false) {
        const auto pub = xext::x509cert_spki(leaf);
        const auto th_cert = tc::tls_hash(hl, tr0);
        if (!(verify_server_cv(al_head(cv), al_tail(cv), pub, th_cert))) {
          return r::err("ERR_NET_PROTO");
        } else {
          return r::ok(
            al_cons(make_hsstate(
              sansio_stage_cv_done(),
              hs.kex_hybrid,
              hs.hs_rx_seq,
              hs.wrapped_sec,
              tr1,
              rest_ps,
              rest_len,
              hs.alpn,
              ders,
              spki_canonical_bytes(pub),
              hs.cr_ctx
            ), r::none())
          );
        }
      }
      return {};
    }
  } else if ((stage == sansio_stage_cv_done()) && (typ == int64_t{20})) {
    if (rest_len > int64_t{0}) {
      return r::err("ERR_NET_PROTO");
    } else {
      return r::ok(al_cons(hs, r::some(finish_handshake(ctx, cfg, cred, bag0, hs, msg, tq, lo_ms, hi_ms, out_cap))));
    }
  } else {
    return r::err("ERR_NET_PROTO");
  }
}

/// Drain all complete 4-byte-framed handshake messages buffered in hs.frag-pieces, joining only once ready.
// local
[[nodiscard]] r::Result<std::pair<HsState, r::Option<SansIoStep>>, std::string> drain_enc_hs_msgs(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, SlotBag bag0, HsState hs, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  const auto fl = hs.frag_len;
  if (fl < int64_t{4}) {
    return r::ok(al_cons(hs, r::none()));
  } else {
    const auto mlen = frag_peek_mlen(hs.frag_pieces);
    if (mlen > max_hs_frag()) {
      return r::err("ERR_SIZE");
    } else if (fl < mlen) {
      return r::ok(al_cons(hs, r::none()));
    } else {
      const auto fb = frag_join(hs.frag_pieces);
      const auto msg = al_sub(fb, int64_t{0}, mlen);
      const auto rem = al_fx_sub(fl, mlen);
      const auto rest_ps = al_if((rem == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_list(al_sub(fb, mlen, fl)); });
      (void)(apply_enc_hs_msg(ctx, cfg, cred, bag0, hs, msg, rest_ps, rem, tq, lo_ms, hi_ms, out_cap));
      if (false) {
        return r::err(e);
      }
      if (false) {
        (void)(al_tail(pr));
        if (false) {
          return r::ok(pr);
        }
        if (false) {
          return drain_enc_hs_msgs(ctx, cfg, cred, bag0, al_head(pr), tq, lo_ms, hi_ms, out_cap);
        }
        return {};
      }
      return {};
    }
  }
}

/// Decrypt and validate one encrypted server handshake record (type 23), returning its non-empty HS fragment.
// local
[[nodiscard]] r::Result<std::string, std::string> decrypt_hs_frag(SlotBag bag0, int64_t seq, int64_t fl, std::string rec) {
  const auto cipher = ctag_to_cipher(bag0.ctag);
  const auto halg = cipher_to_halg(cipher);
  const auto s_shs = bag0.s2;
  const auto s_shk = bag0.s3;
  if ((al_len(rec) < int64_t{22}) ||
    (!(al_at_c<0>(rec) == int64_t{23})) ||
    (!(al_at_c<1>(rec) == int64_t{3})) ||
    (!(al_at_c<2>(rec) == int64_t{3})) ||
    (!(al_fx_add(int64_t{5}, tc::u16_be_at(rec, int64_t{3})) == al_len(rec))) ||
    (tc::u16_be_at(rec, int64_t{3}) > max_ciphertext()) ||
    (cipher <= int64_t{0}) ||
    (s_shs <= int64_t{0}) ||
    (s_shk <= int64_t{0}) ||
    (!al_truthy(secret_slot_live_p(s_shs))) ||
    (!al_truthy(secret_slot_live_p(s_shk)))) {
    return r::err("ERR_NET_PROTO");
  } else if (seq >= int64_t{64}) {
    return r::err("ERR_LIMIT");
  } else {
    const auto hdr = al_sub(rec, int64_t{0}, int64_t{5});
    const auto ct = al_sub(rec, int64_t{5}, al_len(rec));
    const auto iv = secret_slot_hkdf_iv12(halg, s_shs, sansio_hkdf_label(int64_t{12}, "iv", ""));
    const auto inner = al_if((al_len(iv) == int64_t{12}), [&]() { return pqc::tls_slot_open(cipher, s_shk, sansio_tls_nonce(iv, seq), hdr, ct); }, [&]() { return nullptr; });
    if (al_is_null(inner)) {
      return r::err("ERR_TLS_BAD_RECORD_MAC");
    } else {
      const auto sp = strip_inner(inner);
      if (al_is_null(sp) || (!(al_head(sp) == int64_t{22}))) {
        return r::err("ERR_NET_PROTO");
      } else if ((al_len(al_tail(sp)) == int64_t{0}) || (al_len(al_tail(sp)) > max_plaintext())) {
        return r::err("ERR_NET_PROTO");
      } else if (al_fx_add(fl, al_len(al_tail(sp))) > max_hs_frag()) {
        return r::err("ERR_SIZE");
      } else {
        return r::ok(al_tail(sp));
      }
    }
  }
}

/// Decrypt one encrypted server handshake record (type 23) and push its inner HS fragment onto the piece stack.
// local
[[nodiscard]] r::Result<std::pair<HsState, r::Option<SansIoStep>>, std::string> step_enc_hs_record(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, SlotBag bag0, HsState hs, std::string rec, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  const auto seq = hs.hs_rx_seq;
  const auto fl = hs.frag_len;
  (void)(decrypt_hs_frag(bag0, seq, fl, rec));
  if (false) {
    return r::err(e);
  }
  if (false) {
    return drain_enc_hs_msgs(
      ctx,
      cfg,
      cred,
      bag0,
      make_hsstate(
        hs.stage,
        hs.kex_hybrid,
        al_fx_add(seq, int64_t{1}),
        hs.wrapped_sec,
        hs.transcript,
        frag_piece_push(hs.frag_pieces, frag),
        al_fx_add(fl, al_len(frag)),
        hs.alpn,
        hs.cert_ders,
        hs.cv_pubkey,
        hs.cr_ctx
      ),
      tq,
      lo_ms,
      hi_ms,
      out_cap
    );
  }
  return {};
}

/// Zero-reencode fast path for encrypted HS records when dec is nil and hs-state has empty embedded frag-buf:
/// partial fragments update only ctx.(rx-seq, hs-frag-pieces, hs-frag-len) in O(log N); decodes hs-state only once ready.
// local
[[nodiscard]] r::Result<std::pair<SansIoCoreCtx, r::Option<std::pair<HsState, r::Option<SansIoStep>>>>, std::string> step_enc_hs_fast(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, SlotBag bag0, int64_t cseq, std::vector<std::string> ps0, int64_t fl0, std::string rec, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  if (!ctx_frags_valid_p(ctx)) {
    return r::err("ERR_STATE");
  } else {
    (void)(decrypt_hs_frag(bag0, cseq, fl0, rec));
    if (false) {
      return r::err(e);
    }
    if (false) {
      const auto ps1 = frag_piece_push(ps0, frag);
      const auto fl1 = al_fx_add(fl0, al_len(frag));
      const auto nseq = al_fx_add(cseq, int64_t{1});
      if (fl1 < int64_t{4}) {
        return r::ok(al_cons(ctx_with_frags(ctx, nseq, ps1, fl1), r::none()));
      } else {
        const auto mlen = frag_peek_mlen(ps1);
        if (mlen > max_hs_frag()) {
          return r::err("ERR_SIZE");
        } else if (fl1 < mlen) {
          return r::ok(al_cons(ctx_with_frags(ctx, nseq, ps1, fl1), r::none()));
        } else {
          const auto blob = ctx.hs_state;
          const auto hs0 = decode_hs_state(al_sub(blob, int64_t{34}, al_len(blob)));
          if (al_is_null(hs0)) {
            return r::err("ERR_STATE");
          } else {
            (void)(drain_enc_hs_msgs(
              ctx,
              cfg,
              cred,
              bag0,
              make_hsstate(
                hs0.stage,
                hs0.kex_hybrid,
                nseq,
                hs0.wrapped_sec,
                hs0.transcript,
                ps1,
                fl1,
                hs0.alpn,
                hs0.cert_ders,
                hs0.cv_pubkey,
                hs0.cr_ctx
              ),
              tq,
              lo_ms,
              hi_ms,
              out_cap
            ));
            if (false) {
              return r::err(e);
            }
            if (false) {
              return r::ok(al_cons(ctx, r::some(pr)));
            }
            return {};
          }
        }
      }
    }
    return {};
  }
}

/// True iff rec is the 6-byte RFC 8446 Section D.4 middlebox ChangeCipherSpec dummy record.
// local
[[nodiscard]] bool ccs_record_p(std::string rec) {
  return ((al_len(rec) == int64_t{6}) &&
    (al_at_c<0>(rec) == int64_t{20}) &&
    (al_at_c<1>(rec) == int64_t{3}) &&
    (al_at_c<2>(rec) == int64_t{3}) &&
    (al_at_c<3>(rec) == int64_t{0}) &&
    (al_at_c<4>(rec) == int64_t{1}) &&
    (al_at_c<5>(rec) == int64_t{1}));
}

/// Finalize a terminal SansIoStep returned by drain-enc-hs-msgs, rejecting trailing bytes on Done/Ok fail-closed.
// local
[[nodiscard]] SansIoStep finish_enc_step(SansIoStep step, SansIoCoreCtx ctx, std::optional<std::pair<SlotBag, HsState>> dec, SlotBag bag0, std::optional<HsState> hs0, [[maybe_unused]] int64_t cid, int64_t end, int64_t n, std::string out_acc) {
  const auto xar_m = step;
  if (const auto* xar_v = std::get_if<SansStepDone>(&xar_m)) {
    const auto ctx_rdy = xar_v->ctx;
    const auto cfin = xar_v->out_bytes;
    const auto pinfo = xar_v->peer;
    if ((end == n) && (al_len(out_acc) == int64_t{0})) {
      return SansStepDone{ctx_rdy, cfin, pinfo};
    } else {
      return fail_step(ctx_rdy, "ERR_NET_PROTO");
    }
  }
  if (const auto* xar_v = std::get_if<SansStepRetry>(&xar_m)) {
    const auto code = xar_v->code;
    return SansStepRetry{al_if((al_is_null(dec) || al_is_null(hs0)), [&]() { return ctx; }, [&]() { return ctx_with_hs(ctx, bag0, (*hs0)); }), code};
  }
  if (const auto* xar_v = std::get_if<SansStepFatal>(&xar_m)) {
    const auto code = xar_v->code;
    return fail_step(ctx, code);
  }
  if (const auto* xar_v = std::get_if<SansStepOk>(&xar_m)) {
    const auto ctx1 = xar_v->ctx;
    const auto out1 = xar_v->out_bytes;
    if (end == n) {
      return SansStepOk{ctx1, out1, SansEvNone{}};
    } else {
      return fail_step(ctx1, "ERR_NET_PROTO");
    }
  }
  return {};
}

/// Loop over one or more concatenated 5-byte-framed handshake records, retaining structured fragments across
/// both batched records and single-record provider calls with zero per-record closure or hs-state re-encoding.
// local
[[nodiscard]] SansIoStep on_hs_records_loop(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, std::string buf, int64_t off, std::string out_acc, std::optional<std::pair<SlotBag, HsState>> dec, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  const auto n = al_len(buf);
  const auto cid = ctx.ctx_id;
  if (off == n) {
    return SansStepOk{al_if(al_is_null(dec), [&]() { return ctx; }, [&]() { return ctx_with_hs(ctx, al_head(dec), al_tail(dec)); }), out_acc, SansEvNone{}};
  } else if (al_fx_add(off, int64_t{5}) > n) {
    return fail_step(ctx, "ERR_NET_PROTO");
  } else {
    const auto plen = tc::u16_be_at(buf, al_fx_add(off, int64_t{3}));
    const auto end = al_fx_add(al_fx_add(off, int64_t{5}), plen);
    if ((plen > max_ciphertext()) || (end > n)) {
      return fail_step(ctx, "ERR_NET_PROTO");
    } else if (al_truthy(ctx.wiped) || (ctx.epoch > int64_t{0}) || (ctx.slot_handle <= int64_t{0})) {
      return fail_step(ctx, "ERR_STATE");
    } else {
      const auto rec = al_sub(buf, off, end);
      if ((al_len(out_acc) > int64_t{0}) && (!ccs_record_p(rec))) {
        return fail_step(ctx, "ERR_NET_PROTO");
      } else if (ccs_record_p(rec)) {
        if (al_is_null(dec) && (!ctx_frags_valid_p(ctx))) {
          return fail_step(ctx, "ERR_STATE");
        } else {
          return on_hs_records_loop(ctx, cfg, cred, buf, end, out_acc, dec, tq, lo_ms, hi_ms, out_cap);
        }
      } else {
        const auto hs_blob = ctx.hs_state;
        const auto bag_f = al_if(al_is_null(dec), [&]() { return decode_slot_bag(hs_blob, int64_t{72}); }, [&]() { return nullptr; });
        const auto bseq = al_if(al_is_null(bag_f), [&]() { return int64_t{-1}; }, [&]() { return enc_hs_fast_seq(hs_blob); });
        const auto cseq = ctx.rx_seq;
        if (al_is_null(dec) && (!al_is_null(bag_f)) && (bseq >= int64_t{0}) && (cseq >= bseq)) {
          (void)(step_enc_hs_fast(
            ctx,
            cfg,
            cred,
            bag_f,
            cseq,
            ctx.hs_frag_pieces,
            ctx.hs_frag_len,
            rec,
            tq,
            lo_ms,
            hi_ms,
            out_cap
          ));
          if (false) {
            (void)(wipe_slot_bag_bang(bag_f));
            return fail_step(ctx, e);
          }
          if (false) {
            (void)(al_tail(fr));
            if (false) {
              return on_hs_records_loop(
                al_head(fr),
                cfg,
                cred,
                buf,
                end,
                out_acc,
                std::nullopt,
                tq,
                lo_ms,
                hi_ms,
                out_cap
              );
            }
            if (false) {
              (void)(al_tail(pr));
              if (false) {
                return on_hs_records_loop(
                  ctx,
                  cfg,
                  cred,
                  buf,
                  end,
                  out_acc,
                  al_cons(bag_f, al_head(pr)),
                  tq,
                  lo_ms,
                  hi_ms,
                  out_cap
                );
              }
              if (false) {
                return finish_enc_step(step, ctx, std::nullopt, bag_f, std::nullopt, cid, end, n, out_acc);
              }
              return {};
            }
            return {};
          }
          return {};
        } else {
          const auto cur = al_if(al_is_null(dec), [&]() { return decode_ctx_hs(ctx); }, [&]() { return dec; });
          if (al_is_null(cur)) {
            return fail_step(ctx, "ERR_STATE");
          } else {
            const auto bag0 = al_head(cur);
            const auto hs = al_tail(cur);
            if ((hs.stage == sansio_stage_ch_sent()) || (hs.stage == sansio_stage_hrr_sent())) {
              const auto xar_m = step_server_hello(ctx, cfg, bag0, hs, rec, out_cap);
              if (const auto* xar_v = al_get_if<SansStepOk>(xar_m)) {
                const auto ctx1 = xar_v->ctx;
                const auto out1 = xar_v->out_bytes;
                return on_hs_records_loop(
                  ctx1,
                  cfg,
                  cred,
                  buf,
                  end,
                  ((al_len(out1) == int64_t{0}) ? al_str(out_acc) : al_str(al_cat(out_acc, out1))),
                  std::nullopt,
                  tq,
                  lo_ms,
                  hi_ms,
                  out_cap
                );
              }
              if (const auto* xar_v = al_get_if<SansStepDone>(xar_m)) {
                const auto ctx_rdy = xar_v->ctx;
                return fail_step(ctx_rdy, "ERR_NET_PROTO");
              }
              if (const auto* xar_v = al_get_if<SansStepRetry>(xar_m)) {
                const auto ctx_r = xar_v->ctx;
                const auto code = xar_v->code;
                return SansStepRetry{ctx_r, code};
              }
              if (const auto* xar_v = al_get_if<SansStepFatal>(xar_m)) {
                const auto fid = xar_v->ctx_id;
                const auto code = xar_v->code;
                return SansStepFatal{fid, code};
              }
              return {};
            } else {
              (void)(step_enc_hs_record(ctx, cfg, cred, bag0, hs, rec, tq, lo_ms, hi_ms, out_cap));
              if (false) {
                (void)(wipe_slot_bag_bang(bag0));
                return fail_step(ctx, e);
              }
              if (false) {
                (void)(al_tail(pr));
                if (false) {
                  return on_hs_records_loop(
                    ctx,
                    cfg,
                    cred,
                    buf,
                    end,
                    out_acc,
                    al_cons(bag0, al_head(pr)),
                    tq,
                    lo_ms,
                    hi_ms,
                    out_cap
                  );
                }
                if (false) {
                  return finish_enc_step(step, ctx, dec, bag0, hs, cid, end, n, out_acc);
                }
                return {};
              }
              return {};
            }
          }
        }
      }
    }
  }
}

/// Advance the sans-I/O TLS 1.3 handshake with optional mTLS client credential (handles HRR and CertificateRequest).
[[nodiscard]] SansIoStep sansio_on_hs_record_mtls(SansIoCoreCtx ctx, SansIoCfg cfg, std::optional<SansIoClientCred> cred, std::string rec_bytes, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  if (al_len(rec_bytes) <= int64_t{0}) {
    (void)(sansio_wipe_ctx_slots_bang(ctx));
    return SansStepFatal{ctx.ctx_id, "ERR_NET_PROTO"};
  } else {
    const auto multi = ((al_len(rec_bytes) >= int64_t{5}) &&
      (al_fx_add(int64_t{5}, tc::u16_be_at(rec_bytes, int64_t{3})) < al_len(rec_bytes)));
    const auto min_cap = al_if(al_is_null(cred), [&]() { return int64_t{352}; }, [&]() { return al_fx_add(int64_t{432}, al_len(cred.cert_der)); });
    if (al_truthy(multi) && (out_cap < min_cap)) {
      return SansStepRetry{ctx, "ERR_SIZE"};
    } else {
      return on_hs_records_loop(
        ctx,
        cfg,
        cred,
        rec_bytes,
        int64_t{0},
        "",
        std::nullopt,
        tq,
        lo_ms,
        hi_ms,
        out_cap
      );
    }
  }
}

/// Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight).
[[nodiscard]] SansIoStep sansio_on_hs_record(SansIoCoreCtx ctx, SansIoCfg cfg, std::string rec_bytes, int64_t tq, int64_t lo_ms, int64_t hi_ms, int64_t out_cap) {
  return sansio_on_hs_record_mtls(ctx, cfg, std::nullopt, rec_bytes, tq, lo_ms, hi_ms, out_cap);
}

/// Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body.
// local
[[nodiscard]] bool valid_nst_loop(std::string body, int64_t off, int64_t n, int64_t cnt) {
  if (off == n) {
    return (cnt > int64_t{0});
  } else if ((cnt >= int64_t{8}) ||
    (al_fx_add(off, int64_t{17}) > n) ||
    (!(al_at(body, off) == int64_t{4}))) {
    return false;
  } else {
    const auto mlen = al_fx_add(int64_t{4}, tc::u24_be_at(body, al_fx_add(off, int64_t{1})));
    const auto end = al_fx_add(off, mlen);
    if ((mlen < int64_t{17}) || (end > n)) {
      return false;
    } else {
      const auto msg = al_sub(body, off, end);
      const auto t_off = al_fx_add(int64_t{13}, al_at_c<12>(msg));
      if (al_fx_add(t_off, int64_t{2}) > mlen) {
        return false;
      } else {
        const auto tlen = tc::u16_be_at(msg, t_off);
        if ((tlen <= int64_t{0}) ||
          al_is_null(parse_exts_exact(msg, al_fx_add(al_fx_add(t_off, int64_t{2}), tlen)))) {
          return false;
        } else {
          return valid_nst_loop(body, end, n, al_fx_add(cnt, int64_t{1}));
        }
      }
    }
  }
}

/// True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly).
// local
[[nodiscard]] bool valid_nst_p(std::string body) {
  return valid_nst_loop(body, int64_t{0}, al_len(body), int64_t{0});
}

/// Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
/// Uses cached epoch RX key/IV/AES-GCM schedule with zero-copy in-place RFC 8446 §5.4 padding strip inside
/// secret-slot-tls13-open; advances rx-seq (or rotates RX half on KeyUpdate); wipes on fatal error/alert.
[[nodiscard]] SansIoStep sansio_open_app(SansIoCoreCtx ctx, std::string rec_bytes, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto pair_sl = ctx.slot_handle;
  const auto stag = ready_slot_stag(ctx);
  if (stag <= int64_t{0}) {
    return fail_step(ctx, "ERR_STATE");
  } else if ((ctx.rx_seq < int64_t{0}) || (ctx.rx_seq >= ctx.aead_limit)) {
    return fail_step(ctx, "ERR_LIMIT");
  } else if ((al_len(rec_bytes) < int64_t{22}) ||
    (!(al_at_c<0>(rec_bytes) == int64_t{23})) ||
    (!(al_at_c<1>(rec_bytes) == int64_t{3})) ||
    (!(al_at_c<2>(rec_bytes) == int64_t{3})) ||
    (!(al_fx_add(int64_t{5}, tc::u16_be_at(rec_bytes, int64_t{3})) == al_len(rec_bytes))) ||
    (tc::u16_be_at(rec_bytes, int64_t{3}) > max_ciphertext())) {
    return fail_step(ctx, "ERR_NET_PROTO");
  } else {
    const auto sp = secret_slot_tls13_open(stag, pair_sl, ctx.rx_seq, rec_bytes);
    if (al_is_null(sp)) {
      return fail_step(ctx, "ERR_TLS_BAD_RECORD_MAC");
    } else {
      const auto ict = al_head(sp);
      const auto body = al_tail(sp);
      if (ict == int64_t{0}) {
        return fail_step(ctx, "ERR_NET_PROTO");
      } else {
        const auto ctx_next = make_sansiocorectx(
          cid,
          ctx.epoch,
          ctx.tx_seq,
          al_fx_add(ctx.rx_seq, int64_t{1}),
          ctx.aead_limit,
          ctx.suite_id,
          nullptr,
          pair_sl,
          "",
          nullptr,
          int64_t{0}
        );
        if (ict == int64_t{23}) {
          if (al_len(body) > max_plaintext()) {
            return fail_step(ctx, "ERR_NET_PROTO");
          } else if (al_len(body) > out_cap) {
            return SansStepRetry{ctx, "ERR_SIZE"};
          } else {
            return SansStepOk{ctx_next, body, SansEvPlaintext{body}};
          }
        } else if (ict == int64_t{21}) {
          if (!(al_len(body) == int64_t{2})) {
            return fail_step(ctx, "ERR_NET_PROTO");
          } else {
            const auto lvl = al_at_c<0>(body);
            const auto desc = al_at_c<1>(body);
            if (!((lvl == int64_t{1}) || (lvl == int64_t{2}))) {
              return fail_step(ctx, "ERR_NET_PROTO");
            } else if (desc == int64_t{0}) {
              return SansStepOk{ctx_next, "", SansEvCloseNotify{}};
            } else if ((lvl == int64_t{1}) && (desc == int64_t{90})) {
              return SansStepOk{ctx_next, "", SansEvNone{}};
            } else {
              const auto ctx_w = sansio_scrub_ctx_bang(ctx_next);
              return SansStepOk{ctx_w, "", SansEvFatalAlert{desc}};
            }
          }
        } else if (ict == int64_t{22}) {
          if ((al_len(body) == int64_t{5}) &&
            (al_at_c<0>(body) == int64_t{24}) &&
            (tc::u24_be_at(body, int64_t{1}) == int64_t{1}) &&
            (al_at_c<4>(body) <= int64_t{1})) {
            const auto req = (al_at_c<4>(body) == int64_t{1});
            const auto cipher = ctag_to_cipher(stag);
            const auto hl = tc::tls_cipher_hash_len(cipher);
            const auto halg = cipher_to_halg(cipher);
            const auto tx_sec = secret_slot_slice(pair_sl, int64_t{0}, hl);
            const auto rx_sec = secret_slot_slice(pair_sl, hl, hl);
            const auto nrx_sec = al_if((rx_sec > int64_t{0}), [&]() { return secret_slot_hkdf_expand(halg, rx_sec, sansio_hkdf_label(hl, "traffic upd", ""), hl); }, [&]() { return int64_t{0}; });
            const auto new_pair = al_if(((tx_sec > int64_t{0}) && (nrx_sec > int64_t{0})), [&]() { return secret_slot_concat(tx_sec, nrx_sec); }, [&]() { return int64_t{0}; });
            [[maybe_unused]] const auto _w = pqc::tls_slot_wipe_all_bang(tx_sec, rx_sec, nrx_sec, int64_t{0});
            if (new_pair <= int64_t{0}) {
              return fail_step(ctx, "ERR_STATE");
            } else {
              (void)(secret_slot_wipe_bang(pair_sl));
              const auto ctx_ku = make_sansiocorectx(
                cid,
                al_fx_add(ctx.epoch, int64_t{1}),
                ctx.tx_seq,
                int64_t{0},
                ctx.aead_limit,
                ctx.suite_id,
                nullptr,
                new_pair,
                "",
                nullptr,
                int64_t{0}
              );
              return SansStepOk{ctx_ku, "", SansEvKeyUpdate{al_truthy(req)}};
            }
          } else if (valid_nst_p(body)) {
            return SansStepOk{ctx_next, "", SansEvNone{}};
          } else {
            return fail_step(ctx, "ERR_NET_PROTO");
          }
        } else {
          return fail_step(ctx, "ERR_NET_PROTO");
        }
      }
    }
  }
}

/// Seal an inner plaintext with content type ict using cached TX key/IV/AES-GCM schedule for pair-slot at tx-seq.
// local
[[nodiscard]] SansIoStep seal_inner_record(SansIoCoreCtx ctx, int64_t ict, std::string body, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto pair_sl = ctx.slot_handle;
  const auto need = al_fx_add(int64_t{22}, al_len(body));
  if (al_truthy(ctx.wiped) || (pair_sl <= int64_t{0})) {
    return fail_step(ctx, "ERR_STATE");
  } else if (ctx.epoch < int64_t{1}) {
    return SansStepRetry{ctx, "ERR_STATE"};
  } else {
    const auto stag = ready_slot_stag(ctx);
    if (stag <= int64_t{0}) {
      return fail_step(ctx, "ERR_STATE");
    } else if ((ctx.tx_seq < int64_t{0}) || (ctx.tx_seq >= ctx.aead_limit)) {
      return fail_step(ctx, "ERR_LIMIT");
    } else if (al_len(body) > max_plaintext()) {
      return fail_step(ctx, "ERR_SIZE");
    } else if (out_cap < need) {
      return SansStepRetry{ctx, "ERR_SIZE"};
    } else {
      const auto wire = secret_slot_tls13_seal(stag, pair_sl, ctx.tx_seq, ict, body);
      if (!(al_len(wire) == need)) {
        return fail_step(ctx, "ERR_STATE");
      } else {
        return SansStepOk{make_sansiocorectx(
          cid,
          ctx.epoch,
          al_fx_add(ctx.tx_seq, int64_t{1}),
          ctx.rx_seq,
          ctx.aead_limit,
          ctx.suite_id,
          nullptr,
          pair_sl,
          "",
          nullptr,
          int64_t{0}
        ), wire, SansEvNone{}};
      }
    }
  }
}

/// Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap.
[[nodiscard]] SansIoStep sansio_seal_app(SansIoCoreCtx ctx, std::string pt, int64_t out_cap) {
  return seal_inner_record(ctx, int64_t{23}, pt, out_cap);
}

/// Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing.
[[nodiscard]] SansIoStep sansio_seal_key_update(SansIoCoreCtx ctx, bool update_req, int64_t out_cap) {
  const auto cid = ctx.ctx_id;
  const auto pair_sl = ctx.slot_handle;
  const auto ku_body = hs_msg(int64_t{24}, al_bytes_byte((update_req ? int64_t{1} : int64_t{0})));
  if (!sansio_ctx_slots_live_p(ctx)) {
    return fail_step(ctx, "ERR_STATE");
  } else if (out_cap < int64_t{27}) {
    return SansStepRetry{ctx, "ERR_SIZE"};
  } else {
    const auto xar_m = seal_inner_record(ctx, int64_t{22}, ku_body, out_cap);
    if (const auto* xar_v = al_get_if<SansStepOk>(xar_m)) {
      const auto wire = xar_v->out_bytes;
      const auto cipher = ready_slot_cipher(ctx.suite_id, secret_slot_len(pair_sl));
      const auto hl = tc::tls_cipher_hash_len(cipher);
      const auto halg = cipher_to_halg(cipher);
      const auto tx_sec = secret_slot_slice(pair_sl, int64_t{0}, hl);
      const auto rx_sec = secret_slot_slice(pair_sl, hl, hl);
      const auto ntx_sec = al_if((tx_sec > int64_t{0}), [&]() { return secret_slot_hkdf_expand(halg, tx_sec, sansio_hkdf_label(hl, "traffic upd", ""), hl); }, [&]() { return int64_t{0}; });
      const auto new_pair = al_if(((ntx_sec > int64_t{0}) && (rx_sec > int64_t{0})), [&]() { return secret_slot_concat(ntx_sec, rx_sec); }, [&]() { return int64_t{0}; });
      [[maybe_unused]] const auto _w = pqc::tls_slot_wipe_all_bang(tx_sec, rx_sec, ntx_sec, int64_t{0});
      if (new_pair <= int64_t{0}) {
        return fail_step(ctx, "ERR_STATE");
      } else {
        (void)(secret_slot_wipe_bang(pair_sl));
        return SansStepOk{make_sansiocorectx(
          cid,
          al_fx_add(ctx.epoch, int64_t{1}),
          int64_t{0},
          ctx.rx_seq,
          ctx.aead_limit,
          ctx.suite_id,
          nullptr,
          new_pair,
          "",
          nullptr,
          int64_t{0}
        ), wire, SansEvNone{}};
      }
    }
    if (const auto* xar_v = al_get_if<SansStepRetry>(xar_m)) {
      const auto ctx_r = xar_v->ctx;
      const auto code = xar_v->code;
      return SansStepRetry{ctx_r, code};
    }
    if (const auto* xar_v = al_get_if<SansStepFatal>(xar_m)) {
      const auto fid = xar_v->ctx_id;
      const auto code = xar_v->code;
      return SansStepFatal{fid, code};
    }
    if (const auto* xar_v = al_get_if<SansStepDone>(xar_m)) {
      (void)xar_v;
      return fail_step(ctx, "ERR_STATE");
    }
    return {};
  }
}

/// Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key.
[[nodiscard]] SansIoStep sansio_seal_close_notify(SansIoCoreCtx ctx, int64_t out_cap) {
  if (!sansio_ctx_slots_live_p(ctx)) {
    return fail_step(ctx, "ERR_STATE");
  } else {
    return seal_inner_record(
      ctx,
      int64_t{21},
      al_cat(al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{0})),
      out_cap
    );
  }
}

/// Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx.
[[nodiscard]] SansIoCoreCtx sansio_scrub_ctx_bang(SansIoCoreCtx ctx) {
  [[maybe_unused]] const auto _w = sansio_wipe_ctx_slots_bang(ctx);
  return make_sansiocorectx(
    ctx.ctx_id,
    ctx.epoch,
    ctx.tx_seq,
    ctx.rx_seq,
    ctx.aead_limit,
    ctx.suite_id,
    true,
    int64_t{0},
    "",
    nullptr,
    int64_t{0}
  );
}

/// Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share).
// local
[[nodiscard]] std::string build_server_hello_msg(std::string sh_rand, int64_t cipher, int64_t grp, std::string share) {
  const auto exts = al_cat(tls_ext(int64_t{43}, al_cat(al_bytes_byte(int64_t{3}), al_bytes_byte(int64_t{4}))), tls_ext(int64_t{51}, encode_key_share_entry(grp, share)));
  const Strbuf sb = strbuf_new(al_fx_add(int64_t{48}, al_len(exts))); // !unique
  const Strbuf sb_2 = strbuf_push_byte_bang(strbuf_push_byte_bang(sb, int64_t{3}), int64_t{3}); // !unique
  const Strbuf sb_3 = strbuf_push_byte_bang(strbuf_push_str_bang(sb_2, sh_rand), int64_t{0}); // !unique
  const Strbuf sb_4 = strbuf_push_byte_bang(push_u16_be(sb_3, cipher), int64_t{0}); // !unique
  const Strbuf sb_5 = strbuf_push_str_bang(push_u16_be(sb_4, al_len(exts)), exts); // !unique
  return hs_msg(int64_t{2}, strbuf_to_str(sb_5));
}

/// Build an RFC 8446 Certificate handshake message from DER cert list.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string build_cert_entries_loop(std::vector<std::string> ders, Strbuf sb) {
  if (al_list_empty(ders)) {
    return strbuf_to_str(sb);
  } else {
    const auto d = al_head(ders);
    const Strbuf s1 = push_u16_be(strbuf_push_str_bang(push_u24_be(sb, al_len(d)), d), int64_t{0}); // !unique
    return build_cert_entries_loop(al_tail(ders), s1);
  }
}

/// Encode an RFC 8446 Certificate handshake message with empty context.
// local
[[nodiscard]] std::string build_cert_msg(std::vector<std::string> ders) {
  const auto entries = build_cert_entries_loop(ders, strbuf_new(int64_t{256}));
  const Strbuf sb = strbuf_push_str_bang(
    push_u24_be(
      strbuf_push_byte_bang(strbuf_new(al_fx_add(int64_t{4}, al_len(entries))), int64_t{0}),
      al_len(entries)
    ),
    entries
  ); // !unique
  return hs_msg(int64_t{11}, strbuf_to_str(sb));
}

/// Parse ClientHello record header & first key_share entry with full bounds checks.
// local
[[nodiscard]] r::Result<std::tuple<std::string, int64_t, std::string>, std::string> extract_ch_first_kex(std::string ch_rec) {
  if ((al_len(ch_rec) < int64_t{50}) ||
    (!(al_at_c<0>(ch_rec) == int64_t{22})) ||
    (!(al_fx_add(int64_t{5}, tc::u16_be_at(ch_rec, int64_t{3})) == al_len(ch_rec)))) {
    return r::err("ERR_NET_PROTO");
  } else {
    const auto ch_msg = al_sub(ch_rec, int64_t{5}, al_len(ch_rec));
    const auto clen = al_len(ch_msg);
    if ((clen < int64_t{42}) ||
      (!(al_at_c<0>(ch_msg) == int64_t{1})) ||
      (!(al_fx_add(int64_t{4}, tc::u24_be_at(ch_msg, int64_t{1})) == clen))) {
      return r::err("ERR_NET_PROTO");
    } else {
      const auto cs_off = al_fx_add(int64_t{39}, al_at_c<38>(ch_msg));
      if (al_fx_add(cs_off, int64_t{2}) > clen) {
        return r::err("ERR_NET_PROTO");
      } else {
        const auto comp_off = al_fx_add(al_fx_add(cs_off, int64_t{2}), tc::u16_be_at(ch_msg, cs_off));
        if (al_fx_add(comp_off, int64_t{1}) > clen) {
          return r::err("ERR_NET_PROTO");
        } else {
          const auto ext_off = al_fx_add(al_fx_add(comp_off, int64_t{1}), al_at(ch_msg, comp_off));
          if (ext_off > clen) {
            return r::err("ERR_NET_PROTO");
          } else {
            const auto exts = parse_exts_exact(ch_msg, ext_off);
            if (al_is_null(exts) || (!(al_has(exts, int64_t{51})))) {
              return r::err("ERR_NET_PROTO");
            } else {
              const auto ks = al_get(exts, int64_t{51});
              if (al_len(ks) < int64_t{6}) {
                return r::err("ERR_NET_PROTO");
              } else {
                const auto grp = tc::u16_be_at(ks, int64_t{2});
                const auto klen = tc::u16_be_at(ks, int64_t{4});
                if ((klen <= int64_t{0}) || (al_fx_add(int64_t{6}, klen) > al_len(ks))) {
                  return r::err("ERR_NET_PROTO");
                } else {
                  return r::ok(std::vector<AlVal>{ch_msg, grp, al_sub(ks, int64_t{6}, al_fx_add(int64_t{6}, klen))});
                }
              }
            }
          }
        }
      }
    }
  }
}

/// Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
/// answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
[[nodiscard]] r::Result<std::pair<std::string, std::pair<std::string, std::string>>, std::string> sansio_build_server_flight(std::string ch_rec, int64_t cipher, std::string alpn, std::vector<std::string> cert_ders, std::string ed25519_seed32, std::string srv_seed32) {
  if ((!(al_len(ed25519_seed32) == int64_t{32})) ||
    (!(al_len(srv_seed32) == int64_t{32})) ||
    al_list_empty(cert_ders)) {
    return r::err("ERR_ARG");
  } else {
    (void)(extract_ch_first_kex(ch_rec));
    if (false) {
      return r::err(e);
    }
    if (false) {
      const auto ch_msg = al_at_c<0>(parsed);
      const auto grp = al_at_c<1>(parsed);
      const auto c_share = al_at_c<2>(parsed);
      const auto sh_rand = tc::hkdf_expand_label_h(int64_t{32}, srv_seed32, "srv sh rand", "", int64_t{32});
      const auto sx_sk = tc::hkdf_expand_label_h(int64_t{32}, srv_seed32, "srv x25519 sk", "", int64_t{32});
      const auto ml_m = tc::hkdf_expand_label_h(int64_t{32}, srv_seed32, "srv mlkem m", "", int64_t{32});
      const auto kex_r = [&]() -> AlVal {
        if (grp == grp_x25519_mlkem768()) {
          (void)(kem::x25519_mlkem768_server_encaps(c_share, ml_m, sx_sk));
          if (false) {
            return r::err(e);
          }
          if (false) {
            return r::ok(al_cons(kem::kemenc_ct(enc), kem::kemenc_ss(enc)));
          }
          return nullptr;
        } else {
          (void)(c::x25519_base(sx_sk));
          if (false) {
            return r::err(e);
          }
          if (false) {
            (void)(c::x25519(sx_sk, c_share));
            if (false) {
              return r::err(e);
            }
            if (false) {
              return r::ok(al_cons(spub, sh));
            }
            return nullptr;
          }
          return nullptr;
        }
      }();
      (void)(kex_r);
      if (false) {
        return r::err("ERR_STATE");
      }
      if (false) {
        const auto s_share = al_head(kpr);
        const auto shared = al_tail(kpr);
        const auto sh_msg = build_server_hello_msg(sh_rand, cipher, grp, s_share);
        const auto hl = tc::tls_cipher_hash_len(cipher);
        const auto z = tc::zero_bytes(hl);
        const auto empty_h = tc::tls_hash(hl, "");
        const auto early = tc::hkdf_extract_h(hl, z, z);
        const auto d_early = tc::hkdf_expand_label_h(hl, early, "derived", empty_h, hl);
        const auto hs_sec = tc::hkdf_extract_h(hl, d_early, shared);
        const auto tr_sh = al_cat(ch_msg, sh_msg);
        const auto th_sh = tc::tls_hash(hl, tr_sh);
        const auto s_hs = tc::hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl);
        const auto master = tc::hkdf_extract_h(hl, tc::hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl), z);
        const auto ee_exts = build_alpn_ext(alpn);
        const auto ee_msg = hs_msg(int64_t{8}, al_cat(tc::bytes_u16_be(al_len(ee_exts)), ee_exts));
        const auto cert_msg = build_cert_msg(cert_ders);
        const auto tr_cert = al_cat(tr_sh, al_cat(ee_msg, cert_msg));
        const auto th_cert = tc::tls_hash(hl, tr_cert);
        const auto cv_input = al_cat("                                                                ", al_cat("TLS 1.3, server CertificateVerify", al_cat(al_bytes_byte(int64_t{0}), th_cert)));
        (void)(c::ed25519_sign(ed25519_seed32, cv_input));
        if (false) {
          return r::err("ERR_STATE");
        }
        if (false) {
          const auto cv_msg = hs_msg(
            int64_t{15},
            al_cat(tc::bytes_u16_be(int64_t{2055}), al_cat(tc::bytes_u16_be(al_len(cv_sig)), cv_sig))
          );
          const auto tr_cv = al_cat(tr_cert, cv_msg);
          const auto th_cv = tc::tls_hash(hl, tr_cv);
          const auto sfk = tc::hkdf_expand_label_h(hl, s_hs, "finished", "", hl);
          const auto sfin_msg = hs_msg(int64_t{20}, tc::tls_hmac(hl, sfk, th_cv));
          const auto th_sf = tc::tls_hash(hl, al_cat(tr_cv, sfin_msg));
          const auto s_ap = tc::hkdf_expand_label_h(hl, master, "s ap traffic", th_sf, hl);
          const auto c_ap = tc::hkdf_expand_label_h(hl, master, "c ap traffic", th_sf, hl);
          const auto inner = al_cat(ee_msg, al_cat(cert_msg, al_cat(cv_msg, al_cat(sfin_msg, al_bytes_byte(int64_t{22})))));
          const auto skey_sl = pqc::tls_slot_from_key(tc::tls_traffic_key(cipher, s_hs));
          const auto siv = tc::tls_traffic_iv(cipher, s_hs);
          const auto aad = al_cat(al_bytes_byte(int64_t{23}), al_cat(al_bytes_byte(int64_t{3}), al_cat(al_bytes_byte(int64_t{3}), tc::bytes_u16_be(al_fx_add(al_len(inner), int64_t{16})))));
          if ((skey_sl <= int64_t{0}) || (!(al_len(siv) == int64_t{12}))) {
            if (skey_sl > int64_t{0}) {
              (void)(secret_slot_wipe_bang(skey_sl));
            }
            return r::err("ERR_STATE");
          } else {
            const auto ct = pqc::tls_slot_seal(cipher, skey_sl, sansio_tls_nonce(siv, int64_t{0}), aad, inner);
            [[maybe_unused]] const auto _w = secret_slot_wipe_bang(skey_sl);
            if (!(al_len(ct) == al_fx_add(al_len(inner), int64_t{16}))) {
              return r::err("ERR_STATE");
            } else {
              return r::ok(al_cons(al_cat(sansio_build_record(int64_t{22}, int64_t{3}, sh_msg), al_cat(aad, ct)), al_cons(s_ap, c_ap)));
            }
          }
        }
        return {};
      }
      return {};
    }
    return {};
  }
}

/// Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
/// os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
/// Returns (self-test-pin32 . self-test-flight-wire).
[[nodiscard]] std::pair<std::string, std::string> sansio_self_test_fixture() {
  const auto srv_ed_seed = al_cat("SelftestEd25519K", "eySeed0123456789");
  const auto srv_kex_seed = al_cat("SelftestKexSeed!", "9876543210fedcba");
  const auto cli_seed32 = al_cat("0123456789abcdef", "fedcba9876543210");
  const auto ed_pub = [&]() -> AlVal {
    (void)(c::ed25519_public_key(srv_ed_seed));
    if (false) {
      return p;
    }
    if (false) {
      return "";
    }
    return nullptr;
  }();
  const auto spec = x509::make_certbuildspec(
    int64_t{1},
    al_list(al_cons("CN", "selftest.lan")),
    al_list(al_cons("CN", "selftest.lan")),
    int64_t{1700000000},
    int64_t{1700000500},
    nullptr,
    nullptr,
    int64_t{0},
    xext::ku_digital_signature(),
    al_list(xext::oid_eku_server_auth()),
    al_list("selftest.lan"),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto cert_der = [&]() -> AlVal {
    (void)(x509::x509_build_self_signed(spec, x509::prived25519(srv_ed_seed, ed_pub)));
    if (false) {
      return d;
    }
    if (false) {
      return "";
    }
    return nullptr;
  }();
  const auto pin32 = [&]() -> AlVal {
    (void)(sansio_x509_pubkey_pin(xext::pked25519(ed_pub)));
    if (false) {
      return p;
    }
    if (false) {
      return "";
    }
    return nullptr;
  }();
  const auto cfg = make_sansiocfg(
    int64_t{3},
    int64_t{1},
    "selftest.lan",
    "http/1.1",
    nullptr,
    al_list(pin32),
    int64_t{100}
  );
  (void)(sansio_init_ch(cfg, cli_seed32, int64_t{4096}));
  if (false) {
    return std::pair<std::string, std::string>{"", ""};
  }
  if (false) {
    [[maybe_unused]] const auto _w = sansio_scrub_ctx_bang(al_head(init_pr));
    (void)(sansio_build_server_flight(
      al_tail(init_pr),
      sansio_cs_aes128_gcm(),
      "http/1.1",
      std::vector<std::string>{cert_der},
      srv_ed_seed,
      srv_kex_seed
    ));
    if (false) {
      return std::pair<std::string, std::string>{"", ""};
    }
    if (false) {
      return std::pair<std::string, std::string>{pin32, al_head(tup)};
    }
    return {};
  }
  return {};
}

}  // namespace acr_tls_sansio_core

