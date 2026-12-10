// [Alien pure view (cpp) | 131 fns, 0 structs | 0 effectful]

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
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
}
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
}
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
template <typename F, typename A, typename M> inline auto al_map_fold(F&& fn, A acc, const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    for (const auto& kv : m) acc = fn(acc, kv.first, kv.second);
    return acc;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_map_fold(std::forward<F>(fn), std::move(acc), *mp);
    throw std::runtime_error("Expected map");
  } else { (void)fn; (void)acc; (void)m; throw std::runtime_error("Expected map"); }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

[[nodiscard]] int64_t xav_a64_csp_dup_key(int64_t bid, int64_t idx);
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, AlMap dg);
[[nodiscard]] std::optional<std::string> xav_a64_csp_hot_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, auto cur, AlMap seen);
[[nodiscard]] std::optional<std::string> xav_a64_csp_cold_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, AlMap cm);
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, AlMap, AlMap> xav_a64_csp_cold_owners_err(std::vector<AlVal> af, AlMap hm, AlMap cm, int64_t s0);
[[nodiscard]] bool xav_a64_csp_cold_rejoin_succ_p(std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, int64_t ti, int64_t ok);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lbl_refs(std::vector<AlVal> v, int64_t i, int64_t n, AlVal lbl, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range_vec(std::vector<AlVal> rs, int64_t n);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range_list(std::vector<AlVal> rs, int64_t p, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_reps(int64_t k, auto x, std::vector<AlVal> acc);
[[nodiscard]] std::optional<std::string> xav_a64_csp_pro_rng_err(std::vector<AlVal> v, std::vector<AlVal> pm, int64_t s, int64_t e);
[[nodiscard]] bool xav_a64_csp_pro_rng_ok_p(std::vector<AlVal> v, int64_t j, int64_t e);
[[nodiscard]] bool xav_a64_csp_dup_falls_p(std::vector<AlVal> af, AlMap ds, int64_t e, int64_t ok);
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_shape_err(std::vector<AlVal> v, int64_t s, int64_t e, auto h);
[[nodiscard]] bool xav_a64_csp_prefix_p(std::vector<AlVal> a, std::vector<AlVal> b);
[[nodiscard]] bool xav_a64_csp_has_br_p(std::vector<AlVal> v, int64_t s, int64_t e);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ops_of(std::vector<AlVal> v, int64_t s, int64_t e, std::vector<AlVal> acc);
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_call_err(std::vector<AlVal> v, int64_t s, int64_t e);
[[nodiscard]] bool xav_a64_csp_ret_ahead_p(std::vector<AlVal> v, int64_t i, int64_t n);
[[nodiscard]] AlVal xav_a64_csp_alist_v(std::string p, AlVal xs);
[[nodiscard]] std::optional<std::string> xav_a64_csp_missing_blk(std::vector<AlVal> prep, std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, AlMap cm_cold, AlMap bound, int64_t bi, std::vector<AlVal> iv, int64_t i);
[[nodiscard]] bool xav_a64_csp_reg_has_other_p(std::vector<AlVal> st, int64_t i, int64_t e, int64_t skip, auto nm);
[[nodiscard]] AlMap xav_a64_csp_dup_val_defs_loop(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap eqv, AlMap dm, int64_t j, int64_t n);
[[nodiscard]] AlMap xav_a64_csp_sw_val_defs(std::vector<AlVal> af, std::vector<AlVal> v, AlMap dm, int64_t n);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_bfs_all(std::vector<AlVal> ax, int64_t bid, std::vector<AlVal> cur, std::vector<AlVal> nxt, AlMap par, int64_t k, std::vector<AlVal> acc, bool br_ok);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_merge_ren_chains(std::vector<AlVal> chains, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_add_sel_pairs(std::vector<AlVal> al);
[[nodiscard]] bool xav_a64_csp_sel_op_ok_p(auto op, std::vector<AlVal> specs, AlMap gcs);
[[nodiscard]] bool xav_a64_csp_ptr_src_p(auto x, auto vt, AlMap gcs);
[[nodiscard]] bool xav_a64_csp_used_in_blk_p(std::vector<AlVal> iv, int64_t p, int64_t ni, AlMap al, std::string rt);
[[nodiscard]] bool xav_a64_csp_pairs_wrong_sel_p(int64_t sl, auto tok, std::vector<AlVal> pairs, AlMap gcs);
[[nodiscard]] AlMap xav_a64_csp_const_phis_sweep(std::vector<AlVal> af, AlMap pm, AlMap cm, int64_t bi, int64_t nb);
[[nodiscard]] AlMap xav_a64_csp_const_blk_phis(std::vector<AlVal> ies, AlMap cm, std::vector<AlVal> ps, int64_t pi);
[[nodiscard]] AlMap xav_a64_csp_in_edges_map(std::vector<AlVal> succs, int64_t u, int64_t nb, AlMap pm);
[[nodiscard]] AlMap xav_a64_csp_tag0_prop_loop(std::vector<AlVal> af, AlMap eqv, AlMap pm, AlMap m, int64_t rounds);
[[nodiscard]] AlMap xav_a64_csp_tag0_phis(std::vector<AlVal> af, AlMap eqv, AlMap pm, AlMap m, int64_t bi, int64_t nb);
[[nodiscard]] AlMap xav_a64_csp_tag0_blk_phis(AlMap eqv, std::vector<AlVal> ies, AlMap m, std::vector<AlVal> ps, int64_t pi);
[[nodiscard]] bool xav_a64_csp_arg_tag0_p(auto a, AlMap eqv, AlMap m);
[[nodiscard]] bool xav_a64_csp_air_tag0_op_p(std::vector<AlVal> pi, AlMap eqv, AlMap m);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_air_preds(std::vector<AlVal> succs, int64_t target, int64_t i, int64_t nb, std::vector<AlVal> acc);
[[nodiscard]] bool xav_a64_csp_tc_tok_p(auto x);

/// Key of AIR position `(bid, idx)`.
// local
[[nodiscard]] int64_t xav_a64_csp_pk(int64_t bid, int64_t idx) {
  return al_fx_add(al_fx_mul(al_fx_add(bid, int64_t{1}), int64_t{65536}), al_fx_add(idx, int64_t{1}));
}

/// True when `call.clo` instruction `pi` (val-ty `vt`) takes the two-path lowering of xa-be-a64-emit-call-clo-ex: at
/// most 8 arguments after the closure, at most one destination and only GPR arguments.
// local
[[nodiscard]] bool xav_a64_csp_clo_two_p(std::vector<AlVal> pi, AlMap vt) {
  const auto args = al_if(al_is_pair(al_nth(int64_t{2}, pi)), [&]() { return al_tail(al_nth(int64_t{2}, pi)); }, [&]() { return nullptr; });
  return ((xav_list_len(args) <= int64_t{8}) &&
    (xav_list_len(al_nth(int64_t{0}, pi)) <= int64_t{1}) &&
    al_truthy(xav_list_fold(
      [=](bool ok, auto a) -> bool {
        return (ok &&
          al_truthy([&]() -> AlVal {
            const auto ty = al_if(al_is_sym(a), [&]() { return al_map_get_or(vt, al_str(a), "val"); }, [&]() { return "val"; });
            return (!(al_truthy(al_member(ty, sexp("f64", "f32", "vec")))));
          }()));
      },
      true,
      args
    )));
}

/// Expected hot path of AIR instruction `pi`: "fast" for a two-path `call.clo`, else "main".
// local
[[nodiscard]] std::string xav_a64_csp_hot_path(AlVal pi, AlMap vt) {
  if (al_is_pair(pi) &&
    al_equal(al_nth(int64_t{1}, pi), "call.clo") &&
    xav_a64_csp_clo_two_p(pi, vt)) {
    return "fast";
  } else {
    return "main";
  }
}

/// Total number of AIR positions (instructions and terminators) of `af`.
// local
[[nodiscard]] int64_t xav_a64_csp_npos(std::vector<AlVal> af) {
  return xav_list_fold(
    [=](int64_t acc, auto b) -> int64_t {
      return al_fx_add(acc, al_fx_add(al_len(al_at_c<6>(b)), int64_t{1}));
    },
    int64_t{0},
    al_at_c<1>(af)
  );
}

/// Walk of A-CSP-0 over the imap entries `es` in order: `(values err S0 hot-map cold-map)`. The ranges are contiguous from
/// the first start to `n` (hot, cold and duplicate ranges may interleave: a pass can place out-of-line code between hot
/// blocks or copy a block's code elsewhere); each AIR position has one hot range on its lowering's hot path, each
/// block's hot ranges come in instruction order from 0 to its terminator as one group among the hot ranges, each cold
/// range has an owner with a hot range (or the prologue, `(-1 -1)`), at most one per owner, on `slow` exactly for a
/// two-path `call.clo`, and any number of duplicate ranges may name a hot position (xav-a64-csp-dup-ent-err; `dg` maps
/// `(bid . K)` to the next position of copy `K`). `cur` is
/// `(bid . next-idx)` of the open hot block, `seen` the finished blocks; the duplicate ranges are kept in the cold map
/// under xav-a64-csp-dup-key.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, AlMap, AlMap> xav_a64_csp_imap_walk(std::vector<AlVal> es, std::vector<AlVal> af, int64_t n, AlVal cur, AlMap seen, int64_t s0, int64_t pe, AlMap hm, AlMap cm, int64_t k, AlMap dg) {
  if (al_list_empty(es)) {
    if (!(pe == n)) {
      return std::make_tuple("imap ranges do not reach the end of the function", s0, hm, cm);
    } else if (!(k == xav_a64_csp_npos(af))) {
      return std::make_tuple("imap does not hold one hot range per AIR instruction", s0, hm, cm);
    } else if (al_is_pair(cur) &&
      (!(al_tail(cur) == al_fx_add(al_len(al_at_c<6>(al_at(al_at_c<10>(af), al_head(cur)))), int64_t{1})))) {
      return std::make_tuple(al_cat("imap block ", al_str(al_head(cur)), " ends before its terminator"), s0, hm, cm);
    } else {
      return xav_a64_csp_cold_owners_err(af, hm, cm, s0);
    }
  } else {
    const auto e = al_head(es);
    const auto path = xav_a64_csp_path(al_nth(int64_t{2}, e));
    const auto cold = (al_equal(path, "slow") || al_equal(path, "rt-cold"));
    const auto dup = al_equal(path, "dup");
    const auto pro = al_equal(path, "pro");
    const auto err = [&]() -> AlVal {
      if (!((al_nth(int64_t{3}, e) <= al_nth(int64_t{4}, e)) && (al_nth(int64_t{4}, e) <= n))) {
        return al_cat("imap range out of order: ", al_str(e));
      } else if ((pe >= int64_t{0}) && (!(al_nth(int64_t{3}, e) == pe))) {
        return al_cat("imap ranges leave a gap or overlap at ", al_str(e));
      } else if (al_truthy(cold)) {
        return xav_a64_csp_cold_ent_err(af, e, cm);
      } else if (al_truthy(dup)) {
        return xav_a64_csp_dup_ent_err(af, e, dg);
      } else if (al_truthy(pro)) {
        if ((al_nth(int64_t{0}, e) == int64_t{-1}) &&
          (al_nth(int64_t{1}, e) == int64_t{-1}) &&
          (al_nth(int64_t{3}, e) < al_nth(int64_t{4}, e))) {
          return nullptr;
        } else {
          return al_cat("malformed imap prologue range: ", al_str(e));
        }
      } else {
        return xav_a64_csp_hot_ent_err(af, e, cur, seen);
      }
    }();
    if (!al_is_null(err)) {
      return std::make_tuple(err, s0, hm, cm);
    } else if (al_truthy(pro)) {
      return xav_a64_csp_imap_walk(
        al_tail(es),
        af,
        n,
        cur,
        seen,
        al_if((s0 < int64_t{0}), [&]() { return al_nth(int64_t{3}, e); }, [&]() { return s0; }),
        al_nth(int64_t{4}, e),
        hm,
        al_put(cm, al_fx_sub(int64_t{-1099511627776LL}, al_nth(int64_t{3}, e)), al_list(al_nth(int64_t{3}, e), al_nth(int64_t{4}, e))),
        k,
        dg
      );
    } else if (al_truthy(cold)) {
      return xav_a64_csp_imap_walk(
        al_tail(es),
        af,
        n,
        cur,
        seen,
        al_if((s0 < int64_t{0}), [&]() { return al_nth(int64_t{3}, e); }, [&]() { return s0; }),
        al_nth(int64_t{4}, e),
        hm,
        [&]() -> AlVal {
          const auto ck = al_if(((al_nth(int64_t{0}, e) == int64_t{-1}) && (al_nth(int64_t{1}, e) == int64_t{-1})), [&]() { return al_fx_sub(int64_t{-2199023255552LL}, al_nth(int64_t{3}, e)); }, [&]() { return xav_a64_csp_pk(al_nth(int64_t{0}, e), al_nth(int64_t{1}, e)); });
          return al_put(cm, ck, al_list(al_nth(int64_t{3}, e), al_nth(int64_t{4}, e), al_nth(int64_t{2}, e)));
        }(),
        k,
        dg
      );
    } else if (al_truthy(dup)) {
      return xav_a64_csp_imap_walk(
        al_tail(es),
        af,
        n,
        cur,
        seen,
        al_if((s0 < int64_t{0}), [&]() { return al_nth(int64_t{3}, e); }, [&]() { return s0; }),
        al_nth(int64_t{4}, e),
        hm,
        [&]() -> AlVal {
          const auto dk = xav_a64_csp_dup_key(al_nth(int64_t{0}, e), al_nth(int64_t{1}, e));
          return al_put(cm, dk, al_cons(al_list(
            al_nth(int64_t{3}, e),
            al_nth(int64_t{4}, e),
            al_nth(int64_t{1}, al_nth(int64_t{2}, e))
          ), al_map_get_or(cm, dk, nullptr)));
        }(),
        k,
        al_put(dg, al_cons(al_nth(int64_t{0}, e), al_nth(int64_t{1}, al_nth(int64_t{2}, e))), al_fx_add(al_nth(int64_t{1}, e), int64_t{1}))
      );
    } else {
      const auto newb = (al_is_null(cur) || (!(al_head(cur) == al_nth(int64_t{0}, e))));
      return xav_a64_csp_imap_walk(
        al_tail(es),
        af,
        n,
        al_cons(al_nth(int64_t{0}, e), al_fx_add(al_nth(int64_t{1}, e), int64_t{1})),
        al_if((al_truthy(newb) && al_is_pair(cur)), [&]() { return al_put(seen, al_head(cur), true); }, [&]() { return seen; }),
        al_if((s0 < int64_t{0}), [&]() { return al_nth(int64_t{3}, e); }, [&]() { return s0; }),
        al_nth(int64_t{4}, e),
        al_put(hm, xav_a64_csp_pk(al_nth(int64_t{0}, e), al_nth(int64_t{1}, e)), al_list(al_nth(int64_t{3}, e), al_nth(int64_t{4}, e), al_nth(int64_t{2}, e))),
        cm,
        al_fx_add(k, int64_t{1}),
        dg
      );
    }
  }
}

/// Cold-map key of the duplicate ranges `((s e K) ...)` of AIR position `(bid, idx)` (negative: no cold range key).
// local
[[nodiscard]] int64_t xav_a64_csp_dup_key(int64_t bid, int64_t idx) {
  return al_fx_sub(int64_t{-1}, xav_a64_csp_pk(bid, idx));
}

/// Diagnostic for the duplicate imap entry `e` = `(bid idx (dup K) s e)`, or nil: an AIR position on the lowering's
/// `main` hot path (no two-path `call.clo`). A duplicate carries no call (xav-a64-csp-dup-call-err) and no def anchor
/// (its owner path `dup` matches none), so its code only moves and computes words; the edges leaving it rename like its
/// position's (xav-a64-csp-edge-ren).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, [[maybe_unused]] AlMap dg) {
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, e), al_nth(int64_t{1}, e));
  if (al_is_null(pi)) {
    return al_cat("imap names no AIR instruction: ", al_str(e));
  } else if (!(al_equal(xav_a64_csp_hot_path(pi, al_at_c<3>(af)), "main"))) {
    return al_cat("imap duplicate of a two-path instruction: ", al_str(e));
  } else {
    return std::nullopt;
  }
}

/// Diagnostic for the hot imap entry `e` under the open block `cur` and the finished blocks `seen`, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_hot_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, auto cur, AlMap seen) {
  const auto bid = al_nth(int64_t{0}, e);
  const auto idx = al_nth(int64_t{1}, e);
  const auto pi = xav_a64_csp_air_ins(af, bid, idx);
  const auto newb = (al_is_null(cur) || (!(al_head(cur) == bid)));
  if (al_is_null(pi)) {
    return al_cat("imap names no AIR instruction: ", al_str(e));
  } else if (!(al_equal(xav_a64_csp_path(al_nth(int64_t{2}, e)), xav_a64_csp_hot_path(pi, al_at_c<3>(af))))) {
    return al_cat("imap hot path of ", al_str(e), " is not the lowering path of ", al_nth(int64_t{1}, pi));
  } else if (al_truthy(newb) &&
    al_is_pair(cur) &&
    (!(al_tail(cur) == al_fx_add(al_len(al_at_c<6>(al_at(al_at_c<10>(af), al_head(cur)))), int64_t{1})))) {
    return al_cat("imap block ", al_str(al_head(cur)), " ends before its terminator");
  } else if (al_truthy(newb) && al_has(seen, bid)) {
    return al_cat("imap block ", al_str(bid), " is not contiguous");
  } else if (!(idx == al_if(al_truthy(newb), [&]() { return int64_t{0}; }, [&]() { return al_tail(cur); }))) {
    return al_cat("imap ranges of block ", al_str(bid), " are not in AIR order at ", al_str(e));
  } else {
    return std::nullopt;
  }
}

/// Diagnostic for the cold imap entry `e` (cold ranges so far `cm`), or nil: a non-empty range, at most one per owner, on
/// the `slow` path exactly for a two-path `call.clo`.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_cold_ent_err(std::vector<AlVal> af, std::vector<AlVal> e, AlMap cm) {
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, e), al_nth(int64_t{1}, e));
  const auto two = (al_is_pair(pi) &&
    al_equal(al_nth(int64_t{1}, pi), "call.clo") &&
    xav_a64_csp_clo_two_p(pi, al_at_c<3>(af)));
  if (!(al_nth(int64_t{3}, e) < al_nth(int64_t{4}, e))) {
    return al_cat("imap cold range is empty: ", al_str(e));
  } else if ((!((al_nth(int64_t{0}, e) == int64_t{-1}) && (al_nth(int64_t{1}, e) == int64_t{-1}))) &&
    al_has(cm, xav_a64_csp_pk(al_nth(int64_t{0}, e), al_nth(int64_t{1}, e)))) {
    return al_cat("imap owner has two cold ranges: ", al_str(e));
  } else if (!(al_eq(al_equal(xav_a64_csp_path(al_nth(int64_t{2}, e)), "slow"), two))) {
    return al_cat("imap cold path of ", al_str(e), " does not match its lowering");
  } else {
    return std::nullopt;
  }
}

/// Final A-CSP-0 walk result: every cold range's owner has a hot range (or is the prologue).
// local
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, AlMap, AlMap> xav_a64_csp_cold_owners_err([[maybe_unused]] std::vector<AlVal> af, AlMap hm, AlMap cm, int64_t s0) {
  const auto bad = al_map_fold([=](AlVal acc, int64_t key, auto r) -> AlVal {
    if ((!al_is_null(acc)) ||
      (key < int64_t{0}) ||
      al_has(hm, key) ||
      (key == xav_a64_csp_pk(int64_t{-1}, int64_t{-1}))) {
      return acc;
    } else {
      return al_cat("imap cold range has no owner: ", al_str(r));
    }
  }, nullptr, cm);
  return std::make_tuple(bad, s0, hm, cm);
}

/// Map `label -> defining index` of `v`.
// local
[[nodiscard]] AlMap xav_a64_csp_lbl_map(std::vector<AlVal> v, int64_t i, int64_t n, AlMap m) {
  if (i >= n) {
    return m;
  } else if (al_eq(al_head(al_at(v, i)), al_sym("lbl"))) {
    return xav_a64_csp_lbl_map(v, al_fx_add(i, int64_t{1}), n, al_put(m, xav_i1(al_at(v, i)), i));
  } else {
    return xav_a64_csp_lbl_map(v, al_fx_add(i, int64_t{1}), n, m);
  }
}

/// Diagnostic for a cold range `(s e)` of owner hot range `(hs he)`: its first instruction is a label targeted from the
/// owner's hot range and from nowhere outside the two ranges, and it ends in `b` back into the owner's hot range (or a
/// direct AIR successor block of its owner when jump-threading folded a trivial jump), or in a noreturn trap (`brk #0`),
/// or (`falls-p`) falls through into a duplicate of code after its owner.
/// True when v[j, e) contains only straight-line non-branching non-label ops (and calls only to noreturn traps).
// local
[[nodiscard]] bool xav_a64_csp_pure_trap_p(std::vector<AlVal> v, int64_t j, int64_t e) {
  if (j >= e) {
    return true;
  } else {
    const auto ins = al_at(v, j);
    if (al_eq(al_head(ins), al_sym("lbl")) ||
      al_eq(al_head(ins), al_sym("ret")) ||
      al_eq(al_head(ins), al_sym("br")) ||
      al_eq(al_head(ins), al_sym("blr")) ||
      al_truthy(xav_a64_csp_br_p(ins))) {
      return false;
    } else if (al_eq(al_head(ins), al_sym("bl")) && (!al_truthy(xav_a64_trap_lbl_p(xav_i1(ins))))) {
      return false;
    } else {
      return xav_a64_csp_pure_trap_p(v, al_fx_add(j, int64_t{1}), e);
    }
  }
}

// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_cold_shape_err(std::vector<AlVal> af, std::vector<AlVal> v, int64_t s, int64_t e, int64_t hs, int64_t he, AlMap lm, bool falls_p, int64_t ok, AlMap hm) {
  const auto l0 = al_at(v, s);
  const auto lbl = al_if(al_eq(al_head(l0), al_sym("lbl")), [&]() { return xav_i1(l0); }, [&]() { return nullptr; });
  const auto last = al_at(v, al_fx_sub(e, int64_t{1}));
  const auto tgt = xav_a64_csp_br_tgt(last);
  const auto ti = al_if(al_is_null(tgt), [&]() { return int64_t{-1}; }, [&]() { return al_map_get_or(lm, tgt, int64_t{-1}); });
  const auto refs = xav_a64_csp_lbl_refs(v, int64_t{0}, al_len(v), lbl, {});
  if (al_is_null(lbl)) {
    return al_cat("@", al_str(s), ": cold range does not begin with a label");
  } else if (!(al_truthy(xav_list_fold(
    [=](bool acc, auto j) -> bool {
      return (acc || ((j >= hs) && (j < he)));
    },
    nullptr,
    refs
  )))) {
    return al_cat("@", al_str(s), ": cold range is not entered from its owner's hot range");
  } else if ((!(al_eq(al_head(last), al_sym("brk")) &&
      (al_fx_sub(e, s) <= int64_t{7}) &&
      xav_a64_csp_pure_trap_p(v, al_fx_add(s, int64_t{1}), al_fx_sub(e, int64_t{1})))) &&
    (!(al_truthy(xav_list_fold(
      [=](bool ok2, auto j) -> bool {
        return (ok2 && (((j >= hs) && (j < he)) || ((j >= s) && (j < e))));
      },
      true,
      refs
    ))))) {
    return al_cat("@", al_str(s), ": cold range is entered from outside its owner");
  } else if (al_eq(al_head(last), al_sym("brk"))) {
    return std::nullopt;
  } else if (al_truthy(al_member(al_head(last), sexp(al_sym("b"), al_sym("b-far")))) &&
    (ti >= hs) &&
    (ti < he)) {
    return std::nullopt;
  } else if (al_truthy(al_member(al_head(last), sexp(al_sym("b"), al_sym("b-far")))) &&
    (ti >= int64_t{0}) &&
    xav_a64_csp_cold_rejoin_succ_p(af, v, hm, ti, ok)) {
    return std::nullopt;
  } else if (falls_p && (!al_truthy(xav_a64_csp_br_p(last)))) {
    return std::nullopt;
  } else {
    return al_cat("@", al_str(al_fx_sub(e, int64_t{1})), ": cold range neither rejoins its owner's hot range nor ends in a noreturn trap");
  }
}

