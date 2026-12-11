// [Alien pure view (cpp) | 125 fns, 0 structs | 74 effectful]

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
template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }

namespace acr_net {

// export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp-peer-addr, acr-signal-arm, acr-signal-wait, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-net-uring-shards, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, udp-recv-batch, udp-send-batch, acr-udp-set-gro, acr-udp-send-gso, acr-udp-recv-gro, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns, acr-tcp-owner-cas

/// Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
using FdPort = std::pair<int64_t, int64_t>;

/// UDP datagram list carrying payload string, peer IP string, and peer port integer.
using UdpDatagram = std::pair<std::string, std::pair<std::string, std::vector<int64_t>>>;

/// Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
using ParsePosVal = std::pair<int64_t, int64_t>;

/// Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings.
using DnsAnswersRes = std::pair<int64_t, std::vector<std::string>>;

/// Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
using DnsParsedResp = std::pair<AlSym, std::vector<std::string>>;

/// Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
/// sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
/// handle a) and op 3 (probe io_uring) in place of bytes.
using XferSpec = std::tuple<int64_t, std::string, int64_t, int64_t, std::string>;

[[nodiscard]] std::optional<int64_t> acr_net_sendfile_with_head(int64_t fd, std::string head, std::string path, int64_t offset, int64_t count, int64_t timeout_ms);
[[nodiscard]] std::optional<int64_t> acr_net_sendfile_status(int64_t fd, std::string head, std::string path, int64_t offset, int64_t count, int64_t timeout_ms);

/// Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch.
// macro
[[nodiscard]] AlVal acr_net_compat(auto call) {
  return al_quasiquote(sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("v#"),
        sexp(
          al_sym("if"),
          sexp(al_sym("fx="), int64_t{0}, int64_t{1}),
          sexp(al_sym("quote"), al_sym("compat")),
          al_unquote(call)
        )
      )
    ),
    al_sym("v#")
  ));
}

/// Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
/// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
// macro
[[nodiscard]] AlVal acr_net_hook_if(auto extra, auto success) {
  if (al_is_null(extra)) {
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("_t#"), sexp(al_unquote(al_sym("sys-time-ns"))))),
      sexp(
        al_sym("if"),
        sexp(al_sym("fx="), al_sym("_t#"), int64_t{0}),
        nullptr,
        al_unquote(success)
      )
    ));
  } else {
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("_t#"), sexp(al_unquote(al_sym("sys-time-ns"))))),
      sexp(
        al_sym("if"),
        sexp(al_sym("or"), sexp(al_sym("fx="), al_sym("_t#"), int64_t{0}), al_unquote(extra)),
        nullptr,
        al_unquote(success)
      )
    ));
  }
}

/// Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
/// Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
// macro
[[nodiscard]] AlVal acr_net_hook_cond(auto guard, auto success, auto failure) {
  return al_quasiquote(sexp(
    al_sym("let"),
    sexp(sexp(al_sym("_t#"), sexp(al_unquote(al_sym("sys-time-ns"))))),
    sexp(
      al_sym("cond"),
      sexp(sexp(al_sym("fx="), al_sym("_t#"), int64_t{0}), nullptr),
      sexp(al_unquote(guard), al_unquote(success)),
      sexp(true, al_unquote(failure))
    )
  ));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<FdPort> _x_acr_rt_tcp_listen(int64_t port) {
  return acr_net_hook_if(nullptr, al_cons(port, int64_t{0}));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_tcp_accept(int64_t lfd, int64_t timeout_ms) {
  return acr_net_hook_cond((timeout_ms < int64_t{0}), lfd, int64_t{0});
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_tcp_connect(std::string host, int64_t port, int64_t timeout_ms) {
  return acr_net_hook_cond((al_is_str(host) && (timeout_ms >= int64_t{-1})), port, int64_t{0});
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> _x_acr_rt_tcp_read(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) && (max_bytes >= int64_t{0}) && (timeout_ms >= int64_t{-1})),
    "",
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_tcp_write(int64_t fd, AlVal /* std::string | XferSpec */ data, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) && al_is_str(data) && (timeout_ms >= int64_t{-1})),
    int64_t{0},
    nullptr
  );
}

/// Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
/// spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
// local
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<int64_t> _x_acr_rt_tcp_sendfile(int64_t fd, XferSpec spec, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) && (al_at_c<0>(spec) == int64_t{1}) && (timeout_ms >= int64_t{-1})),
    int64_t{0},
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] bool _x_acr_rt_tcp_close(int64_t fd) {
  return al_truthy(acr_net_hook_if(nullptr, (fd >= int64_t{0})));
}

/// Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> _x_acr_rt_tcp_peer_addr([[maybe_unused]] int64_t _fd) {
  [[maybe_unused]] const auto _clock = al_sys_time_ns();
  return std::nullopt;
}

/// Late-bound opt-in signal handling. Stock never changes process signal dispositions.
// local
// effects: !io
[[nodiscard]] bool _x_acr_rt_signal_arm() {
  [[maybe_unused]] const auto _clock = al_sys_time_ns();
  return false;
}

/// Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_signal_wait([[maybe_unused]] int64_t _timeout_ms) {
  [[maybe_unused]] const auto _clock = al_sys_time_ns();
  return std::nullopt;
}

/// Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch.
// local
// effects: !io
[[nodiscard]] bool _x_acr_rt_tcp_owner_cas(int64_t fd, int64_t lane, int64_t expect, int64_t new_) {
  return al_truthy(acr_net_hook_cond(
    ((fd < int64_t{-1}) && (lane == int64_t{9}) && (expect == new_)),
    true,
    nullptr
  ));
}

/// Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine.
// local
// effects: !io
[[nodiscard]] int64_t _x_acr_rt_monotonic_ns(int64_t unused) {
  return al_fx_add(al_sys_time_ns(), unused);
}

/// Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time.
// effects: !io
[[nodiscard]] int64_t acr_monotonic_ns() {
  return _x_acr_rt_monotonic_ns(int64_t{0});
}

/// Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available.
// effects: !io
[[nodiscard]] std::optional<std::string> acr_tcp_peer_addr(int64_t fd) {
  return _x_acr_rt_tcp_peer_addr(fd);
}

/// Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness.
// effects: !io
[[nodiscard]] bool acr_signal_arm() {
  return _x_acr_rt_signal_arm();
}

/// Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
/// Negative waits indefinitely, zero polls, and expiration or error returns nil.
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_signal_wait(int64_t timeout_ms) {
  return _x_acr_rt_signal_wait(timeout_ms);
}

/// Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
// local
// effects: !io
[[nodiscard]] std::optional<FdPort> _x_acr_rt_tcp_listen_reuseport(int64_t port) {
  return acr_net_hook_if(nullptr, al_cons(port, int64_t{0}));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<FdPort> _x_acr_rt_tcp6_listen(int64_t port) {
  return acr_net_hook_if(nullptr, al_cons(port, int64_t{0}));
}

/// Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
// local
// effects: !io
[[nodiscard]] std::optional<FdPort> _x_acr_rt_tcp6_listen_reuseport(int64_t port) {
  return acr_net_hook_if(nullptr, al_cons(port, int64_t{0}));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_tcp6_connect(std::string host, int64_t port, int64_t timeout_ms) {
  return acr_net_hook_cond((al_is_str(host) && (timeout_ms >= int64_t{-1})), port, int64_t{0});
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<FdPort> _x_acr_rt_udp_bind(std::string host, int64_t port) {
  return acr_net_hook_if((!al_is_str(host)), al_cons(port, int64_t{0}));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<int64_t> _x_acr_rt_udp_send_to(int64_t fd, std::string host, int64_t port, std::string data, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) &&
      al_is_str(host) &&
      (port > int64_t{0}) &&
      al_is_str(data) &&
      (timeout_ms >= int64_t{-1})),
    int64_t{0},
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::optional<UdpDatagram> _x_acr_rt_udp_recv_from(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) && (max_bytes >= int64_t{0}) && (timeout_ms >= int64_t{-1})),
    al_cons("", al_cons("", al_cons(int64_t{0}, nullptr))),
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] std::vector<UdpDatagram> _x_acr_rt_udp_recv_batch(int64_t fd, int64_t max_bytes, int64_t max_count, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) &&
      (max_bytes >= int64_t{0}) &&
      (max_count > int64_t{0}) &&
      (timeout_ms >= int64_t{-1})),
    al_cons(al_cons("", al_cons("", al_cons(int64_t{0}, nullptr))), nullptr),
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] int64_t _x_acr_rt_udp_send_batch(int64_t fd, std::string host, int64_t port, std::vector<std::string> pkts, int64_t timeout_ms) {
  [[maybe_unused]] const auto _t = al_sys_time_ns();
  if ((_t == int64_t{0}) ||
    (fd < int64_t{0}) ||
    (!al_is_str(host)) ||
    (port <= int64_t{0}) ||
    (timeout_ms < int64_t{-1})) {
    return int64_t{-1};
  } else if (al_list_empty(pkts)) {
    return int64_t{0};
  } else {
    return int64_t{1};
  }
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable).
// local
// effects: !io
[[nodiscard]] bool _x_acr_rt_udp_set_gro(int64_t fd, bool enable) {
  return al_truthy(acr_net_hook_if(enable, (fd >= int64_t{0})));
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms).
// local
// effects: !io
[[nodiscard]] int64_t _x_acr_rt_udp_send_gso(int64_t fd, std::string host, int64_t port, std::string data, int64_t seg_size, int64_t timeout_ms) {
  [[maybe_unused]] const auto _t = al_sys_time_ns();
  if ((_t == int64_t{0}) ||
    (fd < int64_t{0}) ||
    (!al_is_str(host)) ||
    (port <= int64_t{0}) ||
    (!al_is_str(data)) ||
    (seg_size <= int64_t{0}) ||
    (timeout_ms < int64_t{-1})) {
    return int64_t{-22};
  } else {
    return al_len(data);
  }
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms).
// local
// effects: !io
[[nodiscard]] std::vector<UdpDatagram> _x_acr_rt_udp_recv_gro(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return acr_net_hook_cond(
    ((fd >= int64_t{0}) && (max_bytes > int64_t{0}) && (timeout_ms >= int64_t{-1})),
    al_cons(al_cons("", al_cons("", al_cons(int64_t{0}, nullptr))), nullptr),
    nullptr
  );
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
/// Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !io
[[nodiscard]] bool _x_acr_rt_udp_close(int64_t fd) {
  return al_truthy(acr_net_hook_if(nullptr, (fd >= int64_t{0})));
}

/// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
/// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// effects: !io
[[nodiscard]] std::optional<FdPort> acr_tcp_listen_opt(int64_t port) {
  return _x_acr_rt_tcp_listen(port);
}

/// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
/// Strict Wave-T7 nullable variant returning (? i64).
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_tcp_accept_opt(int64_t lfd, int64_t timeout_ms) {
  return _x_acr_rt_tcp_accept(lfd, timeout_ms);
}

/// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
/// Strict Wave-T7 nullable variant returning (? i64).
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_tcp_connect_opt(std::string host, int64_t port, int64_t timeout_ms) {
  return _x_acr_rt_tcp_connect(host, port, timeout_ms);
}

/// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
/// Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
// effects: !io
[[nodiscard]] std::optional<std::string> acr_tcp_read_opt(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return _x_acr_rt_tcp_read(fd, max_bytes, timeout_ms);
}

/// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
/// Strict Wave-T7 nullable variant returning (? i64).
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_tcp_write_opt(int64_t fd, std::string data, int64_t timeout_ms) {
  return _x_acr_rt_tcp_write(fd, data, timeout_ms);
}

/// Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
/// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// effects: !io
[[nodiscard]] std::optional<FdPort> acr_tcp_listen_reuseport_opt(int64_t port) {
  return _x_acr_rt_tcp_listen_reuseport(port);
}

/// Listen on IPv4 TCP with SO_REUSEPORT (gradual result).
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_listen_reuseport(int64_t port) {
  return acr_net_compat(_x_acr_rt_tcp_listen_reuseport(port));
}

/// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
/// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// effects: !io
[[nodiscard]] std::optional<FdPort> acr_tcp6_listen_opt(int64_t port) {
  return _x_acr_rt_tcp6_listen(port);
}

/// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
/// Strict Wave-T7 nullable variant returning (? i64).
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_tcp6_connect_opt(std::string host, int64_t port, int64_t timeout_ms) {
  return _x_acr_rt_tcp6_connect(host, port, timeout_ms);
}

/// Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
/// Strict Wave-T7 nullable variant.
// effects: !io
[[nodiscard]] std::optional<FdPort> acr_tcp6_listen_reuseport_opt(int64_t port) {
  return _x_acr_rt_tcp6_listen_reuseport(port);
}

/// Listen on IPv6 TCP with SO_REUSEPORT (gradual result).
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp6_listen_reuseport(int64_t port) {
  return acr_net_compat(_x_acr_rt_tcp6_listen_reuseport(port));
}

/// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
/// Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
// effects: !io
[[nodiscard]] std::optional<FdPort> acr_udp_bind_opt(std::string host, int64_t port) {
  return _x_acr_rt_udp_bind(host, port);
}

/// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
/// Strict Wave-T7 nullable variant returning (? i64).
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_udp_send_to_opt(int64_t fd, std::string host, int64_t port, std::string data, int64_t timeout_ms) {
  return _x_acr_rt_udp_send_to(fd, host, port, data, timeout_ms);
}

/// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
/// Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
// effects: !io
[[nodiscard]] std::optional<UdpDatagram> acr_udp_recv_from_opt(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return _x_acr_rt_udp_recv_from(fd, max_bytes, timeout_ms);
}

/// Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
/// Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
// effects: !io
[[nodiscard]] std::vector<UdpDatagram> udp_recv_batch(int64_t fd, int64_t max_bytes, int64_t max_count, int64_t timeout_ms) {
  return _x_acr_rt_udp_recv_batch(fd, max_bytes, max_count, timeout_ms);
}

/// Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
/// Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
// effects: !io
[[nodiscard]] int64_t udp_send_batch(int64_t fd, std::string host, int64_t port, std::vector<std::string> pkts, int64_t timeout_ms) {
  return _x_acr_rt_udp_send_batch(fd, host, port, pkts, timeout_ms);
}

/// Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported.
// effects: !io
[[nodiscard]] bool acr_udp_set_gro(int64_t fd, bool enable) {
  return _x_acr_rt_udp_set_gro(fd, enable);
}

/// Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno.
// effects: !io
[[nodiscard]] int64_t acr_udp_send_gso(int64_t fd, std::string host, int64_t port, std::string data, int64_t seg_size, int64_t timeout_ms) {
  return _x_acr_rt_udp_send_gso(fd, host, port, data, seg_size, timeout_ms);
}

/// Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams.
// effects: !io
[[nodiscard]] std::vector<UdpDatagram> acr_udp_recv_gro(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return _x_acr_rt_udp_recv_gro(fd, max_bytes, timeout_ms);
}

/// Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
/// Returns (cons listener-fd bound-port) on success, or nil on error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_listen(int64_t port) {
  return acr_net_compat(_x_acr_rt_tcp_listen(port));
}

/// Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
/// Returns client fd on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_accept(int64_t lfd, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_tcp_accept(lfd, timeout_ms));
}

/// Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
/// Returns connected client fd on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_connect(std::string host, int64_t port, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_tcp_connect(host, port, timeout_ms));
}

/// Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
/// Returns a string ("" on EOF), or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_read(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_tcp_read(fd, max_bytes, timeout_ms));
}

/// Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
/// Returns total bytes written on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp_write(int64_t fd, std::string data, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_tcp_write(fd, data, timeout_ms));
}

/// Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
/// are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
// effects: !io
[[nodiscard]] bool acr_tcp_owner_cas(int64_t fd, int64_t lane, int64_t expect, int64_t new_) {
  return _x_acr_rt_tcp_owner_cas(fd, lane, expect, new_);
}

/// Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
// effects: !io
[[nodiscard]] bool acr_tcp_close(int64_t fd) {
  return _x_acr_rt_tcp_close(fd);
}

/// Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
/// Returns (cons listener-fd bound-port) on success, or nil on error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp6_listen(int64_t port) {
  return acr_net_compat(_x_acr_rt_tcp6_listen(port));
}

/// Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
/// Returns connected client fd on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_tcp6_connect(std::string host, int64_t port, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_tcp6_connect(host, port, timeout_ms));
}

/// Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
/// Returns (cons fd bound-port) on success, or nil on error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_udp_bind(std::string host, int64_t port) {
  return acr_net_compat(_x_acr_rt_udp_bind(host, port));
}

/// Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
/// Returns bytes sent on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_udp_send_to(int64_t fd, std::string host, int64_t port, std::string data, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_udp_send_to(fd, host, port, data, timeout_ms));
}

/// Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
/// Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
// effects: !io
template <typename R = AlVal>
[[nodiscard]] R acr_udp_recv_from(int64_t fd, int64_t max_bytes, int64_t timeout_ms) {
  return acr_net_compat(_x_acr_rt_udp_recv_from(fd, max_bytes, timeout_ms));
}

/// Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
// effects: !io
[[nodiscard]] bool acr_udp_close(int64_t fd) {
  return _x_acr_rt_udp_close(fd);
}

/// Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs.
// local
[[nodiscard]] bool ipv4_lit_scan(std::string s, int64_t pos, int64_t end, int64_t oct, int64_t acc, int64_t nd) {
  if (pos >= end) {
    return ((oct == int64_t{3}) && (nd > int64_t{0}));
  } else {
    const auto c = al_at(s, pos);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      const auto nv = al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(c, int64_t{48}));
      if ((nv > int64_t{255}) || (nd >= int64_t{3})) {
        return false;
      } else {
        return ipv4_lit_scan(s, al_fx_add(pos, int64_t{1}), end, oct, nv, al_fx_add(nd, int64_t{1}));
      }
    } else if ((c == int64_t{46}) && (nd > int64_t{0}) && (oct < int64_t{3})) {
      return ipv4_lit_scan(
        s,
        al_fx_add(pos, int64_t{1}),
        end,
        al_fx_add(oct, int64_t{1}),
        int64_t{0},
        int64_t{0}
      );
    } else {
      return false;
    }
  }
}

/// Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings.
// local
[[nodiscard]] bool ipv4_lit_range_p(std::string s, int64_t start, int64_t end) {
  const auto n = al_fx_sub(end, start);
  if ((n < int64_t{7}) || (n > int64_t{15})) {
    return false;
  } else {
    return ipv4_lit_scan(s, start, end, int64_t{0}, int64_t{0}, int64_t{0});
  }
}

/// Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical).
// local
[[nodiscard]] bool ipv4_canonical_p(std::string s, int64_t pos, int64_t n, bool at_start) {
  if (pos >= n) {
    return true;
  } else {
    const auto c = al_at(s, pos);
    if (c == int64_t{46}) {
      return ipv4_canonical_p(s, al_fx_add(pos, int64_t{1}), n, true);
    } else if (at_start &&
      (c == int64_t{48}) &&
      (al_fx_add(pos, int64_t{1}) < n) &&
      (!(al_at(s, al_fx_add(pos, int64_t{1})) == int64_t{46}))) {
      return false;
    } else {
      return ipv4_canonical_p(s, al_fx_add(pos, int64_t{1}), n, false);
    }
  }
}

/// Return t iff s contains any ASCII uppercase letter A..Z.
// local
[[nodiscard]] bool dns_has_upper_p(std::string s, int64_t pos, int64_t n) {
  if (pos >= n) {
    return false;
  } else {
    const auto c = al_at(s, pos);
    if ((c >= int64_t{65}) && (c <= int64_t{90})) {
      return true;
    } else {
      return dns_has_upper_p(s, al_fx_add(pos, int64_t{1}), n);
    }
  }
}

/// Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
// local
[[nodiscard]] bool ipv4_literal_p(std::string s) {
  return ipv4_lit_range_p(s, int64_t{0}, al_len(s));
}

/// Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil.
// local
[[nodiscard]] std::optional<ParsePosVal> ipv4_parse_oct(std::string s, int64_t pos, int64_t n, int64_t acc, int64_t nd) {
  if (pos >= n) {
    if (nd > int64_t{0}) {
      return al_cons(pos, acc);
    } else {
      return std::nullopt;
    }
  } else {
    const auto c = al_at(s, pos);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      const auto nv = al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(c, int64_t{48}));
      if ((nv > int64_t{255}) || (nd >= int64_t{3})) {
        return std::nullopt;
      } else {
        return ipv4_parse_oct(s, al_fx_add(pos, int64_t{1}), n, nv, al_fx_add(nd, int64_t{1}));
      }
    } else if (nd > int64_t{0}) {
      return al_cons(pos, acc);
    } else {
      return std::nullopt;
    }
  }
}

/// Return t iff byte c is an ASCII hexadecimal digit.
// local
[[nodiscard]] bool hex_digit_p(int64_t c) {
  return (((c >= int64_t{48}) && (c <= int64_t{57})) ||
    ((c >= int64_t{97}) && (c <= int64_t{102})) ||
    ((c >= int64_t{65}) && (c <= int64_t{70})));
}

/// Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid.
// local
[[nodiscard]] int64_t ipv6_scan_hex_end(std::string s, int64_t pos, int64_t end, int64_t nd) {
  if (pos >= end) {
    if (nd > int64_t{0}) {
      return pos;
    } else {
      return int64_t{-1};
    }
  } else if (hex_digit_p(al_at(s, pos))) {
    if (nd >= int64_t{4}) {
      return int64_t{-1};
    } else {
      return ipv6_scan_hex_end(s, al_fx_add(pos, int64_t{1}), end, al_fx_add(nd, int64_t{1}));
    }
  } else if (nd > int64_t{0}) {
    return pos;
  } else {
    return int64_t{-1};
  }
}

/// Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations.
// local
[[nodiscard]] bool ipv6_lit_loop(std::string s, int64_t pos, int64_t end, int64_t ng, bool has_dc) {
  if (pos >= end) {
    if (has_dc) {
      return (ng < int64_t{8});
    } else {
      return (ng == int64_t{8});
    }
  } else if (ng >= int64_t{8}) {
    return false;
  } else {
    const auto npos = ipv6_scan_hex_end(s, pos, end, int64_t{0});
    if (npos < int64_t{0}) {
      return false;
    } else if ((npos < end) && (al_at(s, npos) == int64_t{46})) {
      return (((ng > int64_t{0}) || has_dc) &&
        (ng <= int64_t{6}) &&
        ipv4_lit_range_p(s, pos, end) &&
        al_truthy((has_dc ? (al_fx_add(ng, int64_t{2}) < int64_t{8}) : (al_fx_add(ng, int64_t{2}) == int64_t{8}))));
    } else if (npos == end) {
      if (has_dc) {
        return (al_fx_add(ng, int64_t{1}) < int64_t{8});
      } else {
        return (al_fx_add(ng, int64_t{1}) == int64_t{8});
      }
    } else if (!(al_at(s, npos) == int64_t{58})) {
      return false;
    } else if (al_fx_add(npos, int64_t{1}) == end) {
      return false;
    } else if (al_at(s, al_fx_add(npos, int64_t{1})) == int64_t{58}) {
      if (has_dc) {
        return false;
      } else {
        return ipv6_lit_loop(s, al_fx_add(npos, int64_t{2}), end, al_fx_add(ng, int64_t{1}), true);
      }
    } else {
      return ipv6_lit_loop(s, al_fx_add(npos, int64_t{1}), end, al_fx_add(ng, int64_t{1}), has_dc);
    }
  }
}

/// Return t iff s[start..end) is a valid IPv6 literal without allocating substrings.
// local
[[nodiscard]] bool ipv6_lit_range_p(std::string s, int64_t start, int64_t end) {
  const auto n = al_fx_sub(end, start);
  if ((n < int64_t{2}) || (n > int64_t{45})) {
    return false;
  } else if (al_at(s, start) == int64_t{58}) {
    if (al_at(s, al_fx_add(start, int64_t{1})) == int64_t{58}) {
      return ipv6_lit_loop(s, al_fx_add(start, int64_t{2}), end, int64_t{0}, true);
    } else {
      return false;
    }
  } else {
    return ipv6_lit_loop(s, start, end, int64_t{0}, false);
  }
}

/// Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
// local
[[nodiscard]] bool ipv6_literal_p(std::string s) {
  return ipv6_lit_range_p(s, int64_t{0}, al_len(s));
}

/// Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n).
// local
[[nodiscard]] std::vector<int64_t> ipv4_octets(std::string s, int64_t pos, int64_t n, std::vector<int64_t> acc) {
  const auto r = ipv4_parse_oct(s, pos, n, int64_t{0}, int64_t{0});
  if (al_is_null(r)) {
    return al_reverse(acc);
  } else {
    const auto npos = al_head(r);
    const auto acc1 = al_cons(al_tail(r), acc);
    if (npos < n) {
      return ipv4_octets(s, al_fx_add(npos, int64_t{1}), n, acc1);
    } else {
      return al_reverse(acc1);
    }
  }
}

/// Safely read a file via ACR dirty-pool read-file, returning "" on I/O error.
// local
// effects: (!fs-ro !try)
[[nodiscard]] std::string dns_read_file_safe(std::string path) {
  const auto r = al_try([=]() -> std::string {
    return al_read_file(path);
  });
  if (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_str(al_at_c<1>(r))) {
    return al_at_c<1>(r);
  } else {
    return "";
  }
}

/// Return t iff byte c is horizontal whitespace (space, tab, or CR).
// local
[[nodiscard]] bool dns_ws_p(int64_t c) {
  return ((c == int64_t{32}) || (c == int64_t{9}) || (c == int64_t{13}));
}

/// Skip horizontal whitespace in s[pos..end).
// local
[[nodiscard]] int64_t dns_skip_ws(std::string s, int64_t pos, int64_t end) {
  if ((pos >= end) || (!(dns_ws_p(al_at(s, pos))))) {
    return pos;
  } else {
    return dns_skip_ws(s, al_fx_add(pos, int64_t{1}), end);
  }
}

/// Scan one non-whitespace token in s[pos..end).
// local
[[nodiscard]] int64_t dns_scan_tok(std::string s, int64_t pos, int64_t end) {
  if ((pos >= end) || dns_ws_p(al_at(s, pos))) {
    return pos;
  } else {
    return dns_scan_tok(s, al_fx_add(pos, int64_t{1}), end);
  }
}

/// Find the comment cutoff (# or optionally ;) within s[pos..end).
// local
[[nodiscard]] int64_t dns_strip_comment(std::string s, int64_t pos, int64_t end, bool semi_p) {
  if (pos >= end) {
    return end;
  } else {
    const auto c = al_at(s, pos);
    if ((c == int64_t{35}) || (semi_p && (c == int64_t{59}))) {
      return pos;
    } else {
      return dns_strip_comment(s, al_fx_add(pos, int64_t{1}), end, semi_p);
    }
  }
}

