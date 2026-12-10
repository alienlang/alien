// [Alien pure view (cpp) | 48 fns, 0 structs | 0 effectful]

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

using AlMap = std::unordered_map<AlVal, AlVal>;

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

[[nodiscard]] std::tuple<bool, int64_t> xav_a64_tc_base_off(int64_t base, XaiIntIntMap tc_ptrs);
[[nodiscard]] int64_t xav_a64_dead_bits(int64_t m);
[[nodiscard]] std::string xav_a64_unwind_deliver_err(auto tgt, std::vector<AlVal> st);
[[nodiscard]] std::vector<AlVal> xav_a64_hdlv_post(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst);
[[nodiscard]] int64_t xav_a64_hdlv_dead(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] bool xav_a64_hdlv_revive_p(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] int64_t xav_a64_hdlv_next(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] bool xav_a64_hdlv_mv_store_p(std::vector<AlVal> ins, std::vector<AlVal> st);
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_hdlv_loads(std::vector<AlVal> ins, std::vector<AlVal> st, auto fresh, int64_t mr, int64_t cr);
[[nodiscard]] int64_t xav_a64_hdlv_flags(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);

/// True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
/// `crec-m`).
// local
[[nodiscard]] bool xav_a64_unk_ptr_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r >= int64_t{0}) &&
    (r < int64_t{31}) &&
    (!(((al_at_c<16>(st) | (al_at_c<17>(st) | (al_at_c<18>(st) | al_at_c<19>(st)))) & xav_bit(r)) == int64_t{0})));
}

/// True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
// local
[[nodiscard]] bool xav_a64_tc_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r == int64_t{28}) || al_has(al_at_c<14>(st), r));
}

/// True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
/// context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
/// reads is unknown, so it may hold a saved frame link or a private TC word.
// local
[[nodiscard]] bool xav_a64_frame_addr_reg_p(int64_t r, std::vector<AlVal> st) {
  return ((r == int64_t{31}) ||
    (r == int64_t{29}) ||
    xav_a64_tc_reg_p(r, st) ||
    al_has(al_at_c<15>(st), r) ||
    xav_a64_unk_ptr_reg_p(r, st));
}

/// True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
/// the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
/// and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
/// [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
/// (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
/// the stack limit 504, the catch-record and arena stacks.
// local
[[nodiscard]] bool xav_a64_tc_plain_span_p(int64_t lo, int64_t hi) {
  return ((lo < hi) &&
    (((lo >= int64_t{144}) && (hi <= int64_t{176})) ||
      ((lo >= int64_t{200}) && (hi <= int64_t{208})) ||
      ((lo >= int64_t{216}) && (hi <= int64_t{224})) ||
      ((lo >= int64_t{232}) && (hi <= int64_t{264})) ||
      ((lo >= int64_t{320}) && (hi <= int64_t{344})) ||
      ((lo >= int64_t{496}) && (hi <= int64_t{504})) ||
      ((lo >= int64_t{512}) && (hi <= int64_t{8704})) ||
      ((lo >= int64_t{65496}) && (hi <= int64_t{65504}))));
}

/// True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
/// `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
// local
[[nodiscard]] bool xav_a64_tc_plain_load_p(std::vector<AlVal> ins, int64_t toff) {
  const auto lo = al_fx_add(toff, xav_a64_load_off(ins));
  return xav_a64_tc_plain_span_p(lo, al_fx_add(lo, xav_a64_load_width(al_head(ins))));
}

/// Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
/// `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
/// or 0 otherwise.
[[nodiscard]] int64_t xav_t2_fn_in_bytes(auto fent, auto lmod) {
  const auto raw_lmod = xav_a64_csp_raw_lmod(lmod);
  if (al_is_null(raw_lmod) || (!(al_is_pair(fent) && (xav_list_len(fent) == int64_t{7})))) {
    return int64_t{0};
  } else {
    const auto t2 = xav_t2_find_section(al_nth(int64_t{6}, fent));
    if (al_is_pair(t2) &&
      (xav_list_len(t2) == int64_t{7}) &&
      al_truthy(fixnump(al_nth(int64_t{3}, t2))) &&
      (al_nth(int64_t{3}, t2) > int64_t{0}) &&
      (al_nth(int64_t{3}, t2) <= int64_t{4096})) {
      return al_fx_mul(int64_t{8}, al_nth(int64_t{3}, t2));
    } else {
      return int64_t{0};
    }
  }
}

/// Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
[[nodiscard]] AlVal xav_t2_in_bytes_map(auto fents, auto lmod, auto acc) {
  if (al_is_null(lmod) || (!al_is_pair(fents))) {
    return acc;
  } else {
    const auto fe = al_head(fents);
    const auto nb = xav_t2_fn_in_bytes(fe, lmod);
    return xav_t2_in_bytes_map(
      al_tail(fents),
      lmod,
      al_if(((nb > int64_t{0}) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_put(acc, al_nth(int64_t{0}, fe), nb); }, [&]() { return acc; })
    );
  }
}

/// Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
/// follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
/// caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
/// a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
/// spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
/// caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
/// with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
/// xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
/// register-offset load with an x28 or TC pointer base or index); 0 neither.
// local
[[nodiscard]] int64_t xav_a64_link_load_kind(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t t2_in_b) {
  const auto op = al_head(ins);
  const auto w = xav_a64_load_width(op);
  const auto di = xav_a64_dyn_index(ins);
  if (w == int64_t{0}) {
    return int64_t{0};
  } else if (di >= int64_t{0}) {
    const auto b = xav_i2(ins);
    const auto ix = al_if((di < int64_t{31}), [&]() { return di; }, [&]() { return int64_t{-1}; });
    if (xav_a64_tc_reg_p(b, st) || ((ix >= int64_t{0}) && xav_a64_tc_reg_p(ix, st))) {
      return int64_t{2};
    } else if (xav_a64_frame_addr_reg_p(b, st) ||
      ((ix >= int64_t{0}) && xav_a64_frame_addr_reg_p(ix, st))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else {
    const auto b = [&]() -> AlVal {
      if (al_eq(op, al_sym("ldp-off")) ||
        al_eq(op, al_sym("ldp-post")) ||
        al_eq(op, al_sym("ldp-d-off")) ||
        al_eq(op, al_sym("ldp-q-off"))) {
        return xav_i3(ins);
      } else {
        return xav_i2(ins);
      }
    }();
    const auto off = xav_a64_load_off(ins);
    const auto [is_stk, boff] = xav_a64_stk_base_off(b, st);
    const auto [is_tc, toff] = xav_a64_tc_base_off(b, al_at_c<14>(st));
    if (al_truthy(is_stk)) {
      const auto lo = al_fx_add(boff, off);
      const auto hi = al_fx_add(lo, w);
      if (((hi > int64_t{0}) && ((lo < int64_t{0}) || (hi > t2_in_b))) ||
        (lo < al_at_c<0>(st)) ||
        (al_truthy(al_at_c<2>(st)) &&
          (lo < al_fx_add(al_at_c<3>(st), int64_t{8})) &&
          (hi > al_at_c<3>(st))) ||
        al_truthy(xav_a64_word_bit_overlap_p(al_at_c<23>(st), lo, hi, int64_t{4}))) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_truthy(is_tc)) {
      if (xav_a64_tc_plain_load_p(ins, toff)) {
        return int64_t{0};
      } else {
        return int64_t{2};
      }
    } else if ((b == int64_t{29}) || xav_a64_unk_ptr_reg_p(b, st)) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  }
}

/// True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
/// frame or TC address that no register map follows.
[[nodiscard]] bool xav_a64_link_load_p(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t t2_in_b) {
  return (!(xav_a64_link_load_kind(ins, st, t2_in_b) == int64_t{0}));
}

/// GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
/// load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
/// neither written through, stored, moved into an FP/SIMD register nor returned.
[[nodiscard]] int64_t xav_a64_link_taint_mask(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t wmask, int64_t t2_in_b) {
  if ((!((wmask & int64_t{536870911}) == int64_t{0})) && xav_a64_link_load_p(ins, st, t2_in_b)) {
    return (wmask & int64_t{536870911});
  } else {
    return int64_t{0};
  }
}

/// True when `op` loads an FP/SIMD register (single, pair or register-offset).
// local
[[nodiscard]] bool xav_a64_fp_load_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off"))) {
    return true;
  } else {
    return false;
  }
}

/// Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
[[nodiscard]] bool xav_a64_d4a_priv_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mrs-sysreg")) || al_equal(xar_case_k, al_sym("msr-sysreg")) || al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc")) || al_equal(xar_case_k, al_sym("wfi")) || al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau")) || al_equal(xar_case_k, al_sym("tlbi-aside1is")) || al_equal(xar_case_k, al_sym("tlbi-vae1is")) || al_equal(xar_case_k, al_sym("msr-daifset")) || al_equal(xar_case_k, al_sym("msr-daifclr"))) {
    return true;
  } else {
    return false;
  }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access.
// local
[[nodiscard]] bool xav_a64_sysreg_readable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
    case int64_t{16389}:
    case int64_t{16432}:
    case int64_t{16640}:
    case int64_t{16944}:
    case int64_t{17984}:
    case int64_t{17986}:
    case int64_t{17987}:
    case int64_t{18011}:
    case int64_t{18016}:
    case int64_t{18018}:
    case int64_t{18019}:
    case int64_t{18020}:
    case int64_t{18021}:
    case int64_t{18022}:
    case int64_t{18023}:
    case int64_t{22816}:
    case int64_t{22817}:
    case int64_t{24320}:
    case int64_t{24322}:
    case int64_t{24344}:
    case int64_t{24345}:
    case int64_t{24346}:
    {
      return true;
    }
    default: {
      return false;
    }
  }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access.