/// True when branch target index `ti` is at the start (ignoring leading labels) of a direct AIR successor block of the
/// owner block encoded in `ok`.
// local
[[nodiscard]] bool xav_a64_csp_cold_rejoin_succ_p(std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, int64_t ti, int64_t ok) {
  const auto ob = al_fx_sub(al_shr(ok, int64_t{16}), int64_t{1});
  if ((ob < int64_t{0}) || (ob >= al_at_c<6>(af))) {
    return false;
  } else {
    return al_truthy(xav_list_fold(
      [=](bool hit, auto e) -> bool {
        if (hit) {
          return true;
        } else {
          const auto h = al_map_get_or(hm, xav_a64_csp_pk(al_head(e), int64_t{0}), nullptr);
          return (al_is_pair(h) &&
            (ti >= al_nth(int64_t{0}, h)) &&
            (ti <= al_nth(int64_t{1}, h)) &&
            al_truthy(xav_a64_csp_nocode_p(v, al_nth(int64_t{0}, h), ti)));
        }
      },
      nullptr,
      al_at(al_at_c<7>(af), ob)
    ));
  }
}

/// Diagnostic for a prologue-owned cold range v[s, e) (stack-guard, fuel and shrink-wrap stub code), or nil: it holds
/// no call other than a noreturn trap.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_stub_err(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return std::nullopt;
  } else if (al_truthy(al_member(al_head(al_at(v, s)), sexp(al_sym("bl"), al_sym("blr")))) &&
    (!(al_truthy(xav_a64_csp_noreturn_p(xav_i1(al_at(v, s)))) &&
      (al_fx_add(s, int64_t{1}) < e) &&
      al_eq(al_head(al_at(v, al_fx_add(s, int64_t{1}))), al_sym("brk"))))) {
    return al_cat("@", al_str(s), ": call in a prologue-owned cold range");
  } else {
    return xav_a64_csp_stub_err(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Indices of the branches of v[i, n) targeting `lbl`, on `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lbl_refs(std::vector<AlVal> v, int64_t i, int64_t n, AlVal lbl, std::vector<AlVal> acc) {
  if ((i >= n) || al_is_null(lbl)) {
    return acc;
  } else if (al_equal(xav_a64_csp_br_tgt(al_at(v, i)), lbl)) {
    return xav_a64_csp_lbl_refs(v, al_fx_add(i, int64_t{1}), n, lbl, al_cons(i, acc));
  } else {
    return xav_a64_csp_lbl_refs(v, al_fx_add(i, int64_t{1}), n, lbl, acc);
  }
}

/// Owner vector of `n` instructions: `(vec bid idx path cold-p)` for every index of a hot, cold or duplicate range, nil in
/// the prologue region and a `(pro)` range.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_owners(std::vector<AlVal> es, int64_t n) {
  return xav_a64_csp_range_vec(
    al_reverse(xav_list_fold(
      [=](std::vector<AlVal> a, auto e) -> std::vector<AlVal> {
        return al_cons(al_list(
          al_nth(int64_t{3}, e),
          al_nth(int64_t{4}, e),
          [&]() -> AlVal {
            if (al_equal(xav_a64_csp_path(al_nth(int64_t{2}, e)), "pro")) {
              return nullptr;
            } else {
              return std::vector<AlVal>{
                al_nth(int64_t{0}, e),
                al_nth(int64_t{1}, e),
                xav_a64_csp_path(al_nth(int64_t{2}, e)),
                al_member(xav_a64_csp_path(al_nth(int64_t{2}, e)), sexp("slow", "rt-cold")),
              };
            }
          }()
        ), a);
      },
      nullptr,
      es
    )),
    n
  );
}

/// `k` nils on `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_nils(int64_t k, std::vector<AlVal> acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_nils(al_fx_sub(k, int64_t{1}), al_cons(nullptr, acc));
  }
}

/// Vector of `n` entries holding `o` at every index of each `(s e o)` of the ascending disjoint ranges `rs`, nil
/// elsewhere (built as one list, linear in `n`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range_vec(std::vector<AlVal> rs, int64_t n) {
  return al_vec_from_list(xav_a64_csp_range_list(al_reverse(rs), n, {}));
}

/// Entries [0, p) of xav-a64-csp-range-vec for the descending ranges `rs`, onto `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range_list(std::vector<AlVal> rs, int64_t p, std::vector<AlVal> acc) {
  if (al_list_empty(rs)) {
    return xav_a64_csp_reps(al_fx_sub(p, int64_t{0}), nullptr, acc);
  } else {
    const auto r = al_head(rs);
    const auto s = al_nth(int64_t{0}, r);
    const auto e = al_if((al_nth(int64_t{1}, r) < p), [&]() { return al_nth(int64_t{1}, r); }, [&]() { return p; });
    return xav_a64_csp_range_list(
      al_tail(rs),
      al_if((s < p), [&]() { return s; }, [&]() { return p; }),
      xav_a64_csp_reps(
        al_fx_sub(e, al_if((s < e), [&]() { return s; }, [&]() { return e; })),
        al_nth(int64_t{2}, r),
        xav_a64_csp_reps(al_fx_sub(p, e), nullptr, acc)
      )
    );
  }
}

/// `k` copies of `x` on `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_reps(int64_t k, auto x, std::vector<AlVal> acc) {
  if (k <= int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_reps(al_fx_sub(k, int64_t{1}), x, al_cons(x, acc));
  }
}

/// A-CSP-0 imap check of entry ranges `es` against `af`: `(values err bind)` with
/// `bind = (vec owners hot-map cold-map S0 H)` (S0 the body start, H the hot end).
// local
[[nodiscard]] std::tuple<std::optional<std::string>, AlVal> xav_a64_csp_imap_check(std::vector<AlVal> es, std::vector<AlVal> af, std::vector<AlVal> v) {
  const auto n = al_len(v);
  const auto [e1, s0, hm, cm0] = xav_a64_csp_imap_walk(
    es,
    af,
    n,
    nullptr,
    {},
    int64_t{-1},
    int64_t{-1},
    {},
    {},
    int64_t{0},
    {}
  );
  if (!al_is_null(e1)) {
    return std::make_tuple(e1, nullptr);
  } else {
    const auto cm = al_map_fold([=](AlMap m, int64_t k, auto r) -> AlMap {
      if ((k < int64_t{0}) && (k > int64_t{-2199023255552LL})) {
        return m;
      } else {
        return al_put(m, k, r);
      }
    }, AlMap{}, cm0);
    const auto dm = al_map_fold([=](AlMap m, int64_t k, auto r) -> AlMap {
      if ((k < int64_t{0}) && (k > int64_t{-1099511627776LL})) {
        return al_put(m, al_fx_sub(int64_t{-1}, k), r);
      } else {
        return m;
      }
    }, AlMap{}, cm0);
    const auto pm = xav_a64_csp_pro_map(v, int64_t{0}, n, nullptr, int64_t{-1}, int64_t{-1});
    const auto e5 = al_map_fold([=](AlVal acc, int64_t k, auto r) -> AlVal {
      if ((!al_is_null(acc)) || (k > int64_t{-1099511627776LL}) || (k <= int64_t{-2199023255552LL})) {
        return acc;
      } else {
        return xav_a64_csp_pro_rng_err(v, pm, al_nth(int64_t{0}, r), al_nth(int64_t{1}, r));
      }
    }, nullptr, cm0);
    const auto ds = al_map_fold([=](AlMap m, int64_t k, auto rs) -> AlMap {
      return xav_list_fold(
        [=](AlMap m2, auto r) -> AlMap {
          return al_put(m2, al_nth(int64_t{0}, r), k);
        },
        m,
        rs
      );
    }, AlMap{}, dm);
    const auto lm = xav_a64_csp_lbl_map(v, int64_t{0}, n, {});
    const auto e3 = al_map_fold([=](AlVal acc, int64_t k, auto r) -> AlVal {
      if (!al_is_null(acc)) {
        return acc;
      } else if ((k <= int64_t{-2199023255552LL}) || (k == xav_a64_csp_pk(int64_t{-1}, int64_t{-1}))) {
        return xav_a64_csp_stub_err(v, al_nth(int64_t{0}, r), al_nth(int64_t{1}, r));
      } else {
        const auto hr = al_map_get_or(hm, k, al_list(int64_t{0}, s0, "main"));
        return xav_a64_csp_cold_shape_err(
          af,
          v,
          al_nth(int64_t{0}, r),
          al_nth(int64_t{1}, r),
          al_nth(int64_t{0}, hr),
          al_nth(int64_t{1}, hr),
          lm,
          xav_a64_csp_dup_falls_p(af, ds, al_nth(int64_t{1}, r), k),
          k,
          hm
        );
      }
    }, nullptr, cm);
    const auto e4 = al_map_fold([=](AlVal acc, int64_t k, auto rs) -> AlVal {
      if (al_is_null(acc)) {
        return xav_list_fold(
          [=](AlVal a, auto r) -> AlVal {
            if (!al_is_null(a)) {
              return a;
            } else if (al_truthy(xav_a64_csp_dup_call_err(v, al_nth(int64_t{0}, r), al_nth(int64_t{1}, r)))) {
              return xav_a64_csp_dup_call_err(v, al_nth(int64_t{0}, r), al_nth(int64_t{1}, r));
            } else {
              return xav_a64_csp_dup_shape_err(
                v,
                al_nth(int64_t{0}, r),
                al_nth(int64_t{1}, r),
                al_map_get_or(hm, k, nullptr)
              );
            }
          },
          nullptr,
          rs
        );
      } else {
        return acc;
      }
    }, nullptr, dm);
    if (!al_is_null(e5)) {
      return std::make_tuple(e5, nullptr);
    } else if (!al_is_null(e3)) {
      return std::make_tuple(e3, nullptr);
    } else if (!al_is_null(e4)) {
      return std::make_tuple(e4, nullptr);
    } else if (al_truthy(al_map_fold([=](bool acc, int64_t k, auto r) -> bool {
      return (acc || (al_equal(xav_a64_csp_path(al_nth(int64_t{2}, r)), "fast") && (!(al_has(cm, k)))));
    }, nullptr, hm))) {
      return std::make_tuple("imap: a two-path call.clo has no slow cold range", nullptr);
    } else {
      return std::make_tuple(std::nullopt, std::vector<AlVal>{xav_a64_csp_owners(es, n), hm, cm, s0, n, dm});
    }
  }
}

/// Diagnostic for a `(pro)` range v[s, e), or nil: code of no AIR owner (the frame push of a shrink-wrapped path into
/// the body, glue a pass placed in a shrink-wrapped prefix) holding no call. It binds no def anchor and renames on no
/// edge (its values are fresh words), while every token rule (stores, clobbers, frame words) still checks it.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_pro_rng_err(std::vector<AlVal> v, [[maybe_unused]] std::vector<AlVal> pm, int64_t s, int64_t e) {
  if (xav_a64_csp_pro_rng_ok_p(v, s, e)) {
    return std::nullopt;
  } else {
    return al_cat("@", al_str(s), ": imap prologue range holds a call");
  }
}

/// True when v[j, e) holds no call.
// local
[[nodiscard]] bool xav_a64_csp_pro_rng_ok_p(std::vector<AlVal> v, int64_t j, int64_t e) {
  if (j >= e) {
    return true;
  } else if (al_truthy(al_member(al_head(al_at(v, j)), sexp(al_sym("bl"), al_sym("blr"))))) {
    return false;
  } else {
    return xav_a64_csp_pro_rng_ok_p(v, al_fx_add(j, int64_t{1}), e);
  }
}

/// True when index `e` (the end of a cold range of owner key `ok`) starts a duplicate range (`ds`: start -> position key)
/// of a later position of the owner's block or of a direct AIR successor block of the owner's block.
// local
[[nodiscard]] bool xav_a64_csp_dup_falls_p(std::vector<AlVal> af, AlMap ds, int64_t e, int64_t ok) {
  const auto dk = al_map_get_or(ds, e, int64_t{-1});
  if (dk < int64_t{0}) {
    return false;
  } else {
    const auto ob = al_fx_sub(al_shr(ok, int64_t{16}), int64_t{1});
    const auto db = al_fx_sub(al_shr(dk, int64_t{16}), int64_t{1});
    return (((db == ob) && ((dk & int64_t{65535}) > (ok & int64_t{65535}))) ||
      ((ob >= int64_t{0}) &&
        (ob < al_at_c<6>(af)) &&
        al_is_pair(xav_a64_csp_alist(db, al_at(al_at_c<7>(af), ob)))));
  }
}

/// Diagnostic for the duplicate range v[s, e) of a position with hot range `h` = `(hs he path)`, or nil: its
/// instructions but labels, branches and register moves have, in order, the opcodes of the first ones of the hot range
/// (a copy of the start of the position's code: registers may be renamed and moved, branches retargeted, inverted or
/// added), and a duplicate holding a branch copies some computation (its edges are its position's).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_shape_err(std::vector<AlVal> v, int64_t s, int64_t e, auto h) {
  const auto d = al_reverse(xav_a64_csp_ops_of(v, s, e, {}));
  const auto m = al_if(al_is_pair(h), [&]() { return al_reverse(xav_a64_csp_ops_of(v, al_nth(int64_t{0}, h), al_nth(int64_t{1}, h), {})); }, [&]() { return nullptr; });
  if (al_is_pair(h) &&
    xav_a64_csp_prefix_p(d, m) &&
    (al_is_pair(d) || (!(xav_a64_csp_has_br_p(v, s, e))))) {
    return std::nullopt;
  } else {
    return al_cat("@", al_str(s), ": duplicate range is no copy of its instruction's hot range");
  }
}

/// True when list `a` is a prefix of list `b` (`equal` elements).
// local
[[nodiscard]] bool xav_a64_csp_prefix_p(std::vector<AlVal> a, std::vector<AlVal> b) {
  if (al_list_empty(a)) {
    return true;
  } else if (al_list_empty(b)) {
    return false;
  } else if (al_equal(al_head(a), al_head(b))) {
    return xav_a64_csp_prefix_p(al_tail(a), al_tail(b));
  } else {
    return false;
  }
}

/// True when v[s, e) holds a branch.
// local
[[nodiscard]] bool xav_a64_csp_has_br_p(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return false;
  } else if (al_truthy(xav_a64_csp_br_p(al_at(v, s)))) {
    return true;
  } else {
    return xav_a64_csp_has_br_p(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Opcodes of v[s, e) but labels, branches and register moves, in order (reversed on `acc`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ops_of(std::vector<AlVal> v, int64_t s, int64_t e, std::vector<AlVal> acc) {
  if (s >= e) {
    return acc;
  } else if (al_truthy(al_member(al_head(al_at(v, s)), sexp(al_sym("lbl"), al_sym("mov-rr"), al_sym("fmov-dd")))) ||
    al_truthy(xav_a64_csp_br_p(al_at(v, s)))) {
    return xav_a64_csp_ops_of(v, al_fx_add(s, int64_t{1}), e, acc);
  } else {
    return xav_a64_csp_ops_of(v, al_fx_add(s, int64_t{1}), e, al_cons(al_head(al_at(v, s)), acc));
  }
}

/// Diagnostic for a call in the duplicate range v[s, e), or nil (a copy of a call would break the call bijection).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_call_err(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return std::nullopt;
  } else if (al_truthy(al_member(al_head(al_at(v, s)), sexp(al_sym("bl"), al_sym("blr"))))) {
    return al_cat("@", al_str(s), ": call in a duplicate range");
  } else {
    return xav_a64_csp_dup_call_err(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Index after the stage-slot scrub that follows `bl rt_b_error` at `k - 1`: `movz x16, #7`, X stores of x16 to frame
/// words (single, pair, or the far-offset `sub x17, x29, #k` address and its store).
// local
[[nodiscard]] int64_t xav_a64_csp_scrub_end(std::vector<AlVal> v, int64_t k, int64_t n) {
  if (k >= n) {
    return k;
  } else {
    const auto ins = al_at(v, k);
    if (al_equal(ins, sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}))) {
      return xav_a64_csp_scrub_end(v, al_fx_add(k, int64_t{1}), n);
    } else if (al_truthy(al_member(al_head(ins), sexp(al_sym("stur-x"), al_sym("str-x")))) &&
      al_equal(xav_i1(ins), int64_t{16}) &&
      al_equal(xav_i2(ins), int64_t{29})) {
      return xav_a64_csp_scrub_end(v, al_fx_add(k, int64_t{1}), n);
    } else if (al_eq(al_head(ins), al_sym("stp-off")) &&
      al_equal(xav_i1(ins), int64_t{16}) &&
      al_equal(xav_i2(ins), int64_t{16}) &&
      al_equal(xav_i3(ins), int64_t{29})) {
      return xav_a64_csp_scrub_end(v, al_fx_add(k, int64_t{1}), n);
    } else if (al_truthy(al_member(al_head(ins), sexp(al_sym("sub-i"), al_sym("sub-i12")))) &&
      al_equal(xav_i1(ins), int64_t{17}) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      (al_fx_add(k, int64_t{1}) < n) &&
      al_truthy([&]() -> AlVal {
        const auto nx = al_at(v, al_fx_add(k, int64_t{1}));
        return al_and(
          al_member(al_head(nx), sexp(al_sym("stur-x"), al_sym("str-x"))),
          [&]() -> AlVal {
            return (al_equal(xav_i1(nx), int64_t{16}) && al_equal(xav_i2(nx), int64_t{17}));
          }
        );
      }())) {
      return xav_a64_csp_scrub_end(v, al_fx_add(k, int64_t{2}), n);
    } else {
      return k;
    }
  }
}

/// True when the instructions after a `bl rt_b_error` at `k - 1` are the stage scrub and the exact forwarding epilogue
/// of xa-be-a64-emit-mv-fwd-epilogue: `ldr x16, [x28, #224]`, `cmp x16, x29`, `b.ne L`, the marker forward
/// `ldr x16, [x29]` / `str x16, [x28, #224]`, `L:` and straight-line code to `ret` (no call, trap, branch or label).
// local
[[nodiscard]] bool xav_a64_csp_fwd_p(std::vector<AlVal> v, int64_t k, int64_t n) {
  const auto j = xav_a64_csp_scrub_end(v, k, n);
  return ((al_fx_add(j, int64_t{5}) < n) &&
    al_equal(al_at(v, j), sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224})) &&
    al_equal(al_at(v, al_fx_add(j, int64_t{1})), sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29})) &&
    al_eq(al_head(al_at(v, al_fx_add(j, int64_t{2}))), al_sym("bcond")) &&
    al_equal(xav_i1(al_at(v, al_fx_add(j, int64_t{2}))), "ne") &&
    al_equal(al_at(v, al_fx_add(j, int64_t{3})), sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0})) &&
    al_equal(al_at(v, al_fx_add(j, int64_t{4})), sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224})) &&
    al_equal(al_at(v, al_fx_add(j, int64_t{5})), al_list(al_sym("lbl"), xav_i2(al_at(v, al_fx_add(j, int64_t{2}))))) &&
    xav_a64_csp_ret_ahead_p(v, al_fx_add(j, int64_t{6}), n));
}

/// True when v[i, ...) reaches `ret` through straight-line code with no call, trap, branch or label.
// local
[[nodiscard]] bool xav_a64_csp_ret_ahead_p(std::vector<AlVal> v, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else if (al_eq(al_head(al_at(v, i)), al_sym("ret"))) {
    return true;
  } else if (al_truthy(xav_a64_csp_cut_p(al_at(v, i)))) {
    return false;
  } else {
    return xav_a64_csp_ret_ahead_p(v, al_fx_add(i, int64_t{1}), n);
  }
}

/// Expected `(origin-text . sp)` of the call at `k`, re-derived from its machine shape.
[[nodiscard]] AlVal xav_a64_csp_origin(std::vector<AlVal> v, int64_t k, int64_t n) {
  const auto ins = al_at(v, k);
  const auto tgt = xav_i1(ins);
  if (al_eq(al_head(ins), al_sym("blr"))) {
    return al_cons("(icall)", int64_t{1});
  } else if (al_truthy(xav_a64_csp_noreturn_p(tgt)) &&
    (al_fx_add(k, int64_t{1}) < n) &&
    al_eq(al_head(al_at(v, al_fx_add(k, int64_t{1}))), al_sym("brk"))) {
    return al_cons("(rt trap)", int64_t{0});
  } else if (al_equal(tgt, "rt_b_error") && xav_a64_csp_fwd_p(v, al_fx_add(k, int64_t{1}), n)) {
    return al_cons("(rt trap-user)", int64_t{0});
  } else if (al_equal(tgt, "rt_alloc")) {
    return al_cons("(rt alloc)", int64_t{1});
  } else if (al_is_str(tgt)) {
    return al_cons(al_cat("(call \"", tgt, "\")"), int64_t{1});
  } else {
    return al_cons("(icall)", int64_t{1});
  }
}

/// Canonical text of a parsed origin form.
// local
[[nodiscard]] std::string xav_a64_csp_origin_text(AlVal o) {
  const auto h = xav_a64_csp_head(o);
  if (al_equal(h, "call") && (xav_list_len(o) == int64_t{2}) && al_is_str(al_nth(int64_t{1}, o))) {
    return al_cat("(call \"", al_nth(int64_t{1}, o), "\")");
  } else if (al_equal(h, "rt") && (xav_list_len(o) == int64_t{2})) {
    return al_cat("(rt ", xav_a64_csp_atom(al_nth(int64_t{1}, o)), ")");
  } else if (al_equal(h, "icall") && (xav_list_len(o) == int64_t{1})) {
    return "(icall)";
  } else {
    return al_cat("?", al_str(o));
  }
}

/// Map `idx -> record` of call records, or a diagnostic for a duplicate index.
// local
[[nodiscard]] AlVal xav_a64_csp_calls_map(AlVal recs, AlMap m) {
  if (al_is_null(recs)) {
    return m;
  } else if (al_has(m, al_nth(int64_t{0}, al_head(recs)))) {
    return al_cat("duplicate call record at ", al_str(al_nth(int64_t{0}, al_head(recs))));
  } else {
    return xav_a64_csp_calls_map(
      al_tail(recs),
      al_put(m, al_nth(int64_t{0}, al_head(recs)), al_head(recs))
    );
  }
}

