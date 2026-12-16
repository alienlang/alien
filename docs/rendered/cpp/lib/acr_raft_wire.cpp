// [Alien pure view (cpp) | 36 fns, 1 structs | 0 effectful]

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
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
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

namespace acr_raft_wire {

// export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, fastputappend, make-fastputappend, fastputappend-a, fastputappend-b, fastputappend-c, fastputappend-key, fastputappend-val, pack-put-append, fpa-from, fpa-to, fpa-term, fpa-prev, fpa-round, fpa-commit, fpa-prev-term, alive-bit-p, alive-mask-all, alive-mask-set, alive-all, apply-command-res, config-cmd-p, apply-cfg-cmd, count-replicated-voters, init-leader-maps-voters, count-votes-voters, count-acked-voters, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, election-ticks-calc, node-group, chaos-hit, fill-groups-ids

// namespace rs = acr_raft_store  (import acr_raft_store)

/// Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
using PackedAppend = std::pair<int64_t, int64_t>;

/// Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops.
struct FastPutAppend {
  int64_t a;
  int64_t b;
  int64_t c;
  std::string key;
  std::string val;
};

[[nodiscard]] inline FastPutAppend make_fastputappend(int64_t a, int64_t b, int64_t c, std::string key, std::string val) {
  return FastPutAppend{std::move(a), std::move(b), std::move(c), std::move(key), std::move(val)};
}

/// Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
/// A field outside its unsigned range selects the regular, full-width RPC instead.
[[nodiscard]] std::optional<PackedAppend> pack_append(int64_t from, int64_t to, int64_t term, bool ok, int64_t idx, int64_t round) {
  if ((from >= int64_t{0}) &&
    (from < int64_t{1024}) &&
    (to >= int64_t{0}) &&
    (to < int64_t{1024}) &&
    (term >= int64_t{0}) &&
    (term < int64_t{549755813888LL}) &&
    (idx >= int64_t{0}) &&
    (idx < int64_t{536870912}) &&
    (round >= int64_t{0}) &&
    (round < int64_t{536870912})) {
    return al_cons((al_shl(term, int64_t{21}) | (al_shl(to, int64_t{11}) | (al_shl(from, int64_t{1}) | (ok ? int64_t{1} : int64_t{0})))), (al_shl(idx, int64_t{29}) | round));
  } else {
    return std::nullopt;
  }
}

/// Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range.
[[nodiscard]] std::optional<FastPutAppend> pack_put_append(int64_t from, int64_t to, int64_t term, int64_t prev, int64_t prev_term, int64_t leader_commit, int64_t round, std::string key, std::string val) {
  if ((from >= int64_t{0}) &&
    (from < int64_t{1024}) &&
    (to >= int64_t{0}) &&
    (to < int64_t{1024}) &&
    (term >= int64_t{0}) &&
    (term < int64_t{549755813888LL}) &&
    (prev >= int64_t{0}) &&
    (prev < int64_t{536870912}) &&
    (round >= int64_t{0}) &&
    (round < int64_t{536870912}) &&
    (leader_commit >= int64_t{0}) &&
    (leader_commit < int64_t{536870912}) &&
    (prev_term >= int64_t{0}) &&
    (prev_term < int64_t{536870912})) {
    return make_fastputappend(
      (al_shl(term, int64_t{20}) | (al_shl(to, int64_t{10}) | from)),
      (al_shl(prev, int64_t{29}) | round),
      (al_shl(leader_commit, int64_t{29}) | prev_term),
      key,
      val
    );
  } else {
    return std::nullopt;
  }
}

/// Recover source replica id from FastPutAppend word a.
[[nodiscard]] int64_t fpa_from(int64_t a) {
  return (a & int64_t{1023});
}

/// Recover destination replica id from FastPutAppend word a.
[[nodiscard]] int64_t fpa_to(int64_t a) {
  return (al_shr(a, int64_t{10}) & int64_t{1023});
}

/// Recover leader term (also the single entry's term) from FastPutAppend word a.
[[nodiscard]] int64_t fpa_term(int64_t a) {
  return al_shr(a, int64_t{20});
}

/// Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b.
[[nodiscard]] int64_t fpa_prev(int64_t b) {
  return al_shr(b, int64_t{29});
}

/// Recover leader heartbeat round from FastPutAppend word b.
[[nodiscard]] int64_t fpa_round(int64_t b) {
  return (b & int64_t{536870911});
}

/// Recover leader commit-index from FastPutAppend word c.
[[nodiscard]] int64_t fpa_commit(int64_t c) {
  return al_shr(c, int64_t{29});
}

/// Recover prev-term from FastPutAppend word c.
[[nodiscard]] int64_t fpa_prev_term(int64_t c) {
  return (c & int64_t{536870911});
}

/// True when node id is in [0, 59] and its bit is set in alive-mask.
[[nodiscard]] bool alive_bit_p(int64_t mask, int64_t id) {
  return ((id >= int64_t{0}) &&
    (id < int64_t{59}) &&
    (!((mask & al_shl(int64_t{1}, id)) == int64_t{0})));
}

/// Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids.
[[nodiscard]] int64_t alive_mask_all(int64_t n) {
  const auto k = [&]() -> AlVal {
    if (n > int64_t{59}) {
      return int64_t{59};
    } else if (n < int64_t{0}) {
      return int64_t{0};
    } else {
      return n;
    }
  }();
  return al_fx_sub(al_shl(int64_t{1}, k), int64_t{1});
}

/// Update bit id in alive-mask when id is in [0, 59].
[[nodiscard]] int64_t alive_mask_set(int64_t mask, int64_t id, bool alive) {
  if ((id < int64_t{0}) || (id >= int64_t{59})) {
    return mask;
  } else {
    const auto bit = al_shl(int64_t{1}, id);
    if (alive) {
      return (mask | bit);
    } else {
      return (mask & (bit ^ int64_t{-1}));
    }
  }
}

/// Recover the original follower id for the leader's per-peer progress table.
[[nodiscard]] int64_t packed_from(int64_t word) {
  return (al_shr(word, int64_t{1}) & int64_t{1023});
}

/// Recover the destination id so the router can enforce topology and chaos.
[[nodiscard]] int64_t packed_to(int64_t word) {
  return (al_shr(word, int64_t{11}) & int64_t{1023});
}

/// Recover the full packed term so stale replies cannot advance commit.
[[nodiscard]] int64_t packed_term(int64_t word) {
  return al_shr(word, int64_t{21});
}

/// Recover the acceptance flag; failed replies drive replication backoff.
[[nodiscard]] bool packed_ok(int64_t word) {
  return ((word & int64_t{1}) == int64_t{1});
}

/// Recover the follower's acknowledged or hinted index.
[[nodiscard]] int64_t packed_match(int64_t word) {
  return al_shr(word, int64_t{29});
}

/// Recover the round for quorum-confirmed leader contact and ReadIndex.
[[nodiscard]] int64_t packed_round(int64_t word) {
  return (word & int64_t{536870911});
}

/// Logical clock period in milliseconds: one heartbeat per tick on leaders.
[[nodiscard]] int64_t tick_ms() {
  return int64_t{25};
}

/// Maximum number of entries shipped in one AppendEntries RPC.
[[nodiscard]] int64_t max_batch() {
  return int64_t{128};
}

/// Applied entries retained past the snapshot before automatic compaction triggers.
[[nodiscard]] int64_t compact_threshold() {
  return int64_t{256};
}

/// Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers).
[[nodiscard]] int64_t min_election_ticks() {
  return int64_t{6};
}

/// Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
/// multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
[[nodiscard]] int64_t min_election_ticks_for(bool has_store) {
  if (has_store) {
    return int64_t{10};
  } else {
    return int64_t{6};
  }
}

/// Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory).
[[nodiscard]] int64_t election_stagger_for(bool has_store) {
  if (has_store) {
    return int64_t{4};
  } else {
    return int64_t{2};
  }
}

/// Return the partition label of one node id (default 0).
[[nodiscard]] int64_t node_group(std::unordered_map<int64_t, int64_t> groups, int64_t id) {
  return al_narrow<int64_t>(al_map_get_or(groups, id, int64_t{0}));
}

/// Return true when a chaos period is enabled and divides the message counter.
[[nodiscard]] bool chaos_hit(int64_t every, int64_t counter) {
  return ((every > int64_t{0}) && (al_mod(counter, every) == int64_t{0}));
}

/// Set every node in ids to one partition label.
[[nodiscard]] std::unordered_map<int64_t, int64_t> fill_groups_ids(std::vector<int64_t> ids, int64_t label, std::unordered_map<int64_t, int64_t> groups) {
  if (al_list_empty(ids)) {
    return groups;
  } else {
    return fill_groups_ids(al_tail(ids), label, al_put(groups, al_head(ids), label));
  }
}

/// Mark node ids [id, n) alive in a liveness map.
[[nodiscard]] std::unordered_map<int64_t, bool> alive_all(int64_t id, int64_t n, std::unordered_map<int64_t, bool> acc) {
  if (id >= n) {
    return acc;
  } else {
    return alive_all(al_fx_add(id, int64_t{1}), n, al_put(acc, id, true));
  }
}

/// Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe).
[[nodiscard]] int64_t election_ticks_calc(int64_t id, int64_t term, int64_t n, bool has_store) {
  const auto slots = ((n > int64_t{0}) ? n : int64_t{1});
  const auto r0 = al_mod((id & int64_t{1152921504606846975LL}), slots);
  const auto r1 = al_mod((term & int64_t{1152921504606846975LL}), slots);
  return al_fx_add(min_election_ticks_for(has_store), al_fx_mul(election_stagger_for(has_store), al_mod(al_fx_add(r0, al_fx_mul(int64_t{3}, r1)), slots)));
}

/// Apply one replicated key/value command atomically, returning updated map and CAS status.
[[nodiscard]] std::pair<std::unordered_map<std::string, std::string>, bool> apply_command_res(std::unordered_map<std::string, std::string> kv, std::tuple<AlSym, std::string, std::string, std::string> cmd) {
  const auto tag = al_at_c<0>(cmd);
  const auto key = al_at_c<1>(cmd);
  if (al_eq(tag, al_sym("put"))) {
    return std::pair<std::unordered_map<std::string, std::string>, bool>{al_put(kv, key, al_at_c<2>(cmd)), true};
  } else if (al_eq(tag, al_sym("del"))) {
    return std::pair<std::unordered_map<std::string, std::string>, bool>{al_if(al_has(kv, key), [&]() { return al_del(kv, key); }, [&]() { return kv; }), true};
  } else if (al_eq(tag, al_sym("cas"))) {
    if (al_has(kv, key) && al_equal(al_get(kv, key), al_at_c<2>(cmd))) {
      return std::pair<std::unordered_map<std::string, std::string>, bool>{al_put(kv, key, al_at_c<3>(cmd)), true};
    } else {
      return std::pair<std::unordered_map<std::string, std::string>, bool>{kv, nullptr};
    }
  } else {
    return std::pair<std::unordered_map<std::string, std::string>, bool>{kv, true};
  }
}

/// True when command cmd is a Raft §6 membership configuration entry.
[[nodiscard]] bool config_cmd_p(std::tuple<AlSym, std::string, std::string, std::string> cmd) {
  const auto tag = al_at_c<0>(cmd);
  return (al_eq(tag, al_sym("cfg-add")) || al_eq(tag, al_sym("cfg-rem")));
}

/// Apply one config entry to voter list vs.
[[nodiscard]] std::vector<int64_t> apply_cfg_cmd(std::vector<int64_t> vs, std::tuple<AlSym, std::string, std::string, std::string> cmd) {
  const auto tag = al_at_c<0>(cmd);
  const auto nid = rs::parse_node_id(al_at_c<1>(cmd));
  if (nid < int64_t{0}) {
    return vs;
  } else if (al_eq(tag, al_sym("cfg-add"))) {
    return rs::voters_add(vs, nid);
  } else if (al_eq(tag, al_sym("cfg-rem"))) {
    return rs::voters_rem(vs, nid);
  } else {
    return vs;
  }
}

/// Count voters in vs whose match-index is at least idx (leader counts itself only if in vs).
[[nodiscard]] int64_t count_replicated_voters(std::vector<int64_t> vs, int64_t idx, int64_t leader_id, int64_t leader_last, std::unordered_map<int64_t, int64_t> match_map, int64_t acc) {
  if (al_list_empty(vs)) {
    return acc;
  } else {
    const auto id = al_head(vs);
    const auto mi = al_if((id == leader_id), [&]() { return leader_last; }, [&]() { return al_map_get_or(match_map, id, int64_t{0}); });
    return count_replicated_voters(
      al_tail(vs),
      idx,
      leader_id,
      leader_last,
      match_map,
      al_if((mi >= idx), [&]() { return al_fx_add(acc, int64_t{1}); }, [&]() { return acc; })
    );
  }
}

/// Initialize leader next-index and match-index maps for every voter in vs.
[[nodiscard]] std::pair<std::unordered_map<int64_t, int64_t>, std::unordered_map<int64_t, int64_t>> init_leader_maps_voters(std::vector<int64_t> vs, int64_t next_val, std::unordered_map<int64_t, int64_t> ni, std::unordered_map<int64_t, int64_t> mi) {
  if (al_list_empty(vs)) {
    return std::pair<std::unordered_map<int64_t, int64_t>, std::unordered_map<int64_t, int64_t>>{ni, mi};
  } else {
    return init_leader_maps_voters(
      al_tail(vs),
      next_val,
      al_put(ni, al_head(vs), next_val),
      al_put(mi, al_head(vs), int64_t{0})
    );
  }
}

/// Count votes granted by members of vs.
[[nodiscard]] int64_t count_votes_voters(std::vector<int64_t> vs, std::unordered_map<int64_t, bool> votes, int64_t acc) {
  if (al_list_empty(vs)) {
    return acc;
  } else {
    return count_votes_voters(
      al_tail(vs),
      votes,
      al_if(al_truthy(al_map_get_or(votes, al_head(vs), nullptr)), [&]() { return al_fx_add(acc, int64_t{1}); }, [&]() { return acc; })
    );
  }
}

/// Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round.
[[nodiscard]] int64_t count_acked_voters(std::vector<int64_t> vs, int64_t self_id, std::unordered_map<int64_t, int64_t> acked, int64_t round, int64_t acc) {
  if (al_list_empty(vs)) {
    return acc;
  } else {
    const auto id = al_head(vs);
    return count_acked_voters(
      al_tail(vs),
      self_id,
      acked,
      round,
      al_if(((id == self_id) || (al_map_get_or(acked, id, int64_t{0}) >= round)), [&]() { return al_fx_add(acc, int64_t{1}); }, [&]() { return acc; })
    );
  }
}

}  // namespace acr_raft_wire