// local
[[nodiscard]] bool xav_a64_sysreg_writable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
    case int64_t{16640}:
    case int64_t{16944}:
    case int64_t{17985}:
    case int64_t{17987}:
    case int64_t{18009}:
    case int64_t{18013}:
    case int64_t{18014}:
    case int64_t{18015}:
    case int64_t{18017}:
    case int64_t{18019}:
    case int64_t{18020}:
    case int64_t{18021}:
    case int64_t{18022}:
    case int64_t{18023}:
    case int64_t{24344}:
    case int64_t{24345}:
    case int64_t{24346}:
    {
      return true;
    }
    default: {
      return false;
    }
  }
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
/// reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
[[nodiscard]] std::string xav_a64_chk_d4a_op(std::vector<AlVal> ins, std::string fn_name, int64_t idx, bool strict_p) {
  if (strict_p) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(al_head(ins)));
  } else {
    const auto op = al_head(ins);
    const auto n = xav_list_len(ins);
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("mrs-sysreg"))) {
      if (!((n == int64_t{3}) &&
        al_truthy(xav_a64_gpr30_p(xav_i1(ins))) &&
        al_truthy(xav_a64_fx_p(xav_i2(ins))) &&
        (xav_i2(ins) >= int64_t{0}) &&
        (xav_i2(ins) <= int64_t{65535}))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid mrs-sysreg operands");
      } else if (!xav_a64_sysreg_readable_p(xav_i2(ins))) {
        return al_cat(fn_name, "@", al_str(idx), ": disallowed mrs-sysreg encoding: ", al_str(xav_i2(ins)));
      } else {
        return "";
      }
    } else if (al_equal(xar_case_k, al_sym("msr-sysreg"))) {
      if (!((n == int64_t{3}) &&
        al_truthy(xav_a64_reg31_p(xav_i1(ins))) &&
        al_truthy(xav_a64_fx_p(xav_i2(ins))) &&
        (xav_i2(ins) >= int64_t{0}) &&
        (xav_i2(ins) <= int64_t{65535}))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid msr-sysreg operands");
      } else if (xav_i1(ins) == int64_t{28}) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden msr-sysreg from x28");
      } else if (!xav_a64_sysreg_writable_p(xav_i2(ins))) {
        return al_cat(fn_name, "@", al_str(idx), ": disallowed msr-sysreg encoding: ", al_str(xav_i2(ins)));
      } else {
        return "";
      }
    } else if (al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc"))) {
      if ((n == int64_t{2}) &&
        al_truthy(xav_a64_fx_p(xav_i1(ins))) &&
        (xav_i1(ins) >= int64_t{0}) &&
        (xav_i1(ins) <= int64_t{65535})) {
        return "";
      } else {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " immediate");
      }
    } else if (al_equal(xar_case_k, al_sym("wfi"))) {
      if (n == int64_t{1}) {
        return "";
      } else {
        return al_cat(fn_name, "@", al_str(idx), ": unexpected operand on wfi");
      }
    } else if (al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau"))) {
      if ((n == int64_t{2}) && al_truthy(xav_a64_gpr30_p(xav_i1(ins)))) {
        return "";
      } else {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " register operand");
      }
    } else if (al_equal(xar_case_k, al_sym("tlbi-aside1is")) || al_equal(xar_case_k, al_sym("tlbi-vae1is"))) {
      if (!((n == int64_t{2}) && al_truthy(xav_a64_gpr30_p(xav_i1(ins))))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " register operand");
      } else if (xav_i1(ins) == int64_t{28}) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden ", al_str(op), " from x28");
      } else {
        return "";
      }
    } else if (al_equal(xar_case_k, al_sym("msr-daifset")) || al_equal(xar_case_k, al_sym("msr-daifclr"))) {
      if (!((n == int64_t{2}) &&
        al_truthy(xav_a64_fx_p(xav_i1(ins))) &&
        (xav_i1(ins) >= int64_t{0}) &&
        (xav_i1(ins) <= int64_t{15}))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " immediate");
      } else if (!(xav_i1(ins) == int64_t{2})) {
        return al_cat(fn_name, "@", al_str(idx), ": disallowed ", al_str(op), " immediate (only #2 IRQ mask allowed): ", al_str(xav_i1(ins)));
      } else {
        return "";
      }
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": unknown D4a privileged opcode: ", al_str(op));
    }
  }
}

/// Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump.
// local
[[nodiscard]] std::optional<std::string> xav_a64_unpriv_d4a_insts(auto insts, std::string fn_name, int64_t idx) {
  if (al_is_null(insts)) {
    return std::nullopt;
  } else {
    const auto ins = al_head(insts);
    if (al_is_pair(ins) && xav_a64_d4a_priv_op_p(al_head(ins))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: ", al_str(al_head(ins)));
    } else {
      return xav_a64_unpriv_d4a_insts(al_tail(insts), fn_name, al_fx_add(idx, int64_t{1}));
    }
  }
}

/// Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump.
[[nodiscard]] std::optional<std::string> xav_a64_check_unpriv_d4a_fns(auto mir_fns) {
  if (al_is_null(mir_fns)) {
    return std::nullopt;
  } else {
    const auto fe = al_head(mir_fns);
    const auto e = [&]() -> AlVal {
      if (al_is_pair(fe) && (xav_list_len(fe) >= int64_t{5}) && al_is_pair(al_nth(int64_t{4}, fe))) {
        return xav_a64_unpriv_d4a_insts(
          al_nth(int64_t{4}, fe),
          al_str(al_nth(int64_t{0}, fe)),
          int64_t{0}
        );
      } else {
        return nullptr;
      }
    }();
    if (!al_is_null(e)) {
      return e;
    } else {
      return xav_a64_check_unpriv_d4a_fns(al_tail(mir_fns));
    }
  }
}

/// Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
// local
[[nodiscard]] std::tuple<bool, int64_t> xav_a64_tc_base_off(int64_t base, XaiIntIntMap tc_ptrs) {
  if (base == int64_t{28}) {
    return std::make_tuple(true, int64_t{0});
  } else if (al_has(tc_ptrs, base)) {
    return std::make_tuple(true, al_narrow<int64_t>(al_get(tc_ptrs, base)));
  } else {
    return std::make_tuple(false, int64_t{0});
  }
}

/// Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
/// `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
// local
[[nodiscard]] std::tuple<std::string, int64_t> xav_a64_check_reserved_writes(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t wmask, bool strict_p, std::string fn_name, int64_t idx) {
  const auto op = al_head(ins);
  const auto hp_rem = al_at_c<10>(st);
  const auto consts = al_at_c<13>(st);
  const auto tc_ptrs = al_at_c<14>(st);
  const auto flags = al_at_c<20>(st);
  if (!((wmask & xav_bit(int64_t{18})) == int64_t{0})) {
    return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden write to platform register x18"), int64_t{0});
  } else if (!((wmask & xav_bit(int64_t{28})) == int64_t{0})) {
    return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden modification of TC register x28"), int64_t{0});
  } else if (!((wmask & xav_bit(int64_t{26})) == int64_t{0})) {
    if ((!strict_p) &&
      (al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x"))) &&
      (xav_i1(ins) == int64_t{26})) {
      const auto [is_tc, toff] = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs);
      if (al_truthy(is_tc) && (al_fx_add(toff, xav_i3(ins)) == int64_t{70024})) {
        return std::make_tuple("", int64_t{0});
      } else {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden modification of heap-limit register x26"), int64_t{0});
      }
    } else {
      return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden modification of heap-limit register x26"), int64_t{0});
    }
  } else if (!((wmask & xav_bit(int64_t{27})) == int64_t{0})) {
    if ((al_eq(op, al_sym("add-i")) || al_eq(op, al_sym("add-i12"))) &&
      (xav_i1(ins) == int64_t{27}) &&
      (xav_i2(ins) == int64_t{27})) {
      const auto step = al_if(al_eq(op, al_sym("add-i12")), [&]() { return al_fx_mul(xav_i3(ins), int64_t{4096}); }, [&]() { return xav_i3(ins); });
      if ((step <= int64_t{0}) || (!((step & int64_t{7}) == int64_t{0}))) {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": unaligned or non-positive heap pointer bump on x27"), int64_t{0});
      } else if (step > hp_rem) {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), int64_t{0});
      } else {
        return std::make_tuple("", al_fx_sub(hp_rem, step));
      }
    } else if ((al_eq(op, al_sym("add-r")) || al_eq(op, al_sym("add-ext"))) &&
      (xav_i1(ins) == int64_t{27}) &&
      (xav_i2(ins) == int64_t{27}) &&
      al_has(consts, xav_i3(ins))) {
      const auto step = al_get(consts, xav_i3(ins));
      if ((step > int64_t{0}) && ((step & int64_t{7}) == int64_t{0}) && (step <= hp_rem)) {
        return std::make_tuple("", al_fx_sub(hp_rem, step));
      } else {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": unchecked heap pointer bump on x27 without x26 limit proof"), int64_t{0});
      }
    } else if (al_eq(op, al_sym("mov-rr")) &&
      (xav_i1(ins) == int64_t{27}) &&
      (xav_i2(ins) < int64_t{31}) &&
      (!((al_at_c<9>(st) & xav_bit(xav_i2(ins))) == int64_t{0}))) {
      return std::make_tuple("", int64_t{0});
    } else if ((al_eq(op, al_sym("add-i")) || al_eq(op, al_sym("add-i12"))) &&
      (xav_i1(ins) == int64_t{27}) &&
      (xav_i2(ins) == int64_t{0}) &&
      (!((flags & int64_t{1}) == int64_t{0}))) {
      const auto step = al_if(al_eq(op, al_sym("add-i12")), [&]() { return al_fx_mul(xav_i3(ins), int64_t{4096}); }, [&]() { return xav_i3(ins); });
      if ((step > int64_t{0}) && ((step & int64_t{7}) == int64_t{0}) && (step <= hp_rem)) {
        return std::make_tuple("", al_fx_sub(hp_rem, step));
      } else {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), int64_t{0});
      }
    } else if (al_eq(op, al_sym("add-r")) &&
      (xav_i1(ins) == int64_t{27}) &&
      (xav_i2(ins) == int64_t{0}) &&
      (!((flags & int64_t{1}) == int64_t{0})) &&
      al_has(consts, xav_i3(ins))) {
      const auto step = al_get(consts, xav_i3(ins));
      if ((step > int64_t{0}) && ((step & int64_t{7}) == int64_t{0}) && (step <= hp_rem)) {
        return std::make_tuple("", al_fx_sub(hp_rem, step));
      } else {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": unaligned or unchecked batch bump on x27 after rt_alloc"), int64_t{0});
      }
    } else if ((!strict_p) &&
      (al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x"))) &&
      (xav_i1(ins) == int64_t{27})) {
      const auto [is_tc, toff] = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs);
      if (al_truthy(is_tc) && (al_fx_add(toff, xav_i3(ins)) == int64_t{70016})) {
        return std::make_tuple("", int64_t{0});
      } else {
        return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": corrupted heap pointer x27"), int64_t{0});
      }
    } else {
      return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": corrupted heap pointer x27"), int64_t{0});
    }
  } else {
    if (al_eq(op, al_sym("bl")) && al_equal(xav_i1(ins), "rt_alloc")) {
      const auto k = al_if(al_has(consts, int64_t{0}), [&]() { return al_get(consts, int64_t{0}); }, [&]() { return int64_t{0}; });
      return std::make_tuple("", al_if(((k > int64_t{0}) && (k <= int64_t{32768}) && ((k & int64_t{7}) == int64_t{0})), [&]() { return k; }, [&]() { return int64_t{0}; }));
    } else if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
      return std::make_tuple("", int64_t{0});
    } else {
      return std::make_tuple("", hp_rem);
    }
  }
}

/// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
/// pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
/// then run `xav-a64-check-inst-policy`. "" or why.
[[nodiscard]] std::string xav_a64_inst_policy_err(std::vector<AlVal> ins, std::vector<AlVal> st, XaiStrSet fn_entries, XaiStrSet local_lbls, bool strict_p, std::string fn_name, int64_t idx, int64_t t2_in_b) {
  const auto k = al_if(xav_a64_fp_load_op_p(al_head(ins)), [&]() { return xav_a64_link_load_kind(ins, st, t2_in_b); }, [&]() { return int64_t{0}; });
  if (strict_p && xav_a64_d4a_priv_op_p(al_head(ins))) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(al_head(ins)));
  } else if ((al_eq(al_head(ins), al_sym("msr-sysreg")) ||
      al_eq(al_head(ins), al_sym("tlbi-aside1is")) ||
      al_eq(al_head(ins), al_sym("tlbi-vae1is"))) &&
    (xav_a64_tc_reg_p(xav_i1(ins), st) || xav_a64_unk_ptr_reg_p(xav_i1(ins), st))) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden ", al_str(al_head(ins)), " from TC/unknown pointer x", al_str(xav_i1(ins)));
  } else if (k == int64_t{1}) {
    return al_cat(fn_name, "@", al_str(idx), ": saved frame link escapes into an FP/SIMD register");
  } else if (k == int64_t{2}) {
    return al_cat(fn_name, "@", al_str(idx), ": private thread-context word escapes into an FP/SIMD register");
  } else if (al_eq(al_head(ins), al_sym("bl")) &&
    (!(al_equal(xav_a64_unwind_deliver_err(xav_i1(ins), st), "")))) {
    return al_cat(fn_name, "@", al_str(idx), ": ", xav_a64_unwind_deliver_err(xav_i1(ins), st));
  } else {
    return xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx);
  }
}

/// Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
/// which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
/// Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
/// catch-chain and stack addresses in x1..x17 at its exits. "" or why.
[[nodiscard]] std::string xav_a64_exit_ptr_err(std::vector<AlVal> st, std::string what) {
  if (al_equal(what, "ret") && (!((int64_t{1} & xav_a64_all_ptr_mask(st)) == int64_t{0}))) {
    return al_cat(what, " returns a frame/stack/TC pointer in x0");
  } else {
    return "";
  }
}

/// unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
/// pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
/// the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
/// left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
/// record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
/// unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
/// x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
/// function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
[[nodiscard]] int64_t xav_a64_hdl_unk_m(std::vector<AlVal> st, bool trap_p) {
  return (int64_t{67108862} | (xav_a64_all_ptr_mask(st) & (trap_p ? int64_t{268435201} : int64_t{268435200})));
}

/// sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
/// label address at the throw (a callee or a trap may leave it as it was).
[[nodiscard]] int64_t xav_a64_hdl_sa_m(std::vector<AlVal> st, bool trap_p) {
  return (int64_t{65536} | (al_at_c<25>(st) & (trap_p ? int64_t{268435201} : int64_t{268435200})));
}

/// hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
/// x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
[[nodiscard]] int64_t xav_a64_hdl_hdlv(std::vector<AlVal> st) {
  return (int64_t{510} | xav_a64_dead_bits((int64_t{260352} & (xav_a64_all_ptr_mask(st) ^ int64_t{-1}))));
}

/// GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
/// x11..x17).
// local
[[nodiscard]] int64_t xav_a64_dead_m(int64_t h) {
  return ((((h & xav_bit(int64_t{51})) == int64_t{0}) ? int64_t{0} : int64_t{256}) | al_shl((al_shr(h, int64_t{52}) & int64_t{127}), int64_t{11}));
}

/// hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m).
// local
[[nodiscard]] int64_t xav_a64_dead_bits(int64_t m) {
  return (al_if(((m & int64_t{256}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return xav_bit(int64_t{51}); }) | al_shl((al_shr(m, int64_t{11}) & int64_t{127}), int64_t{52}));
}

/// True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
/// the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
/// stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
/// extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
/// unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
[[nodiscard]] bool xav_a64_dead_spill_p(std::vector<AlVal> ins, std::vector<AlVal> st) {
  return ((al_eq(al_head(ins), al_sym("str-x")) || al_eq(al_head(ins), al_sym("stur-x"))) &&
    al_truthy([&]() -> AlVal {
      const auto r = xav_i1(ins);
      return al_and(
        fixnump(r),
        [&]() -> AlVal {
          return al_and(
            (r >= int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                (r < int64_t{18}),
                [&]() -> AlVal {
                  return al_and(
                    (!((xav_a64_dead_m(al_at_c<31>(st)) & xav_bit(r)) == int64_t{0})),
                    [&]() -> AlVal {
                      return al_and(
                        (!((al_at_c<16>(st) & xav_bit(r)) == int64_t{0})),
                        [&]() -> AlVal {
                          return al_and(
                            (((al_at_c<17>(st) | (al_at_c<18>(st) | al_at_c<19>(st))) & xav_bit(r)) == int64_t{0}),
                            [&]() -> AlVal {
                              return al_and(
                                (!(al_has(al_at_c<14>(st), r))),
                                [&]() -> AlVal {
                                  return al_and(
                                    (!(al_has(al_at_c<15>(st), r))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        fixnump(xav_i2(ins)),
                                        [&]() -> AlVal {
                                          return al_and(
                                            fixnump(xav_i3(ins)),
                                            [&]() -> AlVal {
                                              return [&]() -> AlVal {
                                                const auto [is_stk, boff] = xav_a64_stk_base_off(xav_i2(ins), st);
                                                const auto w = al_fx_add(boff, xav_i3(ins));
                                                return al_and(
                                                  is_stk,
                                                  [&]() -> AlVal {
                                                    return (((w & int64_t{7}) == int64_t{0}) && (w >= al_at_c<0>(st)));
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
    }()));
}

/// elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
/// eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
[[nodiscard]] int64_t xav_a64_hdl_elig_m(std::vector<AlVal> st, bool trap_p) {
  if (trap_p) {
    return (al_at_c<22>(st) & int64_t{1});
  } else {
    return int64_t{1};
  }
}

/// True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
/// which keeps it clear of the far-negative code-address markers.
[[nodiscard]] bool xav_a64_k48_p(int64_t c) {
  return ((c >= int64_t{-281474976710656LL}) && (c < int64_t{281474976710656LL}));
}

/// `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
/// (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
/// without `rd`.
[[nodiscard]] XaiIntIntMap xav_a64_put_k48(XaiIntIntMap consts, int64_t rd, int64_t lo, int64_t hi) {
  if (hi == int64_t{0}) {
    return al_put(consts, rd, lo);
  } else if (hi == int64_t{65535}) {
    return al_put(consts, rd, al_fx_sub(lo, int64_t{281474976710656LL}));
  } else {
    return al_del(consts, rd);
  }
}

/// Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
[[nodiscard]] int64_t xav_a64_movw_lo(auto op, int64_t imm, int64_t hw) {
  const auto w = al_if((hw <= int64_t{2}), [&]() { return al_shl(imm, al_fx_mul(hw, int64_t{16})); }, [&]() { return int64_t{0}; });
  if (al_eq(op, al_sym("movn"))) {
    return (w ^ int64_t{281474976710655LL});
  } else {
    return w;
  }
}

/// High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
[[nodiscard]] int64_t xav_a64_movw_hi(auto op, int64_t imm, int64_t hw) {
  const auto w = ((hw <= int64_t{2}) ? int64_t{0} : imm);
  if (al_eq(op, al_sym("movn"))) {
    return (w ^ int64_t{65535});
  } else {
    return w;
  }
}

/// True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
/// tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
// local
[[nodiscard]] bool xav_a64_forged_clo_const_p(int64_t r, std::vector<AlVal> st) {
  return (al_has(al_at_c<13>(st), r) &&
    al_truthy([&]() -> AlVal {
      const auto c = al_get(al_at_c<13>(st), r);
      return (xav_a64_k48_p(c) && ((c & int64_t{7}) == int64_t{4}));
    }()));
}

/// Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p).
// local
[[nodiscard]] int64_t xav_a64_forged_lanes(std::vector<AlVal> st, int64_t r, int64_t acc) {
  if (r > int64_t{7}) {
    return acc;
  } else {
    return xav_a64_forged_lanes(
      st,
      al_fx_add(r, int64_t{1}),
      al_if(xav_a64_forged_clo_const_p(r, st), [&]() { return (acc | xav_bit(r)); }, [&]() { return acc; })
    );
  }
}

/// "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
/// (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
/// takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
/// returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
[[nodiscard]] std::string xav_a64_unwind_deliver_err(auto tgt, std::vector<AlVal> st) {
  if (!(al_equal(tgt, "rt_unwind_return"))) {
    return "";
  } else if (!((int64_t{1} & xav_a64_all_ptr_mask(st)) == int64_t{0})) {
    return "catch-return value x0 is a frame/stack/TC pointer";
  } else if (xav_a64_forged_clo_const_p(int64_t{0}, st)) {
    return "catch-return value x0 is a forged closure (an exact tag-4 constant)";
  } else {
    return "";
  }
}

/// Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
/// (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
[[nodiscard]] std::tuple<bool, std::vector<AlVal>, std::string> xav_a64_trap_unwind_edges(std::vector<AlVal> st, auto tgt, std::string fn_name, int64_t idx) {
  const auto de = xav_a64_unwind_deliver_err(tgt, st);
  if (al_equal(de, "")) {
    return xav_a64_unwind_edges(st, al_at_c<26>(st), fn_name, idx, true);
  } else {
    return std::make_tuple(false, {}, al_cat(fn_name, "@", al_str(idx), ": ", de));
  }
}

/// Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
/// `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
/// loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
/// multi-value catch-return path emits after publishing its values.
// local
[[nodiscard]] int64_t xav_a64_catch_unwind_len(std::vector<AlVal> imap, int64_t s, int64_t e) {
  if (!((al_fx_sub(e, s) >= int64_t{4}) &&
    al_equal(al_at(imap, al_fx_sub(e, int64_t{3})), sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16})) &&
    al_equal(al_at(imap, al_fx_sub(e, int64_t{2})), sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24})) &&
    al_equal(al_at(imap, al_fx_sub(e, int64_t{1})), sexp(al_sym("br"), int64_t{16})))) {
    return int64_t{0};
  } else if ((al_fx_sub(e, s) >= int64_t{5}) &&
    al_equal(al_at(imap, al_fx_sub(e, int64_t{5})), sexp(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8})) &&
    al_equal(al_at(imap, al_fx_sub(e, int64_t{4})), sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}))) {
    return int64_t{5};
  } else if (al_equal(al_at(imap, al_fx_sub(e, int64_t{4})), sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}))) {
    return int64_t{4};
  } else {
    return int64_t{0};
  }
}

/// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
/// be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
/// frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
/// dispatch once its count check passes).
[[nodiscard]] std::string xav_a64_catch_tail_err(std::vector<AlVal> st) {
  const auto pm = (int64_t{255} & xav_a64_all_ptr_mask(st));
  const auto fm = xav_a64_forged_lanes(st, int64_t{0}, int64_t{0});
  if (!((!((al_at_c<20>(st) & int64_t{2}) == int64_t{0})) &&
    (!((al_at_c<17>(st) & xav_bit(int64_t{9})) == int64_t{0})))) {
    return "catch unwind tail without verified non-null catch-top in x9";
  } else if (al_truthy(xav_a64_hstk_live_p(al_at_c<26>(st)))) {
    return "catch unwind tail with own catch record still installed";
  } else if (!(pm == int64_t{0})) {
    return al_cat("catch unwind tail delivers a frame/stack/TC pointer in x", al_str(xav_first_bit_loop(pm, int64_t{0})));
  } else if (!(fm == int64_t{0})) {
    return al_cat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", al_str(xav_first_bit_loop(fm, int64_t{0})));
  } else {
    return "";
  }
}

/// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
/// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
/// A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
/// stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
/// them or saves and restores them around a large-offset frame access.
[[nodiscard]] std::vector<AlVal> xav_a64_step_post(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst) {
  const auto op = al_head(ins);
  const auto n1 = [&]() -> AlVal {
    if (xav_a64_dead_spill_p(ins, st)) {
      const auto [_s, boff] = xav_a64_stk_base_off(xav_i2(ins), st);
      const auto w = al_fx_add(boff, xav_i3(ins));
      return al_put(nst, int64_t{23}, al_put(al_at_c<23>(nst), w, (al_map_get_or(al_at_c<23>(nst), w, int64_t{0}) | int64_t{4})));
    } else {
      return nst;
    }
  }();
  const auto n2 = xav_a64_hdlv_post(ins, st, n1);
  if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
    return al_put(al_put(n2, int64_t{16}, (al_at_c<16>(n2) | int64_t{196608})), int64_t{31}, (al_at_c<31>(n2) | xav_a64_dead_bits(int64_t{196608})));
  } else {
    return n2;
  }
}

/// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
/// afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
/// [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
/// 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
/// x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
/// holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
/// delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
/// the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
/// the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
/// prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
/// and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
/// frame.
[[nodiscard]] std::vector<AlVal> xav_a64_hdlv_post(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst) {
  const auto h = al_at_c<31>(st);
  if ((h == int64_t{0}) &&
    (!(al_eq(al_head(ins), al_sym("ldr-x")))) &&
    (!(al_eq(al_head(ins), al_sym("ldur-x"))))) {
    return nst;
  } else {
    const auto hl = [&]() -> AlVal {
      if (al_truthy(al_at_c<1>(nst)) &&
        al_truthy(al_at_c<2>(nst)) &&
        (al_at_c<3>(st) == al_at_c<3>(nst))) {
        return (h & int64_t{2251799813685247LL});
      } else {
        return int64_t{0};
      }
    }();
    const auto n2 = al_put(nst, int64_t{31}, (al_if((hl == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return xav_a64_hdlv_next(ins, st, hl); }) | xav_a64_hdlv_dead(ins, st, h)));
    if ((!(hl == int64_t{0})) && xav_a64_hdlv_revive_p(ins, st, hl)) {
      const auto d = xav_i1(ins);
      return al_put(al_put(n2, int64_t{16}, (al_at_c<16>(n2) & (xav_bit(d) ^ int64_t{2147483647}))), int64_t{22}, al_if(al_truthy(xav_a64_elig_reg_p(xav_i3(ins), al_at_c<22>(st))), [&]() { return (al_at_c<22>(n2) | xav_bit(d)); }, [&]() { return al_at_c<22>(n2); }));
    } else {
      return n2;
    }
  }
}

/// Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
/// register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
/// the destination dead (a stale word below sp keeps its mark but grants no spill permission).
// local
[[nodiscard]] int64_t xav_a64_hdlv_dead(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h) {
  const auto op = al_head(ins);
  const auto dm = xav_a64_dead_m(h);
  const auto d = (dm & (xav_a64_gpr_write_mask(ins) ^ int64_t{-1}));
  const auto rd = [&]() -> AlVal {
    if ((al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x")) || al_eq(op, al_sym("mov-rr"))) &&
      al_truthy(fixnump(xav_i1(ins)))) {
      return xav_i1(ins);
    } else {
      return int64_t{-1};
    }
  }();
  return xav_a64_dead_bits(
    [&]() -> AlVal {
      if (!((rd >= int64_t{0}) && (rd < int64_t{18}) && al_truthy(fixnump(xav_i2(ins))))) {
        return d;
      } else if (al_eq(op, al_sym("mov-rr"))) {
        if ((xav_i2(ins) < int64_t{18}) && (!((dm & xav_bit(xav_i2(ins))) == int64_t{0}))) {
          return (d | xav_bit(rd));
        } else {
          return d;
        }
      } else if (!al_truthy(fixnump(xav_i3(ins)))) {
        return d;
      } else {
        const auto [is_stk, boff] = xav_a64_stk_base_off(xav_i2(ins), st);
        const auto w = al_fx_add(boff, xav_i3(ins));
        if (al_truthy(is_stk) &&
          (w >= al_at_c<0>(st)) &&
          ((al_map_get_or(al_at_c<23>(st), w, int64_t{0}) & int64_t{4}) == int64_t{4})) {
          return (d | xav_bit(rd));
        } else {
          return d;
        }
      }
    }()
  );
}

/// Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
/// only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
/// edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
[[nodiscard]] int64_t xav_a64_hdlv_merge(std::vector<AlVal> a, std::vector<AlVal> b) {
  const auto ha = al_at_c<31>(a);
  const auto hb = al_at_c<31>(b);
  return (((ha & hb) & int64_t{2251799813685247LL}) | xav_a64_dead_bits(((al_at_c<16>(a) | al_at_c<16>(b)) & ((xav_a64_dead_m(ha) | (xav_a64_all_ptr_mask(a) ^ int64_t{-1})) & (xav_a64_dead_m(hb) | (xav_a64_all_ptr_mask(b) ^ int64_t{-1}))))));
}

/// True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
/// satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
/// a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
// local
[[nodiscard]] bool xav_a64_hdlv_revive_p(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h) {
  return (al_eq(al_head(ins), al_sym("csel")) &&
    al_equal(xav_i4(ins), "gt") &&
    (!((h & int64_t{2048}) == int64_t{0})) &&
    al_truthy([&]() -> AlVal {
      const auto d = xav_i1(ins);
      const auto k = xav_i2(ins);
      const auto s = xav_i3(ins);
      return al_and(
        fixnump(d),
        [&]() -> AlVal {
          return al_and(
            (d >= int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                (d < int64_t{31}),
                [&]() -> AlVal {
                  return al_and(
                    fixnump(k),
                    [&]() -> AlVal {
                      return al_and(
                        (k >= int64_t{1}),
                        [&]() -> AlVal {
                          return al_and(
                            (k <= (al_shr(h, int64_t{12}) & int64_t{7})),
                            [&]() -> AlVal {
                              return al_and(
                                (!((h & xav_bit(k)) == int64_t{0})),
                                [&]() -> AlVal {
                                  return al_and(
                                    fixnump(s),
                                    [&]() -> AlVal {
                                      return ((s >= int64_t{0}) &&
                                        (s < int64_t{31}) &&
                                        (((xav_a64_all_ptr_mask(st) | al_at_c<25>(st)) & xav_bit(s)) == int64_t{0}));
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
    }()));
}

/// Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
/// retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
/// the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
// local
[[nodiscard]] int64_t xav_a64_hdlv_next(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h) {
  const auto wm = xav_a64_gpr_write_mask(ins);
  const auto dlv = (h & (int64_t{254} & (wm ^ int64_t{2147483647})));
  const auto keep = ((wm ^ int64_t{2147483647}) & int64_t{262143});
  const auto fresh = (!((h & int64_t{256}) == int64_t{0}));
  if ((dlv == int64_t{0}) ||
    al_eq(al_head(ins), al_sym("bl")) ||
    al_eq(al_head(ins), al_sym("blr"))) {
    return int64_t{0};
  } else {
    const auto [mr, cr] = xav_a64_hdlv_loads(
      ins,
      st,
      fresh,
      (al_shr(h, int64_t{15}) & keep),
      (al_shr(h, int64_t{33}) & keep)
    );
    return (dlv | (((al_truthy(fresh) && (!(xav_a64_hdlv_mv_store_p(ins, st)))) ? int64_t{256} : int64_t{0}) | ((h & int64_t{512}) | (xav_a64_hdlv_flags(ins, st, h) | (al_shl(mr, int64_t{15}) | al_shl(cr, int64_t{33}))))));
  }
}

/// True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
// local
[[nodiscard]] bool xav_a64_hdlv_mv_store_p(std::vector<AlVal> ins, std::vector<AlVal> st) {
  const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
  return (al_truthy(is_st) &&
    al_truthy([&]() -> AlVal {
      const auto [is_tc, toff] = xav_a64_tc_base_off(base, al_at_c<14>(st));
      return al_and(
        is_tc,
        [&]() -> AlVal {
          return ((al_fx_add(toff, lo) < int64_t{232}) && (al_fx_add(toff, hi) > int64_t{216}));
        }
      );
    }()));
}

/// Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
/// a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
/// distinct destinations, through x28 or an exact TC pointer) records its destination.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_hdlv_loads(std::vector<AlVal> ins, std::vector<AlVal> st, auto fresh, int64_t mr, int64_t cr) {
  const auto op = al_head(ins);
  if (!(al_truthy(fresh) &&
    (al_eq(op, al_sym("ldr-x")) ||
      al_eq(op, al_sym("ldur-x")) ||
      (al_eq(op, al_sym("ldp-off")) && (!(al_equal(xav_i1(ins), xav_i2(ins)))))))) {
    return std::make_tuple(mr, cr);
  } else {
    const auto [is_tc, toff] = xav_a64_tc_base_off(
      al_if(al_eq(op, al_sym("ldp-off")), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); }),
      al_at_c<14>(st)
    );
    if (!al_truthy(is_tc)) {
      return std::make_tuple(mr, cr);
    } else {
      const auto t0 = al_fx_add(toff, al_if(al_eq(op, al_sym("ldp-off")), [&]() { return al_fx_mul(int64_t{8}, xav_i4(ins)); }, [&]() { return xav_i3(ins); }));
      const auto b1 = al_if((xav_i1(ins) < int64_t{18}), [&]() { return xav_bit(xav_i1(ins)); }, [&]() { return int64_t{0}; });
      const auto b2 = al_if((al_eq(op, al_sym("ldp-off")) && (xav_i2(ins) < int64_t{18})), [&]() { return xav_bit(xav_i2(ins)); }, [&]() { return int64_t{0}; });
      return std::make_tuple((mr | (al_if((t0 == int64_t{224}), [&]() { return b1; }, [&]() { return int64_t{0}; }) | al_if((t0 == int64_t{216}), [&]() { return b2; }, [&]() { return int64_t{0}; }))), (cr | (al_if((t0 == int64_t{216}), [&]() { return b1; }, [&]() { return int64_t{0}; }) | al_if((t0 == int64_t{208}), [&]() { return b2; }, [&]() { return int64_t{0}; }))));
    }
  }
}

/// Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
/// with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
/// min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
/// does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
// local
[[nodiscard]] int64_t xav_a64_hdlv_flags(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("csel"))) {
    return (h & int64_t{31744});
  } else if (al_equal(xar_case_k, al_sym("cmp-r"))) {
    const auto a = xav_i1(ins);
    const auto b = xav_i2(ins);
    const auto mr = al_shr(h, int64_t{15});
    if (al_truthy(al_at_c<1>(st)) &&
      al_truthy(al_at_c<2>(st)) &&
      (((b == int64_t{29}) && (a < int64_t{18}) && (!((mr & xav_bit(a)) == int64_t{0}))) ||
        ((a == int64_t{29}) && (b < int64_t{18}) && (!((mr & xav_bit(b)) == int64_t{0}))))) {
      return int64_t{1024};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(xar_case_k, al_sym("ccmp-i")) || al_equal(xar_case_k, al_sym("cmp-i"))) {
    const auto c = xav_i1(ins);
    const auto j = xav_i2(ins);
    if (al_truthy(fixnump(c)) &&
      (c < int64_t{18}) &&
      (!((al_shr(h, int64_t{33}) & xav_bit(c)) == int64_t{0})) &&
      al_truthy(fixnump(j)) &&
      (j >= int64_t{0}) &&
      al_truthy([&]() -> AlVal {
        if (al_eq(op, al_sym("cmp-i"))) {
          return (!((h & int64_t{512}) == int64_t{0}));
        } else {
          return (al_equal(xav_i3(ins), int64_t{4}) &&
            ((al_equal(xav_i4(ins), "eq") && (!((h & int64_t{1024}) == int64_t{0}))) ||
              (al_equal(xav_i4(ins), "gt") && (!((h & int64_t{2048}) == int64_t{0})))));
        }
      }())) {
      return (int64_t{2048} | al_shl(al_if((j < int64_t{7}), [&]() { return j; }, [&]() { return int64_t{7}; }), int64_t{12}));
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
/// the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_refine_branch_mv(std::vector<AlVal> imap, int64_t s, int64_t e, std::vector<AlVal> st) {
  const auto [st_t, st_f] = xav_a64_refine_branch(imap, s, e, st);
  const auto ins0 = al_at(imap, al_fx_sub(e, int64_t{1}));
  if ((!(al_eq(al_head(ins0), al_sym("bcond")))) ||
    ((al_at_c<31>(st) & int64_t{1024}) == int64_t{0})) {
    return std::make_tuple(st_t, st_f);
  } else if (al_equal(xav_i1(ins0), "ne")) {
    return std::make_tuple(st_t, xav_a64_st_set_bit(st_f, int64_t{31}, int64_t{512}));
  } else if (al_equal(xav_i1(ins0), "eq")) {
    return std::make_tuple(xav_a64_st_set_bit(st_t, int64_t{31}, int64_t{512}), st_f);
  } else {
    return std::make_tuple(st_t, st_f);
  }
}