/// Diagnostic for the machine call `m` at `j` claimed as path `path` of AIR call `pi`, or nil: `call` / `call.u` is a
/// `bl` to the callee's entry label, `call.rt` a `bl` to its runtime routine, `call.clo` `bl rt_call_clo` on its slow
/// path and a `blr` or `bl rt_call_clo` on its hot path, `call.ext*` any `bl` / `blr`.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_air_tgt_err(std::vector<AlVal> prep, std::vector<AlVal> pi, std::vector<AlVal> m, std::string path, int64_t j) {
  const auto op = al_nth(int64_t{1}, pi);
  const auto c = xav_a64_csp_callee(al_nth(int64_t{2}, pi));
  const auto lbl = al_map_get_or(al_at_c<5>(prep), c, nullptr);
  const auto ok = [&]() -> AlVal {
    if (al_truthy(al_member(op, sexp("call", "call.u")))) {
      return (al_eq(al_head(m), al_sym("bl")) &&
        al_is_str(xav_i1(m)) &&
        (al_is_null(lbl) || al_equal(xav_i1(m), lbl)) &&
        (!(al_truthy(xav_str_starts_with_p(xav_i1(m), "rt_")))));
    } else if (al_equal(op, "call.rt")) {
      return (al_eq(al_head(m), al_sym("bl")) && al_equal(xav_i1(m), c));
    } else if (al_equal(op, "call.clo")) {
      if (al_equal(path, "slow")) {
        return (al_eq(al_head(m), al_sym("bl")) && al_equal(xav_i1(m), "rt_call_clo"));
      } else {
        return (al_eq(al_head(m), al_sym("blr")) ||
          (al_eq(al_head(m), al_sym("bl")) && al_equal(xav_i1(m), "rt_call_clo")));
      }
    } else if (al_truthy(al_member(op, sexp("call.ext", "call.ext.raw")))) {
      return true;
    } else {
      return nullptr;
    }
  }();
  if (al_truthy(ok)) {
    return std::nullopt;
  } else {
    return al_cat("@", al_str(j), ": ", al_str(al_head(m)), " ", al_str(xav_i1(m)), " is not the ", path, " call of AIR ", op, " ", c);
  }
}

/// Diagnostic for an `(air BLK IDX PATH)` record `rec` of the call at `j` (owner vector `ov`), or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_air_rec_err(std::vector<AlVal> prep, AlVal af, std::vector<AlVal> v, int64_t j, std::vector<AlVal> rec, std::vector<AlVal> ov) {
  const auto o = al_nth(int64_t{1}, rec);
  const auto ok_shape = al_and(
    (xav_list_len(o) == int64_t{4}),
    [&]() -> AlVal {
      return al_and(
        fixnump(al_nth(int64_t{1}, o)),
        [&]() -> AlVal {
          return al_and(
            fixnump(al_nth(int64_t{2}, o)),
            [&]() -> AlVal {
              return (!(al_equal(xav_a64_csp_path(al_nth(int64_t{3}, o)), "")));
            }
          );
        }
      );
    }
  );
  const auto path = al_if(al_truthy(ok_shape), [&]() { return xav_a64_csp_path(al_nth(int64_t{3}, o)); }, [&]() { return ""; });
  const auto pi = al_if((al_truthy(ok_shape) && al_is_vec(af)), [&]() { return xav_a64_csp_air_ins(af, al_nth(int64_t{1}, o), al_nth(int64_t{2}, o)); }, [&]() { return nullptr; });
  const auto ow = al_at(ov, j);
  if (!al_is_vec(af)) {
    return al_cat("@", al_str(j), ": (air ...) call origin in a dump without AIR-L");
  } else if (!al_truthy(ok_shape)) {
    return al_cat("@", al_str(j), ": malformed (air BLK IDX PATH) origin");
  } else if (al_is_null(pi)) {
    return al_cat("@", al_str(j), ": call origin names no AIR instruction");
  } else if (!(al_truthy(xav_a64_csp_call_op_p(al_nth(int64_t{1}, pi))))) {
    return al_cat("@", al_str(j), ": call origin names AIR ", al_nth(int64_t{1}, pi), ", which is no call");
  } else if ((!(al_eq(ow, al_sym("any")))) &&
    (!(al_is_vec(ow) &&
      (al_at_c<0>(ow) == al_nth(int64_t{1}, o)) &&
      (al_at_c<1>(ow) == al_nth(int64_t{2}, o)) &&
      al_equal(al_at_c<2>(ow), path)))) {
    return al_cat("@", al_str(j), ": call lies outside the ", path, " range of its AIR call");
  } else if (!(al_is_null(xav_a64_csp_air_tgt_err(prep, pi, al_at(v, j), path, j)))) {
    return xav_a64_csp_air_tgt_err(prep, pi, al_at(v, j), path, j);
  } else if (!(al_nth(int64_t{2}, rec) == xav_a64_csp_air_sp(prep, pi))) {
    return al_cat("@", al_str(j), ": recorded safepoint bit ", al_str(al_nth(int64_t{2}, rec)), " differs from the recomputed ", al_str(xav_a64_csp_air_sp(prep, pi)));
  } else {
    return std::nullopt;
  }
}

/// True when `v[j+1, min(j+8, n))` holds `(bl "rt_tail_guard_chk")` (the slow path of a guarded `tailcall.clo`).
// local
[[nodiscard]] bool xav_a64_csp_tail_guard_chk_p(std::vector<AlVal> v, int64_t j, int64_t n, int64_t k) {
  if ((j >= n) || (k <= int64_t{0})) {
    return false;
  } else if (al_eq(al_head(al_at(v, j)), al_sym("bl")) &&
    al_equal(xav_i1(al_at(v, j)), "rt_tail_guard_chk")) {
    return true;
  } else {
    return xav_a64_csp_tail_guard_chk_p(v, al_fx_add(j, int64_t{1}), n, al_fx_sub(k, int64_t{1}));
  }
}

/// Diagnostic for a backend-origin record `rec` of the call at `j`, or nil: its origin and safepoint bit are the ones
/// its machine shape re-derives; with AIR-L, `(rt trap-user)` belongs to the hot range of a `trap user` terminator and
/// the machine call of an AIR call may not carry a backend origin.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_rt_rec_err(std::vector<AlVal> prep, AlVal af, std::vector<AlVal> v, int64_t j, int64_t n, std::vector<AlVal> rec, std::vector<AlVal> ov) {
  const auto exp_ = xav_a64_csp_origin(v, j, n);
  const auto txt = xav_a64_csp_origin_text(al_nth(int64_t{1}, rec));
  const auto ow = al_if(al_is_vec(af), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
  const auto pi = al_if(al_is_vec(ow), [&]() { return xav_a64_csp_air_ins(af, al_at_c<0>(ow), al_at_c<1>(ow)); }, [&]() { return nullptr; });
  const auto op = al_if(al_is_pair(pi), [&]() { return al_nth(int64_t{1}, pi); }, [&]() { return ""; });
  if (!(al_equal(txt, al_head(exp_)))) {
    return al_cat("@", al_str(j), ": call origin ", txt, " does not match its machine shape ", al_head(exp_));
  } else if (!(al_nth(int64_t{2}, rec) == al_tail(exp_))) {
    return al_cat("@", al_str(j), ": recorded safepoint bit ", al_str(al_nth(int64_t{2}, rec)), " differs from the recomputed ", al_str(al_tail(exp_)));
  } else if (!al_is_vec(af)) {
    return std::nullopt;
  } else if (al_equal(txt, "(rt trap-user)") &&
    al_is_vec(ow) &&
    (!(al_equal(op, "trap") &&
      al_equal(xav_a64_csp_callee(al_nth(int64_t{2}, pi)), "user") &&
      (!al_truthy(al_at_c<3>(ow)))))) {
    return al_cat("@", al_str(j), ": (rt trap-user) call outside the hot range of a trap user terminator");
  } else if (al_is_pair(pi) &&
    al_truthy(xav_a64_csp_call_op_p(op)) &&
    al_is_null(xav_a64_csp_air_tgt_err(prep, pi, al_at(v, j), al_at_c<2>(ow), j)) &&
    (!(al_equal(txt, "(call \"rt_call_clo\")") &&
      xav_a64_csp_tail_guard_chk_p(v, al_fx_add(j, int64_t{1}), n, int64_t{8})))) {
    return al_cat("@", al_str(j), ": the machine call of AIR ", op, " carries the backend origin ", txt);
  } else if (al_truthy(xav_str_starts_with_p(txt, "(call ")) &&
    (!(al_truthy(xav_str_starts_with_p(txt, "(call \"rt_")))) &&
    al_is_vec(ow)) {
    return al_cat("@", al_str(j), ": direct call ", txt, " has no AIR origin");
  } else {
    return std::nullopt;
  }
}

/// A-CSP-1 over v[i, n): every `bl`/`blr` has its record (AIR or backend origin checked) and no record names any other
/// instruction; returns `(values err bound)` with `bound` mapping an AIR position key to its `(j . path)` calls.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, AlMap> xav_a64_csp_calls_loop(std::vector<AlVal> prep, AlVal af, std::vector<AlVal> v, int64_t i, int64_t n, AlMap cm, std::vector<AlVal> ov, int64_t k, AlMap bound) {
  if (i >= n) {
    return std::make_tuple(al_if((k == al_len(cm)), [&]() { return nullptr; }, [&]() { return "call record names an instruction that is no bl or blr"; }), bound);
  } else {
    const auto op = al_head(al_at(v, i));
    if (!(al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr")))) {
      return xav_a64_csp_calls_loop(prep, af, v, al_fx_add(i, int64_t{1}), n, cm, ov, k, bound);
    } else {
      const auto rec = al_map_get_or(cm, i, nullptr);
      const auto air_p = (al_is_pair(rec) && al_equal(xav_a64_csp_head(al_nth(int64_t{1}, rec)), "air"));
      const auto err = [&]() -> AlVal {
        if (al_is_null(rec)) {
          return al_cat("@", al_str(i), ": ", al_str(op), " has no call record (expected ", al_head(xav_a64_csp_origin(v, i, n)), ")");
        } else if (al_truthy(air_p)) {
          return xav_a64_csp_air_rec_err(prep, af, v, i, rec, ov);
        } else {
          return xav_a64_csp_rt_rec_err(prep, af, v, i, n, rec, ov);
        }
      }();
      const auto key = [&]() -> AlVal {
        if (al_truthy(air_p)) {
          return xav_a64_csp_pk(
            al_nth(int64_t{1}, al_nth(int64_t{1}, rec)),
            al_nth(int64_t{2}, al_nth(int64_t{1}, rec))
          );
        } else {
          return int64_t{0};
        }
      }();
      const auto path = al_if(al_truthy(air_p), [&]() { return xav_a64_csp_path(al_nth(int64_t{3}, al_nth(int64_t{1}, rec))); }, [&]() { return ""; });
      const auto prev = al_map_get_or(bound, key, nullptr);
      if (!al_is_null(err)) {
        return std::make_tuple(err, bound);
      } else if (al_truthy(air_p) && al_is_pair(xav_a64_csp_alist_v(path, prev))) {
        return std::make_tuple(al_cat("@", al_str(i), ": second ", path, " call record of one AIR call"), bound);
      } else {
        return xav_a64_csp_calls_loop(
          prep,
          af,
          v,
          al_fx_add(i, int64_t{1}),
          n,
          cm,
          ov,
          al_fx_add(k, int64_t{1}),
          al_if(al_truthy(air_p), [&]() { return al_put(bound, key, al_cons(al_cons(i, path), prev)); }, [&]() { return bound; })
        );
      }
    }
  }
}

/// Entry of `(j . path)` list `xs` whose path is `p`, or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_alist_v(std::string p, AlVal xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_equal(al_tail(al_head(xs)), p)) {
    return al_head(xs);
  } else {
    return xav_a64_csp_alist_v(p, al_tail(xs));
  }
}

/// End of block `bi`'s terminator hot range (its last position `ni`), or `dflt`.
// local
[[nodiscard]] int64_t xav_a64_csp_blk_end(AlMap hm, int64_t bi, int64_t ni, int64_t dflt) {
  const auto h = al_map_get_or(hm, xav_a64_csp_pk(bi, ni), nullptr);
  if (al_is_pair(h)) {
    return al_nth(int64_t{1}, h);
  } else {
    return dflt;
  }
}

/// True when the hot range `(s e)` holds a sibling tail call (`b` / `b-far` to a function label).
// local
[[nodiscard]] bool xav_a64_csp_tail_in_p(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return false;
  } else if (al_truthy(al_member(al_head(al_at(v, s)), sexp(al_sym("b"), al_sym("b-far")))) &&
    al_is_str(xav_i1(al_at(v, s))) &&
    (!(al_truthy(xav_str_starts_with_p(xav_i1(al_at(v, s)), ".L"))))) {
    return true;
  } else {
    return xav_a64_csp_tail_in_p(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Bijection rest of A-CSP-1: every eligible AIR call with a non-empty hot range has its machine call on every path its
/// lowering requires (a sibling tail call excused), from block `bi`.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_missing_calls(std::vector<AlVal> prep, std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, AlMap cm_cold, AlMap bound, int64_t bi) {
  if (bi >= al_at_c<6>(af)) {
    return std::nullopt;
  } else {
    const auto b = al_at(al_at_c<10>(af), bi);
    const auto err = xav_a64_csp_missing_blk(prep, af, v, hm, cm_cold, bound, bi, al_at_c<6>(b), int64_t{0});
    if (!al_is_null(err)) {
      return al_narrow<std::optional<std::string>>(err);
    } else {
      return xav_a64_csp_missing_calls(prep, af, v, hm, cm_cold, bound, al_fx_add(bi, int64_t{1}));
    }
  }
}

/// xav-a64-csp-missing-calls over the instructions iv[i, ...) of block `bi`.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_missing_blk(std::vector<AlVal> prep, std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, AlMap cm_cold, AlMap bound, int64_t bi, std::vector<AlVal> iv, int64_t i) {
  if (i >= al_len(iv)) {
    return std::nullopt;
  } else {
    const auto pi = al_at(iv, i);
    const auto key = xav_a64_csp_pk(bi, i);
    const auto hr = al_map_get_or(hm, key, nullptr);
    const auto bs = al_map_get_or(bound, key, nullptr);
    const auto hp = xav_a64_csp_hot_path(pi, al_at_c<3>(af));
    const auto miss = [&]() -> AlVal {
      if (!(al_truthy(xav_a64_csp_eligible_p(prep, af, bi, i)))) {
        return nullptr;
      } else if (al_is_null(hr) || (al_nth(int64_t{0}, hr) >= al_nth(int64_t{1}, hr))) {
        return nullptr;
      } else if (al_is_null(xav_a64_csp_alist_v(hp, bs)) &&
        (!(xav_a64_csp_tail_in_p(
          v,
          al_nth(int64_t{0}, hr),
          xav_a64_csp_blk_end(hm, bi, al_len(iv), al_nth(int64_t{1}, hr))
        )))) {
        return hp;
      } else if (al_equal(hp, "fast") && al_is_null(xav_a64_csp_alist_v("slow", bs))) {
        return "slow";
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(miss)) {
      return xav_a64_csp_missing_blk(
        prep,
        af,
        v,
        hm,
        cm_cold,
        bound,
        bi,
        iv,
        al_fx_add(i, int64_t{1})
      );
    } else {
      return al_cat("AIR ", al_nth(int64_t{1}, pi), " at (", al_str(bi), " ", al_str(i), ") has no ", miss, " call record");
    }
  }
}

/// True when `x` is a proven tag-000 word (`tag0`, `(f0 . ns)`, fixnum constant with low 3 bits clear, `csel` of two
/// tag-000 words, or a value token whose names all map to `tag0` in `gcs`).
// local
[[nodiscard]] bool xav_a64_csp_tag0_p(auto x, AlMap gcs) {
  if (al_eq(x, al_sym("tag0"))) {
    return true;
  } else if (!al_is_pair(x)) {
    return false;
  } else if (al_eq(al_head(x), al_sym("f0"))) {
    return true;
  } else if (al_eq(al_head(x), al_sym("k"))) {
    return ((al_tail(x) & int64_t{7}) == int64_t{0});
  } else if (al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_tag0_p(al_nth(int64_t{1}, x), gcs) &&
      xav_a64_csp_tag0_p(al_nth(int64_t{2}, x), gcs));
  } else if (al_truthy(al_member(al_head(x), sexp(al_sym("v"), al_sym("w"))))) {
    return (al_is_pair(xav_a64_csp_tnames(x)) &&
      al_truthy(xav_list_fold(
        [=](bool acc, auto nm) -> bool {
          return (acc && al_eq(al_map_get_or(gcs, nm, nullptr), al_sym("tag0")));
        },
        true,
        xav_a64_csp_tnames(x)
      )));
  } else {
    return false;
  }
}

/// Step pure tag-000-preserving bitwise/multiply-add ops (`orr-r`, `eor-r`, `and-r`, `madd`, `msub`, `neg-r`, `lslv`)
/// into `tag0` when operands mathematically guarantee low 3 bits == 000 and none holds a pointer-bearing token, else nil.
// local
[[nodiscard]] AlVal xav_a64_csp_step_tag0(std::vector<AlVal> st, std::vector<AlVal> ins, AlVal d, auto vt, AlMap gcs) {
  const auto op = al_head(ins);
  const auto a = xav_a64_csp_gtok(st, xav_i2(ins), nullptr);
  const auto b = al_if(al_eq(op, al_sym("neg-r")), [&]() { return al_cons(al_sym("k"), int64_t{0}); }, [&]() { return xav_a64_csp_gtok(st, xav_i3(ins), nullptr); });
  if (al_truthy(xav_a64_csp_frame_tok_p(a)) ||
    al_truthy(xav_a64_csp_frame_tok_p(b)) ||
    xav_a64_csp_tc_tok_p(a) ||
    xav_a64_csp_tc_tok_p(b) ||
    xav_a64_csp_ptr_src_p(a, vt, gcs) ||
    xav_a64_csp_ptr_src_p(b, vt, gcs)) {
    return nullptr;
  } else if (al_truthy(al_member(op, sexp(al_sym("orr-r"), al_sym("eor-r"))))) {
    if (xav_a64_csp_tag0_p(a, gcs) && xav_a64_csp_tag0_p(b, gcs)) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return nullptr;
    }
  } else if (al_eq(op, al_sym("and-r"))) {
    if (xav_a64_csp_tag0_p(a, gcs) || xav_a64_csp_tag0_p(b, gcs)) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return nullptr;
    }
  } else if (al_truthy(al_member(op, sexp(al_sym("neg-r"), al_sym("lslv"))))) {
    if (xav_a64_csp_tag0_p(a, gcs)) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return nullptr;
    }
  } else if (al_truthy(al_member(op, sexp(al_sym("madd"), al_sym("msub"))))) {
    const auto c = xav_a64_csp_gtok(st, xav_i4(ins), nullptr);
    if ((!al_truthy(xav_a64_csp_frame_tok_p(c))) &&
      (!xav_a64_csp_tc_tok_p(c)) &&
      (!(xav_a64_csp_ptr_src_p(c, vt, gcs))) &&
      xav_a64_csp_tag0_p(c, gcs) &&
      (xav_a64_csp_tag0_p(a, gcs) || xav_a64_csp_tag0_p(b, gcs))) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Propagate edge-renamed SSA names from `dst` back to `src` when predecessor block `p` ends with `(mov-rr dst src)`
/// (right before fallthrough or branch): both registers hold the exact same machine word on exit from `p`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_mov_sync(std::vector<AlVal> st, std::vector<AlVal> v, std::vector<AlVal> cfg, int64_t p) {
  const auto ps = al_at(al_at_c<0>(cfg), p);
  const auto pe = al_at(al_at_c<1>(cfg), p);
  const auto k = al_if(((pe > ps) && al_truthy(xav_a64_csp_br_p(al_at(v, al_fx_sub(pe, int64_t{1}))))), [&]() { return al_fx_sub(pe, int64_t{2}); }, [&]() { return al_fx_sub(pe, int64_t{1}); });
  const auto ins = al_if((k >= ps), [&]() { return al_at(v, k); }, [&]() { return nullptr; });
  if (al_is_pair(ins) &&
    al_eq(al_head(ins), al_sym("mov-rr")) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    al_truthy(fixnump(xav_i2(ins)))) {
    const auto dst = xav_i1(ins);
    const auto src = xav_i2(ins);
    if ((dst >= int64_t{0}) &&
      (dst < int64_t{31}) &&
      (src >= int64_t{0}) &&
      (src < int64_t{31}) &&
      (!(dst == src))) {
      const auto dt = al_at(st, dst);
      const auto srct = al_at(st, src);
      if (al_is_pair(xav_a64_csp_tnames(dt)) &&
        (!(al_truthy(xav_a64_csp_frame_tok_p(srct)) ||
          al_eq(srct, al_sym("clob")) ||
          al_eq(srct, al_sym("stale"))))) {
        return al_put(st, src, xav_list_fold(
          [=](auto t1, auto nm) -> AlVal {
            return xav_a64_csp_tok_add(t1, nm);
          },
          srct,
          xav_a64_csp_tnames(dt)
        ));
      } else {
        return st;
      }
    } else {
      return st;
    }
  } else {
    return st;
  }
}

/// Refine GPR `r` in `st` to a proven tag-000 word: named tokens upgrade losslessly to `(f0 . ns)` across every GPR
/// holding the exact same token, unnamed non-frame non-clob/stale tokens become `tag0`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_tag0(std::vector<AlVal> st, int64_t r, AlMap gcs) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return st;
  } else {
    const auto cur = al_at(st, r);
    if (al_truthy(xav_a64_csp_frame_tok_p(cur)) ||
      al_eq(cur, al_sym("clob")) ||
      al_eq(cur, al_sym("stale"))) {
      return st;
    } else if (al_is_pair(xav_a64_csp_tnames(cur))) {
      const auto nw = al_cons(al_sym("f0"), al_tail(cur));
      return xav_a64_csp_st_map_regs(
        st,
        int64_t{0},
        [=](auto x) -> AlVal {
          if (al_equal(x, cur)) {
            return nw;
          } else {
            return x;
          }
        }
      );
    } else if (xav_a64_csp_tag0_p(cur, gcs)) {
      return st;
    } else {
      return al_put(st, r, al_sym("tag0"));
    }
  }
}

/// True when none of the SSA names in `cur` are live-in to AIR block `bid` (checked via `ax` slot 10 `li` and slot 3 `eqv`).
// local
[[nodiscard]] bool xav_a64_csp_tok_dead_at_p(auto cur, std::vector<AlVal> ax, int64_t bid) {
  const auto li = al_at_c<10>(ax);
  const auto eqv = al_at_c<3>(ax);
  const auto ns = xav_a64_csp_tnames(cur);
  if (al_is_null(ns)) {
    return true;
  } else if (al_is_null(li) || (bid < int64_t{0}) || (bid >= al_len(li))) {
    return false;
  } else {
    const auto lv = al_at(li, bid);
    return (!(al_truthy(al_map_fold([=](bool hit, std::string nm, [[maybe_unused]] auto _v) -> bool {
      return (hit || (!(al_is_null(al_member(xav_a64_csp_root(eqv, nm, int64_t{16}), ns)))));
    }, nullptr, lv))));
  }
}