/// Find the next newline byte (10) in s[pos..n), returning n if none.
// local
[[nodiscard]] int64_t dns_find_nl(std::string s, int64_t pos, int64_t n) {
  const auto idx = al_bytes_find_byte(s, pos, int64_t{10});
  if (idx < int64_t{0}) {
    return n;
  } else {
    return idx;
  }
}

/// Return t iff string x already appears in xs.
// local
[[nodiscard]] bool dns_str_mem_p(std::string x, std::vector<std::string> xs) {
  if (al_list_empty(xs)) {
    return false;
  } else if (al_equal(x, al_head(xs))) {
    return true;
  } else {
    return dns_str_mem_p(x, al_tail(xs));
  }
}

/// Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively.
// local
[[nodiscard]] bool dns_ascii_eq_lc_p(std::string s, int64_t pos, std::string target_lc, int64_t ti, int64_t tlen) {
  if (ti >= tlen) {
    return true;
  } else {
    const auto c0 = al_at(s, al_fx_add(pos, ti));
    const auto c = al_if(((c0 >= int64_t{65}) && (c0 <= int64_t{90})), [&]() { return al_fx_add(c0, int64_t{32}); }, [&]() { return c0; });
    if (c == al_at(target_lc, ti)) {
      return dns_ascii_eq_lc_p(s, pos, target_lc, al_fx_add(ti, int64_t{1}), tlen);
    } else {
      return false;
    }
  }
}

/// Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc.
// local
[[nodiscard]] bool dns_hosts_line_match_p(std::string txt, int64_t pos, int64_t lim, std::string target_lc, int64_t tlen) {
  const auto p0 = dns_skip_ws(txt, pos, lim);
  if (p0 >= lim) {
    return false;
  } else {
    const auto p1 = dns_scan_tok(txt, p0, lim);
    if ((al_fx_sub(p1, p0) == tlen) && dns_ascii_eq_lc_p(txt, p0, target_lc, int64_t{0}, tlen)) {
      return true;
    } else {
      return dns_hosts_line_match_p(txt, p1, lim, target_lc, tlen);
    }
  }
}

/// Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines.
// local
[[nodiscard]] std::vector<std::string> dns_hosts_loop(std::string txt, int64_t pos, int64_t n, std::string target_lc, int64_t tlen, std::vector<std::string> acc) {
  if (pos >= n) {
    return al_reverse(acc);
  } else {
    const auto nl = dns_find_nl(txt, pos, n);
    const auto lim = dns_strip_comment(txt, pos, nl, false);
    const auto next_pos = al_if((nl < n), [&]() { return al_fx_add(nl, int64_t{1}); }, [&]() { return n; });
    const auto ip0 = dns_skip_ws(txt, pos, lim);
    if (ip0 >= lim) {
      return dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc);
    } else {
      const auto ip1 = dns_scan_tok(txt, ip0, lim);
      if ((ip1 < lim) &&
        dns_hosts_line_match_p(txt, ip1, lim, target_lc, tlen) &&
        (ipv4_lit_range_p(txt, ip0, ip1) || ipv6_lit_range_p(txt, ip0, ip1))) {
        const auto ip = al_sub(txt, ip0, ip1);
        if (dns_str_mem_p(ip, acc)) {
          return dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc);
        } else {
          return dns_hosts_loop(txt, next_pos, n, target_lc, tlen, al_cons(ip, acc));
        }
      } else {
        return dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc);
      }
    }
  }
}

/// Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil.
// local
// effects: (!fs-ro !try)
[[nodiscard]] std::vector<std::string> dns_lookup_hosts(std::string host) {
  const auto txt = dns_read_file_safe("/etc/hosts");
  if (al_len(txt) == int64_t{0}) {
    return {};
  } else {
    const auto hlen = al_len(host);
    const auto lc = al_if(dns_has_upper_p(host, int64_t{0}, hlen), [&]() { return al_string_downcase(host); }, [&]() { return host; });
    return dns_hosts_loop(txt, int64_t{0}, al_len(txt), lc, hlen, {});
  }
}

/// Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines.
// local
[[nodiscard]] std::vector<std::string> dns_resolv_loop(std::string txt, int64_t pos, int64_t n, std::vector<std::string> acc) {
  if (pos >= n) {
    return al_reverse(acc);
  } else {
    const auto nl = dns_find_nl(txt, pos, n);
    const auto lim = dns_strip_comment(txt, pos, nl, true);
    const auto next_pos = al_if((nl < n), [&]() { return al_fx_add(nl, int64_t{1}); }, [&]() { return n; });
    const auto k0 = dns_skip_ws(txt, pos, lim);
    if (k0 >= lim) {
      return dns_resolv_loop(txt, next_pos, n, acc);
    } else {
      const auto k1 = dns_scan_tok(txt, k0, lim);
      if ((al_fx_sub(k1, k0) == int64_t{10}) && al_string_eq_at(txt, k0, "nameserver")) {
        const auto v0 = dns_skip_ws(txt, k1, lim);
        if (v0 >= lim) {
          return dns_resolv_loop(txt, next_pos, n, acc);
        } else {
          const auto v1 = dns_scan_tok(txt, v0, lim);
          if (ipv4_lit_range_p(txt, v0, v1) || ipv6_lit_range_p(txt, v0, v1)) {
            const auto ip = al_sub(txt, v0, v1);
            if (dns_str_mem_p(ip, acc)) {
              return dns_resolv_loop(txt, next_pos, n, acc);
            } else {
              return dns_resolv_loop(txt, next_pos, n, al_cons(ip, acc));
            }
          } else {
            return dns_resolv_loop(txt, next_pos, n, acc);
          }
        }
      } else {
        return dns_resolv_loop(txt, next_pos, n, acc);
      }
    }
  }
}

/// Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file.
// local
// effects: (!fs-ro !try)
[[nodiscard]] std::vector<std::string> dns_parse_resolv_conf() {
  const auto txt = dns_read_file_safe("/etc/resolv.conf");
  if (al_len(txt) == int64_t{0}) {
    return {};
  } else {
    return dns_resolv_loop(txt, int64_t{0}, al_len(txt), {});
  }
}

/// Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
// local
[[nodiscard]] int64_t dns_read_u16(std::string pkt, int64_t off) {
  return (al_shl(al_at(pkt, off), int64_t{8}) | al_at(pkt, al_fx_add(off, int64_t{1})));
}

/// Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL.
// local
[[nodiscard]] bool dns_bytes_clean_p(std::string s, int64_t pos, int64_t end) {
  if (pos >= end) {
    return true;
  } else {
    const auto c = al_at(s, pos);
    if ((c <= int64_t{32}) || (c == int64_t{127})) {
      return false;
    } else {
      return dns_bytes_clean_p(s, al_fx_add(pos, int64_t{1}), end);
    }
  }
}

/// Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes.
// local
[[nodiscard]] std::optional<std::string> dns_encode_labels(std::string s, int64_t pos, int64_t n, std::vector<std::string> acc) {
  if (pos >= n) {
    return al_bytes_concat(al_reverse(al_cons(al_bytes_byte(int64_t{0}), acc)));
  } else {
    const auto dot0 = al_bytes_find_byte(s, pos, int64_t{46});
    const auto dot = al_if(((dot0 >= int64_t{0}) && (dot0 < n)), [&]() { return dot0; }, [&]() { return int64_t{-1}; });
    const auto end = al_if((dot < int64_t{0}), [&]() { return n; }, [&]() { return dot; });
    const auto llen = al_fx_sub(end, pos);
    if ((llen <= int64_t{0}) || (llen > int64_t{63}) || (!(dns_bytes_clean_p(s, pos, end)))) {
      return std::nullopt;
    } else {
      const auto acc1 = al_cons(al_sub(s, pos, end), al_cons(al_bytes_byte(llen), acc));
      if (dot < int64_t{0}) {
        return al_bytes_concat(al_reverse(al_cons(al_bytes_byte(int64_t{0}), acc1)));
      } else {
        return dns_encode_labels(s, al_fx_add(dot, int64_t{1}), n, acc1);
      }
    }
  }
}

/// Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes.
// local
[[nodiscard]] std::optional<std::string> dns_encode_qname(std::string host) {
  const auto n0 = al_len(host);
  const auto n = al_if(((n0 > int64_t{0}) && (al_at(host, al_fx_sub(n0, int64_t{1})) == int64_t{46})), [&]() { return al_fx_sub(n0, int64_t{1}); }, [&]() { return n0; });
  if ((n <= int64_t{0}) ||
    (n > int64_t{253}) ||
    (al_at(host, al_fx_sub(n, int64_t{1})) == int64_t{46})) {
    return std::nullopt;
  } else {
    return dns_encode_labels(host, int64_t{0}, n, {});
  }
}

/// Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname.
// local
[[nodiscard]] std::string dns_build_query_qname(int64_t txid, std::string qname, int64_t qtype) {
  const auto hdr0 = al_bytes_u32(((al_shr(txid, int64_t{8}) & int64_t{255}) | (al_shl((txid & int64_t{255}), int64_t{8}) | int64_t{65536})));
  const auto hdr1 = al_bytes_u64(int64_t{256});
  const auto tail = al_bytes_u32(((al_shr(qtype, int64_t{8}) & int64_t{255}) | (al_shl((qtype & int64_t{255}), int64_t{8}) | int64_t{16777216})));
  return al_cat(hdr0, hdr1, qname, tail);
}

/// Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
/// and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
// local
[[nodiscard]] bool dns_validate_name(std::string pkt, int64_t off, int64_t base, int64_t plen, int64_t nlen, int64_t jumps) {
  if ((off < int64_t{12}) || (off >= plen) || (jumps > int64_t{16})) {
    return false;
  } else {
    const auto b = al_at(pkt, off);
    if (b == int64_t{0}) {
      return (al_fx_add(nlen, int64_t{1}) <= int64_t{255});
    } else if ((b & int64_t{192}) == int64_t{192}) {
      if (al_fx_add(off, int64_t{1}) >= plen) {
        return false;
      } else {
        const auto ptr = (al_shl((b & int64_t{63}), int64_t{8}) | al_at(pkt, al_fx_add(off, int64_t{1})));
        if ((ptr < int64_t{12}) || (ptr >= base)) {
          return false;
        } else {
          return dns_validate_name(pkt, ptr, ptr, plen, nlen, al_fx_add(jumps, int64_t{1}));
        }
      }
    } else if ((b & int64_t{192}) == int64_t{0}) {
      const auto nlen1 = al_fx_add(al_fx_add(nlen, int64_t{1}), b);
      const auto next = al_fx_add(al_fx_add(off, int64_t{1}), b);
      if ((nlen1 > int64_t{254}) || (next >= plen)) {
        return false;
      } else {
        return dns_validate_name(pkt, next, base, plen, nlen1, jumps);
      }
    } else {
      return false;
    }
  }
}

/// Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
/// rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
// local
[[nodiscard]] int64_t dns_skip_name(std::string pkt, int64_t off, int64_t base, int64_t plen, int64_t nlen) {
  if ((off < int64_t{12}) || (off >= plen)) {
    return int64_t{-1};
  } else {
    const auto b = al_at(pkt, off);
    if (b == int64_t{0}) {
      if (al_fx_add(nlen, int64_t{1}) <= int64_t{255}) {
        return al_fx_add(off, int64_t{1});
      } else {
        return int64_t{-1};
      }
    } else if ((b & int64_t{192}) == int64_t{192}) {
      if (al_fx_add(off, int64_t{1}) >= plen) {
        return int64_t{-1};
      } else {
        const auto ptr = (al_shl((b & int64_t{63}), int64_t{8}) | al_at(pkt, al_fx_add(off, int64_t{1})));
        if ((ptr < int64_t{12}) || (ptr >= base)) {
          return int64_t{-1};
        } else if (dns_validate_name(pkt, ptr, ptr, plen, nlen, int64_t{1})) {
          return al_fx_add(off, int64_t{2});
        } else {
          return int64_t{-1};
        }
      }
    } else if ((b & int64_t{192}) == int64_t{0}) {
      const auto nlen1 = al_fx_add(al_fx_add(nlen, int64_t{1}), b);
      const auto next = al_fx_add(al_fx_add(off, int64_t{1}), b);
      if ((nlen1 > int64_t{254}) || (next >= plen)) {
        return int64_t{-1};
      } else {
        return dns_skip_name(pkt, next, base, plen, nlen1);
      }
    } else {
      return int64_t{-1};
    }
  }
}

/// Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively.
// local
[[nodiscard]] bool dns_label_eq_ci_p(std::string pkt, int64_t po, std::string qname, int64_t qo, int64_t rem) {
  if (rem <= int64_t{0}) {
    return true;
  } else {
    const auto a0 = al_at(pkt, po);
    const auto b0 = al_at(qname, qo);
    const auto a = al_if(((a0 >= int64_t{65}) && (a0 <= int64_t{90})), [&]() { return al_fx_add(a0, int64_t{32}); }, [&]() { return a0; });
    const auto b = al_if(((b0 >= int64_t{65}) && (b0 <= int64_t{90})), [&]() { return al_fx_add(b0, int64_t{32}); }, [&]() { return b0; });
    if (a == b) {
      return dns_label_eq_ci_p(
        pkt,
        al_fx_add(po, int64_t{1}),
        qname,
        al_fx_add(qo, int64_t{1}),
        al_fx_sub(rem, int64_t{1})
      );
    } else {
      return false;
    }
  }
}

/// Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
/// Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
// local
[[nodiscard]] int64_t dns_match_qname(std::string pkt, int64_t off, int64_t plen, std::string qname, int64_t qoff, int64_t qlen) {
  if ((qoff >= qlen) || (off >= plen)) {
    return int64_t{-1};
  } else {
    const auto qb = al_at(qname, qoff);
    const auto pb = al_at(pkt, off);
    if (!(qb == pb)) {
      return int64_t{-1};
    } else if (qb == int64_t{0}) {
      if (al_fx_add(qoff, int64_t{1}) == qlen) {
        return al_fx_add(off, int64_t{1});
      } else {
        return int64_t{-1};
      }
    } else if ((al_fx_add(al_fx_add(qoff, int64_t{1}), qb) > qlen) ||
      (al_fx_add(al_fx_add(off, int64_t{1}), pb) >= plen)) {
      return int64_t{-1};
    } else if (!(dns_label_eq_ci_p(
      pkt,
      al_fx_add(off, int64_t{1}),
      qname,
      al_fx_add(qoff, int64_t{1}),
      qb
    ))) {
      return int64_t{-1};
    } else {
      return dns_match_qname(
        pkt,
        al_fx_add(al_fx_add(off, int64_t{1}), pb),
        plen,
        qname,
        al_fx_add(al_fx_add(qoff, int64_t{1}), qb),
        qlen
      );
    }
  }
}

/// Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
// local
[[nodiscard]] std::string dns_fmt_ipv4_rdata(std::string pkt, int64_t off) {
  return al_cat(al_str(al_at(pkt, off)), ".", al_str(al_at(pkt, al_fx_add(off, int64_t{1}))), ".", al_str(al_at(pkt, al_fx_add(off, int64_t{2}))), ".", al_str(al_at(pkt, al_fx_add(off, int64_t{3}))));
}

/// Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code.
// local
[[nodiscard]] int64_t dns_hex_nib(int64_t nib) {
  if (nib < int64_t{10}) {
    return al_fx_add(int64_t{48}, nib);
  } else {
    return al_fx_add(int64_t{87}, nib);
  }
}

/// Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice.
// local
[[nodiscard]] std::string dns_hex16(int64_t v) {
  if (v < int64_t{16}) {
    return al_bytes_byte(dns_hex_nib(v));
  } else {
    const auto c0 = dns_hex_nib((al_shr(v, int64_t{12}) & int64_t{15}));
    const auto c1 = dns_hex_nib((al_shr(v, int64_t{8}) & int64_t{15}));
    const auto c2 = dns_hex_nib((al_shr(v, int64_t{4}) & int64_t{15}));
    const auto c3 = dns_hex_nib((v & int64_t{15}));
    const auto w4 = al_bytes_u32((c0 | (al_shl(c1, int64_t{8}) | (al_shl(c2, int64_t{16}) | al_shl(c3, int64_t{24})))));
    if (v >= int64_t{4096}) {
      return w4;
    } else if (v >= int64_t{256}) {
      return al_sub(w4, int64_t{1}, int64_t{4});
    } else {
      return al_sub(w4, int64_t{2}, int64_t{4});
    }
  }
}

/// Drop k leading elements from a list of 16-bit words.
// local
[[nodiscard]] std::vector<int64_t> dns_drop_words(std::vector<int64_t> ws, int64_t k) {
  if ((k <= int64_t{0}) || al_list_empty(ws)) {
    return ws;
  } else {
    return dns_drop_words(al_tail(ws), al_fx_sub(k, int64_t{1}));
  }
}

/// Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16).
// local
[[nodiscard]] std::vector<int64_t> dns_ipv6_words(std::string pkt, int64_t off, int64_t i, std::vector<int64_t> acc) {
  if (i >= int64_t{8}) {
    return al_reverse(acc);
  } else {
    return dns_ipv6_words(
      pkt,
      off,
      al_fx_add(i, int64_t{1}),
      al_cons(dns_read_u16(pkt, al_fx_add(off, al_fx_mul(i, int64_t{2}))), acc)
    );
  }
}

/// Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len).
// local
[[nodiscard]] ParsePosVal dns_ipv6_best_run(std::vector<int64_t> ws, int64_t i, int64_t cur_pos, int64_t cur_len, int64_t best_pos, int64_t best_len) {
  if (al_list_empty(ws)) {
    return ParsePosVal{best_pos, best_len};
  } else if (al_head(ws) == int64_t{0}) {
    const auto cp = ((cur_pos < int64_t{0}) ? i : cur_pos);
    const auto cl = al_fx_add(cur_len, int64_t{1});
    const auto better = ((cl >= int64_t{2}) && (cl > best_len));
    return dns_ipv6_best_run(
      al_tail(ws),
      al_fx_add(i, int64_t{1}),
      cp,
      cl,
      al_if(al_truthy(better), [&]() { return cp; }, [&]() { return best_pos; }),
      al_if(al_truthy(better), [&]() { return cl; }, [&]() { return best_len; })
    );
  } else {
    return dns_ipv6_best_run(
      al_tail(ws),
      al_fx_add(i, int64_t{1}),
      int64_t{-1},
      int64_t{0},
      best_pos,
      best_len
    );
  }
}

/// Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i.
// local
[[nodiscard]] std::string dns_fmt_ipv6_loop(std::vector<int64_t> ws, int64_t i, int64_t bpos, int64_t blen, std::vector<std::string> acc) {
  if ((i >= int64_t{8}) || al_list_empty(ws)) {
    return al_bytes_concat(al_reverse(acc));
  } else if ((blen >= int64_t{2}) && (i == bpos)) {
    return dns_fmt_ipv6_loop(
      dns_drop_words(ws, blen),
      al_fx_add(i, blen),
      bpos,
      blen,
      al_cons("::", acc)
    );
  } else {
    const auto need_sep = ((i > int64_t{0}) && (!((blen >= int64_t{2}) && (i == al_fx_add(bpos, blen)))));
    const auto grp = dns_hex16(al_head(ws));
    const auto acc1 = al_if(al_truthy(need_sep), [&]() { return al_cons(grp, al_cons(":", acc)); }, [&]() { return al_cons(grp, acc); });
    return dns_fmt_ipv6_loop(al_tail(ws), al_fx_add(i, int64_t{1}), bpos, blen, acc1);
  }
}

/// Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
// local
[[nodiscard]] std::string dns_fmt_ipv6_rdata(std::string pkt, int64_t off) {
  const auto ws = dns_ipv6_words(pkt, off, int64_t{0}, {});
  const auto br = dns_ipv6_best_run(ws, int64_t{0}, int64_t{-1}, int64_t{0}, int64_t{-1}, int64_t{0});
  return dns_fmt_ipv6_loop(ws, int64_t{0}, al_head(br), al_tail(br), {});
}

/// Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error.
// local
[[nodiscard]] int64_t dns_skip_rrs(std::string pkt, int64_t off, int64_t plen, int64_t rem) {
  if (rem <= int64_t{0}) {
    return off;
  } else {
    const auto off1 = dns_skip_name(pkt, off, off, plen, int64_t{0});
    if ((off1 < int64_t{0}) || (al_fx_add(off1, int64_t{10}) > plen)) {
      return int64_t{-1};
    } else {
      const auto rdlen = dns_read_u16(pkt, al_fx_add(off1, int64_t{8}));
      const auto next = al_fx_add(al_fx_add(off1, int64_t{10}), rdlen);
      if (next > plen) {
        return int64_t{-1};
      } else {
        return dns_skip_rrs(pkt, next, plen, al_fx_sub(rem, int64_t{1}));
      }
    }
  }
}

/// Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
/// Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
// local
[[nodiscard]] std::optional<DnsAnswersRes> dns_parse_answers(std::string pkt, int64_t off, int64_t plen, int64_t rem, int64_t want_qtype, std::vector<std::string> acc) {
  if (rem <= int64_t{0}) {
    return al_cons(off, al_reverse(acc));
  } else {
    const auto off1 = dns_skip_name(pkt, off, off, plen, int64_t{0});
    if ((off1 < int64_t{0}) || (al_fx_add(off1, int64_t{10}) > plen)) {
      return std::nullopt;
    } else {
      const auto rtype = dns_read_u16(pkt, off1);
      const auto rclass = dns_read_u16(pkt, al_fx_add(off1, int64_t{2}));
      const auto rdlen = dns_read_u16(pkt, al_fx_add(off1, int64_t{8}));
      const auto rdata = al_fx_add(off1, int64_t{10});
      const auto next = al_fx_add(rdata, rdlen);
      if (next > plen) {
        return std::nullopt;
      } else if ((rclass == int64_t{1}) && (rtype == int64_t{1}) && (!(rdlen == int64_t{4}))) {
        return std::nullopt;
      } else if ((rclass == int64_t{1}) && (rtype == int64_t{28}) && (!(rdlen == int64_t{16}))) {
        return std::nullopt;
      } else {
        const auto acc1 = [&]() -> AlVal {
          if ((rclass == int64_t{1}) &&
            (rtype == int64_t{1}) &&
            ((want_qtype == int64_t{0}) || (want_qtype == int64_t{1}))) {
            const auto ip = dns_fmt_ipv4_rdata(pkt, rdata);
            if (dns_str_mem_p(ip, acc)) {
              return acc;
            } else {
              return al_cons(ip, acc);
            }
          } else if ((rclass == int64_t{1}) &&
            (rtype == int64_t{28}) &&
            ((want_qtype == int64_t{0}) || (want_qtype == int64_t{28}))) {
            const auto ip = dns_fmt_ipv6_rdata(pkt, rdata);
            if (dns_str_mem_p(ip, acc)) {
              return acc;
            } else {
              return al_cons(ip, acc);
            }
          } else {
            return acc;
          }
        }();
        return dns_parse_answers(pkt, next, plen, al_fx_sub(rem, int64_t{1}), want_qtype, acc1);
      }
    }
  }
}

/// Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
/// Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
/// and truncated or malformed Answer, Authority, or Additional RRs.
// local
[[nodiscard]] std::optional<DnsParsedResp> dns_parse_response(std::string pkt, int64_t expected_txid, std::string expected_qname, int64_t want_qtype) {
  const auto plen = al_len(pkt);
  if (plen < int64_t{12}) {
    return std::nullopt;
  } else {
    const auto txid = dns_read_u16(pkt, int64_t{0});
    const auto flags = dns_read_u16(pkt, int64_t{2});
    if ((!(txid == expected_txid)) || ((flags & int64_t{32768}) == int64_t{0})) {
      return std::nullopt;
    } else if ((!((flags & int64_t{30720}) == int64_t{0})) ||
      (!((flags & int64_t{15}) == int64_t{0})) ||
      (!((flags & int64_t{512}) == int64_t{0}))) {
      return al_cons(al_sym("ok"), nullptr);
    } else {
      const auto qdcount = dns_read_u16(pkt, int64_t{4});
      const auto ancount = dns_read_u16(pkt, int64_t{6});
      const auto nscount = dns_read_u16(pkt, int64_t{8});
      const auto arcount = dns_read_u16(pkt, int64_t{10});
      const auto aoff = [&]() -> AlVal {
        if (qdcount == int64_t{0}) {
          return int64_t{12};
        } else if (qdcount == int64_t{1}) {
          const auto qend = dns_match_qname(
            pkt,
            int64_t{12},
            plen,
            expected_qname,
            int64_t{0},
            al_len(expected_qname)
          );
          if ((qend < int64_t{0}) || (al_fx_add(qend, int64_t{4}) > plen)) {
            return int64_t{-1};
          } else {
            const auto qtype = dns_read_u16(pkt, qend);
            const auto qclass = dns_read_u16(pkt, al_fx_add(qend, int64_t{2}));
            if ((qclass == int64_t{1}) && ((want_qtype == int64_t{0}) || (qtype == want_qtype))) {
              return al_fx_add(qend, int64_t{4});
            } else {
              return int64_t{-1};
            }
          }
        } else {
          return int64_t{-1};
        }
      }();
      const auto total_rrs = al_fx_add(ancount, al_fx_add(nscount, arcount));
      if ((aoff < int64_t{0}) || (al_fx_mul(total_rrs, int64_t{11}) > al_fx_sub(plen, aoff))) {
        return al_cons(al_sym("ok"), nullptr);
      } else {
        const auto ans = dns_parse_answers(pkt, aoff, plen, ancount, want_qtype, {});
        if (al_is_null(ans)) {
          return al_cons(al_sym("ok"), nullptr);
        } else if (dns_skip_rrs(pkt, al_head(ans), plen, al_fx_add(nscount, arcount)) < int64_t{0}) {
          return al_cons(al_sym("ok"), nullptr);
        } else {
          return al_cons(al_sym("ok"), al_tail(ans));
        }
      }
    }
  }
}

/// Parse one hexadecimal value in s[pos..end) into an i64.
// local
[[nodiscard]] int64_t dns_parse_hex_val(std::string s, int64_t pos, int64_t end, int64_t acc) {
  if (pos >= end) {
    return acc;
  } else {
    const auto c = al_at(s, pos);
    const auto d = [&]() -> AlVal {
      if ((c >= int64_t{48}) && (c <= int64_t{57})) {
        return al_fx_sub(c, int64_t{48});
      } else if ((c >= int64_t{97}) && (c <= int64_t{102})) {
        return al_fx_sub(c, int64_t{87});
      } else {
        return al_fx_sub(c, int64_t{55});
      }
    }();
    return dns_parse_hex_val(s, al_fx_add(pos, int64_t{1}), end, (al_shl(acc, int64_t{4}) | d));
  }
}