/// Add in-block post-call availability watches for block `bid` instructions `iv[p, ni)` after call at `(j, idx)`:
/// for every operand whose canonical root `rt` is in `want`, watch `rt` at `xav-a64-csp-use-point`.
// local
[[nodiscard]] AlMap xav_a64_csp_blk_watches(std::vector<AlVal> iv, int64_t p, int64_t ni, AlMap hm, int64_t bid, int64_t idx, int64_t j, AlMap al, AlMap want, AlMap m) {
  if (p >= ni) {
    return m;
  } else {
    const auto hr = al_map_get_or(hm, xav_a64_csp_pk(bid, p), nullptr);
    const auto wp = al_if(al_is_pair(hr), [&]() { return xav_a64_csp_use_point(hm, bid, p, idx, j, al_nth(int64_t{0}, hr)); }, [&]() { return int64_t{-1}; });
    const auto m1 = [&]() -> AlVal {
      if (al_is_pair(hr) && (wp > j)) {
        return xav_list_fold(
          [=](AlMap m2, auto nm) -> AlMap {
            const auto rt = xav_a64_csp_root(al, nm, int64_t{16});
            if (al_has(want, rt)) {
              return al_put(m2, wp, al_cons(al_list(al_sym("avail"), rt), al_map_get_or(m2, wp, nullptr)));
            } else {
              return m2;
            }
          },
          m,
          xav_a64_csp_uses(al_at(iv, p), nullptr)
        );
      } else {
        return m;
      }
    }();
    return xav_a64_csp_blk_watches(iv, al_fx_add(p, int64_t{1}), ni, hm, bid, idx, j, al, want, m1);
  }
}

/// Slot of a parameter location name: register `0..63` via xav-a64-csp-loc-slot, or GC frame slot `"g-OFF"` (`OFF >= 16`,
/// 8-byte aligned) returning `-OFF`, else `-1`.
// local
[[nodiscard]] int64_t xav_a64_csp_param_loc_slot(std::string s) {
  const auto r = xav_a64_csp_loc_slot(s);
  if (r >= int64_t{0}) {
    return r;
  } else if ((al_len(s) >= int64_t{4}) && al_equal(al_sub(s, int64_t{0}, int64_t{2}), "g-")) {
    const auto ds = al_sub(s, int64_t{2}, al_len(s));
    if (al_truthy(xav_a64_csp_digits_p(ds, int64_t{0}))) {
      const auto off = al_int(ds);
      if ((off >= int64_t{16}) && ((off & int64_t{7}) == int64_t{0})) {
        return al_fx_sub(int64_t{0}, off);
      } else {
        return int64_t{-1};
      }
    } else {
      return int64_t{-1};
    }
  } else {
    return int64_t{-1};
  }
}

/// True when `ins` is a closure-env capture load `(ldur-x 16 base off)` from the entry closure pointer `(e . 9)` at a
/// valid GC-traced closure-env slot offset (`off >= 36` and `(off - 36) % 8 == 0`).
// local
[[nodiscard]] bool xav_a64_csp_clo_env_load_p(std::vector<AlVal> st, std::vector<AlVal> ins) {
  return (al_eq(al_head(ins), al_sym("ldur-x")) &&
    al_equal(xav_i1(ins), int64_t{16}) &&
    al_truthy(fixnump(xav_i2(ins))) &&
    al_truthy(fixnump(xav_i3(ins))) &&
    (xav_i3(ins) >= int64_t{36}) &&
    ((al_fx_sub(xav_i3(ins), int64_t{36}) & int64_t{7}) == int64_t{0}) &&
    al_equal(xav_a64_csp_gtok(st, xav_i2(ins), nullptr), al_cons(al_sym("e"), int64_t{9})));
}

/// True when runtime helper `sym` is in the exact allowlist of routines whose declared return type in `src/xa_air_rt*.aln`
/// is `(val)` in `x0` (excludes raw `i64`/`f64`/`ptr`/`void` helpers such as `rt_b_i64_bit_raw`, `rt_b_f64_vec_sum_u`,
/// `rt_b_f64_vec_dot_u`, `rt_b_error`, and `rt_alloc`).
// local
[[nodiscard]] bool xav_a64_csp_rt_val_ret_p(auto sym) {
  return (al_is_str(sym) &&
    (!(al_is_null(al_member(sym, sexp(
      "rt_add2",
      "rt_alloc_clo",
      "rt_b_add",
      "rt_b_append",
      "rt_b_append_file",
      "rt_b_apply",
      "rt_b_assoc",
      "rt_b_at",
      "rt_b_bits_to_f64",
      "rt_b_bytes_aes128_ecb_block",
      "rt_b_bytes_aes128_gcm_open",
      "rt_b_bytes_aes128_gcm_seal",
      "rt_b_bytes_aes256_gcm_open",
      "rt_b_bytes_aes256_gcm_seal",
      "rt_b_bytes_ascii_downcase",
      "rt_b_bytes_ascii_upcase",
      "rt_b_bytes_byte",
      "rt_b_bytes_chacha20_poly1305_open",
      "rt_b_bytes_chacha20_poly1305_seal",
      "rt_b_bytes_concat",
      "rt_b_bytes_crc32c",
      "rt_b_bytes_f32_at",
      "rt_b_bytes_f64_at",
      "rt_b_bytes_f64be_at",
      "rt_b_bytes_find_byte",
      "rt_b_bytes_find_byte_in",
      "rt_b_bytes_find_json_special",
      "rt_b_bytes_find_non_ascii",
      "rt_b_bytes_from_tvec",
      "rt_b_bytes_i64_at",
      "rt_b_bytes_keccak_absorb",
      "rt_b_bytes_keccak_f1600",
      "rt_b_bytes_keccak_f1600_4x",
      "rt_b_bytes_keccak_sponge",
      "rt_b_bytes_keccak_xof4x",
      "rt_b_bytes_patch_u32",
      "rt_b_bytes_scan_atom",
      "rt_b_bytes_sha384",
      "rt_b_bytes_sha512",
      "rt_b_bytes_skip_json_ws",
      "rt_b_bytes_skip_ws",
      "rt_b_bytes_to_f32_vec",
      "rt_b_bytes_to_f64_vec",
      "rt_b_bytes_to_i32_vec",
      "rt_b_bytes_to_i64_vec",
      "rt_b_bytes_u16_at",
      "rt_b_bytes_u16be_at",
      "rt_b_bytes_u32",
      "rt_b_bytes_u32_at",
      "rt_b_bytes_u32be_at",
      "rt_b_bytes_u56_at",
      "rt_b_bytes_u64",
      "rt_b_bytes_u64_at",
      "rt_b_bytes_write_file",
      "rt_b_bytes_xxh32",
      "rt_b_bytes_xxh64",
      "rt_b_bytes_xxh64_low",
      "rt_b_caar",
      "rt_b_cadr",
      "rt_b_car",
      "rt_b_cdar",
      "rt_b_cddr",
      "rt_b_cdr",
      "rt_b_char_code",
      "rt_b_char_code_at",
      "rt_b_cli_args",
      "rt_b_cons",
      "rt_b_crc32c_str",
      "rt_b_crc32c_u8_vec",
      "rt_b_elt",
      "rt_b_eq",
      "rt_b_equal",
      "rt_b_f32_beam_search",
      "rt_b_f32_beam_step",
      "rt_b_f32_vec_add",
      "rt_b_f32_vec_dot",
      "rt_b_f32_vec_dot_at",
      "rt_b_f32_vec_dot_batch",
      "rt_b_f32_vec_dot_rows",
      "rt_b_f32_vec_from_list",
      "rt_b_f32_vec_len",
      "rt_b_f32_vec_make",
      "rt_b_f32_vec_ref",
      "rt_b_f32_vec_rng_select",
      "rt_b_f32_vec_scale",
      "rt_b_f32_vec_set",
      "rt_b_f32_vec_sum",
      "rt_b_f32_vecp",
      "rt_b_f64",
      "rt_b_f64_add",
      "rt_b_f64_beam_merge",
      "rt_b_f64_beam_pop",
      "rt_b_f64_beam_reset",
      "rt_b_f64_beam_sort",
      "rt_b_f64_div",
      "rt_b_f64_eq",
      "rt_b_f64_gt",
      "rt_b_f64_lt",
      "rt_b_f64_mul",
      "rt_b_f64_sqrt",
      "rt_b_f64_sub",
      "rt_b_f64_to_bits",
      "rt_b_f64_to_int",
      "rt_b_f64_to_str",
      "rt_b_f64_vec_add",
      "rt_b_f64_vec_axpy",
      "rt_b_f64_vec_axpy_u",
      "rt_b_f64_vec_dot",
      "rt_b_f64_vec_dot_sel",
      "rt_b_f64_vec_filter_sel",
      "rt_b_f64_vec_from_list",
      "rt_b_f64_vec_len",
      "rt_b_f64_vec_make",
      "rt_b_f64_vec_mask_dot",
      "rt_b_f64_vec_mask_filter",
      "rt_b_f64_vec_mul",
      "rt_b_f64_vec_mul_add1",
      "rt_b_f64_vec_ref",
      "rt_b_f64_vec_scale",
      "rt_b_f64_vec_scale_u",
      "rt_b_f64_vec_scatter_add",
      "rt_b_f64_vec_scatter_add2",
      "rt_b_f64_vec_set",
      "rt_b_f64_vec_sum",
      "rt_b_f64_vecp",
      "rt_b_f64p",
      "rt_b_fd_close",
      "rt_b_fd_fallocate",
      "rt_b_fd_fallocate_keep_size",
      "rt_b_fd_fdatasync",
      "rt_b_fd_flock",
      "rt_b_fd_fsync_dir",
      "rt_b_fd_ftruncate",
      "rt_b_fd_mmap_len",
      "rt_b_fd_mmap_read_f32_vec",
      "rt_b_fd_mmap_read_f64_vec",
      "rt_b_fd_mmap_read_i32_vec",
      "rt_b_fd_mmap_read_i64",
      "rt_b_fd_mmap_read_i64_vec",
      "rt_b_fd_mmap_read_u8",
      "rt_b_fd_mmap_ro",
      "rt_b_fd_munmap",
      "rt_b_fd_open",
      "rt_b_fd_pread",
      "rt_b_fd_pread_u8",
      "rt_b_fd_pwrite",
      "rt_b_fd_pwrite_u8",
      "rt_b_fd_size",
      "rt_b_fd_write_append",
      "rt_b_force",
      "rt_b_format_program",
      "rt_b_format_sexp",
      "rt_b_funcall",
      "rt_b_functionp",
      "rt_b_future",
      "rt_b_futurep",
      "rt_b_fx_add",
      "rt_b_fx_div",
      "rt_b_fx_eq",
      "rt_b_fx_ge",
      "rt_b_fx_gt",
      "rt_b_fx_le",
      "rt_b_fx_lt",
      "rt_b_fx_mod",
      "rt_b_fx_mul",
      "rt_b_fx_sub",
      "rt_b_fx_sub_v",
      "rt_b_fxand",
      "rt_b_fxmulhi",
      "rt_b_fxor",
      "rt_b_fxshl",
      "rt_b_fxshr",
      "rt_b_fxxor",
      "rt_b_ge",
      "rt_b_gt",
      "rt_b_hmac_sha256",
      "rt_b_i32_vec_add",
      "rt_b_i32_vec_dot",
      "rt_b_i32_vec_filter_range",
      "rt_b_i32_vec_filter_sel",
      "rt_b_i32_vec_from_list",
      "rt_b_i32_vec_hist",
      "rt_b_i32_vec_len",
      "rt_b_i32_vec_make",
      "rt_b_i32_vec_mask_range",
      "rt_b_i32_vec_pack_cond",
      "rt_b_i32_vec_ref",
      "rt_b_i32_vec_set",
      "rt_b_i32_vec_sum",
      "rt_b_i32_vecp",
      "rt_b_i64_clz",
      "rt_b_i64_ctz",
      "rt_b_i64_popcnt",
      "rt_b_i64_vec_count_distinct_sel",
      "rt_b_i64_vec_ecc",
      "rt_b_i64_vec_from_list",
      "rt_b_i64_vec_hash_sum",
      "rt_b_i64_vec_len",
      "rt_b_i64_vec_make",
      "rt_b_i64_vec_ntt",
      "rt_b_i64_vec_pqmul",
      "rt_b_i64_vec_radix_part8",
      "rt_b_i64_vec_ref",
      "rt_b_i64_vec_set",
      "rt_b_i64_vec_sum",
      "rt_b_i64_vecp",
      "rt_b_int",
      "rt_b_le",
      "rt_b_len",
      "rt_b_length",
      "rt_b_list",
      "rt_b_list_to_vec",
      "rt_b_lt",
      "rt_b_make_map",
      "rt_b_make_pid",
      "rt_b_map_del",
      "rt_b_map_fold",
      "rt_b_map_from_pairs",
      "rt_b_map_get",
      "rt_b_map_get_raw",
      "rt_b_map_get_sym_raw",
      "rt_b_map_has",
      "rt_b_map_has_raw",
      "rt_b_map_has_sym_raw",
      "rt_b_map_keys",
      "rt_b_map_len",
      "rt_b_map_merge",
      "rt_b_map_new",
      "rt_b_map_put",
      "rt_b_mapp",
      "rt_b_member",
      "rt_b_mmap_file",
      "rt_b_monitor",
      "rt_b_mul",
      "rt_b_node_connect",
      "rt_b_node_listen",
      "rt_b_not",
      "rt_b_nth",
      "rt_b_null",
      "rt_b_num_eq",
      "rt_b_number_to_string",
      "rt_b_numberp",
      "rt_b_pairp",
      "rt_b_par_run",
      "rt_b_parse_lisp",
      "rt_b_pfold",
      "rt_b_pidp",
      "rt_b_pmap",
      "rt_b_pmap_vec",
      "rt_b_print",
      "rt_b_print_err",
      "rt_b_print_str",
      "rt_b_print_err_str",
      "rt_b_proc_read_line",
      "rt_b_proc_spawn",
      "rt_b_proc_wait",
      "rt_b_proc_write",
      "rt_b_put",
      "rt_b_read_file",
      "rt_b_read_line",
      "rt_b_recv",
      "rt_b_recv_deadline",
      "rt_b_recv_mbox_raw",
      "rt_b_recv_stash_put",
      "rt_b_recv_stash_take",
      "rt_b_recv_timeout",
      "rt_b_reverse",
      "rt_b_self",
      "rt_b_send",
      "rt_b_sha256",
      "rt_b_shm_ring_attach",
      "rt_b_shm_ring_call",
      "rt_b_shm_ring_close",
      "rt_b_slice",
      "rt_b_slice_eq",
      "rt_b_slice_len",
      "rt_b_slice_ref",
      "rt_b_slice_to_string",
      "rt_b_slice_to_symbol",
      "rt_b_slicep",
      "rt_b_spawn",
      "rt_b_str",
      "rt_b_strbuf_clear",
      "rt_b_strbuf_len",
      "rt_b_strbuf_new",
      "rt_b_strbuf_push_backref",
      "rt_b_strbuf_push_byte",
      "rt_b_strbuf_push_f32",
      "rt_b_strbuf_push_f64",
      "rt_b_strbuf_push_i64",
      "rt_b_strbuf_push_slice",
      "rt_b_strbuf_push_str",
      "rt_b_strbuf_push_u16",
      "rt_b_strbuf_push_u32",
      "rt_b_strbuf_push_u56",
      "rt_b_strbuf_push_u64",
      "rt_b_strbuf_to_str",
      "rt_b_strbufp",
      "rt_b_string_append",
      "rt_b_string_downcase",
      "rt_b_string_eq_at",
      "rt_b_string_find",
      "rt_b_string_join",
      "rt_b_string_length",
      "rt_b_string_ref",
      "rt_b_string_to_number",
      "rt_b_string_to_symbol",
      "rt_b_stringp",
      "rt_b_sub",
      "rt_b_substring",
      "rt_b_sym",
      "rt_b_symbol_to_string",
      "rt_b_symbolp",
      "rt_b_sys_argv",
      "rt_b_sys_exec",
      "rt_b_sys_fd_read_bytes",
      "rt_b_sys_fd_read_exact_ptr",
      "rt_b_sys_fd_read_ptr",
      "rt_b_sys_fd_write_bytes",
      "rt_b_sys_fd_write_ptr",
      "rt_b_sys_getcwd",
      "rt_b_sys_lstat",
      "rt_b_sys_mkdir",
      "rt_b_sys_random_bytes",
      "rt_b_sys_readdir",
      "rt_b_sys_readlink",
      "rt_b_sys_rename",
      "rt_b_sys_stat",
      "rt_b_sys_time_ns",
      "rt_b_sys_unlink",
      "rt_b_sys_wall_seconds",
      "rt_b_u8_vec_adc_rows",
      "rt_b_u8_vec_copy_str",
      "rt_b_u8_vec_find",
      "rt_b_u8_vec_from_list",
      "rt_b_u8_vec_hamming_rows",
      "rt_b_u8_vec_len",
      "rt_b_u8_vec_make",
      "rt_b_u8_vec_ref",
      "rt_b_u8_vec_set",
      "rt_b_u8_vec_sum",
      "rt_b_u8_vecp",
      "rt_b_unix_accept",
      "rt_b_unix_close",
      "rt_b_unix_connect",
      "rt_b_unix_listen",
      "rt_b_unix_read_line",
      "rt_b_unix_read_line_bounded",
      "rt_b_unix_write",
      "rt_b_unix_write_bounded",
      "rt_b_uring_batch_pread_u8",
      "rt_b_uring_batch_pwrite_sync",
      "rt_b_uring_close",
      "rt_b_uring_open",
      "rt_b_uring_probe",
      "rt_b_uring_ring_pread_u8",
      "rt_b_uring_ring_pwrite_sync",
      "rt_b_vec",
      "rt_b_vec_len",
      "rt_b_vec_make",
      "rt_b_vec_ref",
      "rt_b_vec_set",
      "rt_b_vecp",
      "rt_b_vecx_append",
      "rt_b_vecx_drop",
      "rt_b_vecx_push",
      "rt_b_vecx_sub",
      "rt_b_vecx_tail",
      "rt_b_vecx_take",
      "rt_b_write_elf_raw",
      "rt_b_write_file",
      "rt_b_write_stdout",
      "rt_b_xa_jit_call",
      "rt_b_xa_jit_sandbox",
      "rt_b_xa_jit_sandbox_isolated",
      "rt_b_xa_jit_sandbox_stats",
      "rt_b_xa_try",
      "rt_call_clo",
      "rt_div2",
      "rt_i64_to_val",
      "rt_mod2",
      "rt_mul2",
      "rt_neg",
      "rt_sub2"
    ))))));
}

/// True when `r` is caller-saved (`< 19`) and every SSA name in `ns` is also held in a root register (`x19..x22`) of `st`
/// (so refining `r` to constant nil/t cannot lose any live root).
// local
[[nodiscard]] bool xav_a64_csp_held_elsewhere_p(std::vector<AlVal> st, int64_t r, std::vector<AlVal> ns) {
  return ((r < int64_t{19}) &&
    al_truthy(xav_list_fold(
      [=](bool ok, auto nm) -> bool {
        return (ok && xav_a64_csp_reg_has_other_p(st, int64_t{19}, int64_t{23}, int64_t{-1}, nm));
      },
      true,
      ns
    )));
}

/// True when any GPR in `[i, e)` other than `skip` holds SSA name `nm`.
// local
[[nodiscard]] bool xav_a64_csp_reg_has_other_p(std::vector<AlVal> st, int64_t i, int64_t e, int64_t skip, auto nm) {
  if (i >= e) {
    return false;
  } else if ((!(i == skip)) && al_truthy(xav_a64_csp_tok_has_p(al_at(st, i), nm))) {
    return true;
  } else {
    return xav_a64_csp_reg_has_other_p(st, al_fx_add(i, int64_t{1}), e, skip, nm);
  }
}

/// True when machine block `b` is a short edge-store/trampoline block (`<= 3` instructions ending in unconditional `b`).
// local
[[nodiscard]] bool xav_a64_csp_edge_blk_p(std::vector<AlVal> v, std::vector<AlVal> cfg, int64_t b) {
  const auto bs = al_at(al_at_c<0>(cfg), b);
  const auto be = al_at(al_at_c<1>(cfg), b);
  return ((be > bs) &&
    (al_fx_sub(be, bs) <= int64_t{3}) &&
    al_eq(al_head(al_at(v, al_fx_sub(be, int64_t{1}))), al_sym("b")));
}

/// Refine GPR `r` in `st` to constant `(k . k)` along a proven equality edge when `r` is not a frame address or
/// clobbered/stale, and either `r` is unnamed/non-GC-safe or (`edge-p` and `r < 19`) `k` is nil/t (`7`/`15`) and
/// `r`'s SSA names are dead at `bid` or still held in a root register.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_const(std::vector<AlVal> st, int64_t r, int64_t k, std::vector<AlVal> ax, int64_t bid, bool edge_p) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return st;
  } else {
    const auto cur = al_at(st, r);
    const auto gcs = al_at_c<8>(ax);
    if (al_truthy(xav_a64_csp_frame_tok_p(cur)) ||
      al_eq(cur, al_sym("clob")) ||
      al_eq(cur, al_sym("stale"))) {
      return st;
    } else if (!(al_truthy(xav_a64_csp_gc_safe_p(cur, gcs)))) {
      return al_put(st, r, al_cons(al_sym("k"), k));
    } else if (edge_p &&
      (r < int64_t{19}) &&
      ((k == int64_t{7}) || (k == int64_t{15})) &&
      (xav_a64_csp_tok_dead_at_p(cur, ax, bid) ||
        xav_a64_csp_held_elsewhere_p(st, r, xav_a64_csp_tnames(cur)))) {
      return al_put(st, r, al_cons(al_sym("k"), k));
    } else {
      return st;
    }
  }
}

/// Refine a register (and both inputs of a preceding `orr-r`) on a proven zero-tag (`(r & 7) == 0`) edge.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_tag0_pair(std::vector<AlVal> st, std::vector<AlVal> v, int64_t ps, int64_t idx, int64_t r, AlMap gcs) {
  const auto s1 = xav_a64_csp_refine_tag0(st, r, gcs);
  if (idx > ps) {
    const auto p2 = al_at(v, al_fx_sub(idx, int64_t{1}));
    if (al_eq(al_head(p2), al_sym("orr-r")) &&
      al_equal(xav_i1(p2), r) &&
      al_truthy(fixnump(xav_i2(p2))) &&
      al_truthy(fixnump(xav_i3(p2)))) {
      return xav_a64_csp_refine_tag0(xav_a64_csp_refine_tag0(s1, xav_i2(p2), gcs), xav_i3(p2), gcs);
    } else {
      return s1;
    }
  } else {
    return s1;
  }
}

/// Target AIR block id of `b` (or of its single unconditional `(b L)` target when `b` is a 1-instruction trampoline).
// local
[[nodiscard]] int64_t xav_a64_csp_tramp_bid(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ax, int64_t b, int64_t bid) {
  const auto bs = al_at(al_at_c<0>(cfg), b);
  const auto be = al_at(al_at_c<1>(cfg), b);
  const auto su = al_at(al_at_c<3>(cfg), b);
  if ((al_fx_sub(be, bs) == int64_t{1}) &&
    al_eq(al_head(al_at(v, bs)), al_sym("b")) &&
    al_is_pair(su) &&
    al_is_null(al_tail(su))) {
    const auto s2 = al_at(al_at_c<0>(cfg), al_head(su));
    const auto tw = al_at(al_at_c<2>(ax), s2);
    if (al_is_vec(tw)) {
      return al_at_c<0>(tw);
    } else {
      return bid;
    }
  } else {
    return bid;
  }
}

/// Path-sensitive constant and tag-000 refinement on CFG edge `p -> b` from predecessor `p`'s terminating branch:
/// `cbz`/`cbnz` proves `r == 0` on the zero edge (and `(src & 7) == 0` after `and-bm r src 0 2`); `cmp-i r K` +
/// `bcond eq/ne` proves `r == K` on the equal edge; `tst-bm r 0 2` + `bcond eq/ne` proves `(r & 7) == 0` on the
/// zero-tag edge (and both inputs of a preceding `orr-r`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_refine(std::vector<AlVal> st, std::vector<AlVal> v, std::vector<AlVal> cfg, int64_t p, int64_t b, std::vector<AlVal> ax, int64_t bid) {
  const auto ps = al_at(al_at_c<0>(cfg), p);
  const auto pe = al_at(al_at_c<1>(cfg), p);
  const auto bs = al_at(al_at_c<0>(cfg), b);
  const auto li = al_if((pe > ps), [&]() { return al_at(v, al_fx_sub(pe, int64_t{1})); }, [&]() { return nullptr; });
  const auto op = al_if(al_is_pair(li), [&]() { return al_head(li); }, [&]() { return nullptr; });
  const auto tgt = al_if(al_is_pair(li), [&]() { return xav_a64_csp_br_tgt(li); }, [&]() { return nullptr; });
  const auto blbl = al_if(al_eq(al_head(al_at(v, bs)), al_sym("lbl")), [&]() { return xav_i1(al_at(v, bs)); }, [&]() { return nullptr; });
  const auto taken = ((!al_is_null(tgt)) && (!al_is_null(blbl)) && al_equal(tgt, blbl));
  const auto fall = (b == al_fx_add(p, int64_t{1}));
  const auto bid2 = xav_a64_csp_tramp_bid(v, cfg, ax, b, bid);
  const auto gcs = al_at_c<8>(ax);
  if (al_is_null(li) || (al_truthy(taken) && al_truthy(fall))) {
    return st;
  } else if (((al_eq(op, al_sym("cbz")) && al_truthy(taken)) ||
      (al_eq(op, al_sym("cbnz")) && al_truthy(fall))) &&
    al_truthy(fixnump(xav_i1(li)))) {
    const auto r = xav_i1(li);
    const auto s1 = xav_a64_csp_refine_const(st, r, int64_t{0}, ax, bid2, xav_a64_csp_edge_blk_p(v, cfg, b));
    if (al_fx_sub(pe, int64_t{1}) > ps) {
      const auto prev = al_at(v, al_fx_sub(pe, int64_t{2}));
      if (al_eq(al_head(prev), al_sym("and-bm")) &&
        al_equal(xav_i1(prev), r) &&
        al_truthy(fixnump(xav_i2(prev))) &&
        al_equal(xav_i3(prev), int64_t{0}) &&
        al_equal(xav_i4(prev), int64_t{2})) {
        return xav_a64_csp_refine_tag0_pair(s1, v, ps, al_fx_sub(pe, int64_t{2}), xav_i2(prev), gcs);
      } else {
        return s1;
      }
    } else {
      return s1;
    }
  } else if (al_eq(op, al_sym("bcond")) && (al_fx_sub(pe, int64_t{1}) > ps)) {
    const auto prev = al_at(v, al_fx_sub(pe, int64_t{2}));
    const auto cc = xav_i1(li);
    if (al_eq(al_head(prev), al_sym("cmp-i")) &&
      al_truthy(fixnump(xav_i1(prev))) &&
      al_truthy(fixnump(xav_i2(prev))) &&
      ((al_truthy(taken) && al_equal(cc, "eq")) || (al_truthy(fall) && al_equal(cc, "ne")))) {
      const auto r = xav_i1(prev);
      const auto k = xav_i2(prev);
      const auto s1 = xav_a64_csp_refine_const(st, r, k, ax, bid2, xav_a64_csp_edge_blk_p(v, cfg, b));
      if ((k == int64_t{0}) && (al_fx_sub(pe, int64_t{2}) > ps)) {
        const auto p2 = al_at(v, al_fx_sub(pe, int64_t{3}));
        if (al_eq(al_head(p2), al_sym("and-bm")) &&
          al_equal(xav_i1(p2), r) &&
          al_truthy(fixnump(xav_i2(p2))) &&
          al_equal(xav_i3(p2), int64_t{0}) &&
          al_equal(xav_i4(p2), int64_t{2})) {
          return xav_a64_csp_refine_tag0_pair(s1, v, ps, al_fx_sub(pe, int64_t{3}), xav_i2(p2), gcs);
        } else {
          return s1;
        }
      } else {
        return s1;
      }
    } else if (al_eq(al_head(prev), al_sym("tst-bm")) &&
      al_truthy(fixnump(xav_i1(prev))) &&
      al_equal(xav_i2(prev), int64_t{0}) &&
      al_equal(xav_i3(prev), int64_t{2}) &&
      ((al_truthy(taken) && al_equal(cc, "eq")) || (al_truthy(fall) && al_equal(cc, "ne")))) {
      return xav_a64_csp_refine_tag0_pair(st, v, ps, al_fx_sub(pe, int64_t{2}), xav_i1(prev), gcs);
    } else {
      return st;
    }
  } else {
    return st;
  }
}

/// True when AIR block `bid` is a pure trap block (terminator is `trap`).
// local
[[nodiscard]] bool xav_a64_csp_trap_blk_p(std::vector<AlVal> af, int64_t bid) {
  const auto b = al_at(al_at_c<10>(af), bid);
  const auto term = al_at_c<4>(b);
  return (al_is_pair(term) && al_equal(al_nth(int64_t{1}, term), "trap"));
}

/// Find the single source variable of `(l.eq (l.and (l.val.bits X) (i 7)) (i 0))` defining `cond-nm` in block `b`, or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_fix_guard_var(std::vector<AlVal> b, std::string cond_nm, std::string want_op) {
  const auto defs = xav_list_fold(
    [=](AlMap m, std::vector<AlVal> pi) -> AlMap {
      if (al_is_pair(al_nth(int64_t{0}, pi)) && al_is_pair(al_head(al_nth(int64_t{0}, pi)))) {
        return al_put(m, al_head(al_head(al_nth(int64_t{0}, pi))), pi);
      } else {
        return m;
      }
    },
    AlMap{},
    al_at_c<3>(b)
  );
  const auto p1 = al_map_get_or(defs, cond_nm, nullptr);
  if (al_is_pair(p1) &&
    al_equal(al_nth(int64_t{1}, p1), want_op) &&
    (xav_list_len(al_nth(int64_t{2}, p1)) == int64_t{2}) &&
    al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, p1))) &&
    al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, p1)), sexp(al_sym("i"), int64_t{0}))) {
    const auto p2 = al_map_get_or(defs, al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, p1))), nullptr);
    if (al_is_pair(p2) &&
      al_equal(al_nth(int64_t{1}, p2), "l.and") &&
      (xav_list_len(al_nth(int64_t{2}, p2)) == int64_t{2}) &&
      al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, p2))) &&
      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, p2)), sexp(al_sym("i"), int64_t{7}))) {
      const auto p3 = al_map_get_or(defs, al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, p2))), nullptr);
      if (al_is_pair(p3) &&
        al_equal(al_nth(int64_t{1}, p3), "l.val.bits") &&
        (xav_list_len(al_nth(int64_t{2}, p3)) == int64_t{1}) &&
        al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, p3)))) {
        return al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, p3)));
      } else {
        return al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, p2)));
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Walk the straight-line dominator guard chain from block `bid` (at most `fuel` steps) and mark every value proven
/// `(X & 7) == 0` by a trap guard as `b1` (pointer-free fixnum) in `m`.
// local
[[nodiscard]] AlMap xav_a64_csp_entry_fix_names(std::vector<AlVal> af, AlMap eqv, int64_t bid, int64_t fuel, AlMap m) {
  if ((fuel <= int64_t{0}) || (bid < int64_t{0}) || (bid >= al_at_c<6>(af))) {
    return m;
  } else {
    const auto b = al_at(al_at_c<10>(af), bid);
    const auto term = al_at_c<4>(b);
    const auto es = al_at(al_at_c<7>(af), bid);
    if (al_is_pair(term) &&
      al_equal(al_nth(int64_t{1}, term), "br") &&
      (xav_list_len(es) == int64_t{2}) &&
      al_is_pair(al_nth(int64_t{2}, term)) &&
      al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, term)))) {
      const auto t0 = al_head(al_nth(int64_t{0}, es));
      const auto t1 = al_head(al_nth(int64_t{1}, es));
      const auto cn = al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, term)));
      if (xav_a64_csp_trap_blk_p(af, t1) && (!(xav_a64_csp_trap_blk_p(af, t0)))) {
        const auto v = xav_a64_csp_fix_guard_var(b, cn, "l.eq");
        return xav_a64_csp_entry_fix_names(
          af,
          eqv,
          t0,
          al_fx_sub(fuel, int64_t{1}),
          al_if(al_is_str(v), [&]() { return al_put(m, xav_a64_csp_root(eqv, v, int64_t{16}), al_sym("tag0")); }, [&]() { return m; })
        );
      } else if (xav_a64_csp_trap_blk_p(af, t0) && (!(xav_a64_csp_trap_blk_p(af, t1)))) {
        const auto v = xav_a64_csp_fix_guard_var(b, cn, "l.ne");
        return xav_a64_csp_entry_fix_names(
          af,
          eqv,
          t1,
          al_fx_sub(fuel, int64_t{1}),
          al_if(al_is_str(v), [&]() { return al_put(m, xav_a64_csp_root(eqv, v, int64_t{16}), al_sym("tag0")); }, [&]() { return m; })
        );
      } else {
        return m;
      }
    } else {
      return m;
    }
  }
}

/// Token of `(csel rd rn rm cc)` from operand tokens `a` and `b` (depth-1 `csel` token only when at least one operand
/// carries a value name, else `tjoin` so loop fixpoints cannot oscillate).
// local
[[nodiscard]] AlVal xav_a64_csp_csel_tok(auto a, auto b, AlMap gcs) {
  if (al_truthy(xav_a64_csp_frame_tok_p(a)) || al_truthy(xav_a64_csp_frame_tok_p(b))) {
    return al_sym("fpu");
  } else if (xav_a64_csp_tc_tok_p(a) || xav_a64_csp_tc_tok_p(b)) {
    return al_sym("tcu");
  } else if (al_eq(a, al_sym("clob")) || al_eq(b, al_sym("clob"))) {
    return al_sym("clob");
  } else if (al_eq(a, al_sym("stale")) || al_eq(b, al_sym("stale"))) {
    return al_sym("stale");
  } else if (al_equal(a, b)) {
    return a;
  } else if ((al_is_pair(a) && al_eq(al_head(a), al_sym("csel"))) ||
    (al_is_pair(b) && al_eq(al_head(b), al_sym("csel")))) {
    return xav_a64_csp_tjoin(a, b, gcs);
  } else if (al_is_pair(xav_a64_csp_tnames(a)) || al_is_pair(xav_a64_csp_tnames(b))) {
    return al_list(al_sym("csel"), a, b);
  } else {
    return xav_a64_csp_tjoin(a, b, gcs);
  }
}

/// Def-map entries for `dup` ranges (and shrink-wrapped loop-header copies of `[4, pp)`) that copy a single-result
/// `l.load (type val)` instruction: the copied `ldur-x`/`ldr-x` defines a weak token of the AIR load's destination so
/// joins with the hot path preserve GC-safety.
// local
[[nodiscard]] AlMap xav_a64_csp_dup_val_defs(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap eqv, AlMap dm, int64_t j, int64_t n) {
  const auto dm1 = xav_a64_csp_dup_val_defs_loop(af, v, ov, eqv, dm, j, n);
  return xav_a64_csp_sw_val_defs(af, v, dm1, n);
}

/// Loop of xav-a64-csp-dup-val-defs over `dup` ranges in v[j, n).
// local
[[nodiscard]] AlMap xav_a64_csp_dup_val_defs_loop(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap eqv, AlMap dm, int64_t j, int64_t n) {
  if (j >= n) {
    return dm;
  } else {
    const auto ow = al_at(ov, j);
    const auto ins = al_at(v, j);
    const auto pi = [&]() -> AlVal {
      if (al_is_vec(ow) &&
        al_equal(al_at_c<2>(ow), "dup") &&
        al_truthy(al_member(al_head(ins), sexp(al_sym("ldur-x"), al_sym("ldr-x"))))) {
        return xav_a64_csp_air_ins(af, al_at_c<0>(ow), al_at_c<1>(ow));
      } else {
        return nullptr;
      }
    }();
    return xav_a64_csp_dup_val_defs_loop(
      af,
      v,
      ov,
      eqv,
      [&]() -> AlVal {
        if (al_is_pair(pi) &&
          al_equal(al_nth(int64_t{1}, pi), "l.load") &&
          al_is_pair(al_nth(int64_t{0}, pi)) &&
          al_is_null(al_tail(al_nth(int64_t{0}, pi))) &&
          al_equal(al_tail(al_head(al_nth(int64_t{0}, pi))), "val") &&
          al_truthy(fixnump(xav_i1(ins))) &&
          (xav_i1(ins) >= int64_t{0}) &&
          (xav_i1(ins) < int64_t{31}) &&
          (!(al_has(dm, j)))) {
          const auto rt = xav_a64_csp_root(eqv, al_head(al_head(al_nth(int64_t{0}, pi))), int64_t{16});
          return al_put(dm, j, al_list(al_cons(al_cons(al_sym("w"), rt), al_cons(xav_i1(ins), nullptr))));
        } else {
          return dm;
        }
      }(),
      al_fx_add(j, int64_t{1}),
      n
    );
  }
}

/// Index of the first `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_find_push(std::vector<AlVal> v, int64_t i, int64_t n) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_equal(al_at(v, i), sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))) {
    return i;
  } else {
    return xav_a64_csp_find_push(v, al_fx_add(i, int64_t{1}), n);
  }
}

/// Index of the first unconditional `(b L)` in v[i, hi), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_find_b(std::vector<AlVal> v, int64_t i, int64_t hi) {
  if (i >= hi) {
    return int64_t{-1};
  } else if (al_eq(al_head(al_at(v, i)), al_sym("b"))) {
    return i;
  } else {
    return xav_a64_csp_find_b(v, al_fx_add(i, int64_t{1}), hi);
  }
}

/// Index of `(lbl L)` in v[i, n), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_find_lbl(std::vector<AlVal> v, int64_t i, int64_t n, auto lbl) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_eq(al_head(al_at(v, i)), al_sym("lbl")) && al_equal(xav_i1(al_at(v, i)), lbl)) {
    return i;
  } else {
    return xav_a64_csp_find_lbl(v, al_fx_add(i, int64_t{1}), n, lbl);
  }
}

/// Map `offset -> val-root-name` for every `val`-anchored `(ldur-x r base off)` in the shrink-wrap prefix v[i, pp).
// local
[[nodiscard]] AlMap xav_a64_csp_sw_prefix_loads(std::vector<AlVal> af, std::vector<AlVal> v, AlMap dm, int64_t i, int64_t pp, AlMap m) {
  if (i >= pp) {
    return m;
  } else {
    const auto ins = al_at(v, i);
    const auto ws = al_map_get_or(dm, i, nullptr);
    const auto vt = al_at_c<3>(af);
    return xav_a64_csp_sw_prefix_loads(
      af,
      v,
      dm,
      al_fx_add(i, int64_t{1}),
      pp,
      [&]() -> AlVal {
        if (al_eq(al_head(ins), al_sym("ldur-x")) &&
          al_truthy(fixnump(xav_i3(ins))) &&
          al_is_pair(ws) &&
          al_is_pair(al_head(al_head(ws))) &&
          al_equal(al_map_get_or(vt, al_tail(al_head(al_head(ws))), ""), "val")) {
          return al_put(m, xav_i3(ins), al_tail(al_head(al_head(ws))));
        } else {
          return m;
        }
      }()
    );
  }
}

/// Bind unanchored `(ldur-x r base off)` instructions in a shrink-wrapped loop header v[i, ji) whose offset matches a
/// `val`-anchored load in `[4, pp)` (the loop header is a shrink-wrap copy of `[4, pp)` jumping into `join_lbl`).
// local
[[nodiscard]] AlMap xav_a64_csp_sw_hdr_loads(std::vector<AlVal> v, AlMap om, AlMap dm, int64_t i, int64_t ji) {
  if (i >= ji) {
    return dm;
  } else {
    const auto ins = al_at(v, i);
    const auto rt = [&]() -> AlVal {
      if (al_eq(al_head(ins), al_sym("ldur-x")) &&
        al_truthy(fixnump(xav_i3(ins))) &&
        (!(al_has(dm, i))) &&
        al_truthy(fixnump(xav_i1(ins))) &&
        (xav_i1(ins) >= int64_t{0}) &&
        (xav_i1(ins) < int64_t{31})) {
        return al_map_get_or(om, xav_i3(ins), nullptr);
      } else {
        return nullptr;
      }
    }();
    return xav_a64_csp_sw_hdr_loads(
      v,
      om,
      al_if(al_is_str(rt), [&]() { return al_put(dm, i, al_list(al_cons(al_cons(al_sym("w"), rt), al_cons(xav_i1(ins), nullptr)))); }, [&]() { return dm; }),
      al_fx_add(i, int64_t{1}),
      ji
    );
  }
}

/// Add weak `val` defs symmetrically between the shrink-wrap prefix `[4, pp)` and loop-header copy `[bi+1, ji)`.
// local
[[nodiscard]] AlMap xav_a64_csp_sw_val_defs(std::vector<AlVal> af, std::vector<AlVal> v, AlMap dm, int64_t n) {
  const auto pp = xav_a64_csp_find_push(v, int64_t{0}, n);
  if (pp <= int64_t{4}) {
    return dm;
  } else {
    const auto bi = xav_a64_csp_find_b(
      v,
      pp,
      al_if((al_fx_add(pp, int64_t{100}) < n), [&]() { return al_fx_add(pp, int64_t{100}); }, [&]() { return n; })
    );
    const auto ji = al_if((bi >= int64_t{0}), [&]() { return xav_a64_csp_find_lbl(v, al_fx_add(bi, int64_t{1}), n, xav_i1(al_at(v, bi))); }, [&]() { return int64_t{-1}; });
    if ((bi >= int64_t{0}) &&
      (ji > al_fx_add(bi, int64_t{1})) &&
      (al_fx_sub(ji, bi) < int64_t{256})) {
      const auto om1 = xav_a64_csp_sw_prefix_loads(af, v, dm, int64_t{4}, pp, {});
      const auto om2 = xav_a64_csp_sw_prefix_loads(af, v, dm, al_fx_add(bi, int64_t{1}), ji, {});
      const auto dm1 = al_if((al_len(om1) > int64_t{0}), [&]() { return xav_a64_csp_sw_hdr_loads(v, om1, dm, al_fx_add(bi, int64_t{1}), ji); }, [&]() { return dm; });
      if (al_len(om2) > int64_t{0}) {
        return xav_a64_csp_sw_hdr_loads(v, om2, dm1, int64_t{4}, pp);
      } else {
        return dm1;
      }
    } else {
      return dm;
    }
  }
}

/// Collect all rename chains from block `x` to `bid` (both direct edges and paths through codeless/0-inst blocks):
/// fast path when `x` has a direct edge to `bid` (instant `nil` when `bid` has no params; 1-hop codeless check else),
/// else BFS up to 16 visits.
// local
[[nodiscard]] AlVal xav_a64_csp_edge_paths(std::vector<AlVal> ax, int64_t x, int64_t bid) {
  const auto af = al_at_c<0>(ax);
  const auto es = al_at(al_at_c<7>(af), x);
  const auto hit = xav_a64_csp_alist(bid, es);
  const auto bps = al_at_c<2>(al_at(al_at_c<10>(af), bid));
  if (al_is_pair(hit) && al_is_null(bps)) {
    return al_list(nullptr);
  } else if (al_is_pair(hit)) {
    const auto d1 = al_list(xav_a64_csp_edges_ren(ax, es, bid));
    const auto found = xav_list_fold(
      [=](std::vector<AlVal> acc, auto e2) -> std::vector<AlVal> {
        const auto u = al_head(e2);
        if ((u == bid) ||
          (!(al_truthy(xav_a64_csp_codeless_p(ax, u, int64_t{0})) ||
            (al_len(al_at_c<6>(al_at(al_at_c<10>(af), u))) == int64_t{0})))) {
          return acc;
        } else {
          const auto es2 = al_at(al_at_c<7>(af), u);
          if (al_is_pair(xav_a64_csp_alist(bid, es2))) {
            return al_cons(al_list(xav_a64_csp_edges_ren(ax, es, u), xav_a64_csp_edges_ren(ax, es2, bid)), acc);
          } else {
            return acc;
          }
        }
      },
      al_list(d1),
      es
    );
    if (al_is_null(al_tail(found))) {
      return d1;
    } else {
      return al_list(xav_a64_csp_merge_ren_chains(found, {}));
    }
  } else {
    const auto found0 = xav_a64_csp_edge_bfs_all(
      ax,
      bid,
      std::vector<AlVal>{x},
      {},
      al_put(AlMap{}, x, al_cons(int64_t{-1}, nullptr)),
      int64_t{0},
      {},
      false
    );
    const auto found = [&]() -> AlVal {
      if (al_list_empty(found0)) {
        return xav_a64_csp_edge_bfs_all(
          ax,
          bid,
          std::vector<AlVal>{x},
          {},
          al_put(AlMap{}, x, al_cons(int64_t{-1}, nullptr)),
          int64_t{0},
          {},
          true
        );
      } else {
        return found0;
      }
    }();
    if (al_list_empty(found)) {
      return al_sym("none");
    } else if (al_list_empty(al_tail(found))) {
      return al_head(found);
    } else {
      return al_list(xav_a64_csp_merge_ren_chains(found, {}));
    }
  }
}

/// True when AIR block `u` is a pure branch-only block (only pure comparison/bit-test/const ops and `br`/`jump`
/// terminator) that jump-threading can legally skip on an edge.
// local
[[nodiscard]] bool xav_a64_csp_pure_br_blk_p(std::vector<AlVal> af, int64_t u) {
  const auto b = al_at(al_at_c<10>(af), u);
  const auto term = al_at_c<4>(b);
  return (al_is_pair(term) &&
    al_truthy(al_member(al_nth(int64_t{1}, term), sexp("br", "jump"))) &&
    al_truthy(xav_list_fold(
      [=](bool ok, std::vector<AlVal> pi) -> bool {
        return (ok &&
          al_truthy(al_member(al_nth(int64_t{1}, pi), sexp(
            "l.val.bits",
            "l.fix.word",
            "l.and",
            "l.or",
            "l.xor",
            "l.eq",
            "l.ne",
            "l.lt",
            "l.le",
            "l.gt",
            "l.ge",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "h.is",
            "h.const"
          ))));
      },
      true,
      al_at_c<3>(b)
    )));
}