/// Prepend n zero 16-bit words onto acc.
// local
[[nodiscard]] std::vector<int64_t> dns_prepend_zeros(int64_t n, std::vector<int64_t> acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return dns_prepend_zeros(al_fx_sub(n, int64_t{1}), al_cons(int64_t{0}, acc));
  }
}

/// Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words.
// local
[[nodiscard]] std::vector<int64_t> dns_parse_ipv4_words(std::string s, int64_t pos, int64_t n) {
  const auto r0 = ipv4_parse_oct(s, pos, n, int64_t{0}, int64_t{0});
  if (al_is_null(r0)) {
    return std::vector<int64_t>{int64_t{0}, int64_t{0}};
  } else {
    const auto r1 = ipv4_parse_oct(s, al_fx_add(al_head(r0), int64_t{1}), n, int64_t{0}, int64_t{0});
    if (al_is_null(r1)) {
      return std::vector<int64_t>{int64_t{0}, int64_t{0}};
    } else {
      const auto r2 = ipv4_parse_oct(s, al_fx_add(al_head(r1), int64_t{1}), n, int64_t{0}, int64_t{0});
      if (al_is_null(r2)) {
        return std::vector<int64_t>{int64_t{0}, int64_t{0}};
      } else {
        const auto r3 = ipv4_parse_oct(s, al_fx_add(al_head(r2), int64_t{1}), n, int64_t{0}, int64_t{0});
        if (al_is_null(r3)) {
          return std::vector<int64_t>{int64_t{0}, int64_t{0}};
        } else {
          return std::vector<int64_t>{
            (al_shl(al_tail(r0), int64_t{8}) | al_tail(r1)),
            (al_shl(al_tail(r2), int64_t{8}) | al_tail(r3)),
          };
        }
      }
    }
  }
}

/// Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev).
// local
[[nodiscard]] std::pair<std::vector<int64_t>, std::vector<int64_t>> dns_parse_ipv6_groups(std::string s, int64_t pos, int64_t n, bool in_tail, std::vector<int64_t> head, std::vector<int64_t> tail) {
  if (pos >= n) {
    return std::pair<std::vector<int64_t>, std::vector<int64_t>>{head, tail};
  } else {
    const auto npos = ipv6_scan_hex_end(s, pos, n, int64_t{0});
    if (npos < int64_t{0}) {
      return std::pair<std::vector<int64_t>, std::vector<int64_t>>{head, tail};
    } else if ((npos < n) && (al_at(s, npos) == int64_t{46})) {
      const auto ws = dns_parse_ipv4_words(s, pos, n);
      const auto w0 = al_nth(int64_t{0}, ws);
      const auto w1 = al_nth(int64_t{1}, ws);
      if (in_tail) {
        return std::pair<std::vector<int64_t>, std::vector<int64_t>>{head, al_cons(w1, al_cons(w0, tail))};
      } else {
        return std::pair<std::vector<int64_t>, std::vector<int64_t>>{al_cons(w1, al_cons(w0, head)), tail};
      }
    } else {
      const auto w = dns_parse_hex_val(s, pos, npos, int64_t{0});
      const auto head1 = al_if(in_tail, [&]() { return head; }, [&]() { return al_cons(w, head); });
      const auto tail1 = al_if(in_tail, [&]() { return al_cons(w, tail); }, [&]() { return tail; });
      if (npos >= n) {
        return std::pair<std::vector<int64_t>, std::vector<int64_t>>{head1, tail1};
      } else if ((al_fx_add(npos, int64_t{1}) < n) &&
        (al_at(s, al_fx_add(npos, int64_t{1})) == int64_t{58})) {
        return dns_parse_ipv6_groups(s, al_fx_add(npos, int64_t{2}), n, true, head1, tail1);
      } else {
        return dns_parse_ipv6_groups(s, al_fx_add(npos, int64_t{1}), n, in_tail, head1, tail1);
      }
    }
  }
}

/// Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
/// without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
// local
[[nodiscard]] std::string dns_canonical_ip(std::string ip, bool is_v4, bool is_v6) {
  if (al_equal(ip, "localhost")) {
    return "127.0.0.1";
  } else if (is_v4) {
    const auto n = al_len(ip);
    if (ipv4_canonical_p(ip, int64_t{0}, n, true)) {
      return ip;
    } else {
      const auto os = ipv4_octets(ip, int64_t{0}, n, {});
      return al_cat(al_str(al_nth(int64_t{0}, os)), ".", al_str(al_nth(int64_t{1}, os)), ".", al_str(al_nth(int64_t{2}, os)), ".", al_str(al_nth(int64_t{3}, os)));
    }
  } else if (!is_v6) {
    return ip;
  } else if (al_equal(ip, "::1") || al_equal(ip, "::")) {
    return ip;
  } else {
    const auto n = al_len(ip);
    const auto starts_dc = ((n >= int64_t{2}) && (al_at_c<0>(ip) == int64_t{58}) && (al_at_c<1>(ip) == int64_t{58}));
    const auto parsed = al_if(al_truthy(starts_dc), [&]() { return dns_parse_ipv6_groups(ip, int64_t{2}, n, true, {}, {}); }, [&]() { return dns_parse_ipv6_groups(ip, int64_t{0}, n, false, {}, {}); });
    const auto head = al_reverse(al_head(parsed));
    const auto tail = al_reverse(al_tail(parsed));
    const auto zcnt = al_fx_sub(int64_t{8}, al_fx_add(al_len(head), al_len(tail)));
    const auto ws = al_append(head, dns_prepend_zeros(zcnt, tail));
    const auto br = dns_ipv6_best_run(ws, int64_t{0}, int64_t{-1}, int64_t{0}, int64_t{-1}, int64_t{0});
    return dns_fmt_ipv6_loop(ws, int64_t{0}, al_head(br), al_tail(br), {});
  }
}

/// Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums.
// local
[[nodiscard]] int64_t dns_clamp_timeout(int64_t timeout_ms, int64_t default_ms) {
  if (timeout_ms <= int64_t{0}) {
    return default_ms;
  } else if (timeout_ms > int64_t{86400000}) {
    return int64_t{86400000};
  } else {
    return timeout_ms;
  }
}

/// Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
/// Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
/// the queried server so spoofed traffic from unrelated ports cannot abort the query early.
// local
// effects: !io
[[nodiscard]] std::vector<std::string> dns_recv_loop(int64_t fd, int64_t txid, std::string qname, int64_t qtype, std::string server_ip, int64_t server_port, int64_t deadline_ns, int64_t skips_left) {
  const auto now = al_sys_time_ns();
  const auto rem_ns = al_fx_sub(deadline_ns, now);
  if ((rem_ns <= int64_t{0}) || (skips_left <= int64_t{0})) {
    return {};
  } else {
    const auto rem_ms0 = al_fx_div(al_fx_add(rem_ns, int64_t{999999}), int64_t{1000000});
    const auto rem_ms = al_if((rem_ms0 < int64_t{1}), [&]() { return int64_t{1}; }, [&]() { return rem_ms0; });
    const auto rec = acr_udp_recv_from_opt(fd, int64_t{4096}, rem_ms);
    if (al_is_null(rec)) {
      return {};
    } else {
      const auto peer_ip = al_nth(int64_t{1}, rec);
      const auto peer_port = al_nth(int64_t{2}, rec);
      if ((!(al_equal(peer_ip, server_ip))) || (!(peer_port == server_port))) {
        return dns_recv_loop(fd, txid, qname, qtype, server_ip, server_port, deadline_ns, skips_left);
      } else {
        const auto parsed = dns_parse_response(al_head(rec), txid, qname, qtype);
        if (al_is_pair(parsed)) {
          return al_tail(parsed);
        } else {
          return dns_recv_loop(
            fd,
            txid,
            qname,
            qtype,
            server_ip,
            server_port,
            deadline_ns,
            al_fx_sub(skips_left, int64_t{1})
          );
        }
      }
    }
  }
}

/// Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
/// Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
// effects: !io
[[nodiscard]] std::vector<std::string> acr_dns_query_server(std::string host, std::string server_ip, int64_t server_port, int64_t qtype, int64_t timeout_ms) {
  if ((server_port < int64_t{1}) ||
    (server_port > int64_t{65535}) ||
    (qtype < int64_t{0}) ||
    (qtype > int64_t{65535})) {
    return {};
  } else {
    const auto is_v4 = ipv4_literal_p(server_ip);
    const auto is_v6 = al_if(al_truthy(is_v4), [&]() { return nullptr; }, [&]() { return ipv6_literal_p(server_ip); });
    const auto srv_ok = al_or(
      is_v4,
      [&]() -> AlVal {
        return al_or(is_v6, [&]() -> AlVal { return al_equal(server_ip, "localhost"); });
      }
    );
    if (!al_truthy(srv_ok)) {
      return {};
    } else {
      const auto qname = dns_encode_qname(host);
      if (al_is_null(qname)) {
        return {};
      } else {
        const auto tmo = dns_clamp_timeout(timeout_ms, int64_t{2000});
        const auto now = al_sys_time_ns();
        const auto txid0 = ((al_shr(now, int64_t{4}) | al_shr(now, int64_t{20})) & int64_t{65535});
        const auto txid = al_if((txid0 == int64_t{0}), [&]() { return int64_t{1}; }, [&]() { return txid0; });
        const auto pkt = dns_build_query_qname(txid, (*qname), qtype);
        const auto canon_srv = dns_canonical_ip(server_ip, al_truthy(is_v4), al_truthy(is_v6));
        const auto bind_host = (al_truthy(is_v6) ? "::" : "0.0.0.0");
        const auto bp = acr_udp_bind_opt(bind_host, int64_t{0});
        if (al_is_null(bp)) {
          return {};
        } else {
          const auto fd = al_head(bp);
          const auto sent = acr_udp_send_to_opt(fd, canon_srv, server_port, pkt, tmo);
          if (al_is_null(sent) || (!(sent == al_len(pkt)))) {
            (void)(acr_udp_close(fd));
            return {};
          } else {
            const auto res = dns_recv_loop(
              fd,
              txid,
              (*qname),
              qtype,
              canon_srv,
              server_port,
              al_fx_add(al_sys_time_ns(), al_fx_mul(tmo, int64_t{1000000})),
              int64_t{256}
            );
            (void)(acr_udp_close(fd));
            return res;
          }
        }
      }
    }
  }
}

/// Collect elements of ys not present in xs or acc (in reverse order).
// local
[[nodiscard]] std::vector<std::string> dns_merge_filter(std::vector<std::string> xs, std::vector<std::string> ys, std::vector<std::string> acc) {
  if (al_list_empty(ys)) {
    return al_reverse(acc);
  } else if (dns_str_mem_p(al_head(ys), xs) || dns_str_mem_p(al_head(ys), acc)) {
    return dns_merge_filter(xs, al_tail(ys), acc);
  } else {
    return dns_merge_filter(xs, al_tail(ys), al_cons(al_head(ys), acc));
  }
}

/// Append elements of ys not already in xs (preserving order in linear time).
// local
[[nodiscard]] std::vector<std::string> dns_merge_ips(std::vector<std::string> xs, std::vector<std::string> ys) {
  if (al_list_empty(ys)) {
    return xs;
  } else if (al_list_empty(xs)) {
    return dns_merge_filter({}, ys, {});
  } else {
    const auto extra = dns_merge_filter(xs, ys, {});
    if (al_list_empty(extra)) {
      return xs;
    } else {
      return al_append(xs, extra);
    }
  }
}

/// Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums.
// local
[[nodiscard]] int64_t dns_slot_timeout_ms(int64_t rem_ns, int64_t slots) {
  const auto rem_ms = al_fx_div(al_fx_add(rem_ns, int64_t{999999}), int64_t{1000000});
  const auto s = ((slots < int64_t{1}) ? int64_t{1} : slots);
  const auto per = al_fx_div(al_fx_add(rem_ms, al_fx_sub(s, int64_t{1})), s);
  if (per < int64_t{1}) {
    return int64_t{1};
  } else {
    return per;
  }
}

/// Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
/// splitting the remaining timeout budget across all remaining servers so failover can proceed.
// local
// effects: !io
[[nodiscard]] std::vector<std::string> dns_try_servers(std::string host, std::vector<std::string> servers, int64_t deadline_ns) {
  if (al_list_empty(servers)) {
    return {};
  } else {
    const auto rem_ns = al_fx_sub(deadline_ns, al_sys_time_ns());
    if (rem_ns <= int64_t{0}) {
      return {};
    } else {
      const auto nsrv = al_len(servers);
      const auto slots4 = al_fx_mul(nsrv, int64_t{2});
      const auto per_ms = dns_slot_timeout_ms(rem_ns, slots4);
      const auto srv = al_head(servers);
      const auto ips4 = acr_dns_query_server(host, srv, int64_t{53}, int64_t{1}, per_ms);
      const auto rem2_ns = al_fx_sub(deadline_ns, al_sys_time_ns());
      const auto slots6 = al_fx_sub(slots4, int64_t{1});
      const auto ips6 = [&]() -> AlVal {
        if (rem2_ns > int64_t{0}) {
          return acr_dns_query_server(
            host,
            srv,
            int64_t{53},
            int64_t{28},
            dns_slot_timeout_ms(rem2_ns, slots6)
          );
        } else {
          return nullptr;
        }
      }();
      const auto merged = dns_merge_ips(ips4, ips6);
      if (al_is_pair(merged)) {
        return merged;
      } else {
        return dns_try_servers(host, al_tail(servers), deadline_ns);
      }
    }
  }
}

/// Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
/// Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
// effects: (!io !fs-ro !try)
[[nodiscard]] std::vector<std::string> acr_dns_resolve(std::string host, int64_t timeout_ms) {
  const auto hlen = al_len(host);
  if ((hlen <= int64_t{0}) ||
    (hlen > int64_t{254}) ||
    (!(dns_bytes_clean_p(host, int64_t{0}, hlen)))) {
    return {};
  } else if (ipv4_literal_p(host) || ipv6_literal_p(host)) {
    return std::vector<std::string>{host};
  } else {
    const auto from_hosts = dns_lookup_hosts(host);
    if (al_is_pair(from_hosts)) {
      return from_hosts;
    } else {
      const auto servers = dns_parse_resolv_conf();
      if (al_list_empty(servers)) {
        return {};
      } else {
        const auto tmo = dns_clamp_timeout(timeout_ms, int64_t{3000});
        return dns_try_servers(
          host,
          servers,
          al_fx_add(al_sys_time_ns(), al_fx_mul(tmo, int64_t{1000000}))
        );
      }
    }
  }
}

/// Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
/// socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
/// Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
/// regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
/// out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
/// block the worker on disk reads, as with any sendfile(2) server.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<int64_t> acr_net_sendfile(int64_t fd, std::string path, int64_t offset, int64_t count, int64_t timeout_ms) {
  return acr_net_sendfile_with_head(fd, "", path, offset, count, timeout_ms);
}

/// Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
/// it shares packets with the file bytes. head is only written once path proved to be a regular file
/// holding count bytes past offset. Returns head length plus file bytes sent, or nil.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<int64_t> acr_net_sendfile_with_head(int64_t fd, std::string head, std::string path, int64_t offset, int64_t count, int64_t timeout_ms) {
  const auto r = acr_net_sendfile_status(fd, head, path, offset, count, timeout_ms);
  if ((!al_is_null(r)) && (r < int64_t{0})) {
    return std::nullopt;
  } else {
    return al_narrow<std::optional<int64_t>>(r);
  }
}

/// Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
/// returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
/// offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
/// error response, or nil when the socket fails, times out or the actor is killed.
// effects: (!io !fs-ro)
[[nodiscard]] std::optional<int64_t> acr_net_sendfile_status(int64_t fd, std::string head, std::string path, int64_t offset, int64_t count, int64_t timeout_ms) {
  if ((offset < int64_t{0}) || (al_len(path) == int64_t{0})) {
    return int64_t{-1};
  } else {
    return _x_acr_rt_tcp_sendfile(
      fd,
      std::make_tuple(int64_t{1}, path, offset, count, head),
      timeout_ms
    );
  }
}

/// Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
/// dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
/// infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
/// EOF first), or nil on error, timeout or a kill of the relaying actor.
// effects: !io
[[nodiscard]] std::optional<int64_t> acr_net_splice(int64_t src_fd, int64_t dst_fd, int64_t count, int64_t timeout_ms) {
  if (src_fd == dst_fd) {
    return std::nullopt;
  } else {
    return _x_acr_rt_tcp_write(
      dst_fd,
      std::vector<AlVal>{int64_t{2}, "", src_fd, count, ""},
      timeout_ms
    );
  }
}

/// Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
/// errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
/// This does not select the backend; use acr-net-uring-shards to check what is running.
// effects: !io
[[nodiscard]] int64_t acr_net_uring_probe() {
  const auto r = _x_acr_rt_tcp_write(
    int64_t{0},
    std::vector<AlVal>{int64_t{3}, "", int64_t{0}, int64_t{0}, ""},
    int64_t{0}
  );
  if (al_is_null(r)) {
    return int64_t{-38};
  } else {
    return (*r);
  }
}

/// Count active io_uring shards without initializing the reactor (0 = inactive or all epoll).
// effects: !io
[[nodiscard]] int64_t acr_net_uring_shards() {
  const auto r = _x_acr_rt_tcp_write(
    int64_t{0},
    std::vector<AlVal>{int64_t{4}, "", int64_t{0}, int64_t{0}, ""},
    int64_t{0}
  );
  if (al_is_null(r)) {
    return int64_t{0};
  } else {
    return (*r);
  }
}

}  // namespace acr_net