/// BFS collecting all paths from `cur` to `bid` through codeless (or when `br-ok`, pure branch-only) blocks onto `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_bfs_all(std::vector<AlVal> ax, int64_t bid, std::vector<AlVal> cur, std::vector<AlVal> nxt, AlMap par, int64_t k, std::vector<AlVal> acc, bool br_ok) {
  if (al_list_empty(cur) && al_list_empty(nxt)) {
    return acc;
  } else if (al_list_empty(cur)) {
    return xav_a64_csp_edge_bfs_all(ax, bid, al_reverse(nxt), {}, par, k, acc, br_ok);
  } else if (k > (br_ok ? int64_t{8} : int64_t{16})) {
    return acc;
  } else {
    const auto af = al_at_c<0>(ax);
    const auto u = al_head(cur);
    const auto es = al_at(al_at_c<7>(af), u);
    const auto hit = xav_a64_csp_alist(bid, es);
    const auto acc1 = al_if(al_is_pair(hit), [&]() { return al_cons(xav_a64_csp_edge_chain(ax, par, u, al_list(xav_a64_csp_edges_ren(ax, es, bid))), acc); }, [&]() { return acc; });
    const auto r = xav_list_fold(
      [=](auto a, auto e2) -> AlVal {
        const auto v2 = al_head(e2);
        if ((v2 == bid) ||
          al_has(al_head(a), v2) ||
          (!(al_truthy(xav_a64_csp_codeless_p(ax, v2, int64_t{0})) ||
            (al_len(al_at_c<6>(al_at(al_at_c<10>(af), v2))) == int64_t{0}) ||
            (br_ok &&
              al_is_pair(al_at_c<2>(al_at(al_at_c<10>(af), v2))) &&
              xav_a64_csp_pure_br_blk_p(af, v2))))) {
          return a;
        } else {
          return al_cons(al_put(al_head(a), v2, al_cons(u, al_tail(e2))), al_cons(v2, al_tail(a)));
        }
      },
      al_cons(par, nxt),
      es
    );
    return xav_a64_csp_edge_bfs_all(
      ax,
      bid,
      al_tail(cur),
      al_tail(r),
      al_head(r),
      al_fx_add(k, int64_t{1}),
      acc1,
      br_ok
    );
  }
}

/// Merge multiple rename chains into one rename alist (keeping both slot-specific and spilled-param pairs, plus
/// `(slot (sel . specs) . to)` carrying the exact edge-argument specs for each slot-bound parameter).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_merge_ren_chains(std::vector<AlVal> chains, std::vector<AlVal> acc) {
  if (al_list_empty(chains)) {
    return xav_a64_csp_add_sel_pairs(acc);
  } else {
    const auto last_al = al_head(al_reverse(al_head(chains)));
    return xav_a64_csp_merge_ren_chains(al_tail(chains), al_append(last_al, acc));
  }
}

/// Attach `(slot (sel . specs) . (w . tp))` to rename alist `al` for each `(slot . tp)` with slot-bound incoming edge
/// arguments, where `specs` lists only the exact `(v . fa)` names and `(k . kw)` constants passed to `tp` across `al`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_add_sel_pairs(std::vector<AlVal> al) {
  const auto km = xav_list_fold(
    [=](AlMap m, auto pr) -> AlMap {
      if ((!al_truthy(fixnump(al_head(pr)))) &&
        al_is_pair(al_head(pr)) &&
        al_eq(al_head(al_head(pr)), al_sym("k")) &&
        al_is_pair(al_tail(pr))) {
        const auto tp = al_tail(al_tail(pr));
        return al_put(m, tp, al_cons(al_head(pr), al_map_get_or(m, tp, nullptr)));
      } else {
        return m;
      }
    },
    AlMap{},
    al
  );
  const auto sm = xav_list_fold(
    [=](AlMap m, auto pr) -> AlMap {
      if (al_truthy(fixnump(al_head(pr))) &&
        al_is_pair(al_head(al_tail(pr))) &&
        al_eq(al_head(al_head(al_tail(pr))), al_sym("v")) &&
        al_is_pair(al_tail(al_tail(pr)))) {
        const auto k = al_cat(al_str(al_head(pr)), ":", al_tail(al_tail(al_tail(pr))));
        const auto cur = al_map_get_or(m, k, al_list(al_head(pr), al_tail(al_tail(al_tail(pr))), nullptr));
        return al_put(m, k, al_list(
          al_nth(int64_t{0}, cur),
          al_nth(int64_t{1}, cur),
          al_cons(al_head(al_tail(pr)), al_nth(int64_t{2}, cur))
        ));
      } else {
        return m;
      }
    },
    AlMap{},
    al
  );
  return al_map_fold([=](std::vector<AlVal> acc, [[maybe_unused]] std::string _k, auto ent) -> std::vector<AlVal> {
    const auto specs = al_append(al_nth(int64_t{2}, ent), al_map_get_or(km, al_nth(int64_t{1}, ent), nullptr));
    if (al_is_pair(specs)) {
      return al_cons(al_cons(al_nth(int64_t{0}, ent), al_cons(al_cons(al_sym("sel"), specs), al_cons(al_sym("w"), al_nth(int64_t{1}, ent)))), acc);
    } else {
      return acc;
    }
  }, al, sm);
}

/// True when `x` is a `(csel op1 op2)` whose two operands each match an edge argument spec in `specs`
/// (`(v . nm)` by token name or `(k . kw)` by exact constant).
// local
[[nodiscard]] bool xav_a64_csp_sel_match_p(auto x, std::vector<AlVal> specs, AlMap gcs) {
  return (al_is_pair(x) &&
    al_eq(al_head(x), al_sym("csel")) &&
    xav_a64_csp_sel_op_ok_p(al_nth(int64_t{1}, x), specs, gcs) &&
    xav_a64_csp_sel_op_ok_p(al_nth(int64_t{2}, x), specs, gcs));
}

/// True when operand token `op` matches some `(v . nm)` or `(k . kw)` spec in `specs` (`tag0` matches only `tag0` specs).
// local
[[nodiscard]] bool xav_a64_csp_sel_op_ok_p(auto op, std::vector<AlVal> specs, AlMap gcs) {
  if (al_list_empty(specs)) {
    return false;
  } else if (al_eq(al_head(al_head(specs)), al_sym("v")) &&
    (al_truthy(xav_a64_csp_tok_has_p(op, al_tail(al_head(specs)))) ||
      (al_eq(op, al_sym("tag0")) &&
        al_eq(al_map_get_or(gcs, al_tail(al_head(specs)), nullptr), al_sym("tag0"))))) {
    return true;
  } else if (al_eq(al_head(al_head(specs)), al_sym("k")) && al_equal(op, al_head(specs))) {
    return true;
  } else {
    return xav_a64_csp_sel_op_ok_p(op, al_tail(specs), gcs);
  }
}

/// True when token `x` is a derived-pointer token (`dp` or `(dp . N)`).
// local
[[nodiscard]] bool xav_a64_csp_dp_tok_p(auto x) {
  return (al_eq(x, al_sym("dp")) || (al_is_pair(x) && al_eq(al_head(x), al_sym("dp"))));
}

/// True when token `x` can hold a GC-managed heap pointer (or a pointer derived from one).
// local
[[nodiscard]] bool xav_a64_csp_ptr_src_p(auto x, auto vt, AlMap gcs) {
  if (al_eq(x, al_sym("gcok")) || al_eq(x, al_sym("eroot")) || xav_a64_csp_dp_tok_p(x)) {
    return true;
  } else if (al_is_pair(x) &&
    al_eq(al_head(x), al_sym("e")) &&
    (al_tail(x) >= int64_t{19}) &&
    (al_tail(x) <= int64_t{22})) {
    return true;
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_ptr_src_p(al_nth(int64_t{1}, x), vt, gcs) ||
      xav_a64_csp_ptr_src_p(al_nth(int64_t{2}, x), vt, gcs));
  } else if (al_is_pair(xav_a64_csp_tnames(x)) && (!(al_truthy(xav_a64_csp_fxk_p(x, gcs))))) {
    if (al_is_map(vt)) {
      return al_truthy(xav_list_fold(
        [=](bool acc, auto nm) -> bool {
          return (acc || al_equal(al_map_get_or(vt, nm, "val"), "val"));
        },
        nullptr,
        xav_a64_csp_tnames(x)
      ));
    } else {
      return true;
    }
  } else {
    return false;
  }
}

/// True when joining `x` with an unknown/non-GC-safe token must preserve pointer staleness as `dp`.
// local
[[nodiscard]] bool xav_a64_csp_dp_join_p(auto x, AlMap gcs) {
  if (al_eq(x, al_sym("gcok")) || al_eq(x, al_sym("eroot")) || xav_a64_csp_dp_tok_p(x)) {
    return true;
  } else if (al_is_pair(x) &&
    al_eq(al_head(x), al_sym("e")) &&
    (al_tail(x) >= int64_t{19}) &&
    (al_tail(x) <= int64_t{22})) {
    return true;
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_dp_join_p(al_nth(int64_t{1}, x), gcs) ||
      xav_a64_csp_dp_join_p(al_nth(int64_t{2}, x), gcs));
  } else if (al_is_pair(xav_a64_csp_tnames(x))) {
    return ((!(al_truthy(xav_a64_csp_fxk_p(x, gcs)))) && al_truthy(xav_a64_csp_gc_safe_p(x, gcs)));
  } else {
    return false;
  }
}

/// True when any GPR in bitmask `m` (from `r`) holds a pointer-bearing token in `st`.
// local
[[nodiscard]] bool xav_a64_csp_mask_ptr_p(std::vector<AlVal> st, int64_t m, int64_t r, auto vt, AlMap gcs) {
  if ((r >= int64_t{31}) || (m == int64_t{0})) {
    return false;
  } else if ((!((m & xav_bit(r)) == int64_t{0})) && xav_a64_csp_ptr_src_p(al_at(st, r), vt, gcs)) {
    return true;
  } else {
    return xav_a64_csp_mask_ptr_p(st, m, al_fx_add(r, int64_t{1}), vt, gcs);
  }
}

/// True when any FP/SIMD register in bitmask `m` (from `r`) holds a pointer-bearing or stale token in `st`.
// local
[[nodiscard]] bool xav_a64_csp_fp_mask_ptr_p(std::vector<AlVal> st, int64_t m, int64_t r, auto vt, AlMap gcs) {
  if ((r >= int64_t{32}) || (m == int64_t{0})) {
    return false;
  } else if ((!((m & xav_bit(r)) == int64_t{0})) &&
    al_truthy([&]() -> AlVal {
      const auto t1 = al_at(st, al_fx_add(int64_t{32}, r));
      return (al_eq(t1, al_sym("stale")) || xav_a64_csp_ptr_src_p(t1, vt, gcs));
    }())) {
    return true;
  } else {
    return xav_a64_csp_fp_mask_ptr_p(st, m, al_fx_add(r, int64_t{1}), vt, gcs);
  }
}

/// Token a Q store writes into each word: a vector constant keeps it, stale stays stale, pointer-bearing words become
/// derived pointers `(dp . N)`, else fresh.
// local
[[nodiscard]] AlVal xav_a64_csp_qtok(auto q, auto fr, auto vt, AlMap gcs) {
  if (al_is_pair(q) && al_eq(al_head(q), al_sym("k"))) {
    return q;
  } else if (al_eq(q, al_sym("stale"))) {
    return al_sym("stale");
  } else if (xav_a64_csp_ptr_src_p(q, vt, gcs)) {
    return al_cons(al_sym("dp"), al_tail(fr));
  } else {
    return fr;
  }
}

/// Token kind (`stale`, `dp`, or nil) for a non-8B frame load of bytes [lo, hi) overlapping tracked 8B words in `fm`.
// local
[[nodiscard]] AlVal xav_a64_csp_load_ov_tok(AlMap fm, int64_t lo, int64_t hi, auto vt, AlMap gcs) {
  return al_map_fold([=](auto acc, int64_t k, auto t1) -> AlVal {
    if (al_eq(acc, al_sym("stale"))) {
      return al_sym("stale");
    } else if ((k < hi) && (al_fx_add(k, int64_t{8}) > lo)) {
      if (al_eq(t1, al_sym("stale"))) {
        return al_sym("stale");
      } else if (xav_a64_csp_ptr_src_p(t1, vt, gcs)) {
        return al_sym("dp");
      } else {
        return acc;
      }
    } else {
      return acc;
    }
  }, nullptr, fm);
}

/// State after load `ins` at `j` through a frame base of offset `o`: 8-byte X and D loads copy their word's token;
/// non-8B frame loads overlapping a stale or pointer-bearing tracked frame word propagate `stale` or `(dp . j)`, else fresh.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_load(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, int64_t o, std::vector<AlVal> cx) {
  const auto op = al_head(ins);
  const auto ls = xav_a64_csp_load_span(ins);
  const auto w = al_fx_add(o, al_head(al_tail(ls)));
  const auto wt = [=](int64_t k) -> AlVal {
    return al_map_get_or(al_at_c<64>(st), k, al_if((k >= int64_t{16}), [&]() { return al_list(al_sym("f"), j, int64_t{0}); }, [&]() { return al_at(st, int64_t{65}); }));
  };
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x"))) {
    return xav_a64_csp_gset(st, xav_i1(ins), wt(w));
  } else if (al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d"))) {
    return al_put(st, al_fx_add(int64_t{32}, xav_i1(ins)), wt(w));
  } else if (al_equal(xar_case_k, al_sym("ldp-off"))) {
    return xav_a64_csp_gset(
      xav_a64_csp_gset(st, xav_i1(ins), wt(w)),
      xav_i2(ins),
      wt(al_fx_add(w, int64_t{8}))
    );
  } else if (al_equal(xar_case_k, al_sym("ldp-d-off"))) {
    return al_put(al_put(st, al_fx_add(int64_t{32}, xav_i1(ins)), wt(w)), al_fx_add(int64_t{32}, xav_i2(ins)), wt(al_fx_add(w, int64_t{8})));
  } else {
    const auto wm = xav_a64_gpr_write_mask(ins);
    const auto fm = xav_a64_fp_dest_mask(ins);
    const auto ov = xav_a64_csp_load_ov_tok(
      al_at_c<64>(st),
      w,
      al_fx_add(w, al_tail(al_tail(ls))),
      al_at_c<2>(cx),
      al_at_c<6>(cx)
    );
    if (al_eq(ov, al_sym("stale"))) {
      return xav_a64_csp_fresh_loop(
        xav_a64_csp_fresh_loop(st, wm, int64_t{0}, int64_t{31}, int64_t{0}, al_sym("stale")),
        fm,
        int64_t{0},
        int64_t{32},
        int64_t{32},
        al_sym("stale")
      );
    } else {
      return xav_a64_csp_write_fresh(st, wm, fm, j, int64_t{0}, al_eq(ov, al_sym("dp")));
    }
  }
}

/// True when `ins` provably extracts only small non-pointer scalar bits (low <=8-bit mask/bitfield, `clz`, or `crc32c*`).
// local
[[nodiscard]] bool xav_a64_csp_non_ptr_op_p(std::vector<AlVal> ins) {
  const auto op = al_head(ins);
  if (al_truthy(al_member(op, sexp(
    al_sym("clz"),
    al_sym("crc32cb"),
    al_sym("crc32ch"),
    al_sym("crc32cw"),
    al_sym("crc32cx")
  )))) {
    return true;
  } else if (al_truthy(al_member(op, sexp(al_sym("and-bm"), al_sym("and-bm0"))))) {
    return (al_equal(xav_i3(ins), int64_t{0}) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i4(ins) >= int64_t{0}) &&
      (xav_i4(ins) <= int64_t{7}));
  } else if (al_truthy(al_member(op, sexp(al_sym("ubfm"), al_sym("sbfm"))))) {
    return (al_truthy(fixnump(xav_i3(ins))) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i3(ins) <= xav_i4(ins)) &&
      (al_fx_sub(xav_i4(ins), xav_i3(ins)) <= int64_t{7}));
  } else {
    return false;
  }
}

/// Stale any explicit ALU-derived pointer `(dp . N)` in root registers `[r, e)` at a safepoint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_stale_dp_regs(std::vector<AlVal> st, int64_t r, int64_t e) {
  if (r >= e) {
    return st;
  } else if (al_is_pair(al_at(st, r)) && al_eq(al_head(al_at(st, r)), al_sym("dp"))) {
    return xav_a64_csp_stale_dp_regs(al_put(st, r, al_sym("stale")), al_fx_add(r, int64_t{1}), e);
  } else {
    return xav_a64_csp_stale_dp_regs(st, al_fx_add(r, int64_t{1}), e);
  }
}

/// True when token `x` can hold a GC-managed heap pointer that becomes stale if kept outside roots/GC slots across a
/// safepoint (`gcok`, entry root `(e . 19..22)`, a derived pointer `dp`/`(dp . N)`, a `val` token, or a `csel` with any
/// such operand).
// local
[[nodiscard]] bool xav_a64_csp_stale_tok_p(auto x, AlMap vt, AlMap raw) {
  if (al_eq(x, al_sym("gcok")) || al_eq(x, al_sym("eroot")) || xav_a64_csp_dp_tok_p(x)) {
    return true;
  } else if (al_is_pair(x) &&
    al_eq(al_head(x), al_sym("e")) &&
    (al_tail(x) >= int64_t{19}) &&
    (al_tail(x) <= int64_t{22})) {
    return true;
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_stale_tok_p(al_nth(int64_t{1}, x), vt, raw) ||
      xav_a64_csp_stale_tok_p(al_nth(int64_t{2}, x), vt, raw));
  } else {
    return al_truthy(xav_a64_csp_val_tok_p(x, vt, raw));
  }
}

/// Map of label ids defined inside `v[k, ce)` to their instruction index, so cold-tail exit reachability resolves
/// internal forward and backward branches.
// local
[[nodiscard]] AlMap xav_a64_csp_cold_lbls(std::vector<AlVal> v, int64_t k, int64_t ce, AlMap m) {
  if (k >= ce) {
    return m;
  } else if (al_eq(al_head(al_at(v, k)), al_sym("lbl"))) {
    return xav_a64_csp_cold_lbls(
      v,
      al_fx_add(k, int64_t{1}),
      ce,
      al_put(m, xav_i1(al_at(v, k)), k)
    );
  } else {
    return xav_a64_csp_cold_lbls(v, al_fx_add(k, int64_t{1}), ce, m);
  }
}

/// Worklist reachability over cold tail `v[j+1, ce)` after a cold safepoint: attaches an `avail` watch for `res-live`
/// at every reachable exiting branch (`b`/`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` outside `[j+1, ce)`), `ret`, `br`, and on
/// fallthrough past `ce - 1`, following internal branches in `il` in either direction.
// local
[[nodiscard]] AlMap xav_a64_csp_cold_exits(std::vector<AlVal> v, int64_t ce, AlMap il, std::vector<AlVal> wl, AlMap vis, std::vector<AlVal> res_live, AlMap w) {
  if (al_list_empty(wl)) {
    return w;
  } else {
    const auto k = al_head(wl);
    const auto rest = al_tail(wl);
    if (k >= ce) {
      const auto wk = al_fx_sub(int64_t{-2}, al_fx_sub(ce, int64_t{1}));
      return xav_a64_csp_cold_exits(
        v,
        ce,
        il,
        rest,
        al_put(vis, ce, true),
        res_live,
        al_if(al_has(vis, ce), [&]() { return w; }, [&]() { return al_put(w, wk, al_cons(al_cons(al_sym("avail"), res_live), al_map_get_or(w, wk, nullptr))); })
      );
    } else if (al_has(vis, k)) {
      return xav_a64_csp_cold_exits(v, ce, il, rest, vis, res_live, w);
    } else {
      const auto ins = al_at(v, k);
      const auto op = al_head(ins);
      const auto vis1 = al_put(vis, k, true);
      if (al_eq(op, al_sym("brk"))) {
        return xav_a64_csp_cold_exits(v, ce, il, rest, vis1, res_live, w);
      } else if (al_truthy(al_member(op, sexp(al_sym("ret"), al_sym("br"))))) {
        return xav_a64_csp_cold_exits(
          v,
          ce,
          il,
          rest,
          vis1,
          res_live,
          al_put(w, k, al_cons(al_cons(al_sym("avail"), res_live), al_map_get_or(w, k, nullptr)))
        );
      } else if (al_truthy(xav_a64_csp_br_p(ins))) {
        const auto tgt = xav_a64_csp_br_tgt(ins);
        const auto int_p = ((!al_is_null(tgt)) && al_has(il, tgt));
        const auto wl1 = al_if(al_truthy(int_p), [&]() { return al_cons(al_get(il, tgt), rest); }, [&]() { return rest; });
        const auto wl2 = al_if(al_truthy(xav_a64_csp_uncond_p(ins)), [&]() { return wl1; }, [&]() { return al_cons(al_fx_add(k, int64_t{1}), wl1); });
        const auto w1 = al_if(al_truthy(int_p), [&]() { return w; }, [&]() { return al_put(w, k, al_cons(al_cons(al_sym("avail"), res_live), al_map_get_or(w, k, nullptr))); });
        return xav_a64_csp_cold_exits(v, ce, il, wl2, vis1, res_live, w1);
      } else {
        return xav_a64_csp_cold_exits(
          v,
          ce,
          il,
          al_cons(al_fx_add(k, int64_t{1}), rest),
          vis1,
          res_live,
          w
        );
      }
    }
  }
}

/// Add cold-tail rejoin `avail` watches when safepoint `j` lies inside cold range `(cs ce)` of `(bid, idx)`: every live
/// value in `lc` (plus any live result of `res`) must still be held at every exit/rejoin reachable from `j` in `(j, ce)`.
// local
[[nodiscard]] AlMap xav_a64_csp_cold_watch(std::vector<AlVal> v, AlMap cm_cold, int64_t bid, int64_t idx, int64_t j, std::vector<AlVal> lc, std::vector<AlVal> res, std::vector<AlVal> lco, std::vector<AlVal> iv, int64_t ni, AlMap al, AlMap w) {
  const auto cr = al_map_get_or(cm_cold, xav_a64_csp_pk(bid, idx), nullptr);
  if (!(al_is_pair(cr) && (j >= al_nth(int64_t{0}, cr)) && (j < al_nth(int64_t{1}, cr)))) {
    return w;
  } else {
    const auto ce = al_nth(int64_t{1}, cr);
    const auto res_live = xav_list_fold(
      [=](std::vector<AlVal> acc, auto r) -> std::vector<AlVal> {
        if (al_truthy(al_member(r, lco)) ||
          xav_a64_csp_used_in_blk_p(
            iv,
            al_fx_add(idx, int64_t{1}),
            ni,
            al,
            al_narrow<std::string>(r)
          )) {
          return al_cons(r, acc);
        } else {
          return acc;
        }
      },
      lc,
      res
    );
    if (al_is_null(res_live)) {
      return w;
    } else {
      return xav_a64_csp_cold_exits(
        v,
        ce,
        xav_a64_csp_cold_lbls(v, al_fx_add(j, int64_t{1}), ce, {}),
        std::vector<AlVal>{al_fx_add(j, int64_t{1})},
        {},
        res_live,
        w
      );
    }
  }
}

/// True when canonical root `rt` is read by some AIR instruction in `iv[p, ni)`.
// local
[[nodiscard]] bool xav_a64_csp_used_in_blk_p(std::vector<AlVal> iv, int64_t p, int64_t ni, AlMap al, std::string rt) {
  if (p >= ni) {
    return false;
  } else if (al_truthy(xav_list_fold(
    [=](bool hit, auto nm) -> bool {
      return (hit || al_equal(xav_a64_csp_root(al, nm, int64_t{16}), rt));
    },
    nullptr,
    xav_a64_csp_uses(al_at(iv, p), nullptr)
  ))) {
    return true;
  } else {
    return xav_a64_csp_used_in_blk_p(iv, al_fx_add(p, int64_t{1}), ni, al, rt);
  }
}

/// True when `specs` contains any `(k . _)` constant edge-argument spec.
// local
[[nodiscard]] bool xav_a64_csp_specs_has_k_p(std::vector<AlVal> specs) {
  if (al_list_empty(specs)) {
    return false;
  } else if (al_is_pair(al_head(specs)) && al_eq(al_head(al_head(specs)), al_sym("k"))) {
    return true;
  } else {
    return xav_a64_csp_specs_has_k_p(al_tail(specs));
  }
}

/// True when `csel` operand `op` is a definite wrong operand for `specs`: a constant `(k . _)` or a non-`tag0` GC `val`
/// token that does not match any spec in `specs` (ignores imprecise join tokens and `i64`/`tag0` shrink-wrap aliases).
// local
[[nodiscard]] bool xav_a64_csp_def_wrong_sel_op_p(auto op, std::vector<AlVal> specs, AlMap gcs) {
  return (((al_is_pair(op) && al_eq(al_head(op), al_sym("k"))) ||
      (al_is_pair(xav_a64_csp_tnames(op)) &&
        al_truthy(xav_a64_csp_gc_safe_p(op, gcs)) &&
        (!(xav_a64_csp_tag0_p(op, gcs))))) &&
    (!(xav_a64_csp_sel_op_ok_p(op, specs, gcs))));
}

/// True when some pure-variable `(sl (sel . specs) . _)` entry in `ch` proves `tok` = `(csel op1 op2)` has a definite
/// wrong operand (constant or non-`tag0` `val` not in `specs`).
// local
[[nodiscard]] bool xav_a64_csp_chain_wrong_sel_p(int64_t sl, auto tok, std::vector<AlVal> ch, AlMap gcs) {
  if (al_list_empty(ch)) {
    return false;
  } else if (xav_a64_csp_pairs_wrong_sel_p(sl, tok, al_head(ch), gcs)) {
    return true;
  } else {
    return xav_a64_csp_chain_wrong_sel_p(sl, tok, al_tail(ch), gcs);
  }
}

/// True when `pairs` has a pure-variable `(sl (sel . specs) . (w . tp))` entry (where `tp` is a heap-pointer `val` in
/// `gcs`, not `tag0`/`b1`, and `specs` has no `(k . _)`) that proves `tok` = `(csel op1 op2)` has a definite wrong operand.
// local
[[nodiscard]] bool xav_a64_csp_pairs_wrong_sel_p(int64_t sl, auto tok, std::vector<AlVal> pairs, AlMap gcs) {
  if (al_list_empty(pairs)) {
    return false;
  } else if (al_truthy(fixnump(al_head(al_head(pairs)))) &&
    (al_head(al_head(pairs)) == sl) &&
    al_is_pair(al_head(al_tail(al_head(pairs)))) &&
    al_eq(al_head(al_head(al_tail(al_head(pairs)))), al_sym("sel")) &&
    al_is_pair(al_tail(al_tail(al_head(pairs)))) &&
    al_eq(al_map_get_or(gcs, al_tail(al_tail(al_tail(al_head(pairs)))), nullptr), true) &&
    al_truthy([&]() -> AlVal {
      const auto specs = al_tail(al_head(al_tail(al_head(pairs))));
      return al_and(
        (!xav_a64_csp_specs_has_k_p(specs)),
        [&]() -> AlVal {
          return al_and(
            (!(xav_a64_csp_sel_match_p(tok, specs, gcs))),
            [&]() -> AlVal {
              return (xav_a64_csp_def_wrong_sel_op_p(al_nth(int64_t{1}, tok), specs, gcs) ||
                xav_a64_csp_def_wrong_sel_op_p(al_nth(int64_t{2}, tok), specs, gcs));
            }
          );
        }
      );
    }())) {
    return true;
  } else {
    return xav_a64_csp_pairs_wrong_sel_p(sl, tok, al_tail(pairs), gcs);
  }
}

/// Clobber register `sl` in `r0` if predecessor `p`'s last non-branch instruction is `(csel sl ...)` for a pure-variable
/// heap-`val` `(sl (sel . specs) . (w . tp))` merge edge in `ch` and pre-rename `o1[sl]` holds a `(csel ...)` with a
/// definite wrong operand.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_bad_sel_clob(std::vector<AlVal> o1, std::vector<AlVal> r0, std::vector<AlVal> v, std::vector<AlVal> cfg, int64_t p, std::vector<AlVal> ch, AlMap gcs) {
  const auto ps = al_at(al_at_c<0>(cfg), p);
  const auto pe = al_at(al_at_c<1>(cfg), p);
  const auto k = al_if(((pe > ps) && al_truthy(xav_a64_csp_br_p(al_at(v, al_fx_sub(pe, int64_t{1}))))), [&]() { return al_fx_sub(pe, int64_t{2}); }, [&]() { return al_fx_sub(pe, int64_t{1}); });
  const auto ins = al_if((k >= ps), [&]() { return al_at(v, k); }, [&]() { return nullptr; });
  if (al_is_pair(ins) &&
    al_eq(al_head(ins), al_sym("csel")) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    (xav_i1(ins) >= int64_t{0}) &&
    (xav_i1(ins) < int64_t{31})) {
    const auto sl = xav_i1(ins);
    const auto tok = al_at(o1, sl);
    if (al_is_pair(tok) &&
      al_eq(al_head(tok), al_sym("csel")) &&
      xav_a64_csp_chain_wrong_sel_p(sl, tok, ch, gcs)) {
      return al_put(r0, sl, al_sym("clob"));
    } else {
      return r0;
    }
  } else {
    return r0;
  }
}

/// Propagate known constant machine words from `cm` to block parameters whose incoming edge arguments all resolve to the
/// exact same fixnum constant `K` (2 sweeps via prebuilt incoming-edge map).
// local
[[nodiscard]] AlMap xav_a64_csp_const_phis(std::vector<AlVal> af, AlMap cm) {
  const auto pm = xav_a64_csp_in_edges_map(al_at_c<7>(af), int64_t{0}, al_at_c<6>(af), {});
  return xav_a64_csp_const_phis_sweep(
    af,
    pm,
    xav_a64_csp_const_phis_sweep(af, pm, cm, int64_t{0}, al_at_c<6>(af)),
    int64_t{0},
    al_at_c<6>(af)
  );
}

/// One sweep of xav-a64-csp-const-phis over blocks `[bi, nb)`.
// local
[[nodiscard]] AlMap xav_a64_csp_const_phis_sweep(std::vector<AlVal> af, AlMap pm, AlMap cm, int64_t bi, int64_t nb) {
  if (bi >= nb) {
    return cm;
  } else {
    const auto ps = al_at_c<2>(al_at(al_at_c<10>(af), bi));
    const auto ies = al_map_get_or(pm, bi, nullptr);
    return xav_a64_csp_const_phis_sweep(
      af,
      pm,
      al_if((al_is_null(ps) || al_is_null(ies)), [&]() { return cm; }, [&]() { return xav_a64_csp_const_blk_phis(ies, cm, ps, int64_t{0}); }),
      al_fx_add(bi, int64_t{1}),
      nb
    );
  }
}

/// Check each block parameter of `ps` at index `pi` against incoming edge-arg lists `ies`: if all non-self incoming args
/// map to the same fixnum constant `K` in `cm`, bind the parameter to `K` in `cm`.
// local
[[nodiscard]] AlMap xav_a64_csp_const_blk_phis(std::vector<AlVal> ies, AlMap cm, std::vector<AlVal> ps, int64_t pi) {
  if (al_list_empty(ps)) {
    return cm;
  } else {
    const auto pnm = al_head(al_head(ps));
    const auto cm1 = [&]() -> AlVal {
      if (al_has(cm, pnm)) {
        return cm;
      } else {
        const auto kw = xav_list_fold(
          [=](auto acc, auto as) -> AlVal {
            if (al_eq(acc, al_sym("bad"))) {
              return al_sym("bad");
            } else {
              const auto a = al_if((al_is_pair(as) && (pi < xav_list_len(as))), [&]() { return al_nth(pi, as); }, [&]() { return nullptr; });
              const auto an = al_if(al_is_sym(a), [&]() { return al_str(a); }, [&]() { return ""; });
              const auto v = al_if(al_is_sym(a), [&]() { return al_map_get_or(cm, an, nullptr); }, [&]() { return nullptr; });
              if (al_equal(an, pnm)) {
                return acc;
              } else if (!al_truthy(fixnump(v))) {
                return al_sym("bad");
              } else if (al_eq(acc, al_sym("none"))) {
                return v;
              } else if (acc == v) {
                return acc;
              } else {
                return al_sym("bad");
              }
            }
          },
          al_sym("none"),
          ies
        );
        if (al_truthy(fixnump(kw))) {
          return al_put(cm, pnm, kw);
        } else {
          return cm;
        }
      }
    }();
    return xav_a64_csp_const_blk_phis(ies, cm1, al_tail(ps), al_fx_add(pi, int64_t{1}));
  }
}

/// Exact tagged machine word of a constant AIR instruction `pi` (`(h.const (i N))` -> `N << 3`, `nil` -> `7`, `t` ->
/// `15`), or `t` for any other constant.
// local
[[nodiscard]] AlVal xav_a64_csp_const_word(std::vector<AlVal> pi) {
  if (al_equal(al_nth(int64_t{1}, pi), "h.const") && al_is_pair(al_nth(int64_t{2}, pi))) {
    const auto arg = al_nth(int64_t{0}, al_nth(int64_t{2}, pi));
    if (al_is_pair(arg) &&
      al_equal(xav_a64_csp_head(arg), "i") &&
      al_truthy(fixnump(al_nth(int64_t{1}, arg)))) {
      return al_shl(al_nth(int64_t{1}, arg), int64_t{3});
    } else if (al_is_null(arg)) {
      return int64_t{7};
    } else if (al_eq(arg, true)) {
      return int64_t{15};
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/// True when AIR instruction `pi` produces a tag-000 word (`(l.shl _ (i k))` with `k >= 3`, or `(l.and _ (i -8))`).
// local
[[nodiscard]] bool xav_a64_csp_air_tag0_p(std::vector<AlVal> pi) {
  const auto op = al_nth(int64_t{1}, pi);
  const auto args = al_nth(int64_t{2}, pi);
  return (al_is_pair(args) &&
    (xav_list_len(args) == int64_t{2}) &&
    al_is_pair(al_nth(int64_t{1}, args)) &&
    al_equal(xav_a64_csp_head(al_nth(int64_t{1}, args)), "i") &&
    al_truthy(fixnump(al_nth(int64_t{1}, al_nth(int64_t{1}, args)))) &&
    ((al_equal(op, "l.shl") && (al_nth(int64_t{1}, al_nth(int64_t{1}, args)) >= int64_t{3})) ||
      (al_equal(op, "l.and") &&
        ((al_nth(int64_t{1}, al_nth(int64_t{1}, args)) & int64_t{7}) == int64_t{0}))));
}

/// Propagate tag-000 (`b1`) through pure integer arithmetic and block parameters (phis whose non-self incoming args are
/// all tag-000) in `af`, `rounds` sweeps.
// local
[[nodiscard]] AlMap xav_a64_csp_tag0_prop(std::vector<AlVal> af, AlMap eqv, AlMap m, int64_t rounds) {
  const auto pm = xav_a64_csp_in_edges_map(al_at_c<7>(af), int64_t{0}, al_at_c<6>(af), {});
  return xav_a64_csp_tag0_prop_loop(af, eqv, pm, m, rounds);
}

/// Build map `target-bid -> list of incoming edge-arg lists` in O(nb + E).
// local
[[nodiscard]] AlMap xav_a64_csp_in_edges_map(std::vector<AlVal> succs, int64_t u, int64_t nb, AlMap pm) {
  if (u >= nb) {
    return pm;
  } else {
    return xav_a64_csp_in_edges_map(
      succs,
      al_fx_add(u, int64_t{1}),
      nb,
      xav_list_fold(
        [=](AlMap m, auto e) -> AlMap {
          return al_put(m, al_head(e), al_cons(al_tail(e), al_map_get_or(m, al_head(e), nullptr)));
        },
        pm,
        al_at(succs, u)
      )
    );
  }
}

/// Sweep loop of xav-a64-csp-tag0-prop with prebuilt incoming-edge map `pm`.
// local
[[nodiscard]] AlMap xav_a64_csp_tag0_prop_loop(std::vector<AlVal> af, AlMap eqv, AlMap pm, AlMap m, int64_t rounds) {
  if (rounds <= int64_t{0}) {
    return m;
  } else {
    const auto m1 = xav_list_fold(
      [=](AlMap acc, auto b) -> AlMap {
        return xav_list_fold(
          [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
            if (al_is_pair(al_nth(int64_t{0}, pi)) &&
              al_is_pair(al_head(al_nth(int64_t{0}, pi))) &&
              xav_a64_csp_air_tag0_op_p(pi, eqv, m2)) {
              return al_put(m2, xav_a64_csp_root(eqv, al_head(al_head(al_nth(int64_t{0}, pi))), int64_t{16}), al_sym("tag0"));
            } else {
              return m2;
            }
          },
          acc,
          al_at_c<3>(b)
        );
      },
      m,
      al_at_c<1>(af)
    );
    const auto m2 = xav_a64_csp_tag0_phis(af, eqv, pm, m1, int64_t{0}, al_at_c<6>(af));
    return xav_a64_csp_tag0_prop_loop(af, eqv, pm, m2, al_fx_sub(rounds, int64_t{1}));
  }
}

/// Mark every block parameter of blocks `[bi, nb)` in `af` whose incoming edge arguments (ignoring self-edges) are all
/// proven tag-000 under `eqv` and `m` as `b1`.
// local
[[nodiscard]] AlMap xav_a64_csp_tag0_phis(std::vector<AlVal> af, AlMap eqv, AlMap pm, AlMap m, int64_t bi, int64_t nb) {
  if (bi >= nb) {
    return m;
  } else {
    const auto ps = al_at_c<2>(al_at(al_at_c<10>(af), bi));
    const auto ies = al_map_get_or(pm, bi, nullptr);
    return xav_a64_csp_tag0_phis(
      af,
      eqv,
      pm,
      al_if((al_is_null(ps) || al_is_null(ies)), [&]() { return m; }, [&]() { return xav_a64_csp_tag0_blk_phis(eqv, ies, m, ps, int64_t{0}); }),
      al_fx_add(bi, int64_t{1}),
      nb
    );
  }
}

/// Check each block parameter at index `pi` against incoming edge-arg lists `ies` and mark its canonical root as `b1`
/// when all non-self incoming args are tag-000.
// local
[[nodiscard]] AlMap xav_a64_csp_tag0_blk_phis(AlMap eqv, std::vector<AlVal> ies, AlMap m, std::vector<AlVal> ps, int64_t pi) {
  if (al_list_empty(ps)) {
    return m;
  } else {
    const auto pnm = xav_a64_csp_root(eqv, al_head(al_head(ps)), int64_t{16});
    const auto m1 = [&]() -> AlVal {
      if (al_eq(al_map_get_or(m, pnm, nullptr), al_sym("tag0"))) {
        return m;
      } else {
        const auto ok = xav_list_fold(
          [=](bool acc, auto as) -> bool {
            if (!acc) {
              return false;
            } else {
              const auto a = al_if((al_is_pair(as) && (pi < xav_list_len(as))), [&]() { return al_nth(pi, as); }, [&]() { return nullptr; });
              const auto ar = al_if(al_is_sym(a), [&]() { return xav_a64_csp_root(eqv, al_str(a), int64_t{16}); }, [&]() { return ""; });
              return ((al_is_sym(a) && al_equal(ar, pnm)) || xav_a64_csp_arg_tag0_p(a, eqv, m));
            }
          },
          true,
          ies
        );
        if (al_truthy(ok)) {
          return al_put(m, pnm, al_sym("tag0"));
        } else {
          return m;
        }
      }
    }();
    return xav_a64_csp_tag0_blk_phis(eqv, ies, m1, al_tail(ps), al_fx_add(pi, int64_t{1}));
  }
}

/// True when AIR operand `a` is proven tag-000 under `eqv` and `m` (an `(i k)` multiple of 8, or a `tag0`-marked var).
// local
[[nodiscard]] bool xav_a64_csp_arg_tag0_p(auto a, AlMap eqv, AlMap m) {
  if (al_is_pair(a) &&
    al_equal(xav_a64_csp_head(a), "i") &&
    al_truthy(fixnump(al_nth(int64_t{1}, a)))) {
    return ((al_nth(int64_t{1}, a) & int64_t{7}) == int64_t{0});
  } else if (al_is_sym(a)) {
    return al_eq(al_map_get_or(m, xav_a64_csp_root(eqv, al_str(a), int64_t{16}), nullptr), al_sym("tag0"));
  } else {
    return false;
  }
}

/// True when AIR instruction `pi` produces a tag-000 word given known tag-000 map `m`.
// local
[[nodiscard]] bool xav_a64_csp_air_tag0_op_p(std::vector<AlVal> pi, AlMap eqv, AlMap m) {
  const auto op = al_nth(int64_t{1}, pi);
  const auto args = al_nth(int64_t{2}, pi);
  if (xav_a64_csp_air_tag0_p(pi)) {
    return true;
  } else if (!(al_is_pair(args) && (xav_list_len(args) == int64_t{2}))) {
    return false;
  } else if (al_truthy(al_member(op, sexp("l.add", "l.sub", "l.add.ovf", "l.sub.ovf", "l.or", "l.xor")))) {
    return (xav_a64_csp_arg_tag0_p(al_nth(int64_t{0}, args), eqv, m) &&
      xav_a64_csp_arg_tag0_p(al_nth(int64_t{1}, args), eqv, m));
  } else if (al_equal(op, "l.mul")) {
    return (xav_a64_csp_arg_tag0_p(al_nth(int64_t{0}, args), eqv, m) ||
      xav_a64_csp_arg_tag0_p(al_nth(int64_t{1}, args), eqv, m));
  } else {
    return false;
  }
}

/// If block `b` has a single AIR predecessor `p` (from `af[7]`) that has a direct edge to `bid`, return `p -> bid`'s
/// rename chain, else nil (handles a peephole hoisting an instruction from `b` ahead of `p`'s branch to `bid`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pred_edge_ren(std::vector<AlVal> ax, int64_t b, int64_t bid) {
  if (b == bid) {
    return {};
  } else {
    const auto af = al_at_c<0>(ax);
    const auto nb = al_at_c<6>(af);
    const auto ps = xav_a64_csp_air_preds(al_at_c<7>(af), b, int64_t{0}, nb, {});
    if (al_is_pair(ps) && al_list_empty(al_tail(ps))) {
      const auto es = al_at(al_at_c<7>(af), al_head(ps));
      if (al_is_pair(xav_a64_csp_alist(bid, es))) {
        return std::vector<AlVal>{xav_a64_csp_edges_ren(ax, es, bid)};
      } else {
        return {};
      }
    } else {
      return {};
    }
  }
}

/// AIR predecessor block ids of `target` in `succs[i, nb)`, onto `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_air_preds(std::vector<AlVal> succs, int64_t target, int64_t i, int64_t nb, std::vector<AlVal> acc) {
  if (i >= nb) {
    return acc;
  } else if (al_is_pair(xav_a64_csp_alist(target, al_at(succs, i)))) {
    return xav_a64_csp_air_preds(succs, target, al_fx_add(i, int64_t{1}), nb, al_cons(i, acc));
  } else {
    return xav_a64_csp_air_preds(succs, target, al_fx_add(i, int64_t{1}), nb, acc);
  }
}

/// True when `(str-x 16 31 0)` at `j` is the backend's 6-instruction far-offset scratch-save sequence
/// `(sub-i 31 31 16); (str-x 16 31 0); (sub-i/sub-i12 16 29 ...); (str-x _ 16 0); (ldr-x 16 31 0); (add-i 31 31 16)`.
// local
[[nodiscard]] bool xav_a64_csp_far_x16_save_p(std::vector<AlVal> v, int64_t j) {
  const auto n = al_len(v);
  return ((j > int64_t{0}) &&
    (al_fx_add(j, int64_t{4}) < n) &&
    al_equal(al_at(v, al_fx_sub(j, int64_t{1})), sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16})) &&
    al_equal(al_at(v, j), sexp(al_sym("str-x"), int64_t{16}, int64_t{31}, int64_t{0})) &&
    al_truthy(al_member(al_head(al_at(v, al_fx_add(j, int64_t{1}))), sexp(al_sym("sub-i"), al_sym("sub-i12")))) &&
    al_equal(xav_i1(al_at(v, al_fx_add(j, int64_t{1}))), int64_t{16}) &&
    al_equal(xav_i2(al_at(v, al_fx_add(j, int64_t{1}))), int64_t{29}) &&
    al_truthy(al_member(al_head(al_at(v, al_fx_add(j, int64_t{2}))), sexp(
      al_sym("str-x"),
      al_sym("stur-x"),
      al_sym("str-d"),
      al_sym("stur-d"),
      al_sym("str-w"),
      al_sym("stur-w"),
      al_sym("str-b"),
      al_sym("stur-b"),
      al_sym("str-h"),
      al_sym("stur-h")
    ))) &&
    al_equal(xav_i2(al_at(v, al_fx_add(j, int64_t{2}))), int64_t{16}) &&
    al_equal(al_at(v, al_fx_add(j, int64_t{3})), sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{0})) &&
    al_equal(al_at(v, al_fx_add(j, int64_t{4})), sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16})));
}

/// True when `(ldr-x 16 31 0)` at `j` is the matching scratch reload of xav-a64-csp-far-x16-save-p.
// local
[[nodiscard]] bool xav_a64_csp_far_x16_reload_p(std::vector<AlVal> v, int64_t j) {
  return ((j >= int64_t{3}) && xav_a64_csp_far_x16_save_p(v, al_fx_sub(j, int64_t{3})));
}

/// State after a load `ins` at `j` through an unknown-offset frame base `fpu`: never propagates `fpu` to the loaded
/// word; propagates `stale` if any tracked frame slot (< 1000000) is stale, `(dp . j)` if any is pointer-bearing, else fresh.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_fpu_load(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> cx) {
  const auto wm = xav_a64_gpr_write_mask(ins);
  const auto fm_d = xav_a64_fp_dest_mask(ins);
  const auto ov = al_map_fold([=](auto acc, int64_t k, auto t1) -> AlVal {
    if (al_eq(acc, al_sym("stale")) || (k >= int64_t{1000000})) {
      return acc;
    } else if (al_eq(t1, al_sym("stale"))) {
      return al_sym("stale");
    } else if (xav_a64_csp_ptr_src_p(t1, al_at_c<2>(cx), al_at_c<6>(cx))) {
      return al_sym("dp");
    } else {
      return acc;
    }
  }, nullptr, al_at_c<64>(st));
  if (al_eq(ov, al_sym("stale"))) {
    return xav_a64_csp_fresh_loop(
      xav_a64_csp_fresh_loop(st, wm, int64_t{0}, int64_t{31}, int64_t{0}, al_sym("stale")),
      fm_d,
      int64_t{0},
      int64_t{32},
      int64_t{32},
      al_sym("stale")
    );
  } else {
    return xav_a64_csp_write_fresh(st, wm, fm_d, j, int64_t{0}, al_eq(ov, al_sym("dp")));
  }
}

/// `'clob` or `'stale` if any 8-byte TC extra-argument word overlapping `[lo, hi)` holds it, else nil.
// local
[[nodiscard]] AlVal xav_a64_csp_tc_ov_tok(AlMap fm, int64_t lo, int64_t hi, auto def) {
  if (lo >= hi) {
    return nullptr;
  } else {
    const auto k = xav_a64_csp_tc_key((lo & int64_t{-8}));
    const auto t1 = al_if((k >= int64_t{0}), [&]() { return al_map_get_or(fm, k, def); }, [&]() { return nullptr; });
    const auto rest = xav_a64_csp_tc_ov_tok(fm, al_fx_add((lo & int64_t{-8}), int64_t{8}), hi, def);
    if (al_eq(t1, al_sym("clob")) || al_eq(rest, al_sym("clob"))) {
      return al_sym("clob");
    } else if (al_eq(t1, al_sym("stale")) || al_eq(rest, al_sym("stale"))) {
      return al_sym("stale");
    } else {
      return nullptr;
    }
  }
}

/// State after a load `ins` at `j` from the thread-context extra-argument area `[x28 + 512 .. 8704)`: reads tracked TC
/// words or the post-call TC default at key 1000000 (`stale` / `clob` after a call, `unk` before).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_tc_load(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, int64_t lo, int64_t hi) {
  const auto op = al_head(ins);
  const auto fm = al_at_c<64>(st);
  const auto def = al_map_get_or(fm, int64_t{1000000}, al_sym("unk"));
  const auto k = xav_a64_csp_tc_key(lo);
  if (al_truthy(al_member(op, sexp(al_sym("ldr-x"), al_sym("ldur-x"), al_sym("ldar-x"), al_sym("ldaxr-x")))) &&
    (k >= int64_t{0})) {
    return xav_a64_csp_gset(st, xav_i1(ins), al_map_get_or(fm, k, def));
  } else if (al_truthy(al_member(op, sexp(al_sym("ldr-d"), al_sym("ldur-d")))) && (k >= int64_t{0})) {
    return al_put(st, al_fx_add(int64_t{32}, xav_i1(ins)), al_map_get_or(fm, k, def));
  } else if (al_eq(op, al_sym("ldp-off")) && (k >= int64_t{0})) {
    return xav_a64_csp_gset(
      xav_a64_csp_gset(st, xav_i1(ins), al_map_get_or(fm, k, def)),
      xav_i2(ins),
      al_map_get_or(fm, al_fx_add(k, int64_t{8}), def)
    );
  } else if (al_eq(op, al_sym("ldp-d-off")) && (k >= int64_t{0})) {
    return al_put(al_put(st, al_fx_add(int64_t{32}, xav_i1(ins)), al_map_get_or(fm, k, def)), al_fx_add(int64_t{32}, xav_i2(ins)), al_map_get_or(fm, al_fx_add(k, int64_t{8}), def));
  } else {
    const auto wm = xav_a64_gpr_write_mask(ins);
    const auto fm_d = xav_a64_fp_dest_mask(ins);
    const auto ov = xav_a64_csp_tc_ov_tok(fm, lo, hi, def);
    if (al_truthy(al_member(ov, sexp(al_sym("clob"), al_sym("stale"))))) {
      return xav_a64_csp_fresh_loop(
        xav_a64_csp_fresh_loop(st, wm, int64_t{0}, int64_t{31}, int64_t{0}, ov),
        fm_d,
        int64_t{0},
        int64_t{32},
        int64_t{32},
        ov
      );
    } else {
      return xav_a64_csp_write_fresh(st, wm, fm_d, j, int64_t{0}, nullptr);
    }
  }
}

/// True for a thread-context address token `(tc . OFF)` or `tcu`.
// local
[[nodiscard]] bool xav_a64_csp_tc_tok_p(auto x) {
  return (al_eq(x, al_sym("tcu")) || (al_is_pair(x) && al_eq(al_head(x), al_sym("tc"))));
}

/// True when a GPR of mask `m` (from `r`) holds a thread-context address token.
// local
[[nodiscard]] bool xav_a64_csp_mask_tc_p(std::vector<AlVal> st, int64_t m, int64_t r) {
  if (r >= int64_t{31}) {
    return false;
  } else if ((!((m & xav_bit(r)) == int64_t{0})) && xav_a64_csp_tc_tok_p(al_at(st, r))) {
    return true;
  } else {
    return xav_a64_csp_mask_tc_p(st, m, al_fx_add(r, int64_t{1}));
  }
}

/// True when register `r` (`sp-p`: 31 is sp, else xzr) or its token in `st` is a frame, stack, or TC address.
// local
[[nodiscard]] bool xav_a64_csp_addr_reg_p(std::vector<AlVal> st, AlVal r, bool sp_p) {
  return (al_truthy(fixnump(r)) &&
    ((r == int64_t{29}) ||
      (r == int64_t{28}) ||
      (sp_p && (r == int64_t{31})) ||
      al_truthy([&]() -> AlVal {
        const auto t1 = xav_a64_csp_gtok(st, r, sp_p);
        return al_or(xav_a64_csp_frame_tok_p(t1), [&]() -> AlVal { return xav_a64_csp_tc_tok_p(t1); });
      }())));
}

/// Diagnostic when a register-offset (`ldr-r*`/`str-r*`) or atomic store (`stlr-*`/`stlxr-*`/LSE) instruction uses a
/// frame, stack, or thread-context address register, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dyn_addr_err(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j) {
  const auto di = xav_a64_dyn_index(ins);
  const auto dsb = xav_a64_dyn_store_base(ins);
  if ((di >= int64_t{0}) &&
    (xav_a64_csp_addr_reg_p(st, xav_i2(ins), true) || xav_a64_csp_addr_reg_p(st, di, false))) {
    return al_cat("@", al_str(j), ": register-offset memory access through frame/stack/TC");
  } else if ((dsb >= int64_t{0}) && (di < int64_t{0}) && xav_a64_csp_addr_reg_p(st, dsb, true)) {
    return al_cat("@", al_str(j), ": atomic store through frame/stack/TC");
  } else {
    return std::nullopt;
  }
}

/// Drop tracked TC extra-argument keys in `[512, 8704)` whose 8-byte word overlaps `[lo, hi)`.
// local
[[nodiscard]] AlMap xav_a64_csp_tc_drop_ov(AlMap fm, int64_t lo, int64_t hi) {
  if (lo >= hi) {
    return fm;
  } else {
    const auto k = xav_a64_csp_tc_key((lo & int64_t{-8}));
    return xav_a64_csp_tc_drop_ov(
      al_if(((k >= int64_t{0}) && al_has(fm, k)), [&]() { return al_del(fm, k); }, [&]() { return fm; }),
      al_fx_add((lo & int64_t{-8}), int64_t{8}),
      hi
    );
  }
}

/// State after a store `ins` to the thread-context extra-argument area `[x28 + lo .. hi)` overlapping `[512, 8704)`:
/// tracks 8-byte X/D words (single and pair) and drops overlapped TC keys on partial or other stores.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_tc_store(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t lo, int64_t hi) {
  const auto op = al_head(ins);
  const auto fm = al_at_c<64>(st);
  const auto k = xav_a64_csp_tc_key(lo);
  const auto k2 = xav_a64_csp_tc_key(al_fx_add(lo, int64_t{8}));
  return al_put(st, int64_t{64}, [&]() -> AlVal {
    if (al_truthy(al_member(op, sexp(al_sym("str-x"), al_sym("stur-x")))) && (k >= int64_t{0})) {
      return al_put(fm, k, xav_a64_csp_gtok(st, xav_i1(ins), nullptr));
    } else if (al_truthy(al_member(op, sexp(al_sym("str-d"), al_sym("stur-d")))) && (k >= int64_t{0})) {
      return al_put(fm, k, al_at(st, al_fx_add(int64_t{32}, xav_i1(ins))));
    } else if (al_eq(op, al_sym("stp-off")) && (k >= int64_t{0})) {
      const auto m1 = al_put(fm, k, xav_a64_csp_gtok(st, xav_i1(ins), nullptr));
      if (k2 >= int64_t{0}) {
        return al_put(m1, k2, xav_a64_csp_gtok(st, xav_i2(ins), nullptr));
      } else {
        return m1;
      }
    } else if (al_eq(op, al_sym("stp-d-off")) && (k >= int64_t{0})) {
      const auto m1 = al_put(fm, k, al_at(st, al_fx_add(int64_t{32}, xav_i1(ins))));
      if (k2 >= int64_t{0}) {
        return al_put(m1, k2, al_at(st, al_fx_add(int64_t{32}, xav_i2(ins))));
      } else {
        return m1;
      }
    } else {
      return xav_a64_csp_tc_drop_ov(fm, lo, hi);
    }
  }());
}

/// State after a load `ins` at `j` through an unknown-offset TC base `tcu`: propagates `clob`/`stale` if the post-call
/// TC default or any tracked TC word (`>= 1000000`) holds it, else fresh.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_tcu_load(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j) {
  const auto wm = xav_a64_gpr_write_mask(ins);
  const auto fm_d = xav_a64_fp_dest_mask(ins);
  const auto ov = al_map_fold([=](auto acc, int64_t k, auto t1) -> AlVal {
    if (al_eq(acc, al_sym("clob")) || (k < int64_t{1000000})) {
      return acc;
    } else if (al_eq(t1, al_sym("clob"))) {
      return al_sym("clob");
    } else if (al_eq(t1, al_sym("stale"))) {
      return al_sym("stale");
    } else {
      return acc;
    }
  }, nullptr, al_at_c<64>(st));
  if (al_truthy(al_member(ov, sexp(al_sym("clob"), al_sym("stale"))))) {
    return xav_a64_csp_fresh_loop(
      xav_a64_csp_fresh_loop(st, wm, int64_t{0}, int64_t{31}, int64_t{0}, ov),
      fm_d,
      int64_t{0},
      int64_t{32},
      int64_t{32},
      ov
    );
  } else {
    return xav_a64_csp_write_fresh(st, wm, fm_d, j, int64_t{0}, nullptr);
  }
}

/// Memory and generic instructions of xav-a64-csp-step-raw: frame stores and loads through a frame address base, the
/// 8-byte words of the thread-context extra-argument area (`[x28 + 512 ..]`, kept in the frame map under
/// xav-a64-csp-tc-key until a call), register-offset and unknown-base frame/TC accesses, any other write fresh.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_mem(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> cx) {
  const auto ss = xav_a64_csp_store_span(ins);
  const auto ls = al_if(al_is_pair(ss), [&]() { return nullptr; }, [&]() { return xav_a64_csp_load_span(ins); });
  const auto bt = [&]() -> AlVal {
    if (al_is_pair(ss)) {
      return xav_a64_csp_gtok(st, al_head(ss), true);
    } else if (al_is_pair(ls)) {
      return xav_a64_csp_gtok(st, al_head(ls), true);
    } else {
      return nullptr;
    }
  }();
  const auto fo = al_if((al_is_pair(bt) && al_eq(al_head(bt), al_sym("f"))), [&]() { return al_tail(bt); }, [&]() { return nullptr; });
  const auto tco = [&]() -> AlVal {
    if (al_is_pair(bt) && al_eq(al_head(bt), al_sym("tc"))) {
      return al_tail(bt);
    } else if ((al_is_pair(ss) && al_equal(al_head(ss), int64_t{28})) ||
      (al_is_pair(ls) && al_equal(al_head(ls), int64_t{28}))) {
      return int64_t{0};
    } else {
      return nullptr;
    }
  }();
  const auto di = xav_a64_dyn_index(ins);
  if ((di >= int64_t{0}) &&
    (xav_a64_csp_addr_reg_p(st, xav_i2(ins), true) || xav_a64_csp_addr_reg_p(st, di, false))) {
    return xav_a64_csp_fresh_loop(
      xav_a64_csp_fresh_loop(
        st,
        xav_a64_gpr_write_mask(ins),
        int64_t{0},
        int64_t{31},
        int64_t{0},
        al_sym("stale")
      ),
      xav_a64_fp_dest_mask(ins),
      int64_t{0},
      int64_t{32},
      int64_t{32},
      al_sym("stale")
    );
  } else if (al_is_pair(ss) && al_truthy(fixnump(fo))) {
    return xav_a64_csp_step_store(st, ins, j, fo, cx);
  } else if (al_is_pair(ss) &&
    al_truthy(fixnump(tco)) &&
    (al_fx_add(tco, al_head(al_tail(ss))) < int64_t{8704}) &&
    (al_fx_add(tco, al_tail(al_tail(ss))) > int64_t{512})) {
    return xav_a64_csp_step_tc_store(
      st,
      ins,
      al_fx_add(tco, al_head(al_tail(ss))),
      al_fx_add(tco, al_tail(al_tail(ss)))
    );
  } else if (al_is_pair(ls) &&
    al_truthy(fixnump(tco)) &&
    (al_fx_add(tco, al_head(al_tail(ls))) < int64_t{8704}) &&
    (al_fx_add(tco, al_fx_add(al_head(al_tail(ls)), al_tail(al_tail(ls)))) > int64_t{512})) {
    return xav_a64_csp_step_tc_load(
      st,
      ins,
      j,
      al_fx_add(tco, al_head(al_tail(ls))),
      al_fx_add(tco, al_fx_add(al_head(al_tail(ls)), al_tail(al_tail(ls))))
    );
  } else if (al_is_pair(ss)) {
    if (al_eq(bt, al_sym("fpu")) &&
      (!(al_equal(ins, sexp(al_sym("str-x"), int64_t{16}, int64_t{31}, int64_t{0}))))) {
      return al_put(st, int64_t{64}, AlMap{});
    } else {
      return st;
    }
  } else if (al_is_pair(ls) && al_truthy(fixnump(fo))) {
    return xav_a64_csp_step_load(st, ins, j, fo, cx);
  } else if (al_is_pair(ls) && al_eq(bt, al_sym("fpu"))) {
    return xav_a64_csp_step_fpu_load(st, ins, j, cx);
  } else if (al_is_pair(ls) && al_eq(bt, al_sym("tcu"))) {
    return xav_a64_csp_step_tcu_load(st, ins, j);
  } else if (xav_a64_csp_clo_env_load_p(st, ins)) {
    return xav_a64_csp_gset(st, xav_i1(ins), al_sym("gcok"));
  } else {
    const auto src = xav_a64_gpr_val_read_mask(ins);
    const auto fsrc = xav_a64_fp_src_mask(ins);
    return xav_a64_csp_write_fresh(
      st,
      xav_a64_gpr_write_mask(ins),
      xav_a64_fp_dest_mask(ins),
      j,
      al_if(al_is_pair(ls), [&]() { return int64_t{0}; }, [&]() { return src; }),
      al_and(
        (!xav_a64_csp_non_ptr_op_p(ins)),
        [&]() -> AlVal {
          return (xav_a64_csp_mask_ptr_p(st, src, int64_t{0}, al_at_c<2>(cx), al_at_c<6>(cx)) ||
            xav_a64_csp_fp_mask_ptr_p(st, fsrc, int64_t{0}, al_at_c<2>(cx), al_at_c<6>(cx)));
        }
      )
    );
  }
}

/// State after `stp-pre rt1 rt2 base imm`: canonical frame prologue `(stp-pre 29 30 31 -2)` resets the frame map,
/// keeping TC words; any other `stp-pre` computes `new-base = tadd(base, imm*8)`, records the stored pair into the
/// frame map (for `(f . o)`), drops the frame map on `fpu`, or tracks TC extra-arg words for `(tc . o)` / `x28`, then
/// writes `new-base` back into `base`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_stp_pre(std::vector<AlVal> st, std::vector<AlVal> ins) {
  if (al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))) {
    return al_put(al_put(al_put(st, int64_t{31}, al_sym("unk")), int64_t{64}, xav_a64_csp_tc_words(al_at_c<64>(st))), int64_t{65}, al_sym("undef"));
  } else {
    const auto base = xav_i3(ins);
    const auto off = al_fx_mul(int64_t{8}, xav_i4(ins));
    const auto nb = xav_a64_csp_tadd(xav_a64_csp_gtok(st, base, true), off, al_sym("unk"));
    const auto t1 = xav_a64_csp_gtok(st, xav_i1(ins), nullptr);
    const auto t2 = xav_a64_csp_gtok(st, xav_i2(ins), nullptr);
    const auto tco = [&]() -> AlVal {
      if (al_is_pair(nb) && al_eq(al_head(nb), al_sym("tc"))) {
        return al_tail(nb);
      } else if (al_equal(base, int64_t{28})) {
        return off;
      } else {
        return nullptr;
      }
    }();
    const auto s1 = [&]() -> AlVal {
      if (al_is_pair(nb) && al_eq(al_head(nb), al_sym("f"))) {
        const auto lo = al_tail(nb);
        return al_put(st, int64_t{64}, xav_a64_csp_fm_store(
          al_at_c<64>(st),
          lo,
          al_fx_add(lo, int64_t{16}),
          al_list(al_cons(lo, t1), al_cons(al_fx_add(lo, int64_t{8}), t2))
        ));
      } else if (al_eq(nb, al_sym("fpu"))) {
        return al_put(st, int64_t{64}, AlMap{});
      } else if (al_truthy(fixnump(tco)) &&
        (tco < int64_t{8704}) &&
        (al_fx_add(tco, int64_t{16}) > int64_t{512})) {
        const auto fm = al_at_c<64>(st);
        const auto k1 = xav_a64_csp_tc_key(tco);
        const auto k2 = xav_a64_csp_tc_key(al_fx_add(tco, int64_t{8}));
        const auto m1 = al_if((k1 >= int64_t{0}), [&]() { return al_put(fm, k1, t1); }, [&]() { return fm; });
        return al_put(st, int64_t{64}, al_if((k2 >= int64_t{0}), [&]() { return al_put(m1, k2, t2); }, [&]() { return m1; }));
      } else {
        return st;
      }
    }();
    if (al_equal(base, int64_t{31})) {
      return al_put(s1, int64_t{31}, nb);
    } else if (al_truthy(fixnump(base)) && (base >= int64_t{0}) && (base < int64_t{31})) {
      return xav_a64_csp_gset(s1, base, nb);
    } else {
      return s1;
    }
  }
}

/// State after `ldp-post rt1 rt2 base imm`: canonical epilogue `(ldp-post 29 30 31 2)` resets the frame map, keeping TC
/// words; any other `ldp-post` reads `base` before writeback, loads `rt1`/`rt2` from the tracked frame/TC words (or via
/// `fpu`/`tcu` load semantics so post-safepoint pops propagate `stale`/`clob`), and writes `tadd(base, imm*8)` to `base`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_ldp_post(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> cx) {
  if (al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
    return al_put(al_put(al_put(al_put(al_put(st, int64_t{29}, al_cons(al_sym("f"), int64_t{0})), int64_t{30}, al_cons(al_sym("i"), j)), int64_t{31}, al_sym("unk")), int64_t{64}, xav_a64_csp_tc_words(al_at_c<64>(st))), int64_t{65}, al_sym("unk"));
  } else {
    const auto base = xav_i3(ins);
    const auto off = al_fx_mul(int64_t{8}, xav_i4(ins));
    const auto b = xav_a64_csp_gtok(st, base, true);
    const auto nb = xav_a64_csp_tadd(b, off, al_sym("unk"));
    const auto r1 = xav_i1(ins);
    const auto r2 = xav_i2(ins);
    const auto tco = [&]() -> AlVal {
      if (al_is_pair(b) && al_eq(al_head(b), al_sym("tc"))) {
        return al_tail(b);
      } else if (al_equal(base, int64_t{28})) {
        return int64_t{0};
      } else {
        return nullptr;
      }
    }();
    const auto s1 = [&]() -> AlVal {
      if (al_is_pair(b) && al_eq(al_head(b), al_sym("f"))) {
        const auto w = al_tail(b);
        const auto fm = al_at_c<64>(st);
        const auto def = al_at(st, int64_t{65});
        return xav_a64_csp_gset(
          xav_a64_csp_gset(st, r1, al_map_get_or(fm, w, def)),
          r2,
          al_map_get_or(fm, al_fx_add(w, int64_t{8}), def)
        );
      } else if (al_eq(b, al_sym("fpu"))) {
        return xav_a64_csp_step_fpu_load(st, ins, j, cx);
      } else if (al_truthy(fixnump(tco)) &&
        (tco < int64_t{8704}) &&
        (al_fx_add(tco, int64_t{16}) > int64_t{512})) {
        const auto fm = al_at_c<64>(st);
        const auto def = al_map_get_or(fm, int64_t{1000000}, al_sym("unk"));
        const auto k1 = xav_a64_csp_tc_key(tco);
        const auto k2 = xav_a64_csp_tc_key(al_fx_add(tco, int64_t{8}));
        return xav_a64_csp_gset(
          xav_a64_csp_gset(
            st,
            r1,
            al_if((k1 >= int64_t{0}), [&]() { return al_map_get_or(fm, k1, def); }, [&]() { return al_cons(al_sym("i"), j); })
          ),
          r2,
          al_if((k2 >= int64_t{0}), [&]() { return al_map_get_or(fm, k2, def); }, [&]() { return al_cons(al_sym("i"), j); })
        );
      } else if (al_eq(b, al_sym("tcu"))) {
        return xav_a64_csp_step_tcu_load(st, ins, j);
      } else if (al_equal(base, int64_t{31})) {
        return xav_a64_csp_step_fpu_load(st, ins, j, cx);
      } else {
        return xav_a64_csp_write_fresh(
          st,
          xav_a64_gpr_write_mask(ins),
          int64_t{0},
          j,
          int64_t{0},
          nullptr
        );
      }
    }();
    if (al_equal(base, int64_t{31})) {
      return al_put(s1, int64_t{31}, nb);
    } else if (al_truthy(fixnump(base)) && (base >= int64_t{0}) && (base < int64_t{31})) {
      return xav_a64_csp_gset(s1, base, nb);
    } else {
      return s1;
    }
  }
}

/// Diagnostic for non-canonical `stp-pre` / `ldp-post` through an unknown-offset frame (`fpu`) or TC (`tcu`) base, or
/// a non-canonical `ldp-post` reading an uninitialized frame slot below `x29`, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_pp_err(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, int64_t nn) {
  const auto op = al_head(ins);
  if (al_eq(op, al_sym("stp-pre")) &&
    (!(al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))))) {
    const auto nb = xav_a64_csp_tadd(
      xav_a64_csp_gtok(st, xav_i3(ins), true),
      al_fx_mul(int64_t{8}, xav_i4(ins)),
      al_sym("unk")
    );
    if (al_eq(nb, al_sym("fpu"))) {
      return al_cat("@", al_str(j), ": store through an x29-derived register of unknown offset");
    } else if (al_eq(nb, al_sym("tcu"))) {
      return al_cat("@", al_str(j), ": store through a thread-context register of unknown offset");
    } else {
      return std::nullopt;
    }
  } else if (al_eq(op, al_sym("ldp-post")) &&
    (!(al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))))) {
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), true);
    if (al_eq(b, al_sym("fpu")) &&
      (!(al_equal(ins, sexp(al_sym("ldp-post"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{2}))))) {
      return al_cat("@", al_str(j), ": load through an x29-derived register of unknown offset");
    } else if (al_eq(b, al_sym("tcu"))) {
      return al_cat("@", al_str(j), ": load through a thread-context register of unknown offset");
    } else if (al_is_pair(b) &&
      al_eq(al_head(b), al_sym("f")) &&
      (al_tail(b) < int64_t{0}) &&
      (al_eq(al_map_get_or(al_at_c<64>(st), al_tail(b), al_at(st, int64_t{65})), al_sym("undef")) ||
        ((al_fx_add(al_tail(b), int64_t{8}) < int64_t{0}) &&
          al_eq(al_map_get_or(al_at_c<64>(st), al_fx_add(al_tail(b), int64_t{8}), al_at(st, int64_t{65})), al_sym("undef"))))) {
      return al_cat("@", al_str(j), ": load of ", (al_truthy(xav_a64_csp_in_fp_p(al_tail(b), nn)) ? "a GC" : "a raw"), " frame slot [x29 - ", al_str(al_fx_sub(int64_t{0}, al_tail(b))), "] that no store on some path to it writes");
    } else {
      return std::nullopt;
    }
  } else {
    return std::nullopt;
  }
}

