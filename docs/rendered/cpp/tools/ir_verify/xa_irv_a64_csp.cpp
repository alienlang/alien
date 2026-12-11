// [Alien pure view (cpp) | 265 fns, 0 structs | 0 effectful]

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
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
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

[[nodiscard]] bool xav_a64_csp_dup_anchor_p(AlVal a);
[[nodiscard]] bool xav_a64_csp_plan_shape_p(AlVal ents);
[[nodiscard]] AlVal xav_a64_csp_fb(AlVal r, AlVal xb);
[[nodiscard]] bool xav_a64_csp_any_fb_p(int64_t m, AlVal xb);
[[nodiscard]] AlVal xav_a64_csp_xb_drop_mask(AlVal xb, int64_t wm);
[[nodiscard]] bool xav_a64_csp_pro_word_ok_p(std::vector<AlVal> v, int64_t p, int64_t i, int64_t nn, AlVal r, int64_t w);
[[nodiscard]] AlMap xav_a64_csp_labels(AlVal fents, AlMap m);
[[nodiscard]] bool xav_a64_csp_legacy_p(std::vector<AlVal> rt_tbls);
[[nodiscard]] AlVal xav_a64_csp_air_fn(auto form);
[[nodiscard]] AlMap xav_a64_csp_fix_names(auto x, AlMap m);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_air_fn_mk(std::string name, std::vector<AlVal> blks, std::vector<AlVal> bforms, AlMap b2i, std::vector<AlVal> fparams, AlVal fattrs, AlMap fixm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_blk_models(std::vector<AlVal> blks, std::vector<AlVal> bfs, std::vector<AlVal> acc);
[[nodiscard]] AlMap xav_a64_csp_blk_types(std::vector<AlVal> b, AlMap m);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_succs(std::vector<AlVal> bl, AlMap b2i);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_rev_fold(AlVal f, std::vector<AlVal> acc, std::vector<AlVal> xs);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_map_list(AlMap m, int64_t i, auto dflt, std::vector<AlVal> acc);
[[nodiscard]] AlMap xav_a64_csp_live_iter(std::vector<AlVal> af, AlMap li, int64_t it);
[[nodiscard]] bool xav_a64_csp_live_same_p(AlMap a, AlMap b, int64_t i);
[[nodiscard]] AlMap xav_a64_csp_live_sweep(std::vector<AlVal> af, AlMap li, int64_t i);
[[nodiscard]] AlMap xav_a64_csp_live_entry(std::vector<AlVal> af, auto li, int64_t bid);
[[nodiscard]] AlMap xav_a64_csp_live_term(std::vector<AlVal> af, auto li, int64_t bid);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_term_uses(std::vector<AlVal> af, auto li, std::vector<AlVal> term);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_uses(auto as, std::vector<AlVal> ps, AlMap lv, bool all_p, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_msub(std::vector<AlVal> xs, std::vector<AlVal> ys);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_del1(std::vector<AlVal> xs, auto y);
[[nodiscard]] AlMap xav_a64_csp_li_at(auto li, int64_t i);
[[nodiscard]] AlMap xav_a64_csp_live_out(std::vector<AlVal> af, auto li, int64_t bid);
[[nodiscard]] AlMap xav_a64_csp_live_back(std::vector<AlVal> iv, int64_t k, int64_t stop, AlMap live);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_live_across_ins(std::vector<AlVal> af, std::vector<AlVal> li, int64_t bid, int64_t idx);
[[nodiscard]] bool xav_a64_csp_pure_nogc_p(AlVal cls);
[[nodiscard]] int64_t xav_a64_csp_eff_mask(AlVal xs, int64_t acc);
[[nodiscard]] bool xav_a64_csp_fxk_p(auto x, AlMap gcs);
[[nodiscard]] bool xav_a64_csp_gc_safe_p(auto x, AlMap gcs);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tnames(auto x);
[[nodiscard]] AlVal xav_a64_csp_tmk(auto kind, std::vector<AlVal> ns);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_sins(std::vector<AlVal> xs, auto nm);
[[nodiscard]] bool xav_a64_csp_str_lt(std::string a, std::string b, int64_t i);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tinter(std::vector<AlVal> a, std::vector<AlVal> b);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_fill(int64_t r, std::vector<AlVal> tail, std::function<AlVal(int64_t)> f);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_regs(int64_t r, std::function<AlVal(int64_t)> f, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_reg_join(std::vector<AlVal> a, std::vector<AlVal> b, int64_t r, std::vector<AlVal> acc, AlMap gcs);
[[nodiscard]] bool xav_a64_csp_reg_eq_p(std::vector<AlVal> a, std::vector<AlVal> b, int64_t r);
[[nodiscard]] AlVal xav_a64_csp_ren_tok(auto x, AlMap gm, AlMap tm, AlMap tos, AlMap gcs);
[[nodiscard]] AlVal xav_a64_csp_tok_add(auto x, auto nm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_map_regs(std::vector<AlVal> st, int64_t r, std::function<AlVal(AlVal)> f);
[[nodiscard]] bool xav_a64_csp_mask_frame_p(std::vector<AlVal> st, int64_t m, int64_t r);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fresh_loop(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base, auto x);
[[nodiscard]] AlMap xav_a64_csp_fm_del(AlMap m, int64_t k, int64_t hi);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fresh_words(int64_t lo, int64_t hi, auto fr);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_clob_range(std::vector<AlVal> st, int64_t r, int64_t e, int64_t keep, int64_t j);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_stale(std::vector<AlVal> st, AlMap vt, int64_t nn, AlMap raw);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_stale_regs(std::vector<AlVal> st, AlMap vt, int64_t r, int64_t e, AlMap raw);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_kill(std::vector<AlVal> st, auto nm, AlMap gcs);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_kill_if(std::vector<AlVal> st, auto nm, auto kill_p, AlMap gcs);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_subst_tok(std::vector<AlVal> st, auto from, auto to);
[[nodiscard]] AlVal xav_a64_csp_copy_src(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t sl);
[[nodiscard]] AlMap xav_a64_csp_op_atoms(std::vector<AlVal> v, int64_t i, int64_t n, AlMap m);
[[nodiscard]] AlMap xav_a64_csp_atoms(auto x, AlMap m);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ends(std::vector<AlVal> sv, int64_t i, int64_t nb, int64_t n, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_blk_ranges(std::vector<AlVal> sv, std::vector<AlVal> ev, int64_t b, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_succ_list(std::vector<AlVal> v, std::vector<AlVal> sv, std::vector<AlVal> ev, std::vector<AlVal> bo, AlMap lm, AlVal jl, int64_t b, int64_t nb, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_br_table(std::vector<AlVal> v, int64_t j, int64_t s, AlVal jl);
[[nodiscard]] AlMap xav_a64_csp_preds(std::vector<AlVal> su, int64_t b, int64_t nb, AlMap pm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_jt_lbls(AlVal x, std::vector<AlVal> acc);
[[nodiscard]] AlVal xav_a64_csp_edge_path(std::vector<AlVal> ax, int64_t x, int64_t bid, int64_t fuel);
[[nodiscard]] bool xav_a64_csp_codeless_p(std::vector<AlVal> ax, int64_t bid, int64_t i);
[[nodiscard]] bool xav_a64_csp_lbls_only_p(std::vector<AlVal> v, int64_t s, int64_t e);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edges_ren(std::vector<AlVal> ax, std::vector<AlVal> es, int64_t bid);
[[nodiscard]] int64_t xav_a64_csp_edges_to(std::vector<AlVal> es, int64_t bid, int64_t k);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_chain(std::vector<AlVal> ax, AlMap par, int64_t u, std::vector<AlVal> tail);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_arg_ren(AlVal as, std::vector<AlVal> ps, std::vector<AlVal> acc, std::vector<AlVal> ax, bool uniq);
[[nodiscard]] int64_t xav_a64_csp_tc_key(int64_t off);
[[nodiscard]] AlVal xav_a64_csp_edge_owner(std::vector<AlVal> cfg, std::vector<AlVal> ov, int64_t p, int64_t k);
[[nodiscard]] AlVal xav_a64_csp_last_owner(std::vector<AlVal> ov, int64_t j, int64_t s);
[[nodiscard]] AlMap xav_a64_csp_set_of(std::vector<AlVal> xs);
[[nodiscard]] AlVal xav_a64_csp_fix_run(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, AlMap pend, int64_t c, AlMap ins, AlMap outs, int64_t fuel, int64_t nb, int64_t u0);
[[nodiscard]] int64_t xav_a64_csp_first_null(AlMap ins, int64_t i, int64_t nb, std::vector<AlVal> v, std::vector<AlVal> cfg);
[[nodiscard]] AlVal xav_a64_csp_reg(std::string s);
[[nodiscard]] bool xav_a64_csp_digits_p(std::string s, int64_t i);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_xstore_words(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t lo);
[[nodiscard]] std::optional<std::string> xav_a64_csp_gc_word_bad(auto x, auto vt, AlMap vr);
[[nodiscard]] bool xav_a64_csp_sp_push_p(std::vector<AlVal> ins);
[[nodiscard]] int64_t xav_a64_csp_first_stale(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base);
[[nodiscard]] int64_t xav_a64_csp_first_clob(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base);
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_run(std::vector<AlVal> v, int64_t j, int64_t e, std::vector<AlVal> st, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> k, int64_t s);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range(int64_t s, int64_t e, std::vector<AlVal> acc);
[[nodiscard]] bool xav_a64_csp_addr_chain_p(std::vector<AlVal> v, int64_t j, int64_t ri, int64_t r);
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a);
[[nodiscard]] std::optional<std::string> xav_a64_csp_main_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, std::vector<AlVal> sp, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, std::string loc, AlMap hm, AlMap cm);
[[nodiscard]] std::string xav_a64_csp_abi_res(std::vector<AlVal> ds, int64_t pos, int64_t i, int64_t g, int64_t f);
[[nodiscard]] bool xav_a64_csp_copy_op_p(std::string op);
[[nodiscard]] std::optional<std::string> xav_a64_csp_alias_err(std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, std::string src);
[[nodiscard]] bool xav_a64_csp_fused_into_p(AlMap hm, std::vector<AlVal> v, int64_t bid, int64_t idx, int64_t i2);
[[nodiscard]] bool xav_a64_csp_nocode_p(std::vector<AlVal> v, int64_t s, int64_t e);
[[nodiscard]] bool xav_a64_csp_nocode_between_p(AlMap hm, std::vector<AlVal> v, int64_t bid, int64_t i, int64_t k);
[[nodiscard]] bool xav_a64_csp_empty_between_p(AlMap hm, int64_t bid, int64_t i, int64_t k);
[[nodiscard]] AlVal xav_a64_csp_param_locs(std::vector<AlVal> af, std::vector<AlVal> ps);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_defs_fold(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, std::vector<AlVal> sp, std::vector<AlVal> ds, AlMap dsites, AlMap hm, AlMap cm);
[[nodiscard]] int64_t xav_a64_csp_first_cut(std::vector<AlVal> v, int64_t i, int64_t e);
[[nodiscard]] int64_t xav_a64_csp_blk_last_end(AlMap hm, int64_t bid, int64_t i, int64_t best);
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_body(std::vector<AlVal> prep, std::vector<AlVal> fent, std::vector<AlVal> sec, auto af, std::vector<AlVal> es, std::vector<AlVal> v);
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_full(std::vector<AlVal> prep, auto af, std::vector<AlVal> v, AlMap cm, AlMap sm, auto b, std::vector<AlVal> ds, int64_t nn, std::vector<AlVal> fent);
[[nodiscard]] std::optional<std::string> xav_a64_csp_tokens(std::vector<AlVal> prep, auto af, std::vector<AlVal> v, AlMap cm, AlMap sm, auto b, AlMap bound, AlMap dm, int64_t nn, std::vector<AlVal> fent, std::vector<AlVal> sp, AlMap al);
[[nodiscard]] AlMap xav_a64_csp_move_names(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ins, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart);
[[nodiscard]] AlVal xav_a64_csp_state_at(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ins, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, int64_t j);
[[nodiscard]] AlMap xav_a64_csp_gc_names(AlMap eqv, auto af);
[[nodiscard]] AlMap xav_a64_csp_val_roots(AlMap eqv, auto vt);
[[nodiscard]] AlMap xav_a64_csp_eqv(auto af, AlMap al);
[[nodiscard]] AlMap xav_a64_csp_canon_defs(AlMap dm, AlMap eqv);
[[nodiscard]] bool xav_a64_csp_in_own_p(AlMap hm, std::vector<AlVal> ds, int64_t j);
[[nodiscard]] bool xav_a64_csp_live_root_p(AlMap live, AlMap al, std::string nm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_call_fact(auto af, std::vector<AlVal> r);
[[nodiscard]] std::string xav_a64_csp_root(AlMap al, std::string nm, int64_t k);
[[nodiscard]] AlMap xav_a64_csp_dup_starts(std::vector<AlVal> ov, int64_t j, int64_t n, AlMap m);
[[nodiscard]] AlMap xav_a64_csp_bstarts(std::vector<AlVal> af, AlMap hm);

/// Symbol or string name of evidence head `x` ("" for anything else).
// local
[[nodiscard]] std::string xav_a64_csp_head(AlVal x) {
  if (al_is_pair(x)) {
    const auto h = al_head(x);
    if (al_is_sym(h) || al_is_str(h)) {
      return al_str(h);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// Name of an atom (symbol or string), else "".
// local
[[nodiscard]] std::string xav_a64_csp_atom(AlVal x) {
  if (al_is_sym(x) || al_is_str(x)) {
    return al_str(x);
  } else {
    return "";
  }
}

/// The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section).
// local
[[nodiscard]] AlVal xav_a64_csp_find_sec(AlVal secs, AlVal found) {
  if (al_is_null(secs)) {
    if (al_is_null(found)) {
      return "evidence lacks its (csp-v1 ...) section";
    } else {
      return found;
    }
  } else if (!al_is_pair(secs)) {
    return "malformed evidence section list";
  } else if (al_equal(xav_a64_csp_head(al_head(secs)), "csp-v1")) {
    if (al_is_null(found)) {
      return xav_a64_csp_find_sec(al_tail(secs), al_head(secs));
    } else {
      return "duplicate (csp-v1 ...) evidence section";
    }
  } else if (al_truthy([&]() -> AlVal {
    const auto h = xav_a64_csp_head(al_head(secs));
    return (al_equal(h, "tier2-v1") || al_equal(h, "air-fn") || al_equal(h, "rodata"));
  }())) {
    return xav_a64_csp_find_sec(al_tail(secs), found);
  } else {
    return al_cat("unknown evidence section: ", xav_a64_csp_head(al_head(secs)));
  }
}

/// Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
/// K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
/// between a prefix and the body), else "".
// local
[[nodiscard]] std::string xav_a64_csp_path(AlVal p) {
  const auto s = al_if(al_is_pair(p), [&]() { return xav_a64_csp_head(p); }, [&]() { return xav_a64_csp_atom(p); });
  if (al_is_pair(p) &&
    al_equal(s, "rt-cold") &&
    (xav_list_len(p) == int64_t{2}) &&
    al_truthy(fixnump(al_nth(int64_t{1}, p)))) {
    return "rt-cold";
  } else if (al_is_pair(p) &&
    al_equal(s, "dup") &&
    (xav_list_len(p) == int64_t{2}) &&
    al_truthy(fixnump(al_nth(int64_t{1}, p))) &&
    (al_nth(int64_t{1}, p) >= int64_t{1})) {
    return "dup";
  } else if (al_is_pair(p) && al_equal(s, "pro") && al_is_null(al_tail(p))) {
    return "pro";
  } else if (al_is_pair(p)) {
    return "";
  } else if (al_equal(s, "main") || al_equal(s, "fast") || al_equal(s, "slow")) {
    return s;
  } else {
    return "";
  }
}

/// True for a fixnum list of length `k`.
// local
[[nodiscard]] bool xav_a64_csp_fx_list_p(AlVal xs, int64_t k) {
  if (k == int64_t{0}) {
    return al_is_null(xs);
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (!al_truthy(fixnump(al_head(xs)))) {
    return false;
  } else {
    return xav_a64_csp_fx_list_p(al_tail(xs), al_fx_sub(k, int64_t{1}));
  }
}

/// Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_imap_shape_err(AlVal es) {
  if (al_is_null(es)) {
    return std::nullopt;
  } else if (!al_is_pair(es)) {
    return "malformed (imap ...) section";
  } else if (al_truthy([&]() -> AlVal {
    const auto e = al_head(es);
    return (!(al_is_pair(e) &&
      (xav_list_len(e) == int64_t{5}) &&
      al_truthy(fixnump(al_nth(int64_t{0}, e))) &&
      al_truthy(fixnump(al_nth(int64_t{1}, e))) &&
      (!(al_equal(xav_a64_csp_path(al_nth(int64_t{2}, e)), ""))) &&
      al_truthy(fixnump(al_nth(int64_t{3}, e))) &&
      al_truthy(fixnump(al_nth(int64_t{4}, e)))));
  }())) {
    return al_cat("malformed imap range: ", al_str(al_head(es)));
  } else {
    return xav_a64_csp_imap_shape_err(al_tail(es));
  }
}

/// True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors.
// local
[[nodiscard]] bool xav_a64_csp_anchors_p(AlVal as) {
  return (al_is_pair(as) &&
    al_truthy(xav_list_fold(
      [=](bool ok, auto a) -> bool {
        return (ok &&
          al_is_pair(a) &&
          (((xav_list_len(a) == int64_t{3}) &&
              (!(al_equal(xav_a64_csp_path(al_nth(int64_t{0}, a)), "")))) ||
            ((xav_list_len(a) == int64_t{4}) &&
              xav_a64_csp_dup_anchor_p(a) &&
              al_is_str(al_nth(int64_t{3}, a)))) &&
          al_truthy(fixnump(al_nth(int64_t{1}, a))) &&
          al_truthy(fixnump(al_nth(int64_t{2}, a))));
      },
      true,
      as
    )));
}

/// True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
/// register LOC of its own).
// local
[[nodiscard]] bool xav_a64_csp_dup_anchor_p(AlVal a) {
  return (al_is_pair(a) &&
    (xav_list_len(a) == int64_t{4}) &&
    al_equal(xav_a64_csp_atom(al_nth(int64_t{0}, a)), "dup"));
}

/// Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor.
// local
[[nodiscard]] std::string xav_a64_csp_anchor_loc(std::vector<AlVal> a, std::string loc) {
  if (xav_a64_csp_dup_anchor_p(a)) {
    return al_nth(int64_t{3}, a);
  } else {
    return loc;
  }
}

/// Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_def_shape_err(AlVal ds) {
  if (al_is_null(ds)) {
    return std::nullopt;
  } else if (!al_is_pair(ds)) {
    return "malformed (def ...) section";
  } else if (al_truthy([&]() -> AlVal {
    const auto d = al_head(ds);
    return (!(al_is_pair(d) &&
      (xav_list_len(d) == int64_t{3}) &&
      al_is_str(al_nth(int64_t{0}, d)) &&
      xav_a64_csp_anchors_p(al_nth(int64_t{1}, d)) &&
      al_is_str(al_nth(int64_t{2}, d))));
  }())) {
    return al_cat("malformed def record: ", al_str(al_head(ds)));
  } else {
    return xav_a64_csp_def_shape_err(al_tail(ds));
  }
}

/// Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_calls_shape_err(AlVal recs) {
  if (al_is_null(recs)) {
    return std::nullopt;
  } else if (!al_is_pair(recs)) {
    return "malformed (calls ...) section";
  } else if (al_truthy([&]() -> AlVal {
    const auto r = al_head(recs);
    return (!(al_is_pair(r) &&
      (xav_list_len(r) == int64_t{3}) &&
      al_truthy(fixnump(al_nth(int64_t{0}, r))) &&
      al_is_pair(al_nth(int64_t{1}, r)) &&
      al_truthy(fixnump(al_nth(int64_t{2}, r)))));
  }())) {
    return al_cat("malformed call record: ", al_str(al_head(recs)));
  } else {
    return xav_a64_csp_calls_shape_err(al_tail(recs));
  }
}

/// Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
/// converted call with nothing live in caller-saved registers).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_sites_shape_err(AlVal sites) {
  if (al_is_null(sites)) {
    return std::nullopt;
  } else if (!al_is_pair(sites)) {
    return "malformed site list";
  } else if (al_truthy([&]() -> AlVal {
    const auto s = al_head(sites);
    return (!(al_equal(xav_a64_csp_head(s), "site") &&
      (xav_list_len(s) == int64_t{3}) &&
      al_truthy(fixnump(al_nth(int64_t{1}, s))) &&
      al_equal(xav_a64_csp_head(al_nth(int64_t{2}, s)), "plan") &&
      xav_a64_csp_plan_shape_p(al_tail(al_nth(int64_t{2}, s)))));
  }())) {
    return al_cat("malformed site record: ", al_str(al_head(sites)));
  } else {
    return xav_a64_csp_sites_shape_err(al_tail(sites));
  }
}

/// True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`.
// local
[[nodiscard]] bool xav_a64_csp_plan_shape_p(AlVal ents) {
  if (al_is_null(ents)) {
    return true;
  } else if (!al_is_pair(ents)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto e = al_head(ents);
    return al_and(
      al_is_pair(e),
      [&]() -> AlVal {
        return al_and(
          (xav_list_len(e) == int64_t{3}),
          [&]() -> AlVal {
            return al_and(
              al_is_str(al_nth(int64_t{0}, e)),
              [&]() -> AlVal {
                return al_and(
                  fixnump(al_nth(int64_t{2}, e)),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto c = xav_a64_csp_atom(al_nth(int64_t{1}, e));
                      return (al_equal(c, "val") || al_equal(c, "raw") || al_equal(c, "fp"));
                    }();
                  }
                );
              }
            );
          }
        );
      }
    );
  }())) {
    return xav_a64_csp_plan_shape_p(al_tail(ents));
  } else {
    return false;
  }
}

/// `xs` without its first `k` elements.
// local
[[nodiscard]] AlVal xav_a64_csp_drop(AlVal xs, int64_t k) {
  if ((k <= int64_t{0}) || (!al_is_pair(xs))) {
    return xs;
  } else {
    return xav_a64_csp_drop(al_tail(xs), al_fx_sub(k, int64_t{1}));
  }
}

/// True for an instruction that ends a straight-line run: a label, branch, call, return or trap.
// local
[[nodiscard]] bool xav_a64_csp_cut_p(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("brk"))) {
    return true;
  } else {
    return false;
  }
}

/// True for a branch or return that ends a machine basic block (calls do not).
// local
[[nodiscard]] bool xav_a64_csp_br_p(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
    return true;
  } else {
    return false;
  }
}

/// True for an unconditional transfer (no fallthrough successor).
// local
[[nodiscard]] bool xav_a64_csp_uncond_p(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
    return true;
  } else {
    return false;
  }
}

/// Branch target label of `ins` (the last label-like operand of a branch), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_br_tgt(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
    return xav_i1(ins);
  } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far"))) {
    return xav_i2(ins);
  } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
    return xav_i3(ins);
  } else {
    return nullptr;
  }
}

/// Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
/// fuel, capability and out-of-memory traps.
[[nodiscard]] bool xav_a64_csp_noreturn_p(AlVal lbl) {
  return (al_is_str(lbl) &&
    (al_truthy(xav_str_starts_with_p(lbl, "rt_err_")) ||
      al_equal(lbl, "rt_prim_oob") ||
      al_equal(lbl, "rt_prim_oob_val") ||
      al_equal(lbl, "rt_div_zero") ||
      al_equal(lbl, "rt_sb_stack_err") ||
      al_equal(lbl, "rt_sandbox_fuel_err") ||
      al_equal(lbl, "rt_sb_cap_err") ||
      al_equal(lbl, "rt_gc_oom") ||
      al_equal(lbl, "rt_fatal_str")));
}

/// GPR read mask of `ins`: value sources plus the base (and index) register of every memory access.
// local
[[nodiscard]] int64_t xav_a64_csp_gpr_reads(std::vector<AlVal> ins) {
  const auto base = [&]() -> AlVal {
    const auto xar_case_k = al_head(ins);
    if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("ldar-x")) || al_equal(xar_case_k, al_sym("ldar-w")) || al_equal(xar_case_k, al_sym("ldaxr-x")) || al_equal(xar_case_k, al_sym("ldaxr-w"))) {
      return xav_i2(ins);
    } else if (al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("stp-pre"))) {
      return xav_i3(ins);
    } else {
      return int64_t{-1};
    }
  }();
  const auto dyn = xav_a64_dyn_index(ins);
  return ((xav_a64_gpr_val_read_mask(ins) | al_if((al_truthy(fixnump(base)) && (base >= int64_t{0}) && (base < int64_t{31})), [&]() { return xav_bit(base); }, [&]() { return int64_t{0}; })) | [&]() -> AlVal {
    if (al_truthy(fixnump(dyn)) &&
      (dyn >= int64_t{0}) &&
      (dyn < int64_t{31}) &&
      (!(al_equal(dyn, base)))) {
      return xav_bit(dyn);
    } else {
      return int64_t{0};
    }
  }());
}

/// FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores.
// local
[[nodiscard]] int64_t xav_a64_csp_fp_reads(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("str-rd"))) {
    return xav_a64_vbit(xav_i1(ins));
  } else if (al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off"))) {
    return (xav_a64_vbit(xav_i1(ins)) | xav_a64_vbit(xav_i2(ins)));
  } else {
    return xav_a64_fp_src_mask(ins);
  }
}

/// `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_store_span(std::vector<AlVal> ins) {
  const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
  if (al_truthy(is_st) && (!(al_eq(al_head(ins), al_sym("stp-pre"))))) {
    return al_cons(base, al_cons(lo, hi));
  } else {
    return nullptr;
  }
}

/// `(base . (lo . width))` of an immediate-offset load (single or pair), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_load_span(std::vector<AlVal> ins) {
  const auto op = al_head(ins);
  const auto w = xav_a64_load_width(op);
  const auto pair_p = al_member(op, sexp(al_sym("ldp-off"), al_sym("ldp-d-off"), al_sym("ldp-q-off")));
  if ((w == int64_t{0}) ||
    al_eq(op, al_sym("ldp-post")) ||
    (xav_a64_dyn_index(ins) >= int64_t{0})) {
    return nullptr;
  } else {
    return al_cons(al_if(al_truthy(pair_p), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); }), al_cons(xav_a64_load_off(ins), w));
  }
}

/// True when op stores a full 8-byte X register word (single or pair).
// local
[[nodiscard]] bool xav_a64_csp_xstore_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stp-off"))) {
    return true;
  } else {
    return false;
  }
}

/// Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0).
// local
[[nodiscard]] int64_t xav_a64_csp_const(std::vector<AlVal> v, int64_t i, int64_t k, int64_t r, int64_t acc) {
  if (r == int64_t{31}) {
    return int64_t{0};
  } else if (i >= k) {
    return acc;
  } else {
    const auto ins = al_at(v, i);
    return xav_a64_csp_const(
      v,
      al_fx_add(i, int64_t{1}),
      k,
      r,
      [&]() -> AlVal {
        if (al_eq(al_head(ins), al_sym("movz")) && al_equal(xav_i1(ins), r)) {
          return al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins)));
        } else if (al_eq(al_head(ins), al_sym("movk")) && al_equal(xav_i1(ins), r) && (acc >= int64_t{0})) {
          return (al_fx_sub(acc, (acc & al_shl(int64_t{65535}, al_fx_mul(int64_t{16}, xav_i3(ins))))) | al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins))));
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(r)) == int64_t{0})) {
          return int64_t{-1};
        } else {
          return acc;
        }
      }()
    );
  }
}

/// First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_push(std::vector<AlVal> v, int64_t i, int64_t n) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_equal(al_at(v, i), sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))) {
    return i;
  } else {
    return xav_a64_csp_push(v, al_fx_add(i, int64_t{1}), n);
  }
}

/// Association lookup of `k` in alist `xs`, or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_alist(AlVal k, AlVal xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(xs)), k)) {
    return al_head(xs);
  } else {
    return xav_a64_csp_alist(k, al_tail(xs));
  }
}

/// `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it.
// local
[[nodiscard]] AlVal xav_a64_csp_xb_drop(int64_t r, AlVal xb, int64_t wm) {
  if ((wm & xav_bit(r)) == int64_t{0}) {
    return xb;
  } else {
    return xav_list_fold(
      [=](AlVal acc, auto e) -> AlVal {
        if (al_equal(al_head(e), r)) {
          return acc;
        } else {
          return al_append(acc, al_list(e));
        }
      },
      nullptr,
      xb
    );
  }
}

/// Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
/// offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
/// a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
/// the destination unknown; other writes drop the register.
// local
[[nodiscard]] AlVal xav_a64_csp_xb_step(std::vector<AlVal> ins, AlVal xb, AlVal kb) {
  const auto op = al_head(ins);
  const auto wm = xav_a64_gpr_write_mask(ins);
  const auto d = xav_i1(ins);
  const auto src = xav_a64_gpr_val_read_mask(ins);
  const auto b2 = xav_a64_csp_fb(xav_i2(ins), xb);
  const auto b3 = xav_a64_csp_fb(xav_i3(ins), xb);
  const auto sub_p = al_member(op, sexp(al_sym("sub-i"), al_sym("sub-i12"), al_sym("sub-r")));
  const auto off = [&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("mov-rr"))) {
      return b2;
    } else if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12"))) {
      if (al_truthy(fixnump(b2))) {
        const auto k = al_if(al_truthy(al_member(op, sexp(al_sym("add-i12"), al_sym("sub-i12")))), [&]() { return al_fx_mul(xav_i3(ins), int64_t{4096}); }, [&]() { return xav_i3(ins); });
        if (al_truthy(sub_p)) {
          return al_fx_sub(b2, k);
        } else {
          return al_fx_add(b2, k);
        }
      } else {
        return b2;
      }
    } else if (al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r"))) {
      const auto c3 = xav_a64_csp_alist(xav_i3(ins), kb);
      if (al_truthy(fixnump(b2)) && al_is_pair(c3)) {
        if (al_truthy(sub_p)) {
          return al_fx_sub(b2, al_tail(c3));
        } else {
          return al_fx_add(b2, al_tail(c3));
        }
      } else if ((!al_is_null(b2)) || (!al_is_null(b3))) {
        return al_sym("unk");
      } else {
        return nullptr;
      }
    } else {
      if (xav_a64_csp_any_fb_p(src, xb)) {
        return al_sym("unk");
      } else {
        return nullptr;
      }
    }
  }();
  if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
    return xav_a64_csp_xb_drop_mask(xb, wm);
  } else if ((wm == int64_t{0}) || (!al_truthy(fixnump(d))) || (d >= int64_t{31})) {
    return xb;
  } else if (al_is_null(off)) {
    return xav_a64_csp_xb_drop(d, xb, int64_t{-1});
  } else {
    return al_cons(al_cons(d, al_if(al_eq(off, al_sym("unk")), [&]() { return nullptr; }, [&]() { return off; })), xav_a64_csp_xb_drop(d, xb, int64_t{-1}));
  }
}

/// x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
/// register of unknown offset, else nil.
// local
[[nodiscard]] AlVal xav_a64_csp_fb(AlVal r, AlVal xb) {
  if (al_equal(r, int64_t{29})) {
    return int64_t{0};
  } else if (!al_truthy(fixnump(r))) {
    return nullptr;
  } else if (al_is_pair(xav_a64_csp_alist(r, xb))) {
    const auto o = al_tail(xav_a64_csp_alist(r, xb));
    if (al_is_null(o)) {
      return al_sym("unk");
    } else {
      return o;
    }
  } else {
    return nullptr;
  }
}

/// True when a register of read mask `m` is x29 or x29-derived under `xb`.
// local
[[nodiscard]] bool xav_a64_csp_any_fb_p(int64_t m, AlVal xb) {
  return ((!((m & xav_bit(int64_t{29})) == int64_t{0})) ||
    al_truthy(xav_list_fold(
      [=](bool acc, auto e) -> bool {
        return (acc || (!((m & xav_bit(al_head(e))) == int64_t{0})));
      },
      nullptr,
      xb
    )));
}

/// `xb` without the registers of write mask `wm`.
// local
[[nodiscard]] AlVal xav_a64_csp_xb_drop_mask(AlVal xb, int64_t wm) {
  return xav_list_fold(
    [=](AlVal acc, auto e) -> AlVal {
      if ((wm & xav_bit(al_head(e))) == int64_t{0}) {
        return al_append(acc, al_list(e));
      } else {
        return acc;
      }
    },
    nullptr,
    xb
  );
}

/// Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
// local
[[nodiscard]] AlVal xav_a64_csp_kb_step(std::vector<AlVal> ins, AlVal kb) {
  const auto op = al_head(ins);
  const auto d = xav_i1(ins);
  const auto wm = xav_a64_gpr_write_mask(ins);
  const auto old = al_if(al_truthy(fixnump(d)), [&]() { return xav_a64_csp_alist(d, kb); }, [&]() { return nullptr; });
  const auto kb1 = xav_a64_csp_xb_drop_mask(kb, wm);
  if (al_eq(op, al_sym("movz"))) {
    return al_cons(al_cons(d, al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins)))), kb1);
  } else if (al_eq(op, al_sym("movk")) && al_is_pair(old)) {
    const auto acc = al_tail(old);
    return al_cons(al_cons(d, (al_fx_sub(acc, (acc & al_shl(int64_t{65535}, al_fx_mul(int64_t{16}, xav_i3(ins))))) | al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins))))), kb1);
  } else {
    return kb1;
  }
}

/// `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
/// x29-derived register of unknown offset, or nil for a non-frame store.
// local
[[nodiscard]] AlVal xav_a64_csp_fspan(std::vector<AlVal> ins, AlVal xb) {
  const auto sp = xav_a64_csp_store_span(ins);
  const auto adj = al_if(al_is_pair(sp), [&]() { return xav_a64_csp_fb(al_head(sp), xb); }, [&]() { return nullptr; });
  if (al_is_null(adj)) {
    return nullptr;
  } else if (al_eq(adj, al_sym("unk"))) {
    return al_sym("unk");
  } else {
    return al_cons(al_fx_add(adj, al_head(al_tail(sp))), al_fx_add(adj, al_tail(al_tail(sp))));
  }
}

/// True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7.
// local
[[nodiscard]] bool xav_a64_csp_vnil_p(std::vector<AlVal> v, int64_t p, int64_t j, AlVal r) {
  if (j <= p) {
    return false;
  } else if (!((xav_a64_fp_dest_mask(al_at(v, j)) & xav_a64_vbit(r)) == int64_t{0})) {
    const auto ins = al_at(v, j);
    return (al_eq(al_head(ins), al_sym("v-dup-gpr")) &&
      (xav_a64_csp_const(v, al_fx_add(p, int64_t{1}), j, xav_i3(ins), int64_t{-1}) == int64_t{7}));
  } else {
    return xav_a64_csp_vnil_p(v, p, al_fx_sub(j, int64_t{1}), r);
  }
}

/// True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
/// `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
/// The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
// local
[[nodiscard]] bool xav_a64_csp_pro_src_ok(std::vector<AlVal> v, int64_t p, int64_t i, AlVal r, AlVal woff) {
  if (!al_truthy(fixnump(r))) {
    return false;
  } else if ((r == int64_t{31}) || ((r >= int64_t{19}) && (r <= int64_t{25}))) {
    return true;
  } else if ((r == int64_t{16}) || (r == int64_t{17})) {
    const auto c = xav_a64_csp_const(v, al_fx_add(p, int64_t{1}), i, r, int64_t{-1});
    if (al_equal(woff, int64_t{-8})) {
      return (c >= int64_t{0});
    } else {
      return (c == int64_t{7});
    }
  } else {
    return false;
  }
}

/// True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
/// registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
/// prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
/// save with its zero count. The first other instruction ends it.
[[nodiscard]] bool xav_a64_csp_pro_p(std::vector<AlVal> v, int64_t p, int64_t i, AlVal xb) {
  const auto ins = al_at(v, i);
  const auto op = al_head(ins);
  const auto fs = xav_a64_csp_fspan(ins, xb);
  const auto w0 = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return nullptr; });
  const auto w1 = al_if(al_is_pair(fs), [&]() { return al_fx_add(al_head(fs), int64_t{8}); }, [&]() { return nullptr; });
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mov-rr"))) {
    return al_equal(ins, sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}));
  } else if (al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("sub-i12"))) {
    return ((al_equal(xav_i1(ins), int64_t{31}) && al_equal(xav_i2(ins), int64_t{31})) ||
      ((al_equal(xav_i1(ins), int64_t{16}) || al_equal(xav_i1(ins), int64_t{17})) &&
        al_equal(xav_i2(ins), int64_t{29})));
  } else if (al_equal(xar_case_k, al_sym("add-i"))) {
    return ((al_equal(xav_i1(ins), int64_t{16}) || al_equal(xav_i1(ins), int64_t{17})) &&
      al_equal(xav_i2(ins), int64_t{29}));
  } else if (al_equal(xar_case_k, al_sym("sub-ext"))) {
    return (al_equal(xav_i1(ins), int64_t{31}) && al_equal(xav_i2(ins), int64_t{31}));
  } else if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movk"))) {
    return (al_equal(xav_i1(ins), int64_t{16}) || al_equal(xav_i1(ins), int64_t{17}));
  } else if (al_equal(xar_case_k, al_sym("v-dup-gpr"))) {
    return (al_equal(xav_i3(ins), int64_t{16}) || al_equal(xav_i3(ins), int64_t{17}));
  } else if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x"))) {
    return (al_is_pair(fs) && xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0));
  } else if (al_equal(xar_case_k, al_sym("stp-off"))) {
    return (al_is_pair(fs) &&
      ((al_equal(xav_i2(ins), int64_t{31}) &&
          al_equal(xav_i3(ins), int64_t{29}) &&
          al_equal(xav_i4(ins), int64_t{-2})) ||
        (xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0) &&
          xav_a64_csp_pro_src_ok(v, p, i, xav_i2(ins), w1))));
  } else if (al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-d"))) {
    return (al_is_pair(fs) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      (xav_i1(ins) >= int64_t{8}) &&
      (xav_i1(ins) <= int64_t{15}));
  } else if (al_equal(xar_case_k, al_sym("stp-d-off"))) {
    return (al_is_pair(fs) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      (xav_i1(ins) >= int64_t{8}) &&
      (xav_i1(ins) <= int64_t{15}) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{8}) &&
      (xav_i2(ins) <= int64_t{15}));
  } else if (al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q"))) {
    return (al_is_pair(fs) && xav_a64_csp_vnil_p(v, p, al_fx_sub(i, int64_t{1}), xav_i1(ins)));
  } else if (al_equal(xar_case_k, al_sym("stp-q-off"))) {
    return (al_is_pair(fs) &&
      xav_a64_csp_vnil_p(v, p, al_fx_sub(i, int64_t{1}), xav_i1(ins)) &&
      xav_a64_csp_vnil_p(v, p, al_fx_sub(i, int64_t{1}), xav_i2(ins)));
  } else {
    return false;
  }
}

/// First index at or after `i` outside the prologue region of the push at `p`, or n.
[[nodiscard]] int64_t xav_a64_csp_pro_end(std::vector<AlVal> v, int64_t p, int64_t i, int64_t n, AlVal xb) {
  if (i >= n) {
    return n;
  } else if (xav_a64_csp_pro_p(v, p, i, xb)) {
    return xav_a64_csp_pro_end(
      v,
      p,
      al_fx_add(i, int64_t{1}),
      n,
      xav_a64_csp_xb_step(al_at(v, i), xb, nullptr)
    );
  } else {
    return i;
  }
}

/// Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_hdr(std::vector<AlVal> v, int64_t i, int64_t e, AlVal xb) {
  if (i >= e) {
    return int64_t{-1};
  } else {
    const auto fs = xav_a64_csp_fspan(al_at(v, i), xb);
    if (al_is_pair(fs) && (al_head(fs) < int64_t{0}) && (al_tail(fs) > int64_t{-8})) {
      return i;
    } else {
      return xav_a64_csp_hdr(
        v,
        al_fx_add(i, int64_t{1}),
        e,
        xav_a64_csp_xb_step(al_at(v, i), xb, nullptr)
      );
    }
  }
}

/// Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`.
// local
[[nodiscard]] int64_t xav_a64_csp_last_fp_store(std::vector<AlVal> v, int64_t i, int64_t e, int64_t nn, int64_t last, AlVal xb) {
  if (i >= e) {
    return last;
  } else {
    const auto fs = xav_a64_csp_fspan(al_at(v, i), xb);
    return xav_a64_csp_last_fp_store(
      v,
      al_fx_add(i, int64_t{1}),
      e,
      nn,
      [&]() -> AlVal {
        if (al_is_pair(fs) &&
          (al_head(fs) < int64_t{0}) &&
          (al_tail(fs) > al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1})))) {
          return i;
        } else {
          return last;
        }
      }(),
      xav_a64_csp_xb_step(al_at(v, i), xb, nullptr)
    );
  }
}

/// Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
/// `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
// local
[[nodiscard]] int64_t xav_a64_csp_hdr_count(std::vector<AlVal> v, int64_t p, int64_t h) {
  const auto ins = al_at(v, h);
  if (al_eq(al_head(ins), al_sym("stp-off")) &&
    al_equal(xav_i3(ins), int64_t{29}) &&
    al_equal(xav_i4(ins), int64_t{-2})) {
    return xav_a64_csp_const(v, al_fx_add(p, int64_t{1}), h, xav_i2(ins), int64_t{-1});
  } else if (al_eq(al_head(ins), al_sym("stur-x")) &&
    al_equal(xav_i2(ins), int64_t{29}) &&
    al_equal(xav_i3(ins), int64_t{-8})) {
    return xav_a64_csp_const(v, al_fx_add(p, int64_t{1}), h, xav_i1(ins), int64_t{-1});
  } else {
    return int64_t{0};
  }
}

/// `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
/// footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
// local
[[nodiscard]] AlVal xav_a64_csp_frame_from(std::vector<AlVal> v, int64_t i, int64_t n) {
  const auto p = xav_a64_csp_push(v, i, n);
  const auto e = al_if((p < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xav_a64_csp_pro_end(v, p, al_fx_add(p, int64_t{1}), n, nullptr); });
  const auto h = al_if((p < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xav_a64_csp_hdr(v, al_fx_add(p, int64_t{1}), e, nullptr); });
  const auto nn = al_if((h < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return xav_a64_csp_hdr_count(v, p, h); });
  if (p < int64_t{0}) {
    return al_cons(int64_t{0}, int64_t{-1});
  } else if (nn > int64_t{0}) {
    return al_cons(nn, xav_a64_csp_last_fp_store(v, al_fx_add(p, int64_t{1}), e, nn, h, nullptr));
  } else {
    return xav_a64_csp_frame_from(v, al_fx_add(p, int64_t{1}), n);
  }
}

/// `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from).
[[nodiscard]] AlVal xav_a64_csp_frame(std::vector<AlVal> v) {
  return xav_a64_csp_frame_from(v, int64_t{0}, al_len(v));
}

/// Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
/// (-1 elsewhere).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pro_map(std::vector<AlVal> v, int64_t i, int64_t n, std::vector<AlVal> acc, int64_t p, int64_t pe) {
  if (i >= n) {
    return al_vec_from_list(al_reverse(acc));
  } else {
    const auto push_p = al_equal(al_at(v, i), sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}));
    const auto p1 = (al_truthy(push_p) ? i : p);
    const auto pe1 = [&]() -> AlVal {
      if (al_truthy(push_p)) {
        return xav_a64_csp_pro_end(v, i, al_fx_add(i, int64_t{1}), n, nullptr);
      } else if (i >= pe) {
        return int64_t{-1};
      } else {
        return pe;
      }
    }();
    return xav_a64_csp_pro_map(
      v,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_if(((!al_truthy(push_p)) && (pe1 >= int64_t{0}) && (i < pe1)), [&]() { return p1; }, [&]() { return int64_t{-1}; }), acc),
      p1,
      pe1
    );
  }
}

/// True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`.
// local
[[nodiscard]] bool xav_a64_csp_root_or_nil_p(std::vector<AlVal> v, int64_t p, int64_t i, AlVal r) {
  return (al_truthy(fixnump(r)) &&
    (((r >= int64_t{19}) && (r <= int64_t{22})) ||
      (xav_a64_csp_const(v, al_fx_add(p, int64_t{1}), i, r, int64_t{-1}) == int64_t{7})));
}

/// Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
/// `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
/// count, or a zero count in an uncounted frame.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_pro_hdr_err(std::vector<AlVal> v, int64_t p, int64_t i, int64_t nn, std::vector<AlVal> ins) {
  const auto stp_p = (al_eq(al_head(ins), al_sym("stp-off")) &&
    al_equal(xav_i3(ins), int64_t{29}) &&
    al_equal(xav_i4(ins), int64_t{-2}));
  const auto stur_p = (al_eq(al_head(ins), al_sym("stur-x")) &&
    al_equal(xav_i2(ins), int64_t{29}) &&
    al_equal(xav_i3(ins), int64_t{-8}));
  if (!(al_truthy(stp_p) || al_truthy(stur_p))) {
    return al_cat("@", al_str(i), ": count header written by a store that is no counted header shape");
  } else if (!(xav_a64_csp_hdr_count(v, p, i) == nn)) {
    return al_cat("@", al_str(i), ": prologue count header does not store the slot count ", al_str(nn));
  } else if (al_truthy(stp_p) &&
    (nn > int64_t{0}) &&
    (!(xav_a64_csp_root_or_nil_p(v, p, i, xav_i1(ins))))) {
    return al_cat("@", al_str(i), ": counted prologue stp slot 0 holds neither nil nor a root register");
  } else {
    return std::nullopt;
  }
}

/// True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`.
// local
[[nodiscard]] bool xav_a64_csp_in_fp_p(int64_t w, int64_t nn) {
  return ((nn > int64_t{0}) &&
    (w < int64_t{-8}) &&
    (w >= al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1}))));
}

/// Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
/// must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
/// store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
/// nil Q vector.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_pro_store_err(std::vector<AlVal> v, int64_t p, int64_t i, int64_t nn, AlVal fs) {
  const auto ins = al_at(v, i);
  const auto op = al_head(ins);
  const auto w0 = al_if(al_is_pair(fs), [&]() { return al_head(fs); }, [&]() { return int64_t{0}; });
  if (!(al_is_pair(fs) &&
    (al_head(fs) < int64_t{0}) &&
    (al_tail(fs) > al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1}))))) {
    return std::nullopt;
  } else if (al_tail(fs) > int64_t{-8}) {
    return xav_a64_csp_pro_hdr_err(v, p, i, nn, ins);
  } else if (!((al_fx_sub(int64_t{0}, w0) & int64_t{7}) == int64_t{0})) {
    return al_cat("@", al_str(i), ": prologue stores a misaligned word into a GC slot");
  } else if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x"))) {
      return xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0);
    } else if (al_equal(xar_case_k, al_sym("stp-off"))) {
      return (xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0) &&
        xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i2(ins), al_fx_add(w0, int64_t{8})));
    } else if (al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q"))) {
      return true;
    } else if (al_equal(xar_case_k, al_sym("stp-q-off"))) {
      return true;
    } else {
      return nullptr;
    }
  }())) {
    return std::nullopt;
  } else {
    return al_cat("@", al_str(i), ": prologue ", al_str(op), " writes a raw, FP or non-root word into the GC slot footprint");
  }
}

/// True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
/// a root register `x19..x22` inside it.
// local
[[nodiscard]] bool xav_a64_csp_pro_word_ok_p(std::vector<AlVal> v, int64_t p, int64_t i, int64_t nn, AlVal r, int64_t w) {
  return ((!(xav_a64_csp_in_fp_p(w, nn))) || xav_a64_csp_root_or_nil_p(v, p, i, r));
}

/// Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
/// builtins and the portable FFI helpers).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_rt_nogc_names() {
  return std::vector<AlVal>{
    "rt_cmp",
    "rt_b_eq",
    "rt_b_lt",
    "rt_b_gt",
    "rt_b_le",
    "rt_b_ge",
    "rt_b_not",
    "rt_cmp_i",
    "rt_b_len",
    "rt_b_nth",
    "rt_b_fxor",
    "rt_b_null",
    "rt_b_vecp",
    "rt_b_mapp",
    "rt_b_pidp",
    "rt_b_f64p",
    "rt_b_fx_lt",
    "rt_b_fx_gt",
    "rt_b_fx_le",
    "rt_b_fx_ge",
    "rt_b_fx_eq",
    "rt_b_fxand",
    "rt_b_fxxor",
    "rt_b_fxshl",
    "rt_b_fxshr",
    "rt_b_pairp",
    "rt_b_equal",
    "rt_el_core",
    "rt_b_fx_add",
    "rt_b_fx_sub",
    "rt_b_fx_mul",
    "rt_b_fx_div",
    "rt_b_fx_mod",
    "rt_b_slicep",
    "rt_b_length",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
    "rt_b_f64_eq",
    "rt_rem_slot",
    "rt_b_num_eq",
    "rt_f64_both",
    "rt_b_symbolp",
    "rt_b_stringp",
    "rt_b_numberp",
    "rt_b_futurep",
    "rt_b_u8_vecp",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_slice_chk",
    "rt_b_map_has",
    "rt_b_map_get",
    "rt_f64_unbox",
    "rt_crc32c_hw",
    "rt_b_fx_sub_v",
    "rt_b_f64_vecp",
    "rt_b_i64_vecp",
    "rt_b_f32_vecp",
    "rt_b_i32_vecp",
    "rt_equal_bool",
    "rt_b_slice_eq",
    "rt_val_to_i64",
    "rt_ryu_ent_mv",
    "rt_ryu_format",
    "rt_err_u8_rng",
    "rt_err_i32_rng",
    "rt_b_functionp",
    "rt_b_slice_len",
    "rt_b_char_code",
    "rt_b_slice_ref",
    "rt_arena_enter",
    "rt_big_cmp_abs",
    "rt_b_u8_vec_len",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_sum",
    "rt_str_range_eq",
    "rt_b_bytes_byte",
    "rt_b_unix_close",
    "rt_b_f64_vec_len",
    "rt_b_i64_vec_len",
    "rt_b_f32_vec_len",
    "rt_b_i32_vec_len",
    "rt_b_string_find",
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_find",
    "rt_b_map_get_raw",
    "rt_b_map_has_raw",
    "rt_arena_exit_mv",
    "rt_b_char_code_at",
    "rt_b_string_eq_at",
    "rt_b_bytes_u32_at",
    "rt_val_to_raw_i64",
    "rt_w1d_in_nursery",
    "rt_b_string_length",
    "rt_b_bytes_skip_ws",
    "rt_arena_unwind_to",
    "rt_b_recv_deadline",
    "rt_b_f64_vec_sum_u",
    "rt_b_f64_vec_dot_u",
    "rt_b_recv_stash_put",
    "rt_b_shm_ring_close",
    "rt_w1d_vec_writable",
    "rt_w1d_hash_seed",
    "rt_map_get_str_range",
    "rt_b_map_get_sym_raw",
    "rt_b_map_has_sym_raw",
    "rt_b_map_get_id_sub",
    "rt_b_map_get_str_sub",
    "rt_b_bytes_find_byte",
    "rt_b_recv_stash_take",
    "rt_b_shm_ring_attach",
    "rt_sha1_blocks_shani",
    "rt_sha256_blocks_shani",
    "rt_arena_unwind_to_depth",
    "rt_b_bytes_find_non_ascii",
    "rt_b_bytes_find_html_special",
    "rt_b_i64_popcnt",
    "rt_b_i64_ctz",
    "rt_b_i64_clz",
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at",
    "rt_b_fxmulhi",
    "rt_b_i64_bit_raw",
    "rt_w1d_strbuf_writable",
    "rt_aead_hw_probe",
    "rt_w1d_val_to_low_u64",
    "rt_b_u64_add_carry",
    "rt_b_u64_sub_borrow",
    "rt_b_u64_eq",
    "rt_b_u64_lt",
    "rt_b_u64_le",
    "rt_b_u64_gt",
    "rt_b_u64_ge",
    "rt_aead_aes128_ecb_hw",
    "rt_aead_aes128_gcm_hw",
    "rt_aead_aes256_gcm_hw",
    "rt_aead_chacha20_avx2",
    "rt_aead_chacha20_avx512",
    "rt_aead_aes256_gcm_siv_hw",
    "rt_argon2_fill_block_avx512",
    "rt_argon2_fill_block_avx2",
    "rt_media_hw_probe",
    "rt_crc32_ieee_hw",
    "rt_adler32_hw",
    "rt_r4_byte_op_hw",
    "rt_r4_swizzle4_hw",
    "rt_r4_deinterleave_hw",
    "rt_r4_interleave_hw",
    "rt_r4_macc_u8_hw",
    "rt_r4_resample_h_hw",
    "rt_r4_resample_v16_hw",
    "rt_b_crc32_ieee_str",
    "rt_b_crc32_ieee_u8_vec",
    "rt_b_adler32_update",
    "rt_b_adler32_combine",
    "rt_ext_bytes_len",
    "rt_ext_bytes_u8_at",
    "rt_ext_bytes_u16_at",
    "rt_ext_bytes_u32_at",
    "rt_ext_bytes_eq",
    "rt_ext_bytes_eq_str_at",
    "rt_ext_bytes_cmp_str_range",
    "rt_ext_bytes_crc32c",
    "rt_ffi_find_json_special",
    "rt_ffi_skip_json_ws",
    "rt_ffi_span_eq",
    "rt_ffi_memeq",
    "rt_ffi_copy_at",
    "rt_ffi_memcpy",
    "rt_ffi_memset",
    "rt_ffi_read_u8",
    "rt_ffi_write_u8",
    "rt_ffi_read_i64_fx",
    "rt_ffi_read_i32",
    "rt_ffi_read_u32",
    "rt_ffi_write_i32",
    "rt_ffi_write_i64",
    "rt_ffi_write_f64",
    "rt_ffi_write_f32",
    "rt_ffi_read_u32_be",
    "rt_ffi_write_u32_be",
    "rt_ffi_write_u64_be",
    "rt_ffi_f64_dot_ptr_u",
    "rt_ffi_scan_copy_json_str",
    "rt_ffi_parse_i64_to",
    "rt_ffi_parse_f64_to",
    "rt_ffi_read_leb128_to",
    "rt_ffi_read_zigzag_to",
    "rt_ffi_read_zigzag_array",
    "rt_ffi_write_leb128",
    "rt_ffi_write_zigzag",
    "rt_ffi_write_zigzag_from",
    "rt_ffi_write_zigzag_array",
    "rt_ffi_write_bytes",
    "rt_ffi_write_i64_dec",
  };
}

/// nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
/// helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
// local
[[nodiscard]] bool xav_a64_csp_rt_nhr_excl_p(std::string c) {
  return (al_truthy(xav_str_starts_with_p(c, "rt_arena_")) ||
    al_truthy(al_member(c, sexp(
      "rt_b_vec",
      "rt_b_add",
      "rt_b_sub",
      "rt_b_mul",
      "rt_b_list",
      "rt_b_print",
      "rt_b_apply",
      "rt_b_error",
      "rt_b_append",
      "rt_b_funcall",
      "rt_b_map_new",
      "rt_b_fx_sub_v",
      "rt_b_print_err",
      "rt_b_string_append",
      "rt_b_xa_jit_sandbox",
      "rt_b_xa_jit_sandbox_stats",
      "rt_b_xa_jit_sandbox_isolated",
      "rt_rem_slot",
      "rt_b_recv_stash_put",
      "rt_ffi_memset",
      "rt_fatal_str",
      "rt_w1d_in_nursery",
      "rt_w1d_vec_writable",
      "rt_w1d_hash_seed",
      "rt_w1d_strbuf_writable",
      "rt_b_fx_add",
      "rt_b_fx_sub",
      "rt_b_fx_mul",
      "rt_b_fx_div",
      "rt_b_fx_mod"
    ))));
}

/// AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
/// thread-context registers, arenas).
// local
[[nodiscard]] bool xav_a64_csp_nhr_l_bad_p(std::string op) {
  return (al_truthy(al_member(op, sexp(
      "l.alloc",
      "l.alloc.fill",
      "l.gc.poll",
      "l.sys",
      "l.store.wb",
      "l.fp.get",
      "l.hp.get",
      "l.hp.set",
      "l.hl.get",
      "l.hl.set",
      "l.tc.load",
      "l.tc.store"
    ))) ||
    al_truthy(xav_str_starts_with_p(op, "l.arena")));
}

/// Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "".
// local
[[nodiscard]] std::string xav_a64_csp_callee(AlVal args) {
  if (!al_is_pair(args)) {
    return "";
  } else {
    const auto a0 = al_head(args);
    if (al_is_pair(a0) &&
      al_truthy(al_member(xav_a64_csp_head(a0), sexp("sym", "str"))) &&
      al_is_pair(al_tail(a0))) {
      return xav_a64_csp_atom(al_nth(int64_t{1}, a0));
    } else {
      return xav_a64_csp_atom(a0);
    }
  }
}

/// No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
/// a list: module callees) or nil when the call is not provably heap-register free.
// local
[[nodiscard]] AlVal xav_a64_csp_nhr_call(std::string op, AlVal args, AlVal cls, AlVal deps, AlMap nogc) {
  const auto c = xav_a64_csp_callee(args);
  if (al_equal(c, "") || al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))) {
    return nullptr;
  } else if (al_truthy(al_member(op, sexp("call", "call.u", "tailcall", "tailcall.u")))) {
    return al_cons(c, al_if(al_eq(deps, true), [&]() { return nullptr; }, [&]() { return deps; }));
  } else if (al_has(nogc, c) && (!xav_a64_csp_rt_nhr_excl_p(c))) {
    return deps;
  } else {
    return nullptr;
  }
}

/// Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`.
// local
[[nodiscard]] AlVal xav_a64_csp_nhr_inst(std::vector<AlVal> pi, AlVal deps, AlMap nogc) {
  const auto op = al_nth(int64_t{1}, pi);
  if (al_is_null(deps)) {
    return nullptr;
  } else if (al_truthy(al_member(op, sexp("call", "call.u", "tailcall", "tailcall.u"))) ||
    al_equal(op, "call.rt") ||
    al_equal(op, "tailcall.rt")) {
    return xav_a64_csp_nhr_call(op, al_nth(int64_t{2}, pi), al_nth(int64_t{3}, pi), deps, nogc);
  } else if (al_equal(op, "h.const") ||
    al_equal(op, "h.refine") ||
    al_truthy(xav_str_starts_with_p(op, "v."))) {
    return deps;
  } else if (al_truthy(xav_str_starts_with_p(op, "l.")) && (!xav_a64_csp_nhr_l_bad_p(op))) {
    return deps;
  } else if (al_truthy(al_member(op, sexp("ret", "jump", "br", "switch", "unreachable")))) {
    return deps;
  } else if (al_equal(op, "trap") && (!(al_equal(xav_a64_csp_callee(al_nth(int64_t{2}, pi)), "user")))) {
    return deps;
  } else {
    return nullptr;
  }
}

/// No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn).
// local
[[nodiscard]] AlVal xav_a64_csp_nhr_fn_deps(std::vector<AlVal> af, AlMap nogc) {
  if (al_truthy(al_at_c<9>(af))) {
    return nullptr;
  } else {
    return xav_list_fold(
      [=](AlVal deps, auto b) -> AlVal {
        return xav_a64_csp_nhr_inst(
          al_at_c<4>(b),
          xav_list_fold(
            [=](AlVal d, auto pi) -> AlVal {
              return xav_a64_csp_nhr_inst(al_narrow<std::vector<AlVal>>(pi), d, nogc);
            },
            deps,
            al_at_c<3>(b)
          ),
          nogc
        );
      },
      true,
      al_at_c<1>(af)
    );
  }
}

/// Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set.
// local
[[nodiscard]] AlMap xav_a64_csp_nhr_fix(AlMap cands) {
  const auto next = al_map_fold([=](AlMap acc, std::string k, auto deps) -> AlMap {
    if (al_is_pair(deps) &&
      (!(al_truthy(xav_list_fold(
        [=](bool ok, auto c) -> bool {
          return (ok && al_has(cands, c));
        },
        true,
        deps
      ))))) {
      return acc;
    } else {
      return al_put(acc, k, deps);
    }
  }, AlMap{}, cands);
  if (al_len(next) == al_len(cands)) {
    return cands;
  } else {
    return xav_a64_csp_nhr_fix(next);
  }
}

/// Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
/// AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
/// `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
[[nodiscard]] std::vector<AlVal> xav_a64_csp_prep(auto lmod, auto mir_fns, std::vector<AlVal> rt_tbls) {
  const auto nogc = xav_list_fold(
    [=](AlMap m, auto s) -> AlMap {
      return al_put(m, s, true);
    },
    AlMap{},
    xav_a64_csp_rt_nogc_names()
  );
  const auto items = al_if((al_is_pair(lmod) && al_is_pair(al_tail(lmod))), [&]() { return al_tail(al_tail(lmod)); }, [&]() { return nullptr; });
  const auto fns = xav_list_fold(
    [=](AlMap m, auto it) -> AlMap {
      if (al_is_pair(it) &&
        al_equal(xav_a64_csp_head(it), "func") &&
        (xav_list_len(it) >= int64_t{6})) {
        const auto af = xav_a64_csp_air_fn(it);
        if (al_is_vec(af)) {
          return al_put(m, al_at_c<0>(af), af);
        } else {
          return m;
        }
      } else {
        return m;
      }
    },
    AlMap{},
    al_if((xav_list_len(items) >= int64_t{0}), [&]() { return items; }, [&]() { return nullptr; })
  );
  const auto cands = al_map_fold([=](AlMap m, std::string k, auto af) -> AlMap {
    const auto d = xav_a64_csp_nhr_fn_deps(al_narrow<std::vector<AlVal>>(af), nogc);
    if (al_is_null(d)) {
      return m;
    } else {
      return al_put(m, k, d);
    }
  }, AlMap{}, fns);
  return std::vector<AlVal>{
    al_sym("csp-prep"),
    lmod,
    fns,
    xav_a64_csp_nhr_fix(cands),
    xav_a64_csp_legacy_p(rt_tbls),
    xav_a64_csp_labels(mir_fns, {}),
    nogc,
  };
}

/// Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
[[nodiscard]] std::vector<AlVal> xav_a64_csp_prep_form(auto form, auto lmod, auto mir_fns, std::vector<AlVal> rt_tbls) {
  const auto p = xav_a64_csp_prep(lmod, mir_fns, rt_tbls);
  return al_put(p, int64_t{4}, al_and(
    al_at_c<4>(p),
    [&]() -> AlVal {
      return al_equal(al_nth(int64_t{1}, xav_mir_dump_root_of(form, "a64")), int64_t{1});
    }
  ));
}

/// `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default.
[[nodiscard]] std::vector<AlVal> xav_a64_csp_strict_tbls(std::vector<AlVal> rt_tbls) {
  return rt_tbls;
}

/// AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims).
// local
[[nodiscard]] AlMap xav_a64_csp_labels(AlVal fents, AlMap m) {
  if (!al_is_pair(fents)) {
    return m;
  } else {
    const auto fe = al_head(fents);
    const auto sec = al_if((al_is_pair(fe) && (xav_list_len(fe) == int64_t{7}) && al_is_pair(al_nth(int64_t{6}, fe))), [&]() { return xav_a64_csp_find_sec(al_tail(al_tail(al_nth(int64_t{6}, fe))), nullptr); }, [&]() { return nullptr; });
    const auto im = al_if((al_is_pair(sec) && (xav_list_len(sec) >= int64_t{4})), [&]() { return al_nth(int64_t{3}, sec); }, [&]() { return nullptr; });
    const auto fnf = al_if((al_is_pair(im) && al_is_pair(al_tail(im))), [&]() { return al_nth(int64_t{1}, im); }, [&]() { return nullptr; });
    return xav_a64_csp_labels(
      al_tail(fents),
      [&]() -> AlVal {
        if (al_is_pair(fnf) &&
          al_equal(xav_a64_csp_head(fnf), "fn") &&
          al_is_pair(al_tail(fnf)) &&
          al_is_str(al_nth(int64_t{0}, fe))) {
          return al_put(m, xav_a64_csp_atom(al_nth(int64_t{1}, fnf)), al_nth(int64_t{0}, fe));
        } else {
          return m;
        }
      }()
    );
  }
}

/// The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L.
[[nodiscard]] AlVal xav_a64_csp_raw_lmod(auto x) {
  if (al_is_vec(x) && (al_len(x) > int64_t{1}) && al_eq(al_at_c<0>(x), al_sym("csp-prep"))) {
    return al_at_c<1>(x);
  } else {
    return x;
  }
}

/// `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_legacy_tbls(std::vector<AlVal> rt_tbls) {
  return al_append(rt_tbls, al_list(al_sym("legacy-dump")));
}

/// True when `rt-tbls` carries the `--legacy-dump` mark.
[[nodiscard]] bool xav_a64_csp_legacy_p(std::vector<AlVal> rt_tbls) {
  return al_truthy(xav_list_fold(
    [=](bool acc, auto x) -> bool {
      return (acc || al_eq(x, al_sym("legacy-dump")));
    },
    nullptr,
    rt_tbls
  ));
}

/// Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil.
// local
[[nodiscard]] AlVal xav_a64_csp_battrs(AlVal bf) {
  const auto b0 = xav_a64_csp_drop(bf, int64_t{3});
  if (al_is_pair(b0) &&
    al_is_pair(al_head(b0)) &&
    al_equal(xav_a64_csp_head(al_head(b0)), "attrs")) {
    return al_tail(al_head(b0));
  } else {
    return nullptr;
  }
}

/// Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
/// `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
/// `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
[[nodiscard]] AlVal xav_a64_csp_air_fn(auto form) {
  const auto name = xav_a64_csp_atom(al_nth(int64_t{1}, form));
  const auto body0 = xav_a64_csp_drop(form, int64_t{5});
  const auto has_a = (al_is_pair(body0) &&
    al_is_pair(al_head(body0)) &&
    al_equal(xav_a64_csp_head(al_head(body0)), "attrs"));
  const auto bforms = al_if(al_truthy(has_a), [&]() { return al_tail(body0); }, [&]() { return body0; });
  const auto [ok_p, fparams, err_p] = [&]() -> std::tuple<AlVal, AlVal, AlVal> {
    if (al_is_null(al_nth(int64_t{2}, form))) {
      return std::make_tuple(true, nullptr, nullptr);
    } else {
      return xav_air_parse_params_loop(al_nth(int64_t{2}, form), nullptr);
    }
  }();
  const auto [ok_b, blks, b2i, b2a, b2h, err_b] = [&]() -> std::tuple<AlVal, AlVal, AlVal, AlVal, AlVal, AlVal> {
    if (al_truthy(ok_p)) {
      return xav_air_parse_blocks_loop(bforms, int64_t{0}, nullptr, AlMap{}, AlMap{}, AlMap{}, name);
    } else {
      return std::make_tuple(nullptr, nullptr, nullptr, nullptr, nullptr, err_p);
    }
  }();
  if (!al_truthy(ok_b)) {
    return al_cat("unparsable AIR-L function ", name, ": ", al_str(err_b));
  } else {
    return xav_a64_csp_air_fn_mk(
      name,
      blks,
      bforms,
      b2i,
      fparams,
      al_if(al_truthy(has_a), [&]() { return al_tail(al_head(body0)); }, [&]() { return nullptr; }),
      xav_a64_csp_fix_names(form, {})
    );
  }
}

/// Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
/// single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
/// out of the roots by: a fixnum is no heap pointer).
// local
[[nodiscard]] AlMap xav_a64_csp_fix_names(auto x, AlMap m) {
  if (!al_is_pair(x)) {
    return m;
  } else if ((xav_list_len(x) == int64_t{3}) &&
    (al_is_sym(al_nth(int64_t{0}, x)) || al_is_str(al_nth(int64_t{0}, x))) &&
    al_equal(xav_a64_csp_atom(al_nth(int64_t{1}, x)), "val") &&
    al_is_pair(al_nth(int64_t{2}, x)) &&
    al_truthy(xav_list_fold(
      [=](bool a, auto f) -> bool {
        return (a || al_equal(xav_a64_csp_atom(f), "fix"));
      },
      nullptr,
      al_nth(int64_t{2}, x)
    ))) {
    return al_put(m, xav_a64_csp_atom(al_nth(int64_t{0}, x)), true);
  } else if (al_equal(xav_a64_csp_head(x), "=") &&
    al_is_pair(al_tail(x)) &&
    al_is_pair(al_nth(int64_t{1}, x)) &&
    (xav_list_len(al_nth(int64_t{1}, x)) == int64_t{2}) &&
    al_truthy(xav_list_fold(
      [=](bool acc, auto c) -> bool {
        return (acc ||
          (al_is_pair(c) &&
            al_equal(xav_a64_csp_head(c), "facts") &&
            al_truthy(xav_list_fold(
              [=](bool a, auto f) -> bool {
                return (a || al_equal(xav_a64_csp_atom(f), "fix"));
              },
              nullptr,
              al_tail(c)
            ))));
      },
      nullptr,
      xav_a64_csp_drop(x, int64_t{3})
    ))) {
    return al_put(m, xav_a64_csp_atom(al_nth(int64_t{0}, al_nth(int64_t{1}, x))), true);
  } else {
    return xav_list_fold(
      [=](AlMap acc, auto y) -> AlMap {
        return xav_a64_csp_fix_names(y, acc);
      },
      m,
      x
    );
  }
}

/// Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_air_fn_mk(std::string name, std::vector<AlVal> blks, std::vector<AlVal> bforms, AlMap b2i, std::vector<AlVal> fparams, AlVal fattrs, AlMap fixm) {
  const auto bl = xav_a64_csp_blk_models(blks, bforms, {});
  const auto vt = xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      return xav_a64_csp_blk_types(al_narrow<std::vector<AlVal>>(b), m);
    },
    xav_list_fold(
      [=](AlMap m, auto p) -> AlMap {
        return al_put(m, al_head(p), al_tail(p));
      },
      AlMap{},
      fparams
    ),
    bl
  );
  const auto hp = xav_list_fold(
    [=](bool acc, auto b) -> bool {
      return (acc || al_truthy(xav_air_list_has_id_p(al_at_c<5>(b), "handler")));
    },
    nullptr,
    bl
  );
  const auto bad = xav_list_fold(
    [=](bool acc, auto b) -> bool {
      return (acc ||
        al_truthy(xav_list_fold(
          [=](bool a, auto pi) -> bool {
            return (a ||
              al_truthy(al_member(al_nth(int64_t{1}, pi), sexp("h.catch.enter", "h.arena.enter", "h.arena.exit"))));
          },
          nullptr,
          al_at_c<3>(b)
        )));
    },
    nullptr,
    bl
  );
  const auto ok = ((!al_truthy(hp)) &&
    (!al_truthy(bad)) &&
    (!(al_truthy(xav_air_list_has_id_p(fattrs, "isr")))) &&
    (!(al_truthy(xav_air_list_has_id_p(fattrs, "acr-preempt")))));
  return std::vector<AlVal>{
    name,
    bl,
    b2i,
    vt,
    fparams,
    fattrs,
    xav_list_len(bl),
    xav_a64_csp_succs(bl, b2i),
    ok,
    hp,
    al_vec_from_list(bl),
    fixm,
  };
}

/// Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_blk_models(std::vector<AlVal> blks, std::vector<AlVal> bfs, std::vector<AlVal> acc) {
  if (al_list_empty(blks) || (!al_is_pair(bfs))) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(blks);
    const auto ba = xav_a64_csp_battrs(al_head(bfs));
    return xav_a64_csp_blk_models(
      al_tail(blks),
      al_tail(bfs),
      al_cons(std::vector<AlVal>{
        al_nth(int64_t{0}, b),
        al_nth(int64_t{1}, b),
        al_nth(int64_t{2}, b),
        al_nth(int64_t{3}, b),
        al_nth(int64_t{4}, b),
        ba,
        al_vec_from_list(al_nth(int64_t{3}, b)),
        xav_air_list_has_id_p(ba, "cold"),
      }, acc)
    );
  }
}

/// `val-ty` extended with the types of block model `b`'s parameters and destinations.
// local
[[nodiscard]] AlMap xav_a64_csp_blk_types(std::vector<AlVal> b, AlMap m) {
  return xav_list_fold(
    [=](AlMap acc, auto pi) -> AlMap {
      return xav_list_fold(
        [=](AlMap a, auto d) -> AlMap {
          return al_put(a, al_head(d), al_tail(d));
        },
        acc,
        al_nth(int64_t{0}, pi)
      );
    },
    xav_list_fold(
      [=](AlMap acc, auto p) -> AlMap {
        return al_put(acc, al_head(p), al_tail(p));
      },
      m,
      al_at_c<2>(b)
    ),
    al_at_c<3>(b)
  );
}

/// Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
/// `(blk ...)` operands of its instructions.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_succs(std::vector<AlVal> bl, AlMap b2i) {
  return al_vec_from_list(xav_a64_csp_rev_fold(
    [=](std::vector<AlVal> acc, auto b) -> std::vector<AlVal> {
      const auto [ok, tg, vs, er] = xav_air_term_info(al_at_c<4>(b));
      const auto edges = al_append(al_if(al_truthy(ok), [&]() { return tg; }, [&]() { return nullptr; }), xav_list_fold(
        [=](std::vector<AlVal> a, auto pi) -> std::vector<AlVal> {
          return al_append(a, xav_air_collect_blk_opnds_loop(al_nth(int64_t{2}, pi), nullptr));
        },
        nullptr,
        al_at_c<3>(b)
      ));
      return al_cons(al_reverse(xav_list_fold(
        [=](std::vector<AlVal> a, auto e) -> std::vector<AlVal> {
          if (al_has(b2i, al_head(e))) {
            return al_cons(al_cons(al_get(b2i, al_head(e)), al_tail(e)), a);
          } else {
            return a;
          }
        },
        nullptr,
        edges
      )), acc);
    },
    {},
    bl
  ));
}

/// Value names an instruction or terminator `pi` reads (its operands, edge arguments included).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_uses(std::vector<AlVal> pi, bool term_p) {
  if (term_p) {
    const auto [ok, tg, vs, er] = xav_air_term_info(pi);
    if (al_truthy(ok)) {
      return vs;
    } else {
      return xav_air_opnds_vars_loop(al_nth(int64_t{2}, pi), nullptr);
    }
  } else {
    return xav_air_opnds_vars_loop(al_nth(int64_t{2}, pi), nullptr);
  }
}

/// `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_rev_fold(AlVal f, std::vector<AlVal> acc, std::vector<AlVal> xs) {
  return al_reverse(xav_list_fold(f, acc, xs));
}

/// Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
/// liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
/// block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
/// linear in the function size.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_live_in(std::vector<AlVal> af) {
  const auto m = xav_a64_csp_live_iter(af, {}, int64_t{0});
  return al_vec_from_list(xav_a64_csp_map_list(m, al_fx_sub(al_at_c<6>(af), int64_t{1}), AlMap{}, {}));
}

/// Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_map_list(AlMap m, int64_t i, auto dflt, std::vector<AlVal> acc) {
  if (i < int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_map_list(
      m,
      al_fx_sub(i, int64_t{1}),
      dflt,
      al_cons(al_map_get_or(m, i, dflt), acc)
    );
  }
}

/// One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2).
// local
[[nodiscard]] AlMap xav_a64_csp_live_iter(std::vector<AlVal> af, AlMap li, int64_t it) {
  const auto nl = xav_a64_csp_live_sweep(af, li, al_fx_sub(al_at_c<6>(af), int64_t{1}));
  if ((it > al_fx_add(al_at_c<6>(af), int64_t{2})) ||
    xav_a64_csp_live_same_p(nl, li, al_fx_sub(al_at_c<6>(af), int64_t{1}))) {
    return nl;
  } else {
    return xav_a64_csp_live_iter(af, nl, al_fx_add(it, int64_t{1}));
  }
}

/// True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow).
// local
[[nodiscard]] bool xav_a64_csp_live_same_p(AlMap a, AlMap b, int64_t i) {
  if (i < int64_t{0}) {
    return true;
  } else if (!(al_len(al_map_get_or(a, i, AlMap{})) == al_len(al_map_get_or(b, i, AlMap{})))) {
    return false;
  } else {
    return xav_a64_csp_live_same_p(a, b, al_fx_sub(i, int64_t{1}));
  }
}

/// Backward sweep over blocks `i` down to 0 updating their live-in sets.
// local
[[nodiscard]] AlMap xav_a64_csp_live_sweep(std::vector<AlVal> af, AlMap li, int64_t i) {
  if (i < int64_t{0}) {
    return li;
  } else {
    return xav_a64_csp_live_sweep(
      af,
      al_put(li, i, xav_a64_csp_live_entry(af, li, i)),
      al_fx_sub(i, int64_t{1})
    );
  }
}

/// Values live at the entry of block `bid`, its live parameters included.
// local
[[nodiscard]] AlMap xav_a64_csp_live_entry(std::vector<AlVal> af, auto li, int64_t bid) {
  const auto iv = al_at_c<6>(al_at(al_at_c<10>(af), bid));
  return xav_a64_csp_live_back(
    iv,
    al_fx_sub(al_len(iv), int64_t{1}),
    int64_t{-1},
    xav_a64_csp_live_term(af, li, bid)
  );
}

/// Values live just before the terminator of block `bid`: its live-out set and the terminator's reads.
// local
[[nodiscard]] AlMap xav_a64_csp_live_term(std::vector<AlVal> af, auto li, int64_t bid) {
  return xav_list_fold(
    [=](AlMap m, auto u) -> AlMap {
      return al_put(m, u, true);
    },
    xav_a64_csp_live_out(af, li, bid),
    xav_a64_csp_term_uses(af, li, al_at_c<4>(al_at(al_at_c<10>(af), bid)))
  );
}

/// Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
/// argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_term_uses(std::vector<AlVal> af, auto li, std::vector<AlVal> term) {
  const auto [ok, tg, vs, er] = xav_air_term_info(term);
  if (!al_truthy(ok)) {
    return xav_air_opnds_vars_loop(al_nth(int64_t{2}, term), nullptr);
  } else {
    return xav_list_fold(
      [=](std::vector<AlVal> acc, auto e) -> std::vector<AlVal> {
        const auto sb = al_map_get_or(al_at_c<2>(af), al_head(e), int64_t{-1});
        const auto ps = al_if((sb >= int64_t{0}), [&]() { return al_at_c<2>(al_at(al_at_c<10>(af), sb)); }, [&]() { return nullptr; });
        const auto lv = al_if((sb >= int64_t{0}), [&]() { return xav_a64_csp_li_at(li, sb); }, [&]() { return AlMap{}; });
        return xav_a64_csp_edge_uses(al_tail(e), ps, lv, (sb < int64_t{0}), acc);
      },
      xav_list_fold(
        [=](std::vector<AlVal> acc, auto e) -> std::vector<AlVal> {
          return xav_a64_csp_msub(acc, xav_air_opnds_vars_loop(al_tail(e), nullptr));
        },
        vs,
        tg
      ),
      tg
    );
  }
}

/// `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_uses(auto as, std::vector<AlVal> ps, AlMap lv, bool all_p, std::vector<AlVal> acc) {
  if (!al_is_pair(as)) {
    return acc;
  } else {
    return xav_a64_csp_edge_uses(
      al_tail(as),
      al_if(al_is_pair(ps), [&]() { return al_tail(ps); }, [&]() { return nullptr; }),
      lv,
      all_p,
      al_if((all_p || (!al_is_pair(ps)) || al_has(lv, al_head(al_head(ps)))), [&]() { return al_append(xav_air_opnd_vars(al_head(as), nullptr), acc); }, [&]() { return acc; })
    );
  }
}

/// `xs` without one occurrence of each element of `ys`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_msub(std::vector<AlVal> xs, std::vector<AlVal> ys) {
  if (al_list_empty(ys)) {
    return xs;
  } else {
    return xav_a64_csp_msub(xav_a64_csp_del1(xs, al_head(ys)), al_tail(ys));
  }
}

/// `xs` without its first occurrence of `y`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_del1(std::vector<AlVal> xs, auto y) {
  if (al_list_empty(xs)) {
    return {};
  } else if (al_equal(al_head(xs), y)) {
    return al_tail(xs);
  } else {
    return al_cons(al_head(xs), xav_a64_csp_del1(al_tail(xs), y));
  }
}

/// Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map).
// local
[[nodiscard]] AlMap xav_a64_csp_li_at(auto li, int64_t i) {
  if (al_is_vec(li)) {
    return al_at(li, i);
  } else {
    return al_narrow<AlMap>(al_map_get_or(li, i, AlMap{}));
  }
}

/// Live-out set of block `bid`: the union of its successors' live-in sets without their parameters.
// local
[[nodiscard]] AlMap xav_a64_csp_live_out(std::vector<AlVal> af, auto li, int64_t bid) {
  return xav_list_fold(
    [=](AlMap m, auto e) -> AlMap {
      const auto ps = al_at_c<2>(al_at(al_at_c<10>(af), al_head(e)));
      return al_map_fold([=](AlMap a, std::string k, [[maybe_unused]] auto v) -> AlMap {
        if (al_truthy(xav_a64_csp_alist(k, ps))) {
          return a;
        } else {
          return al_put(a, k, true);
        }
      }, m, xav_a64_csp_li_at(li, al_head(e)));
    },
    AlMap{},
    al_at(al_at_c<7>(af), bid)
  );
}

/// Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed).
// local
[[nodiscard]] AlMap xav_a64_csp_live_before(std::vector<AlVal> af, auto li, int64_t bid, int64_t idx) {
  const auto b = al_at(al_at_c<10>(af), bid);
  const auto iv = al_at_c<6>(b);
  const auto l0 = xav_a64_csp_live_term(af, li, bid);
  const auto l1 = xav_a64_csp_live_back(iv, al_fx_sub(al_len(iv), int64_t{1}), idx, l0);
  if (idx < int64_t{0}) {
    return xav_list_fold(
      [=](AlMap m, auto p) -> AlMap {
        return al_del(m, al_head(p));
      },
      l1,
      al_at_c<2>(b)
    );
  } else {
    return l1;
  }
}

/// Backward liveness over instructions iv[k] down to (excluding) `stop`.
// local
[[nodiscard]] AlMap xav_a64_csp_live_back(std::vector<AlVal> iv, int64_t k, int64_t stop, AlMap live) {
  if (k <= stop) {
    return live;
  } else {
    const auto pi = al_at(iv, k);
    const auto l1 = xav_list_fold(
      [=](AlMap m, auto d) -> AlMap {
        return al_del(m, al_head(d));
      },
      live,
      al_nth(int64_t{0}, pi)
    );
    return xav_a64_csp_live_back(
      iv,
      al_fx_sub(k, int64_t{1}),
      stop,
      xav_list_fold(
        [=](AlMap m, auto u) -> AlMap {
          return al_put(m, u, true);
        },
        l1,
        xav_a64_csp_uses(pi, false)
      )
    );
  }
}

/// `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_live_across(std::vector<AlVal> af, std::vector<AlVal> li, int64_t bid, int64_t idx) {
  if ((bid < int64_t{0}) ||
    (idx < int64_t{0}) ||
    (idx >= al_len(al_at_c<6>(al_at(al_at_c<10>(af), bid))))) {
    return {};
  } else {
    return xav_a64_csp_live_across_ins(af, li, bid, idx);
  }
}

/// xav-a64-csp-live-across of an instruction (not a terminator) position.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_live_across_ins(std::vector<AlVal> af, std::vector<AlVal> li, int64_t bid, int64_t idx) {
  const auto b = al_at(al_at_c<10>(af), bid);
  const auto pi = al_at(al_at_c<6>(b), idx);
  const auto l = xav_list_fold(
    [=](AlMap m, auto d) -> AlMap {
      return al_del(m, al_head(d));
    },
    xav_a64_csp_live_before(af, li, bid, idx),
    al_nth(int64_t{0}, pi)
  );
  return al_map_keys(l);
}

/// Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_air_ins(std::vector<AlVal> af, int64_t bid, int64_t idx) {
  if ((bid < int64_t{0}) || (bid >= al_at_c<6>(af))) {
    return nullptr;
  } else {
    const auto b = al_at(al_at_c<10>(af), bid);
    if (idx < int64_t{0}) {
      return nullptr;
    } else if (idx < al_len(al_at_c<6>(b))) {
      return al_at(al_at_c<6>(b), idx);
    } else if (idx == al_len(al_at_c<6>(b))) {
      return al_at_c<4>(b);
    } else {
      return nullptr;
    }
  }
}

/// True for the AIR call opcodes with a machine call per lowering path.
// local
[[nodiscard]] bool xav_a64_csp_call_op_p(AlVal op) {
  return al_truthy(al_member(op, sexp("call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw")));
}

/// Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
/// for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
/// callee without `safepoint`; every other call one.
[[nodiscard]] int64_t xav_a64_csp_air_sp(std::vector<AlVal> prep, std::vector<AlVal> pi) {
  const auto op = al_nth(int64_t{1}, pi);
  const auto c = xav_a64_csp_callee(al_nth(int64_t{2}, pi));
  const auto sp_attr = xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "safepoint");
  if (al_truthy(al_member(op, sexp("call.ext", "call.ext.raw")))) {
    return int64_t{0};
  } else if (al_equal(op, "call.rt")) {
    if ((!al_truthy(sp_attr)) &&
      (al_has(al_at_c<6>(prep), c) || xav_a64_csp_pure_nogc_p(al_nth(int64_t{3}, pi)))) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  } else if (al_truthy(al_member(op, sexp("call", "call.u")))) {
    if ((!al_truthy(sp_attr)) && al_has(al_at_c<3>(prep), c)) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  } else {
    return int64_t{1};
  }
}

/// True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
/// and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
// local
[[nodiscard]] bool xav_a64_csp_pure_nogc_p(AlVal cls) {
  const auto ng = xav_list_fold(
    [=](AlVal acc, auto c) -> AlVal {
      if (al_is_null(acc) &&
        al_is_pair(c) &&
        al_equal(xav_a64_csp_head(c), "attr") &&
        al_is_pair(al_tail(c)) &&
        al_equal(xav_a64_csp_atom(al_nth(int64_t{1}, c)), "nogc") &&
        al_is_pair(al_tail(al_tail(c)))) {
        return al_tail(al_tail(c));
      } else {
        return acc;
      }
    },
    nullptr,
    al_if(al_is_pair(cls), [&]() { return cls; }, [&]() { return nullptr; })
  );
  return (al_is_pair(ng) &&
    (!al_is_null(al_head(ng))) &&
    ((xav_a64_csp_eff_mask(cls, int64_t{0}) & int64_t{28}) == int64_t{0}));
}

/// Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses.
// local
[[nodiscard]] int64_t xav_a64_csp_eff_mask(AlVal xs, int64_t acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else if (al_truthy([&]() -> AlVal {
    const auto c = al_head(xs);
    return al_and(
      al_is_pair(c),
      [&]() -> AlVal {
        return al_and(
          al_member(xav_a64_csp_head(c), sexp("eff", "effects")),
          [&]() -> AlVal {
            return al_and(al_is_pair(al_tail(c)), [&]() -> AlVal { return fixnump(al_nth(int64_t{1}, c)); });
          }
        );
      }
    );
  }())) {
    return xav_a64_csp_eff_mask(al_tail(xs), (acc | al_nth(int64_t{1}, al_head(xs))));
  } else if (al_truthy([&]() -> AlVal {
    const auto c = al_head(xs);
    return al_and(
      al_is_pair(c),
      [&]() -> AlVal {
        return al_and(
          al_equal(xav_a64_csp_head(c), "attr"),
          [&]() -> AlVal {
            return al_and(
              (xav_list_len(c) == int64_t{3}),
              [&]() -> AlVal {
                return al_and(
                  al_member(xav_a64_csp_atom(al_nth(int64_t{1}, c)), sexp("eff", "effects")),
                  [&]() -> AlVal {
                    return fixnump(al_nth(int64_t{2}, c));
                  }
                );
              }
            );
          }
        );
      }
    );
  }())) {
    return xav_a64_csp_eff_mask(al_tail(xs), (acc | al_nth(int64_t{2}, al_head(xs))));
  } else {
    return xav_a64_csp_eff_mask(al_tail(xs), acc);
  }
}

/// True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
/// with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
/// `acr-preempt` attribute).
[[nodiscard]] bool xav_a64_csp_eligible_p(std::vector<AlVal> prep, std::vector<AlVal> af, int64_t bid, int64_t idx) {
  const auto pi = xav_a64_csp_air_ins(af, bid, idx);
  return (al_truthy(al_at_c<8>(af)) &&
    al_is_pair(pi) &&
    (idx < al_len(al_at_c<6>(al_at(al_at_c<10>(af), bid)))) &&
    al_truthy(al_member(al_nth(int64_t{1}, pi), sexp("call", "call.u", "call.rt"))) &&
    al_truthy(al_at_c<7>(al_at(al_at_c<10>(af), bid))) &&
    (xav_a64_csp_air_sp(prep, pi) == int64_t{1}));
}

/// True for a frame address token `(f . OFF)` or `fpu`.
// local
[[nodiscard]] bool xav_a64_csp_frame_tok_p(auto x) {
  return (al_eq(x, al_sym("fpu")) || (al_is_pair(x) && al_eq(al_head(x), al_sym("f"))));
}

/// Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
/// `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
/// different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
/// (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
/// collector may scan, of no known value), any other mix `unk`.
// local
[[nodiscard]] AlVal xav_a64_csp_tjoin(auto a, auto b, AlMap gcs) {
  if (al_equal(a, b)) {
    return a;
  } else if (al_is_pair(xav_a64_csp_tnames(a)) &&
    al_is_pair(xav_a64_csp_tnames(b)) &&
    al_is_pair(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))) {
    return xav_a64_csp_tmk(
      [&]() -> AlVal {
        if (al_eq(al_head(a), al_sym("f0")) && al_eq(al_head(b), al_sym("f0"))) {
          return al_sym("f0");
        } else if (al_eq(al_head(a), al_sym("v")) && al_eq(al_head(b), al_sym("v"))) {
          return al_sym("v");
        } else {
          return al_sym("w");
        }
      }(),
      xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b))
    );
  } else if (al_eq(a, al_sym("clob")) || al_eq(b, al_sym("clob"))) {
    return al_sym("clob");
  } else if (al_eq(a, al_sym("stale")) || al_eq(b, al_sym("stale"))) {
    return al_sym("stale");
  } else if (al_eq(a, al_sym("undef")) || al_eq(b, al_sym("undef"))) {
    return al_sym("undef");
  } else if (xav_a64_csp_frame_tok_p(a) || xav_a64_csp_frame_tok_p(b)) {
    return al_sym("fpu");
  } else if (al_truthy(xav_a64_csp_tc_tok_p(a)) || al_truthy(xav_a64_csp_tc_tok_p(b))) {
    return al_sym("tcu");
  } else if (al_truthy(xav_a64_csp_tag0_p(a, gcs)) && al_truthy(xav_a64_csp_tag0_p(b, gcs))) {
    return al_sym("tag0");
  } else if (xav_a64_csp_fxk_p(a, gcs) && xav_a64_csp_fxk_p(b, gcs)) {
    return al_sym("fxk");
  } else if (xav_a64_csp_gc_safe_p(a, gcs) && xav_a64_csp_gc_safe_p(b, gcs)) {
    return al_sym("gcok");
  } else if ((xav_a64_csp_gc_safe_p(a, gcs) ||
      al_eq(a, al_sym("eroot")) ||
      (al_is_pair(a) &&
        al_eq(al_head(a), al_sym("e")) &&
        (al_tail(a) >= int64_t{19}) &&
        (al_tail(a) <= int64_t{22}))) &&
    (xav_a64_csp_gc_safe_p(b, gcs) ||
      al_eq(b, al_sym("eroot")) ||
      (al_is_pair(b) &&
        al_eq(al_head(b), al_sym("e")) &&
        (al_tail(b) >= int64_t{19}) &&
        (al_tail(b) <= int64_t{22})))) {
    return al_sym("eroot");
  } else if (al_truthy(xav_a64_csp_dp_join_p(a, gcs)) || al_truthy(xav_a64_csp_dp_join_p(b, gcs))) {
    return al_sym("dp");
  } else {
    return al_sym("unk");
  }
}

/// True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
/// their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
// local
[[nodiscard]] bool xav_a64_csp_fxk_p(auto x, AlMap gcs) {
  if (al_eq(x, al_sym("fxk")) || al_eq(x, al_sym("tag0"))) {
    return true;
  } else if (!al_is_pair(x)) {
    return false;
  } else if (al_eq(al_head(x), al_sym("f0"))) {
    return true;
  } else if (al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_fxk_p(al_nth(int64_t{1}, x), gcs) &&
      xav_a64_csp_fxk_p(al_nth(int64_t{2}, x), gcs));
  } else if (al_eq(al_head(x), al_sym("k"))) {
    return ((al_tail(x) == int64_t{7}) ||
      (al_tail(x) == int64_t{15}) ||
      ((al_tail(x) & int64_t{7}) == int64_t{0}));
  } else if (al_truthy(al_member(al_head(x), sexp(al_sym("v"), al_sym("w"))))) {
    return (al_is_pair(xav_a64_csp_tnames(x)) &&
      al_truthy(xav_list_fold(
        [=](bool acc, auto nm) -> bool {
          return (acc &&
            (!(al_is_null(al_member(al_map_get_or(gcs, nm, nullptr), sexp(al_sym("b1"), al_sym("tag0")))))));
        },
        true,
        xav_a64_csp_tnames(x)
      )));
  } else {
    return false;
  }
}

/// True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
/// (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
// local
[[nodiscard]] bool xav_a64_csp_gc_safe_p(auto x, AlMap gcs) {
  if (al_eq(x, al_sym("gcok")) || al_eq(x, al_sym("fxk")) || al_eq(x, al_sym("tag0"))) {
    return true;
  } else if (!al_is_pair(x)) {
    return false;
  } else if (al_eq(al_head(x), al_sym("f0"))) {
    return true;
  } else if (al_eq(al_head(x), al_sym("csel"))) {
    return (xav_a64_csp_gc_safe_p(al_nth(int64_t{1}, x), gcs) &&
      xav_a64_csp_gc_safe_p(al_nth(int64_t{2}, x), gcs));
  } else if (al_eq(al_head(x), al_sym("k"))) {
    return ((al_tail(x) == int64_t{7}) ||
      (al_tail(x) == int64_t{15}) ||
      ((al_tail(x) & int64_t{7}) == int64_t{0}));
  } else if (al_truthy(al_member(al_head(x), sexp(al_sym("v"), al_sym("w"))))) {
    return al_truthy(xav_list_fold(
      [=](bool acc, auto nm) -> bool {
        return (acc || al_has(gcs, nm));
      },
      nullptr,
      xav_a64_csp_tnames(x)
    ));
  } else {
    return false;
  }
}

/// Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
/// `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tnames(auto x) {
  if (!(al_is_pair(x) &&
    (al_eq(al_head(x), al_sym("v")) ||
      al_eq(al_head(x), al_sym("w")) ||
      al_eq(al_head(x), al_sym("f0"))))) {
    return {};
  } else if (al_is_str(al_tail(x))) {
    return std::vector<AlVal>{al_tail(x)};
  } else {
    return al_tail(x);
  }
}

/// Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
/// empty.
// local
[[nodiscard]] AlVal xav_a64_csp_tmk(auto kind, std::vector<AlVal> ns) {
  const auto ss = xav_list_fold(
    [=](std::vector<AlVal> acc, auto nm) -> std::vector<AlVal> {
      return xav_a64_csp_sins(acc, nm);
    },
    nullptr,
    ns
  );
  if (al_is_null(ss)) {
    return al_sym("unk");
  } else if (al_is_null(al_tail(ss))) {
    return al_cons(kind, al_head(ss));
  } else {
    return al_cons(kind, ss);
  }
}

/// Sorted string list `xs` with `nm` inserted once.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_sins(std::vector<AlVal> xs, auto nm) {
  if (al_list_empty(xs)) {
    return std::vector<AlVal>{nm};
  } else if (al_equal(al_head(xs), nm)) {
    return xs;
  } else if (xav_a64_csp_str_lt(al_narrow<std::string>(nm), al_head(xs), int64_t{0})) {
    return al_cons(nm, xs);
  } else {
    return al_cons(al_head(xs), xav_a64_csp_sins(al_tail(xs), nm));
  }
}

/// True when string `a` sorts before `b` (bytewise from `i`, a prefix first).
// local
[[nodiscard]] bool xav_a64_csp_str_lt(std::string a, std::string b, int64_t i) {
  if (i >= al_len(b)) {
    return false;
  } else if (i >= al_len(a)) {
    return true;
  } else if (al_at(a, i) < al_at(b, i)) {
    return true;
  } else if (al_at(a, i) > al_at(b, i)) {
    return false;
  } else {
    return xav_a64_csp_str_lt(a, b, al_fx_add(i, int64_t{1}));
  }
}

/// Names of `a` also in `b`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tinter(std::vector<AlVal> a, std::vector<AlVal> b) {
  return xav_list_fold(
    [=](std::vector<AlVal> acc, auto nm) -> std::vector<AlVal> {
      if (al_truthy(al_member(nm, b))) {
        return al_cons(nm, acc);
      } else {
        return acc;
      }
    },
    nullptr,
    a
  );
}

/// True when value token `x` names `nm`.
// local
[[nodiscard]] bool xav_a64_csp_tok_has_p(auto x, auto nm) {
  return (!(al_is_null(al_member(nm, xav_a64_csp_tnames(x)))));
}

/// Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_entry() {
  return xav_a64_csp_st_fill(
    int64_t{0},
    std::vector<AlVal>{AlMap{}, al_sym("undef")},
    [=](int64_t r) -> AlVal {
      if (r == int64_t{29}) {
        return al_cons(al_sym("f"), int64_t{0});
      } else if (r == int64_t{28}) {
        return al_cons(al_sym("tc"), int64_t{0});
      } else if (r == int64_t{31}) {
        return al_sym("unk");
      } else {
        return al_cons(al_sym("e"), r);
      }
    }
  );
}

/// State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_unknown() {
  return xav_a64_csp_st_fill(
    int64_t{0},
    std::vector<AlVal>{AlMap{}, al_sym("unk")},
    [=](int64_t r) -> AlVal {
      if (r == int64_t{29}) {
        return al_cons(al_sym("f"), int64_t{0});
      } else if (r == int64_t{28}) {
        return al_cons(al_sym("tc"), int64_t{0});
      } else {
        return al_sym("unk");
      }
    }
  );
}

/// 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_fill([[maybe_unused]] int64_t r, std::vector<AlVal> tail, std::function<AlVal(int64_t)> f) {
  return al_vec_from_list(al_append(xav_a64_csp_st_regs(int64_t{63}, f, {}), tail));
}

/// Register tokens `f(0) .. f(r)` as a list.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_regs(int64_t r, std::function<AlVal(int64_t)> f, std::vector<AlVal> acc) {
  if (r < int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_st_regs(al_fx_sub(r, int64_t{1}), f, al_cons(f(r), acc));
  }
}

/// Join of two states (slot by slot; frame words absent on one side read as its absent-word token).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_join(std::vector<AlVal> a, std::vector<AlVal> b, AlMap gcs) {
  const auto da = al_at(a, int64_t{65});
  const auto db = al_at(b, int64_t{65});
  const auto fa = al_at_c<64>(a);
  const auto fb = al_at_c<64>(b);
  const auto tda = al_map_get_or(fa, int64_t{1000000}, al_sym("unk"));
  const auto tdb = al_map_get_or(fb, int64_t{1000000}, al_sym("unk"));
  const auto fm = [&]() -> AlVal {
    if (al_eq(fa, fb) && al_equal(da, db)) {
      return fa;
    } else {
      return al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
        if (al_has(fb, k)) {
          return m;
        } else {
          const auto j1 = xav_a64_csp_tjoin(
            t1,
            al_if((k >= int64_t{1000000}), [&]() { return tdb; }, [&]() { return db; }),
            gcs
          );
          if (al_equal(j1, t1)) {
            return m;
          } else {
            return al_put(m, k, j1);
          }
        }
      }, al_map_fold([=](AlMap m, int64_t k, auto t2) -> AlMap {
        const auto t1 = al_map_get_or(fa, k, al_if((k >= int64_t{1000000}), [&]() { return tda; }, [&]() { return da; }));
        const auto j1 = xav_a64_csp_tjoin(t1, t2, gcs);
        if (al_has(fa, k) && al_equal(j1, t1)) {
          return m;
        } else {
          return al_put(m, k, j1);
        }
      }, fa, fb), fa);
    }
  }();
  return al_put(al_put(xav_a64_csp_reg_join(a, b, int64_t{0}, a, gcs), int64_t{64}, fm), int64_t{65}, xav_a64_csp_tjoin(da, db, gcs));
}

/// `acc` with registers [r, 64) joined from `a` and `b`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_reg_join(std::vector<AlVal> a, std::vector<AlVal> b, int64_t r, std::vector<AlVal> acc, AlMap gcs) {
  if (r >= int64_t{64}) {
    return acc;
  } else if (al_equal(al_at(a, r), al_at(b, r))) {
    return xav_a64_csp_reg_join(a, b, al_fx_add(r, int64_t{1}), acc, gcs);
  } else {
    return xav_a64_csp_reg_join(
      a,
      b,
      al_fx_add(r, int64_t{1}),
      al_put(acc, r, xav_a64_csp_tjoin(al_at(a, r), al_at(b, r), gcs)),
      gcs
    );
  }
}

/// True when states `a` and `b` are equal.
// local
[[nodiscard]] bool xav_a64_csp_st_eq_p(std::vector<AlVal> a, std::vector<AlVal> b) {
  return (xav_a64_csp_reg_eq_p(a, b, int64_t{0}) &&
    al_equal(al_at(a, int64_t{65}), al_at(b, int64_t{65})) &&
    (al_len(al_at_c<64>(a)) == al_len(al_at_c<64>(b))) &&
    al_truthy(al_map_fold([=](bool ok, int64_t k, auto t1) -> bool {
      return (ok && al_equal(t1, al_map_get_or(al_at_c<64>(b), k, al_sym("none"))));
    }, true, al_at_c<64>(a))));
}

/// True when the register slots [r, 64) of `a` and `b` are equal.
// local
[[nodiscard]] bool xav_a64_csp_reg_eq_p(std::vector<AlVal> a, std::vector<AlVal> b, int64_t r) {
  if (r >= int64_t{64}) {
    return true;
  } else if (!(al_equal(al_at(a, r), al_at(b, r)))) {
    return false;
  } else {
    return xav_a64_csp_reg_eq_p(a, b, al_fx_add(r, int64_t{1}));
  }
}

/// State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
/// every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
/// the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
/// `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
/// register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
/// else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
/// every word (it is redefined on this edge).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_rename(std::vector<AlVal> st, std::vector<AlVal> pairs, AlMap gcs) {
  if (al_list_empty(pairs)) {
    return st;
  } else {
    const auto tn = [=](auto pr) -> AlVal {
      if (al_truthy(fixnump(al_head(pr)))) {
        return al_tail(al_tail(al_tail(pr)));
      } else {
        return al_tail(al_tail(pr));
      }
    };
    const auto hits = xav_list_fold(
      [=](AlMap m, auto pr) -> AlMap {
        const auto x = [&]() -> AlVal {
          if (!al_truthy(fixnump(al_head(pr)))) {
            return nullptr;
          } else if (al_head(pr) >= int64_t{0}) {
            return al_at(st, al_head(pr));
          } else {
            return al_map_get_or(al_at_c<64>(st), al_head(pr), al_at(st, int64_t{65}));
          }
        }();
        const auto fr = al_if(al_truthy(fixnump(al_head(pr))), [&]() { return al_head(al_tail(pr)); }, [&]() { return nullptr; });
        if (!al_truthy(fixnump(al_head(pr)))) {
          return m;
        } else if (al_is_pair(xav_a64_csp_tnames(fr)) &&
          xav_a64_csp_tok_has_p(x, al_head(xav_a64_csp_tnames(fr)))) {
          return al_put(m, al_head(pr), tn(pr));
        } else if (al_is_pair(fr) && al_eq(al_head(fr), al_sym("c")) && xav_a64_csp_gc_safe_p(x, al_tail(fr))) {
          return al_put(m, al_head(pr), tn(pr));
        } else if (al_is_pair(fr) &&
          al_eq(al_head(fr), al_sym("sel")) &&
          al_truthy(xav_a64_csp_sel_match_p(x, al_tail(fr), gcs))) {
          return al_put(m, al_head(pr), tn(pr));
        } else {
          return m;
        }
      },
      AlMap{},
      pairs
    );
    const auto ph = al_map_fold([=](AlMap m, [[maybe_unused]] int64_t k, auto x) -> AlMap {
      return al_put(m, x, true);
    }, AlMap{}, hits);
    const auto ent = xav_list_fold(
      [=](AlVal acc, auto pr) -> AlVal {
        const auto fr = al_if(al_truthy(fixnump(al_head(pr))), [&]() { return al_head(al_tail(pr)); }, [&]() { return al_head(pr); });
        const auto to = al_if(al_truthy(fixnump(al_head(pr))), [&]() { return al_tail(al_tail(pr)); }, [&]() { return al_tail(pr); });
        const auto fn = xav_a64_csp_tnames(fr);
        if ((!al_truthy(fixnump(al_head(pr)))) &&
          al_is_pair(fr) &&
          al_truthy(al_member(al_head(fr), sexp(al_sym("e"), al_sym("k"))))) {
          return std::vector<AlVal>{al_at_c<0>(acc), al_put(al_at_c<1>(acc), fr, to), al_at_c<2>(acc)};
        } else if (al_list_empty(fn)) {
          return std::vector<AlVal>{
            al_at_c<0>(acc),
            al_at_c<1>(acc),
            al_if(al_is_pair(to), [&]() { return al_put(al_at_c<2>(acc), al_tail(to), true); }, [&]() { return al_at_c<2>(acc); }),
          };
        } else if (al_truthy(fixnump(al_head(pr))) && al_has(ph, al_tail(to))) {
          return std::vector<AlVal>{
            al_at_c<0>(acc),
            al_at_c<1>(acc),
            al_put(al_at_c<2>(acc), al_tail(to), true),
          };
        } else {
          return std::vector<AlVal>{
            al_put(al_at_c<0>(acc), al_head(fn), xav_a64_csp_sins(
              al_narrow<std::vector<AlVal>>(al_map_get_or(al_at_c<0>(acc), al_head(fn), nullptr)),
              al_tail(to)
            )),
            al_at_c<1>(acc),
            al_put(al_at_c<2>(acc), al_tail(to), true),
          };
        }
      },
      std::vector<AlVal>{AlMap{}, AlMap{}, AlMap{}},
      pairs
    );
    const auto rn = [=](auto x) -> AlVal {
      return xav_a64_csp_ren_tok(x, al_at_c<0>(ent), al_at_c<1>(ent), al_at_c<2>(ent), gcs);
    };
    const auto s1 = al_put(xav_a64_csp_st_map_regs(st, int64_t{0}, rn), int64_t{64}, al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
      return al_put(m, k, rn(t1));
    }, AlMap{}, al_at_c<64>(st)));
    return al_map_fold([=](std::vector<AlVal> s2, int64_t k, auto nm) -> std::vector<AlVal> {
      if (k >= int64_t{0}) {
        return al_put(s2, k, xav_a64_csp_tok_add(al_at(s2, k), nm));
      } else {
        return al_put(s2, int64_t{64}, al_put(al_at_c<64>(s2), k, xav_a64_csp_tok_add(al_map_get_or(al_at_c<64>(s2), k, al_sym("unk")), nm)));
      }
    }, s1, hits);
  }
}

/// Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
/// and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
/// dropped); any other token unchanged.
// local
[[nodiscard]] AlVal xav_a64_csp_ren_tok(auto x, AlMap gm, AlMap tm, AlMap tos, AlMap gcs) {
  const auto ns = xav_a64_csp_tnames(x);
  if (al_is_pair(x) && al_has(tm, x)) {
    return al_get(tm, x);
  } else if (al_list_empty(ns)) {
    return x;
  } else {
    const auto r = xav_a64_csp_tmk(
      al_head(x),
      xav_list_fold(
        [=](std::vector<AlVal> acc, auto nm) -> std::vector<AlVal> {
          return al_append(al_map_get_or(gm, nm, nullptr), al_if(al_has(tos, nm), [&]() { return acc; }, [&]() { return al_cons(nm, acc); }));
        },
        nullptr,
        ns
      )
    );
    if (!(al_eq(r, al_sym("unk")))) {
      return r;
    } else if (xav_a64_csp_gc_safe_p(x, gcs)) {
      return al_sym("gcok");
    } else {
      return al_sym("unk");
    }
  }
}

/// Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value).
// local
[[nodiscard]] AlVal xav_a64_csp_tok_add(auto x, auto nm) {
  if (al_is_pair(xav_a64_csp_tnames(x))) {
    return xav_a64_csp_tmk(al_head(x), al_cons(nm, xav_a64_csp_tnames(x)));
  } else {
    return al_cons(al_sym("w"), nm);
  }
}

/// True when tokens `a` and `b` share a value name.
// local
[[nodiscard]] bool xav_a64_csp_same_val_p(auto a, auto b) {
  return al_is_pair(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)));
}

/// `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_st_map_regs(std::vector<AlVal> st, int64_t r, std::function<AlVal(AlVal)> f) {
  if (r >= int64_t{64}) {
    return st;
  } else {
    const auto v = al_at(st, r);
    const auto nv = f(v);
    return xav_a64_csp_st_map_regs(
      al_if(al_eq(nv, v), [&]() { return st; }, [&]() { return al_put(st, r, nv); }),
      al_fx_add(r, int64_t{1}),
      f
    );
  }
}

/// Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register).
// local
[[nodiscard]] AlVal xav_a64_csp_gtok(std::vector<AlVal> st, AlVal r, bool sp_p) {
  if (!al_truthy(fixnump(r))) {
    return al_sym("unk");
  } else if (r == int64_t{31}) {
    if (sp_p) {
      return al_at_c<31>(st);
    } else {
      return al_cons(al_sym("k"), int64_t{0});
    }
  } else if (r < int64_t{0}) {
    return al_sym("unk");
  } else {
    return al_at(st, r);
  }
}

/// `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_gset(std::vector<AlVal> st, AlVal r, AlVal x) {
  if (al_truthy(fixnump(r)) && (r >= int64_t{0}) && (r < int64_t{31})) {
    return al_put(st, r, x);
  } else {
    return st;
  }
}

/// Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
/// multiple of 8 stay `tag0`, others become fresh.
// local
[[nodiscard]] AlVal xav_a64_csp_tadd(auto a, int64_t k, AlVal fresh) {
  if (al_is_pair(a) && al_eq(al_head(a), al_sym("f"))) {
    return al_cons(al_sym("f"), al_fx_add(al_tail(a), k));
  } else if (al_eq(a, al_sym("fpu"))) {
    return al_sym("fpu");
  } else if (al_is_pair(a) && al_eq(al_head(a), al_sym("tc"))) {
    return al_cons(al_sym("tc"), al_fx_add(al_tail(a), k));
  } else if (al_eq(a, al_sym("tcu"))) {
    return al_sym("tcu");
  } else if (al_is_pair(a) && al_eq(al_head(a), al_sym("k"))) {
    return al_cons(al_sym("k"), al_fx_add(al_tail(a), k));
  } else if (al_eq(a, al_sym("tag0")) && ((k & int64_t{7}) == int64_t{0})) {
    return al_sym("tag0");
  } else {
    return fresh;
  }
}

/// Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
/// frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
// local
[[nodiscard]] AlVal xav_a64_csp_tadd_r(auto a, auto b, bool sub_p, AlVal fresh, AlMap gcs) {
  const auto kc = [=](auto x) -> bool {
    return (al_is_pair(x) && al_eq(al_head(x), al_sym("k")));
  };
  if (al_truthy(kc(b)) && (!al_truthy(kc(a)))) {
    return xav_a64_csp_tadd(
      a,
      al_if(sub_p, [&]() { return al_fx_sub(int64_t{0}, al_tail(b)); }, [&]() { return al_tail(b); }),
      [&]() -> AlVal {
        if (xav_a64_csp_frame_tok_p(a)) {
          return al_sym("fpu");
        } else if (al_truthy(xav_a64_csp_tc_tok_p(a))) {
          return al_sym("tcu");
        } else {
          return fresh;
        }
      }()
    );
  } else if (al_truthy(kc(a)) &&
    (!sub_p) &&
    (xav_a64_csp_frame_tok_p(b) || al_truthy(xav_a64_csp_tc_tok_p(b)))) {
    return xav_a64_csp_tadd(
      b,
      al_tail(a),
      (xav_a64_csp_frame_tok_p(b) ? al_sym("fpu") : al_sym("tcu"))
    );
  } else if (al_truthy(kc(a)) && al_truthy(kc(b))) {
    return al_cons(al_sym("k"), al_if(sub_p, [&]() { return al_fx_sub(al_tail(a), al_tail(b)); }, [&]() { return al_fx_add(al_tail(a), al_tail(b)); }));
  } else if (xav_a64_csp_frame_tok_p(a) || xav_a64_csp_frame_tok_p(b)) {
    return al_sym("fpu");
  } else if (al_truthy(xav_a64_csp_tc_tok_p(a)) || al_truthy(xav_a64_csp_tc_tok_p(b))) {
    return al_sym("tcu");
  } else if (al_truthy(xav_a64_csp_tag0_p(a, gcs)) && al_truthy(xav_a64_csp_tag0_p(b, gcs))) {
    return al_sym("tag0");
  } else {
    return fresh;
  }
}

/// State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
/// becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_write_fresh(std::vector<AlVal> st, int64_t wm, int64_t fm, int64_t j, int64_t src, bool dp_p) {
  const auto x = [&]() -> AlVal {
    if (xav_a64_csp_mask_frame_p(st, src, int64_t{0})) {
      return al_sym("fpu");
    } else if (al_truthy(xav_a64_csp_mask_tc_p(st, src, int64_t{0}))) {
      return al_sym("tcu");
    } else if (dp_p) {
      return al_cons(al_sym("dp"), j);
    } else {
      return al_cons(al_sym("i"), j);
    }
  }();
  return xav_a64_csp_fresh_loop(
    xav_a64_csp_fresh_loop(st, wm, int64_t{0}, int64_t{31}, int64_t{0}, x),
    fm,
    int64_t{0},
    int64_t{32},
    int64_t{32},
    al_if(dp_p, [&]() { return al_cons(al_sym("dp"), j); }, [&]() { return al_cons(al_sym("i"), j); })
  );
}

/// True when a GPR of mask `m` (from `r`) holds a frame address token.
// local
[[nodiscard]] bool xav_a64_csp_mask_frame_p(std::vector<AlVal> st, int64_t m, int64_t r) {
  if (r >= int64_t{31}) {
    return false;
  } else if ((!((m & xav_bit(r)) == int64_t{0})) && xav_a64_csp_frame_tok_p(al_at(st, r))) {
    return true;
  } else {
    return xav_a64_csp_mask_frame_p(st, m, al_fx_add(r, int64_t{1}));
  }
}

/// `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
/// distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fresh_loop(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base, auto x) {
  if ((r >= lim) || (m == int64_t{0})) {
    return st;
  } else if ((m & xav_bit(r)) == int64_t{0}) {
    return xav_a64_csp_fresh_loop(st, m, al_fx_add(r, int64_t{1}), lim, base, x);
  } else {
    return xav_a64_csp_fresh_loop(
      al_put(st, al_fx_add(base, r), al_if((al_is_pair(x) && (al_eq(al_head(x), al_sym("i")) || al_eq(al_head(x), al_sym("dp")))), [&]() { return al_cons(al_head(x), al_fx_add(al_fx_mul(al_tail(x), int64_t{64}), al_fx_add(base, r))); }, [&]() { return x; })),
      al_fx_sub(m, xav_bit(r)),
      al_fx_add(r, int64_t{1}),
      lim,
      base,
      x
    );
  }
}

/// Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
/// of `ws` (`(off . token)`) written.
// local
[[nodiscard]] AlMap xav_a64_csp_fm_store(AlMap fm, int64_t lo, int64_t hi, std::vector<AlVal> ws) {
  const auto m1 = [&]() -> AlVal {
    if (al_len(fm) < al_fx_sub(hi, lo)) {
      return al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
        if ((k < hi) && (al_fx_add(k, int64_t{8}) > lo)) {
          return m;
        } else {
          return al_put(m, k, t1);
        }
      }, AlMap{}, fm);
    } else {
      return xav_a64_csp_fm_del(fm, al_fx_sub(lo, int64_t{7}), hi);
    }
  }();
  return xav_list_fold(
    [=](AlMap m, auto w) -> AlMap {
      return al_put(m, al_head(w), al_tail(w));
    },
    m1,
    ws
  );
}

/// `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps).
// local
[[nodiscard]] AlMap xav_a64_csp_fm_del(AlMap m, int64_t k, int64_t hi) {
  if (k >= hi) {
    return m;
  } else {
    return xav_a64_csp_fm_del(
      al_if(al_has(m, k), [&]() { return al_del(m, k); }, [&]() { return m; }),
      al_fx_add(k, int64_t{1}),
      hi
    );
  }
}

/// State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
/// and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_store(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, int64_t o, std::vector<AlVal> cx) {
  const auto sp = xav_a64_csp_store_span(ins);
  const auto lo = al_fx_add(o, al_head(al_tail(sp)));
  const auto hi = al_fx_add(o, al_tail(al_tail(sp)));
  const auto op = al_head(ins);
  const auto fr = al_cons(al_sym("i"), al_fx_add(al_fx_mul(j, int64_t{64}), int64_t{62}));
  const auto ws = [&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x"))) {
      return al_list(al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), false)));
    } else if (al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-d"))) {
      return al_list(al_cons(lo, al_at(st, al_fx_add(int64_t{32}, xav_i1(ins)))));
    } else if (al_equal(xar_case_k, al_sym("stp-off"))) {
      return al_list(
        al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), false)),
        al_cons(al_fx_add(lo, int64_t{8}), xav_a64_csp_gtok(st, xav_i2(ins), false))
      );
    } else if (al_equal(xar_case_k, al_sym("stp-d-off"))) {
      return al_list(
        al_cons(lo, al_at(st, al_fx_add(int64_t{32}, xav_i1(ins)))),
        al_cons(al_fx_add(lo, int64_t{8}), al_at(st, al_fx_add(int64_t{32}, xav_i2(ins))))
      );
    } else if (al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("str-q"))) {
      const auto q = xav_a64_csp_qtok(
        al_at(st, al_fx_add(int64_t{32}, xav_i1(ins))),
        fr,
        al_at_c<2>(cx),
        al_at_c<6>(cx)
      );
      return al_list(al_cons(lo, q), al_cons(al_fx_add(lo, int64_t{8}), q));
    } else if (al_equal(xar_case_k, al_sym("stp-q-off"))) {
      const auto q1 = xav_a64_csp_qtok(
        al_at(st, al_fx_add(int64_t{32}, xav_i1(ins))),
        fr,
        al_at_c<2>(cx),
        al_at_c<6>(cx)
      );
      const auto q2 = xav_a64_csp_qtok(
        al_at(st, al_fx_add(int64_t{32}, xav_i2(ins))),
        fr,
        al_at_c<2>(cx),
        al_at_c<6>(cx)
      );
      return al_list(
        al_cons(lo, q1),
        al_cons(al_fx_add(lo, int64_t{8}), q1),
        al_cons(al_fx_add(lo, int64_t{16}), q2),
        al_cons(al_fx_add(lo, int64_t{24}), q2)
      );
    } else {
      return xav_a64_csp_fresh_words(lo, hi, fr);
    }
  }();
  return al_put(st, int64_t{64}, xav_a64_csp_fm_store(al_at_c<64>(st), lo, hi, ws));
}

/// Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fresh_words(int64_t lo, int64_t hi, auto fr) {
  if (((al_fx_sub(int64_t{0}, lo) & int64_t{7}) == int64_t{0}) &&
    (al_fx_sub(hi, lo) >= int64_t{8})) {
    return std::vector<AlVal>{al_cons(lo, fr)};
  } else {
    return {};
  }
}

/// State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
/// register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
/// root registers and the GC footprint (`nn` slots) turns stale.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_call(std::vector<AlVal> st, int64_t j, int64_t g, int64_t f, bool sp_p, AlVal vt, int64_t nn, AlMap raw) {
  const auto s1 = xav_a64_csp_clob_range(st, int64_t{0}, int64_t{19}, g, j);
  const auto s2a = al_put(xav_a64_csp_clob_range(
    xav_a64_csp_clob_range(s1, int64_t{32}, int64_t{40}, al_fx_add(int64_t{32}, f), j),
    int64_t{48},
    int64_t{64},
    int64_t{0},
    j
  ), int64_t{30}, al_sym("clob"));
  const auto td = ((sp_p && al_is_map(vt)) ? al_sym("stale") : al_sym("clob"));
  const auto s2 = al_put(s2a, int64_t{64}, al_put(al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
    return al_put(m, k, al_if((k >= int64_t{1000000}), [&]() { return td; }, [&]() { return t1; }));
  }, AlMap{}, al_at_c<64>(s2a)), int64_t{1000000}, td));
  if (sp_p && al_is_map(vt)) {
    return xav_a64_csp_stale(s2, vt, nn, raw);
  } else {
    return s2;
  }
}

/// `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
/// token per result register).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_clob_range(std::vector<AlVal> st, int64_t r, int64_t e, int64_t keep, int64_t j) {
  if (r >= e) {
    return st;
  } else {
    return xav_a64_csp_clob_range(
      al_put(st, r, al_if((r < keep), [&]() { return al_cons(al_sym("i"), al_fx_add(al_fx_mul(j, int64_t{64}), r)); }, [&]() { return al_sym("clob"); })),
      al_fx_add(r, int64_t{1}),
      e,
      keep,
      j
    );
  }
}

/// True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
/// class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
/// which all its names share, stay a raw word).
// local
[[nodiscard]] bool xav_a64_csp_val_tok_p(auto x, AlMap vt, AlMap raw) {
  return ((!(al_is_pair(x) && al_eq(al_head(x), al_sym("f0")))) &&
    al_truthy(xav_list_fold(
      [=](bool acc, auto nm) -> bool {
        return (acc || al_equal(al_map_get_or(vt, nm, "val"), "val"));
      },
      nullptr,
      xav_a64_csp_tnames(x)
    )) &&
    (!(al_truthy(xav_list_fold(
      [=](bool acc, auto nm) -> bool {
        return (acc || al_has(raw, nm));
      },
      nullptr,
      xav_a64_csp_tnames(x)
    )))));
}

/// Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
/// `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
/// updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_stale(std::vector<AlVal> st, AlMap vt, int64_t nn, AlMap raw) {
  const auto s1 = xav_a64_csp_stale_regs(st, vt, int64_t{23}, int64_t{26}, raw);
  const auto s2 = xav_a64_csp_stale_dp_regs(
    xav_a64_csp_stale_regs(s1, vt, int64_t{32}, int64_t{64}, raw),
    int64_t{19},
    int64_t{23}
  );
  return al_put(s2, int64_t{64}, al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
    return al_put(m, k, [&]() -> AlVal {
      if (al_truthy(xav_a64_csp_stale_tok_p(t1, vt, raw)) &&
        (!(xav_a64_csp_in_fp_p(k, nn))) &&
        (k < int64_t{1000000})) {
        return al_sym("stale");
      } else {
        return t1;
      }
    }());
  }, AlMap{}, al_at_c<64>(s2)));
}

/// `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_stale_regs(std::vector<AlVal> st, AlMap vt, int64_t r, int64_t e, AlMap raw) {
  if (r >= e) {
    return st;
  } else if (al_truthy(xav_a64_csp_stale_tok_p(al_at(st, r), vt, raw))) {
    return xav_a64_csp_stale_regs(
      al_put(st, r, al_sym("stale")),
      vt,
      al_fx_add(r, int64_t{1}),
      e,
      raw
    );
  } else {
    return xav_a64_csp_stale_regs(st, vt, al_fx_add(r, int64_t{1}), e, raw);
  }
}

/// State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
/// ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
/// xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step_raw(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> cx) {
  const auto op = al_head(ins);
  const auto d = xav_i1(ins);
  const auto fr = al_cons(al_sym("i"), al_fx_add(al_fx_mul(j, int64_t{64}), int64_t{63}));
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("lbl"))) {
    if (al_is_null(al_at_c<2>(cx))) {
      return st;
    } else {
      return al_put(al_put(st, int64_t{16}, al_sym("clob")), int64_t{17}, al_sym("clob"));
    }
  } else if (al_equal(xar_case_k, al_sym("mov-rr"))) {
    if (al_equal(d, int64_t{29}) && al_equal(xav_i2(ins), int64_t{31})) {
      return al_put(al_put(st, int64_t{29}, al_cons(al_sym("f"), int64_t{0})), int64_t{31}, al_cons(al_sym("f"), int64_t{0}));
    } else if (al_equal(d, int64_t{31})) {
      return al_put(st, int64_t{31}, xav_a64_csp_gtok(st, xav_i2(ins), true));
    } else {
      return xav_a64_csp_gset(st, d, xav_a64_csp_gtok(st, xav_i2(ins), true));
    }
  } else if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i"))) {
    const auto k = al_if(al_truthy(al_member(op, sexp(al_sym("add-i12"), al_sym("sub-i12")))), [&]() { return al_fx_mul(xav_i3(ins), int64_t{4096}); }, [&]() { return xav_i3(ins); });
    const auto src = xav_a64_csp_gtok(st, xav_i2(ins), true);
    const auto x0 = xav_a64_csp_tadd(
      src,
      al_if(al_truthy(al_member(op, sexp(al_sym("sub-i"), al_sym("sub-i12"), al_sym("subs-i")))), [&]() { return al_fx_sub(int64_t{0}, k); }, [&]() { return k; }),
      fr
    );
    const auto x = [&]() -> AlVal {
      if (al_equal(x0, fr) &&
        ((k & int64_t{7}) == int64_t{0}) &&
        al_truthy(xav_a64_csp_tag0_p(src, al_at_c<6>(cx)))) {
        return al_sym("tag0");
      } else if (al_equal(x0, fr) && al_truthy(xav_a64_csp_ptr_src_p(src, al_at_c<2>(cx), al_at_c<6>(cx)))) {
        return al_cons(al_sym("dp"), al_tail(fr));
      } else {
        return x0;
      }
    }();
    if (al_equal(d, int64_t{31})) {
      return al_put(st, int64_t{31}, x);
    } else {
      return xav_a64_csp_gset(st, d, x);
    }
  } else if (al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("adds-r")) || al_equal(xar_case_k, al_sym("subs-r"))) {
    const auto a = xav_a64_csp_gtok(st, xav_i2(ins), false);
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), false);
    const auto x0 = xav_a64_csp_tadd_r(
      a,
      b,
      al_truthy(al_member(op, sexp(al_sym("sub-r"), al_sym("subs-r")))),
      fr,
      al_at_c<6>(cx)
    );
    const auto x = [&]() -> AlVal {
      if (al_equal(x0, fr) &&
        (al_truthy(xav_a64_csp_ptr_src_p(a, al_at_c<2>(cx), al_at_c<6>(cx))) ||
          al_truthy(xav_a64_csp_ptr_src_p(b, al_at_c<2>(cx), al_at_c<6>(cx))))) {
        return al_cons(al_sym("dp"), al_tail(fr));
      } else {
        return x0;
      }
    }();
    return xav_a64_csp_gset(st, d, x);
  } else if (al_equal(xar_case_k, al_sym("mul"))) {
    const auto a = xav_a64_csp_gtok(st, xav_i2(ins), false);
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), false);
    if ((!xav_a64_csp_frame_tok_p(a)) &&
      (!xav_a64_csp_frame_tok_p(b)) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(a))) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(b))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(a, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(b, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      (al_truthy(xav_a64_csp_tag0_p(a, al_at_c<6>(cx))) ||
        al_truthy(xav_a64_csp_tag0_p(b, al_at_c<6>(cx))))) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("adr-ldr-x"))) {
    const auto sym = xav_i2(ins);
    if (al_equal(sym, "rt_val_t")) {
      return xav_a64_csp_gset(st, d, al_cons(al_sym("k"), int64_t{15}));
    } else if (al_is_str(sym) &&
      (al_equal(sym, "rt_val_empty_str") ||
        al_truthy(xav_str_starts_with_p(sym, "xsym_")) ||
        al_truthy(xav_str_starts_with_p(sym, "xq_")) ||
        al_truthy(xav_str_starts_with_p(sym, "xbig_")))) {
      return xav_a64_csp_gset(st, d, al_sym("gcok"));
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("adr-lbl-add"))) {
    const auto sym = xav_i2(ins);
    if (al_is_str(sym) &&
      al_truthy(xav_str_starts_with_p(sym, "xstr_")) &&
      al_equal(xav_i3(ins), int64_t{2})) {
      return xav_a64_csp_gset(st, d, al_sym("gcok"));
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("movz"))) {
    return xav_a64_csp_gset(
      st,
      d,
      al_cons(al_sym("k"), al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins))))
    );
  } else if (al_equal(xar_case_k, al_sym("movn"))) {
    return xav_a64_csp_gset(
      st,
      d,
      al_cons(al_sym("k"), al_fx_sub(int64_t{-1}, al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins)))))
    );
  } else if (al_equal(xar_case_k, al_sym("ubfm"))) {
    const auto c = xav_a64_csp_gtok(st, xav_i2(ins), false);
    if ((!xav_a64_csp_frame_tok_p(c)) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(c))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(c, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i3(ins) == al_fx_add(xav_i4(ins), int64_t{1})) &&
      (xav_i4(ins) <= int64_t{60})) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("csel"))) {
    return xav_a64_csp_gset(
      st,
      d,
      xav_a64_csp_csel_tok(
        xav_a64_csp_gtok(st, xav_i2(ins), false),
        xav_a64_csp_gtok(st, xav_i3(ins), false),
        al_at_c<6>(cx)
      )
    );
  } else if (al_equal(xar_case_k, al_sym("csneg"))) {
    const auto a = xav_a64_csp_gtok(st, xav_i2(ins), false);
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), false);
    if ((!xav_a64_csp_frame_tok_p(b)) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(b))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(b, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      al_truthy(xav_a64_csp_tag0_p(b, al_at_c<6>(cx)))) {
      return xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(a, al_sym("tag0"), al_at_c<6>(cx)));
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("sub-r-lsl")) || al_equal(xar_case_k, al_sym("eor-r-lsl")) || al_equal(xar_case_k, al_sym("and-r-lsl"))) {
    const auto a = xav_a64_csp_gtok(st, xav_i2(ins), false);
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), false);
    const auto sh = xav_i4(ins);
    if ((!xav_a64_csp_frame_tok_p(a)) &&
      (!xav_a64_csp_frame_tok_p(b)) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(a))) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(b))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(a, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(b, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      al_truthy(fixnump(sh)) &&
      (sh >= int64_t{0}) &&
      (sh < int64_t{64})) {
      if ((al_eq(op, al_sym("add-r-lsl")) || al_eq(op, al_sym("sub-r-lsl"))) &&
        al_is_pair(a) &&
        al_eq(al_head(a), al_sym("k")) &&
        al_is_pair(b) &&
        al_eq(al_head(b), al_sym("k")) &&
        (sh < int64_t{60})) {
        return xav_a64_csp_gset(
          st,
          d,
          al_cons(al_sym("k"), al_if(al_eq(op, al_sym("add-r-lsl")), [&]() { return al_fx_add(al_tail(a), al_shl(al_tail(b), sh)); }, [&]() { return al_fx_sub(al_tail(a), al_shl(al_tail(b), sh)); }))
        );
      } else if (((sh >= int64_t{3}) || al_truthy(xav_a64_csp_tag0_p(b, al_at_c<6>(cx)))) &&
        (al_eq(op, al_sym("and-r-lsl")) || al_truthy(xav_a64_csp_tag0_p(a, al_at_c<6>(cx))))) {
        return xav_a64_csp_gset(st, d, al_sym("tag0"));
      } else {
        return xav_a64_csp_step_mem(st, ins, j, cx);
      }
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm"))) {
    const auto c = xav_a64_csp_gtok(st, xav_i2(ins), false);
    if (al_eq(op, al_sym("and-bm")) &&
      (!xav_a64_csp_frame_tok_p(c)) &&
      (!al_truthy(xav_a64_csp_tc_tok_p(c))) &&
      (!(al_truthy(xav_a64_csp_ptr_src_p(c, al_at_c<2>(cx), al_at_c<6>(cx))))) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i3(ins) > int64_t{0}) &&
      (xav_i3(ins) <= int64_t{61}) &&
      (xav_i4(ins) < xav_i3(ins))) {
      return xav_a64_csp_gset(st, d, al_sym("tag0"));
    } else if (al_is_pair(c) &&
      al_eq(al_head(c), al_sym("k")) &&
      al_equal(xav_i3(ins), int64_t{0}) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i4(ins) >= int64_t{0}) &&
      (xav_i4(ins) < int64_t{60})) {
      const auto m = al_fx_sub(al_shl(int64_t{1}, al_fx_add(xav_i4(ins), int64_t{1})), int64_t{1});
      return xav_a64_csp_gset(
        st,
        d,
        al_cons(al_sym("k"), [&]() -> AlVal {
          const auto xar_case_k_2 = op;
          if (al_equal(xar_case_k_2, al_sym("and-bm"))) {
            return (al_tail(c) & m);
          } else if (al_equal(xar_case_k_2, al_sym("orr-bm"))) {
            return ((al_tail(c) & al_fx_sub(int64_t{-1}, m)) | m);
          } else {
            return (al_tail(c) ^ m);
          }
        }())
      );
    } else {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    }
  } else if (al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("madd")) || al_equal(xar_case_k, al_sym("msub")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("lslv"))) {
    const auto s1 = xav_a64_csp_step_tag0(st, ins, d, al_at_c<2>(cx), al_at_c<6>(cx));
    if (al_is_null(s1)) {
      return xav_a64_csp_step_mem(st, ins, j, cx);
    } else {
      return s1;
    }
  } else if (al_equal(xar_case_k, al_sym("movk"))) {
    const auto c = xav_a64_csp_gtok(st, d, false);
    return xav_a64_csp_gset(
      st,
      d,
      [&]() -> AlVal {
        if (al_is_pair(c) && al_eq(al_head(c), al_sym("k"))) {
          return al_cons(al_sym("k"), (al_fx_sub(al_tail(c), (al_tail(c) & al_shl(int64_t{65535}, al_fx_mul(int64_t{16}, xav_i3(ins))))) | al_shl(xav_i2(ins), al_fx_mul(int64_t{16}, xav_i3(ins)))));
        } else if (xav_a64_csp_frame_tok_p(c)) {
          return al_sym("fpu");
        } else if (al_truthy(xav_a64_csp_tc_tok_p(c))) {
          return al_sym("tcu");
        } else if (al_truthy(xav_a64_csp_ptr_src_p(c, al_at_c<2>(cx), al_at_c<6>(cx)))) {
          return al_cons(al_sym("dp"), al_tail(fr));
        } else {
          return fr;
        }
      }()
    );
  } else if (al_equal(xar_case_k, al_sym("fmov-dd"))) {
    return al_put(st, al_fx_add(int64_t{32}, d), al_at(st, al_fx_add(int64_t{32}, xav_i2(ins))));
  } else if (al_equal(xar_case_k, al_sym("fmov-xd"))) {
    return xav_a64_csp_gset(st, d, al_at(st, al_fx_add(int64_t{32}, xav_i2(ins))));
  } else if (al_equal(xar_case_k, al_sym("fmov-dx"))) {
    return al_put(st, al_fx_add(int64_t{32}, d), xav_a64_csp_gtok(st, xav_i2(ins), false));
  } else if (al_equal(xar_case_k, al_sym("v-dup-gpr"))) {
    return al_put(st, al_fx_add(int64_t{32}, xav_i2(ins)), [&]() -> AlVal {
      const auto c = xav_a64_csp_gtok(st, xav_i3(ins), false);
      if (al_is_pair(c) && al_eq(al_head(c), al_sym("k"))) {
        return c;
      } else if (xav_a64_csp_frame_tok_p(c)) {
        return al_sym("fpu");
      } else if (al_truthy(xav_a64_csp_tc_tok_p(c))) {
        return al_sym("tcu");
      } else if (al_truthy(xav_a64_csp_ptr_src_p(c, al_at_c<2>(cx), al_at_c<6>(cx)))) {
        return al_cons(al_sym("dp"), al_tail(fr));
      } else {
        return fr;
      }
    }());
  } else if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr"))) {
    const auto ci = al_map_get_or(al_at_c<1>(cx), j, al_list(int64_t{8}, int64_t{8}, true));
    const auto s3 = xav_a64_csp_step_call(
      st,
      j,
      al_nth(int64_t{0}, ci),
      al_nth(int64_t{1}, ci),
      al_truthy(al_nth(int64_t{2}, ci)),
      al_at_c<2>(cx),
      al_at_c<3>(cx),
      al_narrow<AlMap>(al_map_get_or(al_at_c<5>(cx), j, AlMap{}))
    );
    if (al_eq(op, al_sym("bl")) && al_truthy(xav_a64_csp_rt_val_ret_p(xav_i1(ins)))) {
      return al_put(s3, int64_t{0}, al_sym("gcok"));
    } else {
      return s3;
    }
  } else if (al_equal(xar_case_k, al_sym("stp-pre"))) {
    return xav_a64_csp_step_stp_pre(st, ins);
  } else if (al_equal(xar_case_k, al_sym("ldp-post"))) {
    return xav_a64_csp_step_ldp_post(st, ins, j, cx);
  } else if (al_equal(xar_case_k, al_sym("add-ext")) || al_equal(xar_case_k, al_sym("sub-ext"))) {
    if (al_equal(d, int64_t{31})) {
      return al_put(st, int64_t{31}, xav_a64_csp_tadd_r(
        xav_a64_csp_gtok(st, xav_i2(ins), true),
        xav_a64_csp_gtok(st, xav_i3(ins), false),
        al_eq(op, al_sym("sub-ext")),
        al_sym("unk"),
        al_at_c<6>(cx)
      ));
    } else {
      const auto src = xav_a64_gpr_val_read_mask(ins);
      return xav_a64_csp_write_fresh(
        st,
        xav_a64_gpr_write_mask(ins),
        int64_t{0},
        j,
        src,
        al_truthy(xav_a64_csp_mask_ptr_p(st, src, int64_t{0}, al_at_c<2>(cx), al_at_c<6>(cx)))
      );
    }
  } else {
    return xav_a64_csp_step_mem(st, ins, j, cx);
  }
}

/// State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
/// into the slot (the anchor of an identity-class root first drops the name from every older copy).
/// An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
/// that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
/// register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
/// claim is dropped (conservative: the claimed value is then just not held there).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_step(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> cx) {
  const auto s0 = xav_a64_csp_step_raw(st, ins, j, cx);
  const auto nm = al_map_get_or(al_at_c<4>(cx), j, nullptr);
  const auto s1 = [&]() -> AlVal {
    if (al_is_null(nm)) {
      return s0;
    } else {
      return xav_list_fold(
        [=](std::vector<AlVal> s, auto pr) -> std::vector<AlVal> {
          return xav_a64_csp_subst_tok(
            xav_a64_csp_kill(s, al_tail(al_tail(pr)), al_at_c<6>(cx)),
            al_head(pr),
            al_tail(pr)
          );
        },
        s0,
        nm
      );
    }
  }();
  return xav_list_fold(
    [=](std::vector<AlVal> s, auto d) -> std::vector<AlVal> {
      const auto sl = al_head(al_tail(d));
      const auto src = xav_a64_csp_copy_src(st, ins, sl);
      const auto tk = [&]() -> AlVal {
        if (al_truthy(xav_a64_csp_tag0_p(al_at(s0, sl), al_at_c<6>(cx))) &&
          al_is_pair(al_head(d)) &&
          al_truthy(al_member(al_head(al_head(d)), sexp(al_sym("v"), al_sym("w"))))) {
          return al_cons(al_sym("f0"), al_tail(al_head(d)));
        } else {
          return al_head(d);
        }
      }();
      if (xav_a64_csp_frame_tok_p(al_at(s0, sl)) || al_truthy(xav_a64_csp_tc_tok_p(al_at(s0, sl)))) {
        return s;
      } else if (al_is_pair(xav_a64_csp_tnames(src))) {
        return s;
      } else if (al_is_pair(src) && al_eq(al_head(src), al_sym("i"))) {
        return xav_a64_csp_subst_tok(
          al_put(xav_a64_csp_kill_if(s, al_tail(al_head(d)), al_tail(al_tail(d)), al_at_c<6>(cx)), sl, tk),
          src,
          tk
        );
      } else {
        return al_put(xav_a64_csp_kill_if(s, al_tail(al_head(d)), al_tail(al_tail(d)), al_at_c<6>(cx)), sl, tk);
      }
    },
    s1,
    al_map_get_or(al_at_c<0>(cx), j, nullptr)
  );
}

/// `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
/// instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_kill(std::vector<AlVal> st, auto nm, AlMap gcs) {
  const auto rn = [=](auto x) -> AlVal {
    if (xav_a64_csp_tok_has_p(x, nm)) {
      const auto r = xav_a64_csp_tmk(
        al_head(x),
        xav_list_fold(
          [=](std::vector<AlVal> a, auto n) -> std::vector<AlVal> {
            if (al_equal(n, nm)) {
              return a;
            } else {
              return al_cons(n, a);
            }
          },
          nullptr,
          xav_a64_csp_tnames(x)
        )
      );
      if (!(al_eq(r, al_sym("unk")))) {
        return r;
      } else if (xav_a64_csp_gc_safe_p(x, gcs)) {
        return al_sym("gcok");
      } else {
        return al_sym("unk");
      }
    } else {
      return x;
    }
  };
  const auto s1 = xav_a64_csp_st_map_regs(st, int64_t{0}, rn);
  const auto m0 = al_at_c<64>(s1);
  const auto m1 = al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
    const auto t2 = rn(t1);
    if (al_eq(t2, t1)) {
      return m;
    } else {
      return al_put(m, k, t2);
    }
  }, m0, m0);
  if (al_eq(m1, m0)) {
    return s1;
  } else {
    return al_put(s1, int64_t{64}, m1);
  }
}

/// `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
/// anchor names the same bits).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_kill_if(std::vector<AlVal> st, auto nm, auto kill_p, AlMap gcs) {
  if (al_truthy(kill_p)) {
    return xav_a64_csp_kill(st, nm, gcs);
  } else {
    return st;
  }
}

/// `st` with every word holding token `from` set to `to`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_subst_tok(std::vector<AlVal> st, auto from, auto to) {
  const auto rn = [=](auto x) -> AlVal {
    if (al_equal(x, from)) {
      return to;
    } else {
      return x;
    }
  };
  const auto s1 = xav_a64_csp_st_map_regs(st, int64_t{0}, rn);
  const auto m0 = al_at_c<64>(s1);
  const auto m1 = al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
    const auto t2 = rn(t1);
    if (al_eq(t2, t1)) {
      return m;
    } else {
      return al_put(m, k, t2);
    }
  }, m0, m0);
  if (al_eq(m1, m0)) {
    return s1;
  } else {
    return al_put(s1, int64_t{64}, m1);
  }
}

/// Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
/// load through a frame address (a reload); nil for any other instruction.
// local
[[nodiscard]] AlVal xav_a64_csp_copy_src(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t sl) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("mov-rr"))) {
    return xav_a64_csp_gtok(st, xav_i2(ins), true);
  } else if (al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("fmov-dd"))) {
    return al_at(st, al_fx_add(int64_t{32}, xav_i2(ins)));
  } else if (al_equal(xar_case_k, al_sym("fmov-dx"))) {
    return xav_a64_csp_gtok(st, xav_i2(ins), false);
  } else if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d"))) {
    const auto b = xav_a64_csp_gtok(st, xav_i2(ins), true);
    if (al_is_pair(b) && al_eq(al_head(b), al_sym("f")) && al_truthy(fixnump(xav_i3(ins)))) {
      return al_map_get_or(al_at_c<64>(st), al_fx_add(al_tail(b), al_head(al_tail(xav_a64_csp_load_span(ins)))), al_at(st, int64_t{65}));
    } else {
      return nullptr;
    }
  } else if (al_equal(xar_case_k, al_sym("ldp-off"))) {
    const auto b = xav_a64_csp_gtok(st, xav_i3(ins), true);
    if (al_is_pair(b) && al_eq(al_head(b), al_sym("f")) && al_truthy(fixnump(xav_i4(ins)))) {
      const auto lo = al_fx_add(al_tail(b), al_head(al_tail(xav_a64_csp_load_span(ins))));
      if (al_equal(sl, xav_i1(ins))) {
        return al_map_get_or(al_at_c<64>(st), lo, al_at(st, int64_t{65}));
      } else if (al_equal(sl, xav_i2(ins))) {
        return al_map_get_or(al_at_c<64>(st), al_fx_add(lo, int64_t{8}), al_at(st, int64_t{65}));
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

/// Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_leaders(std::vector<AlVal> v, int64_t i, int64_t n, bool prev_br, std::vector<AlVal> acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ld = al_or(
      (i == int64_t{0}),
      [&]() -> AlVal {
        return al_or(prev_br, [&]() -> AlVal { return al_eq(al_head(al_at(v, i)), al_sym("lbl")); });
      }
    );
    return xav_a64_csp_leaders(
      v,
      al_fx_add(i, int64_t{1}),
      n,
      xav_a64_csp_br_p(al_at(v, i)),
      al_if(al_truthy(ld), [&]() { return al_cons(i, acc); }, [&]() { return acc; })
    );
  }
}

/// Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
/// (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
/// manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
/// (the labels a block without predecessors may still be entered through).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_cfg(std::vector<AlVal> v, AlVal jl) {
  const auto n = al_len(v);
  const auto sv = al_vec_from_list(xav_a64_csp_leaders(v, int64_t{0}, n, false, {}));
  const auto nb = al_len(sv);
  const auto ev = al_vec_from_list(xav_a64_csp_ends(sv, int64_t{1}, nb, n, {}));
  const auto bo = xav_a64_csp_range_vec(xav_a64_csp_blk_ranges(sv, ev, al_fx_sub(nb, int64_t{1}), {}), n);
  const auto lm = xav_a64_csp_lbl_map(v, int64_t{0}, n, AlMap{});
  const auto su = al_vec_from_list(xav_a64_csp_succ_list(v, sv, ev, bo, lm, jl, int64_t{0}, nb, {}));
  return std::vector<AlVal>{
    sv,
    ev,
    bo,
    su,
    al_vec_from_list(xav_a64_csp_map_list(
      xav_a64_csp_preds(su, int64_t{0}, nb, {}),
      al_fx_sub(nb, int64_t{1}),
      nullptr,
      {}
    )),
    xav_a64_csp_atoms(jl, xav_a64_csp_op_atoms(v, int64_t{0}, n, {})),
  };
}

/// `m` with every atom of the operands of the non-label instructions of v[i, n).
// local
[[nodiscard]] AlMap xav_a64_csp_op_atoms(std::vector<AlVal> v, int64_t i, int64_t n, AlMap m) {
  if (i >= n) {
    return m;
  } else if (al_eq(al_head(al_at(v, i)), al_sym("lbl"))) {
    return xav_a64_csp_op_atoms(v, al_fx_add(i, int64_t{1}), n, m);
  } else {
    return xav_a64_csp_op_atoms(
      v,
      al_fx_add(i, int64_t{1}),
      n,
      xav_a64_csp_atoms(al_tail(al_at(v, i)), m)
    );
  }
}

/// `m` with every string and fixnum atom of the tree `x`.
// local
[[nodiscard]] AlMap xav_a64_csp_atoms(auto x, AlMap m) {
  if (al_is_str(x) || al_truthy(fixnump(x))) {
    return al_put(m, x, true);
  } else if (al_is_pair(x)) {
    return xav_a64_csp_atoms(al_tail(x), xav_a64_csp_atoms(al_head(x), m));
  } else {
    return m;
  }
}

/// Block end indices (exclusive): the next leader, `n` for the last block.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ends(std::vector<AlVal> sv, int64_t i, int64_t nb, int64_t n, std::vector<AlVal> acc) {
  if (i > nb) {
    return al_reverse(acc);
  } else {
    return xav_a64_csp_ends(
      sv,
      al_fx_add(i, int64_t{1}),
      nb,
      n,
      al_cons(al_if((i < nb), [&]() { return al_at(sv, i); }, [&]() { return n; }), acc)
    );
  }
}

/// Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_blk_ranges(std::vector<AlVal> sv, std::vector<AlVal> ev, int64_t b, std::vector<AlVal> acc) {
  if (b < int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_blk_ranges(
      sv,
      ev,
      al_fx_sub(b, int64_t{1}),
      al_cons(al_list(al_at(sv, b), al_at(ev, b), b), acc)
    );
  }
}

/// Successor lists of blocks [b, nb).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_succ_list(std::vector<AlVal> v, std::vector<AlVal> sv, std::vector<AlVal> ev, std::vector<AlVal> bo, AlMap lm, AlVal jl, int64_t b, int64_t nb, std::vector<AlVal> acc) {
  if (b >= nb) {
    return al_reverse(acc);
  } else {
    const auto li = al_at(v, al_fx_sub(al_at(ev, b), int64_t{1}));
    const auto tgt = xav_a64_csp_br_tgt(li);
    const auto ti = al_if(al_is_null(tgt), [&]() { return int64_t{-1}; }, [&]() { return al_map_get_or(lm, tgt, int64_t{-1}); });
    const auto s1 = al_if((xav_a64_csp_uncond_p(li) || (al_fx_add(b, int64_t{1}) >= nb)), [&]() { return nullptr; }, [&]() { return al_list(al_fx_add(b, int64_t{1})); });
    const auto s2 = al_if((ti >= int64_t{0}), [&]() { return al_cons(al_at(bo, ti), s1); }, [&]() { return s1; });
    const auto s3 = [&]() -> AlVal {
      if (al_eq(al_head(li), al_sym("br"))) {
        return xav_list_fold(
          [=](std::vector<AlVal> a, auto l) -> std::vector<AlVal> {
            if (al_has(lm, l)) {
              return al_cons(al_at(bo, al_get(lm, l)), a);
            } else {
              return a;
            }
          },
          s2,
          xav_a64_csp_br_table(v, al_fx_sub(al_at(ev, b), int64_t{2}), al_at(sv, b), jl)
        );
      } else {
        return s2;
      }
    }();
    return xav_a64_csp_succ_list(
      v,
      sv,
      ev,
      bo,
      lm,
      jl,
      al_fx_add(b, int64_t{1}),
      nb,
      al_cons(s3, acc)
    );
  }
}

/// Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
/// label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_br_table(std::vector<AlVal> v, int64_t j, int64_t s, AlVal jl) {
  if (j < s) {
    return xav_a64_csp_jt_lbls(jl, {});
  } else if (al_truthy(al_member(al_head(al_at(v, j)), sexp(al_sym("adr-lbl"), al_sym("adr-lbl-add")))) &&
    al_is_str(xav_i2(al_at(v, j)))) {
    const auto t1 = xav_list_fold(
      [=](auto acc, auto tb) -> AlVal {
        if (al_is_null(acc) && al_is_pair(tb) && al_equal(al_head(tb), xav_i2(al_at(v, j)))) {
          return tb;
        } else {
          return acc;
        }
      },
      nullptr,
      al_if(al_is_pair(jl), [&]() { return jl; }, [&]() { return nullptr; })
    );
    if (al_is_pair(t1)) {
      return xav_a64_csp_jt_lbls(al_tail(t1), {});
    } else {
      return xav_a64_csp_jt_lbls(jl, {});
    }
  } else {
    return xav_a64_csp_br_table(v, al_fx_sub(j, int64_t{1}), s, jl);
  }
}

/// Predecessor lists (a `bid -> list` map) from the successor lists.
// local
[[nodiscard]] AlMap xav_a64_csp_preds(std::vector<AlVal> su, int64_t b, int64_t nb, AlMap pm) {
  if (b >= nb) {
    return pm;
  } else {
    return xav_a64_csp_preds(
      su,
      al_fx_add(b, int64_t{1}),
      nb,
      xav_list_fold(
        [=](AlMap p, auto s) -> AlMap {
          return al_put(p, s, al_cons(b, al_map_get_or(p, s, nullptr)));
        },
        pm,
        al_at(su, b)
      )
    );
  }
}

/// Local labels named by the entry's jump-table manifests (any string inside them).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_jt_lbls(AlVal x, std::vector<AlVal> acc) {
  if (al_is_str(x)) {
    return al_cons(x, acc);
  } else if (al_is_pair(x)) {
    return xav_a64_csp_jt_lbls(al_tail(x), xav_a64_csp_jt_lbls(al_head(x), acc));
  } else {
    return acc;
  }
}

/// Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
/// `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
/// arguments of the owner block's edge to `bid`
/// become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
/// chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
/// edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
/// owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
/// such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
/// registers become the parameters.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_ren(std::vector<AlVal> ax, AlVal o, int64_t bid, auto tw) {
  const auto af = al_at_c<0>(ax);
  if (al_is_null(o) && (bid == int64_t{0})) {
    return std::vector<AlVal>{al_at_c<1>(ax)};
  } else if (al_is_null(o)) {
    const auto ch = xav_a64_csp_edge_path(ax, int64_t{0}, bid, int64_t{4});
    if (al_eq(ch, al_sym("none"))) {
      return {};
    } else {
      return ch;
    }
  } else if (!(al_is_vec(o) &&
    (!al_truthy(al_at_c<3>(o))) &&
    al_truthy([&]() -> AlVal {
      const auto ni = al_len(al_at_c<6>(al_at(al_at_c<10>(af), al_at_c<0>(o))));
      return ((!(al_at_c<0>(o) == bid)) ||
        (al_at_c<1>(o) == ni) ||
        xav_a64_csp_empty_between_p(
          al_at_c<4>(ax),
          al_at_c<0>(o),
          al_fx_add(al_at_c<1>(o), int64_t{1}),
          al_fx_add(ni, int64_t{1})
        ));
    }()))) {
    return {};
  } else {
    const auto ch = xav_a64_csp_edge_path(ax, al_at_c<0>(o), bid, int64_t{4});
    const auto es = al_at(al_at_c<7>(af), al_at_c<0>(o));
    const auto one = (al_eq(ch, al_sym("none")) &&
      al_is_pair(es) &&
      al_is_null(al_tail(es)) &&
      (!(al_equal(tw, o))));
    if (!(al_eq(ch, al_sym("none")))) {
      return ch;
    } else if (al_truthy(one)) {
      const auto c2 = xav_a64_csp_edge_path(ax, al_at_c<0>(o), al_head(al_head(es)), int64_t{4});
      if (al_eq(c2, al_sym("none"))) {
        return {};
      } else {
        return c2;
      }
    } else {
      return xav_a64_csp_pred_edge_ren(ax, al_at_c<0>(o), bid);
    }
  }
}

/// Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
/// blocks (breadth first, each block once), or `none`.
// local
[[nodiscard]] AlVal xav_a64_csp_edge_path(std::vector<AlVal> ax, int64_t x, int64_t bid, [[maybe_unused]] int64_t fuel) {
  return xav_a64_csp_edge_paths(ax, x, bid);
}

/// Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
/// block to `(parent . edge-args)`, `k` blocks visited).
// local
[[nodiscard]] AlVal xav_a64_csp_edge_bfs(std::vector<AlVal> ax, int64_t bid, std::vector<AlVal> cur, std::vector<AlVal> nxt, AlMap par, int64_t k) {
  if (al_list_empty(cur) && al_list_empty(nxt)) {
    return al_sym("none");
  } else if (al_list_empty(cur)) {
    return xav_a64_csp_edge_bfs(ax, bid, al_reverse(nxt), {}, par, k);
  } else if (k > int64_t{256}) {
    return al_sym("none");
  } else {
    const auto af = al_at_c<0>(ax);
    const auto u = al_head(cur);
    const auto es = al_at(al_at_c<7>(af), u);
    const auto hit = xav_a64_csp_alist(bid, es);
    if (al_is_pair(hit)) {
      return xav_a64_csp_edge_chain(
        ax,
        par,
        u,
        std::vector<AlVal>{xav_a64_csp_edges_ren(ax, es, bid)}
      );
    } else {
      const auto r = xav_list_fold(
        [=](auto acc, auto e2) -> AlVal {
          if (al_has(al_head(acc), al_head(e2)) ||
            (!(xav_a64_csp_codeless_p(ax, al_head(e2), int64_t{0})))) {
            return acc;
          } else {
            return al_cons(al_put(al_head(acc), al_head(e2), al_cons(u, al_tail(e2))), al_cons(al_head(e2), al_tail(acc)));
          }
        },
        al_cons(par, nxt),
        es
      );
      return xav_a64_csp_edge_bfs(
        ax,
        bid,
        al_tail(cur),
        al_tail(r),
        al_head(r),
        al_fx_add(k, int64_t{1})
      );
    }
  }
}

/// True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
/// branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
/// is the jump a threaded branch skips (no data effect lies on the skipped path).
// local
[[nodiscard]] bool xav_a64_csp_codeless_p(std::vector<AlVal> ax, int64_t bid, int64_t i) {
  const auto ni = al_len(al_at_c<6>(al_at(al_at_c<10>(al_at_c<0>(ax)), bid)));
  const auto h = al_map_get_or(al_at_c<4>(ax), xav_a64_csp_pk(bid, i), nullptr);
  if (i > ni) {
    return true;
  } else if (al_is_pair(h) &&
    (!(xav_a64_csp_lbls_only_p(al_at_c<5>(ax), al_nth(int64_t{0}, h), al_nth(int64_t{1}, h))))) {
    return false;
  } else {
    return xav_a64_csp_codeless_p(ax, bid, al_fx_add(i, int64_t{1}));
  }
}

/// True when v[s, e) holds labels and unconditional `b` branches only.
// local
[[nodiscard]] bool xav_a64_csp_lbls_only_p(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return true;
  } else if (!(al_truthy(al_member(al_head(al_at(v, s)), sexp(al_sym("lbl"), al_sym("b")))))) {
    return false;
  } else {
    return xav_a64_csp_lbls_only_p(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
/// edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
/// a fresh word there, the branchless select of the two, `(sel . 0)`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edges_ren(std::vector<AlVal> ax, std::vector<AlVal> es, int64_t bid) {
  const auto ps = al_at_c<2>(al_at(al_at_c<10>(al_at_c<0>(ax)), bid));
  const auto n = xav_a64_csp_edges_to(es, bid, int64_t{0});
  const auto al = al_head(xav_list_fold(
    [=](auto acc, auto e) -> AlVal {
      if (!(al_head(e) == bid)) {
        return acc;
      } else if (!al_truthy(al_tail(acc))) {
        return al_cons(xav_a64_csp_arg_ren(al_tail(e), ps, al_head(acc), ax, (n == int64_t{1})), true);
      } else {
        return al_cons(xav_a64_csp_arg_ren(al_tail(e), ps, al_head(acc), ax, false), true);
      }
    },
    al_cons(nullptr, nullptr),
    es
  ));
  if (n > int64_t{1}) {
    return xav_a64_csp_add_sel_pairs(al);
  } else {
    return al;
  }
}

/// Number of the edges of `es` into block `bid`, plus `k`.
// local
[[nodiscard]] int64_t xav_a64_csp_edges_to(std::vector<AlVal> es, int64_t bid, int64_t k) {
  if (al_list_empty(es)) {
    return k;
  } else if (al_head(al_head(es)) == bid) {
    return xav_a64_csp_edges_to(al_tail(es), bid, al_fx_add(k, int64_t{1}));
  } else {
    return xav_a64_csp_edges_to(al_tail(es), bid, k);
  }
}

/// Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_edge_chain(std::vector<AlVal> ax, AlMap par, int64_t u, std::vector<AlVal> tail) {
  const auto p = al_map_get_or(par, u, al_cons(int64_t{-1}, nullptr));
  if (al_head(p) < int64_t{0}) {
    return tail;
  } else {
    return xav_a64_csp_edge_chain(
      ax,
      par,
      al_head(p),
      al_cons(xav_a64_csp_edges_ren(ax, al_at(al_at_c<7>(al_at_c<0>(ax)), al_head(p)), u), tail)
    );
  }
}

/// `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_rename_chain(std::vector<AlVal> st, std::vector<AlVal> chain, AlMap gcs) {
  return xav_list_fold(
    [=](std::vector<AlVal> s1, auto pairs) -> std::vector<AlVal> {
      return xav_a64_csp_rename(s1, al_narrow<std::vector<AlVal>>(pairs), gcs);
    },
    st,
    chain
  );
}

/// `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
/// argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
/// records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
/// argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
/// block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
/// GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_arg_ren(AlVal as, std::vector<AlVal> ps, std::vector<AlVal> acc, std::vector<AlVal> ax, bool uniq) {
  if ((!al_is_pair(as)) || al_list_empty(ps)) {
    return acc;
  } else {
    return xav_a64_csp_arg_ren(
      al_tail(as),
      al_tail(ps),
      [&]() -> AlVal {
        if (al_is_sym(al_head(as))) {
          const auto al = al_at_c<3>(ax);
          const auto fa = xav_a64_csp_root(al, al_str(al_head(as)), int64_t{16});
          const auto tp = xav_a64_csp_root(al, al_head(al_head(ps)), int64_t{16});
          const auto sl = al_map_get_or(al_at_c<6>(ax), al_head(al_head(ps)), int64_t{-1});
          const auto kw = al_map_get_or(al_at_c<9>(ax), fa, nullptr);
          const auto acc0 = al_if(al_truthy(fixnump(kw)), [&]() { return al_cons(al_cons(al_cons(al_sym("k"), kw), al_cons(al_sym("w"), tp)), acc); }, [&]() { return acc; });
          if ((!(sl == int64_t{-1})) && al_has(al_at_c<8>(ax), tp)) {
            const auto a1 = al_cons(al_cons(sl, al_cons(al_cons(al_sym("c"), al_at_c<8>(ax)), al_cons(al_sym("w"), tp))), al_cons(al_cons(sl, al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp))), al_cons(al_cons(sl, al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp))), acc0)));
            if (uniq) {
              return al_cons(al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp)), al_cons(al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp)), a1));
            } else {
              return a1;
            }
          } else if (!(sl == int64_t{-1})) {
            const auto a1 = al_cons(al_cons(sl, al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp))), al_cons(al_cons(sl, al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp))), acc0));
            if (uniq) {
              return al_cons(al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp)), al_cons(al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp)), a1));
            } else {
              return a1;
            }
          } else {
            return al_cons(al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp)), al_cons(al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp)), acc0));
          }
        } else {
          return acc;
        }
      }(),
      ax,
      uniq
    );
  }
}

/// Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
/// `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_param_ren(std::vector<AlVal> ps, int64_t g, int64_t f, std::vector<AlVal> acc, AlMap eqv) {
  if (al_list_empty(ps)) {
    return acc;
  } else {
    const auto ty = al_tail(al_head(ps));
    const auto fp_p = al_member(ty, sexp("f64", "f32"));
    const auto vec_p = al_equal(ty, "vec");
    const auto slot = [&]() -> AlVal {
      if (al_truthy(vec_p)) {
        return int64_t{-1};
      } else if (al_truthy(fp_p)) {
        if (f < int64_t{8}) {
          return al_fx_add(int64_t{32}, f);
        } else if (f < int64_t{16}) {
          return al_fx_add(int64_t{40}, f);
        } else {
          return int64_t{-1};
        }
      } else {
        if (g < int64_t{8}) {
          return g;
        } else {
          return int64_t{-1};
        }
      }
    }();
    return xav_a64_csp_param_ren(
      al_tail(ps),
      al_if((al_truthy(fp_p) || al_truthy(vec_p)), [&]() { return g; }, [&]() { return al_fx_add(g, int64_t{1}); }),
      al_if((al_truthy(fp_p) || al_truthy(vec_p)), [&]() { return al_fx_add(f, int64_t{1}); }, [&]() { return f; }),
      al_if((slot >= int64_t{0}), [&]() { return al_cons(al_cons(al_cons(al_sym("e"), slot), al_cons(al_sym("v"), xav_a64_csp_root(eqv, al_head(al_head(ps)), int64_t{16}))), acc); }, [&]() { return acc; }),
      eqv
    );
  }
}

/// Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
/// travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
/// stack at `[x29 + 16 + 8*(f - 16)]`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_param_tc(std::vector<AlVal> ps, int64_t g, int64_t f, int64_t e, std::vector<AlVal> acc, AlMap eqv) {
  if (al_list_empty(ps)) {
    return acc;
  } else {
    const auto ty = al_tail(al_head(ps));
    const auto fp_p = al_member(ty, sexp("f64", "f32"));
    const auto vec_p = al_equal(ty, "vec");
    const auto fpv = al_or(fp_p, [&]() -> AlVal { return vec_p; });
    const auto over_tc = [&]() -> AlVal {
      if (al_truthy(fp_p)) {
        return nullptr;
      } else if (al_truthy(vec_p)) {
        return (f >= int64_t{8});
      } else {
        return (g >= int64_t{8});
      }
    }();
    const auto tk = al_cons(al_sym("v"), xav_a64_csp_root(eqv, al_head(al_head(ps)), int64_t{16}));
    const auto acc1 = [&]() -> AlVal {
      if (al_truthy(fp_p) && (f >= int64_t{16})) {
        return al_cons(al_cons(al_fx_add(int64_t{16}, al_fx_mul(int64_t{8}, al_fx_sub(f, int64_t{16}))), tk), acc);
      } else if (al_truthy(over_tc) && (!al_truthy(vec_p))) {
        return al_cons(al_cons(xav_a64_csp_tc_key(al_fx_add(int64_t{512}, al_fx_mul(int64_t{8}, e))), tk), acc);
      } else {
        return acc;
      }
    }();
    return xav_a64_csp_param_tc(
      al_tail(ps),
      al_if(al_truthy(fpv), [&]() { return g; }, [&]() { return al_fx_add(g, int64_t{1}); }),
      al_if(al_truthy(fpv), [&]() { return al_fx_add(f, int64_t{1}); }, [&]() { return f; }),
      al_if(al_truthy(over_tc), [&]() { return al_fx_add(e, (al_truthy(vec_p) ? int64_t{2} : int64_t{1})); }, [&]() { return e; }),
      acc1,
      eqv
    );
  }
}

/// The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
/// while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
// local
[[nodiscard]] AlMap xav_a64_csp_tc_words(AlMap fm) {
  return al_map_fold([=](AlMap m, int64_t k, auto t1) -> AlMap {
    if ((k >= int64_t{1000000}) || (k >= int64_t{16})) {
      return al_put(m, k, t1);
    } else {
      return m;
    }
  }, AlMap{}, fm);
}

/// Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
/// clobbers them), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_tc_key(int64_t off) {
  if ((off >= int64_t{512}) && (off < int64_t{8704}) && ((off & int64_t{7}) == int64_t{0})) {
    return al_fx_add(int64_t{1000000}, off);
  } else {
    return int64_t{-1};
  }
}

/// In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
/// that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
/// loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
/// so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
// local
[[nodiscard]] AlVal xav_a64_csp_in_state(int64_t b, std::vector<AlVal> cfg, AlMap outs, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> v) {
  const auto s = al_at(al_at_c<0>(cfg), b);
  const auto e = al_at(al_at_c<1>(cfg), b);
  const auto ov = al_at_c<2>(ax);
  const auto tw = al_at(ov, s);
  const auto bid = [&]() -> AlVal {
    if (al_has(bstart, s)) {
      return al_get(bstart, s);
    } else if ((e == al_fx_add(s, int64_t{1})) &&
      al_eq(al_head(al_at(v, s)), al_sym("lbl")) &&
      al_has(bstart, e)) {
      return al_get(bstart, e);
    } else if (al_is_vec(tw)) {
      return al_at_c<0>(tw);
    } else {
      return int64_t{-1};
    }
  }();
  return xav_list_fold(
    [=](auto acc, auto p) -> AlVal {
      const auto o = al_map_get_or(outs, p, nullptr);
      if (al_is_null(o)) {
        return acc;
      } else {
        const auto o1 = xav_a64_csp_edge_refine(o, v, cfg, p, b, ax, bid);
        const auto ps = al_at(al_at_c<0>(cfg), p);
        const auto pe = al_at(al_at_c<1>(cfg), p);
        const auto dup_lbl = (al_has(bstart, s) &&
          (!(al_has(bstart, ps))) &&
          (pe == s) &&
          (pe == al_fx_add(ps, int64_t{1})) &&
          al_eq(al_head(al_at(v, ps)), al_sym("lbl")));
        const auto ch = [&]() -> AlVal {
          if ((bid >= int64_t{0}) && (!al_truthy(dup_lbl))) {
            return xav_a64_csp_edge_ren(
              ax,
              xav_a64_csp_edge_owner(cfg, ov, al_narrow<int64_t>(p), int64_t{4}),
              bid,
              tw
            );
          } else {
            return nullptr;
          }
        }();
        const auto r0 = [&]() -> AlVal {
          if (al_is_pair(ch)) {
            return xav_a64_csp_bad_sel_clob(
              o1,
              xav_a64_csp_rename_chain(o1, ch, al_at_c<8>(ax)),
              v,
              cfg,
              p,
              ch,
              al_at_c<8>(ax)
            );
          } else {
            return o1;
          }
        }();
        const auto r = al_if((bid >= int64_t{0}), [&]() { return xav_a64_csp_edge_mov_sync(r0, v, cfg, p); }, [&]() { return r0; });
        if (al_is_null(acc)) {
          return r;
        } else {
          return xav_a64_csp_st_join(al_narrow<std::vector<AlVal>>(acc), r, al_at_c<8>(ax));
        }
      }
    },
    [&]() -> AlVal {
      if (b == int64_t{0}) {
        const auto s0 = xav_a64_csp_rename(xav_a64_csp_st_entry(), al_at_c<1>(ax), al_at_c<8>(ax));
        return al_put(s0, int64_t{64}, xav_list_fold(
          [=](AlMap m, auto kt) -> AlMap {
            return al_put(m, al_head(kt), al_tail(kt));
          },
          al_at_c<64>(s0),
          al_at_c<7>(ax)
        ));
      } else {
        return nullptr;
      }
    }(),
    al_at(al_at_c<4>(cfg), b)
  );
}

/// AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
/// code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
/// most), else nil (the prologue).
// local
[[nodiscard]] AlVal xav_a64_csp_edge_owner(std::vector<AlVal> cfg, std::vector<AlVal> ov, int64_t p, int64_t k) {
  const auto o = xav_a64_csp_last_owner(
    ov,
    al_fx_sub(al_at(al_at_c<1>(cfg), p), int64_t{1}),
    al_at(al_at_c<0>(cfg), p)
  );
  const auto ps = al_at(al_at_c<4>(cfg), p);
  if (al_is_vec(o)) {
    return o;
  } else if ((k > int64_t{0}) && al_is_pair(ps) && al_is_null(al_tail(ps))) {
    return xav_a64_csp_edge_owner(cfg, ov, al_head(ps), al_fx_sub(k, int64_t{1}));
  } else {
    return nullptr;
  }
}

/// The owner of the last instruction of ov[s, j] with an AIR owner, or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_last_owner(std::vector<AlVal> ov, int64_t j, int64_t s) {
  if (j < s) {
    return nullptr;
  } else if (al_is_vec(al_at(ov, j))) {
    return al_at(ov, j);
  } else {
    return xav_a64_csp_last_owner(ov, al_fx_sub(j, int64_t{1}), s);
  }
}

/// Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_mid_ren(std::vector<AlVal> st, std::vector<AlVal> v, int64_t j, int64_t bid, std::vector<AlVal> ax) {
  const auto ch = xav_a64_csp_edge_ren(
    ax,
    al_at(al_at_c<2>(ax), al_fx_sub(j, int64_t{1})),
    bid,
    al_at(al_at_c<2>(ax), j)
  );
  if (al_is_pair(ch)) {
    return xav_a64_csp_bad_sel_clob_ins(
      st,
      xav_a64_csp_rename_chain(st, ch, al_at_c<8>(ax)),
      al_at(v, al_fx_sub(j, int64_t{1})),
      ch,
      al_at_c<8>(ax)
    );
  } else {
    return st;
  }
}

/// Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
/// `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_run_blk(std::vector<AlVal> v, int64_t j, int64_t e, std::vector<AlVal> st, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, int64_t s) {
  if (j >= e) {
    return st;
  } else {
    const auto bid = al_if((j > s), [&]() { return al_map_get_or(bstart, j, int64_t{-1}); }, [&]() { return int64_t{-1}; });
    const auto ins = al_at(v, j);
    if ((bid >= int64_t{0}) && al_eq(al_head(ins), al_sym("csneg"))) {
      const auto st1 = xav_a64_csp_step(st, ins, j, cx);
      const auto ch = xav_a64_csp_edge_ren(
        ax,
        al_at(al_at_c<2>(ax), al_fx_sub(j, int64_t{1})),
        bid,
        al_at(al_at_c<2>(ax), j)
      );
      const auto st2 = xav_a64_csp_rename_chain(st1, ch, al_at_c<8>(ax));
      const auto st3 = [&]() -> AlVal {
        if (al_is_pair(ch)) {
          return xav_a64_csp_bad_sel_clob_ins(
            st1,
            st2,
            al_at(v, al_fx_sub(j, int64_t{1})),
            ch,
            al_at_c<8>(ax)
          );
        } else {
          return st2;
        }
      }();
      return xav_a64_csp_run_blk(v, al_fx_add(j, int64_t{1}), e, st3, cx, ax, bstart, s);
    } else {
      const auto st1 = al_if((bid >= int64_t{0}), [&]() { return xav_a64_csp_mid_ren(st, v, j, bid, ax); }, [&]() { return st; });
      return xav_a64_csp_run_blk(
        v,
        al_fx_add(j, int64_t{1}),
        e,
        xav_a64_csp_step(st1, ins, j, cx),
        cx,
        ax,
        bstart,
        s
      );
    }
  }
}

/// Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
/// of a monotone run.
// local
[[nodiscard]] int64_t xav_a64_csp_fix_sweeps() {
  return int64_t{4096};
}

/// Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
/// `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
/// the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
/// (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
// local
[[nodiscard]] AlVal xav_a64_csp_fix(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> wl, AlMap ins, AlMap outs, int64_t fuel) {
  const auto nb = al_len(al_at_c<0>(cfg));
  return xav_a64_csp_fix_run(
    v,
    cfg,
    cx,
    ax,
    bstart,
    xav_a64_csp_set_of(wl),
    int64_t{0},
    ins,
    outs,
    fuel,
    nb,
    int64_t{0}
  );
}

/// Set of the elements of `xs`.
// local
[[nodiscard]] AlMap xav_a64_csp_set_of(std::vector<AlVal> xs) {
  return xav_list_fold(
    [=](AlMap m, auto x) -> AlMap {
      return al_put(m, x, true);
    },
    AlMap{},
    xs
  );
}

/// First pending block of `pend` in [b, nb), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_next_pend(AlMap pend, int64_t b, int64_t nb) {
  if (b >= nb) {
    return int64_t{-1};
  } else if (al_has(pend, b)) {
    return b;
  } else {
    return xav_a64_csp_next_pend(pend, al_fx_add(b, int64_t{1}), nb);
  }
}

/// Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
/// lack an in-state, `fuel` the sweeps left.
// local
[[nodiscard]] AlVal xav_a64_csp_fix_run(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, AlMap pend, int64_t c, AlMap ins, AlMap outs, int64_t fuel, int64_t nb, int64_t u0) {
  const auto b = al_if((al_len(pend) == int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xav_a64_csp_next_pend(pend, c, nb); });
  if (fuel <= int64_t{0}) {
    return nullptr;
  } else if ((b < int64_t{0}) && (al_len(pend) > int64_t{0})) {
    return xav_a64_csp_fix_run(
      v,
      cfg,
      cx,
      ax,
      bstart,
      pend,
      int64_t{0},
      ins,
      outs,
      al_fx_sub(fuel, int64_t{1}),
      nb,
      u0
    );
  } else if (b < int64_t{0}) {
    const auto u = xav_a64_csp_first_null(ins, u0, nb, v, cfg);
    if (u < int64_t{0}) {
      return std::vector<AlVal>{
        al_vec_from_list(xav_a64_csp_map_list(ins, al_fx_sub(nb, int64_t{1}), nullptr, {})),
        al_vec_from_list(xav_a64_csp_map_list(outs, al_fx_sub(nb, int64_t{1}), nullptr, {})),
      };
    } else {
      return xav_a64_csp_fix_run(
        v,
        cfg,
        cx,
        ax,
        bstart,
        al_put(AlMap{}, u, true),
        u,
        al_put(ins, u, xav_a64_csp_st_unknown()),
        outs,
        fuel,
        nb,
        al_fx_add(u, int64_t{1})
      );
    }
  } else {
    const auto rest = al_del(pend, b);
    const auto in0 = al_if(((b > int64_t{0}) && al_is_null(al_at(al_at_c<4>(cfg), b))), [&]() { return al_map_get_or(ins, b, nullptr); }, [&]() { return xav_a64_csp_in_state(b, cfg, outs, ax, bstart, v); });
    if (al_is_null(in0)) {
      return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, rest, b, ins, outs, fuel, nb, u0);
    } else {
      const auto o1 = xav_a64_csp_run_blk(
        v,
        al_at(al_at_c<0>(cfg), b),
        al_at(al_at_c<1>(cfg), b),
        in0,
        cx,
        ax,
        bstart,
        al_at(al_at_c<0>(cfg), b)
      );
      const auto o0 = al_map_get_or(outs, b, nullptr);
      const auto o = al_if(al_is_null(o0), [&]() { return o1; }, [&]() { return xav_a64_csp_st_join(o0, o1, al_at_c<8>(ax)); });
      if ((!al_is_null(o0)) && xav_a64_csp_st_eq_p(o, o0)) {
        return xav_a64_csp_fix_run(
          v,
          cfg,
          cx,
          ax,
          bstart,
          rest,
          b,
          al_put(ins, b, in0),
          outs,
          fuel,
          nb,
          u0
        );
      } else {
        return xav_a64_csp_fix_run(
          v,
          cfg,
          cx,
          ax,
          bstart,
          xav_list_fold(
            [=](AlMap m, auto s) -> AlMap {
              return al_put(m, s, true);
            },
            rest,
            al_at(al_at_c<3>(cfg), b)
          ),
          b,
          al_put(ins, b, in0),
          al_put(outs, b, o),
          fuel,
          nb,
          u0
        );
      }
    }
  }
}

/// First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
/// jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
/// and is never checked, since it never runs.
// local
[[nodiscard]] int64_t xav_a64_csp_first_null(AlMap ins, int64_t i, int64_t nb, std::vector<AlVal> v, std::vector<AlVal> cfg) {
  if (i >= nb) {
    return int64_t{-1};
  } else if ((!(al_has(ins, i))) &&
    al_is_null(al_at(al_at_c<4>(cfg), i)) &&
    al_truthy([&]() -> AlVal {
      const auto l0 = al_at(v, al_at(al_at_c<0>(cfg), i));
      return (al_eq(al_head(l0), al_sym("lbl")) &&
        al_is_str(xav_i1(l0)) &&
        al_has(al_at_c<5>(cfg), xav_i1(l0)));
    }())) {
    return i;
  } else {
    return xav_a64_csp_first_null(ins, al_fx_add(i, int64_t{1}), nb, v, cfg);
  }
}

/// Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_loc_slot(std::string s) {
  const auto rg = xav_a64_csp_reg(s);
  if (al_is_null(rg)) {
    return int64_t{-1};
  } else if (al_equal(al_head(rg), "x")) {
    if (al_tail(rg) < int64_t{31}) {
      return al_tail(rg);
    } else {
      return int64_t{-1};
    }
  } else {
    return al_fx_add(int64_t{32}, al_tail(rg));
  }
}

/// `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_reg(std::string s) {
  if (al_len(s) < int64_t{2}) {
    return nullptr;
  } else {
    const auto k = al_sub(s, int64_t{0}, int64_t{1});
    const auto ds = al_sub(s, int64_t{1}, al_len(s));
    if ((al_equal(k, "x") || al_equal(k, "d")) &&
      (al_len(ds) <= int64_t{2}) &&
      xav_a64_csp_digits_p(ds, int64_t{0})) {
      return al_cons(k, al_int(ds));
    } else {
      return nullptr;
    }
  }
}

/// True when `s` from `i` holds only decimal digits.
// local
[[nodiscard]] bool xav_a64_csp_digits_p(std::string s, int64_t i) {
  if (i >= al_len(s)) {
    return true;
  } else if ((al_at(s, i) >= int64_t{48}) && (al_at(s, i) <= int64_t{57})) {
    return xav_a64_csp_digits_p(s, al_fx_add(i, int64_t{1}));
  } else {
    return false;
  }
}

/// Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
/// header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
/// every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
/// address or a clobbered register.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_body_store_err(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t i, int64_t nn, AlVal fs, AlVal vt, AlMap vr) {
  const auto op = al_head(ins);
  if ((al_head(fs) < int64_t{0}) && (al_tail(fs) > int64_t{-8})) {
    return al_cat("@", al_str(i), ": store to the count header [x29 - 8] outside the prologue");
  } else if (!((nn > int64_t{0}) &&
    (al_head(fs) < int64_t{-8}) &&
    (al_tail(fs) > al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1}))))) {
    return std::nullopt;
  } else if (!(xav_a64_csp_xstore_p(op) &&
    ((al_fx_sub(int64_t{0}, al_head(fs)) & int64_t{7}) == int64_t{0}))) {
    return al_cat("@", al_str(i), ": ", al_str(op), " writes a raw, partial or misaligned word into the GC slot footprint");
  } else {
    const auto bad = xav_list_fold(
      [=](AlVal acc, auto w) -> AlVal {
        if ((!al_is_null(acc)) || (!(xav_a64_csp_in_fp_p(al_head(w), nn)))) {
          return acc;
        } else {
          return xav_a64_csp_gc_word_bad(al_tail(w), vt, vr);
        }
      },
      nullptr,
      xav_a64_csp_xstore_words(st, ins, al_head(fs))
    );
    if (al_is_null(bad)) {
      return std::nullopt;
    } else {
      return al_cat("@", al_str(i), ": ", al_str(op), " stores ", bad, " into a GC slot");
    }
  }
}

/// `(off . token)` words an aligned X store `ins` of span start `lo` writes.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_xstore_words(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t lo) {
  if (al_eq(al_head(ins), al_sym("stp-off"))) {
    return std::vector<AlVal>{
      al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), false)),
      al_cons(al_fx_add(lo, int64_t{8}), xav_a64_csp_gtok(st, xav_i2(ins), false)),
    };
  } else {
    return std::vector<AlVal>{al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), false))};
  }
}

/// Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
/// the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
/// whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
/// `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
/// constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
/// clobbered registers are judged.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_gc_word_bad(auto x, auto vt, AlMap vr) {
  const auto ty = al_if((al_is_pair(xav_a64_csp_tnames(x)) && al_is_map(vt)), [&]() { return al_map_get_or(vt, al_head(xav_a64_csp_tnames(x)), "?"); }, [&]() { return ""; });
  if (xav_a64_csp_frame_tok_p(x)) {
    return "a frame address";
  } else if (al_eq(x, al_sym("clob"))) {
    return "a clobbered register";
  } else if (al_eq(x, al_sym("gcok")) ||
    al_eq(x, al_sym("fxk")) ||
    al_eq(x, al_sym("tag0")) ||
    al_eq(x, al_sym("eroot"))) {
    return std::nullopt;
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("f0"))) {
    return std::nullopt;
  } else if (al_is_pair(x) &&
    al_eq(al_head(x), al_sym("e")) &&
    (al_tail(x) >= int64_t{19}) &&
    (al_tail(x) <= int64_t{22})) {
    return std::nullopt;
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("csel"))) {
    return al_or(
      xav_a64_csp_gc_word_bad(al_nth(int64_t{1}, x), vt, vr),
      [&]() -> AlVal {
        return xav_a64_csp_gc_word_bad(al_nth(int64_t{2}, x), vt, vr);
      }
    );
  } else if (al_is_pair(x) && al_eq(al_head(x), al_sym("k"))) {
    if ((al_tail(x) == int64_t{7}) ||
      (al_tail(x) == int64_t{15}) ||
      ((al_tail(x) & int64_t{7}) == int64_t{0})) {
      return std::nullopt;
    } else {
      return al_cat("the raw constant ", al_str(al_tail(x)));
    }
  } else if (!al_is_map(vt)) {
    return std::nullopt;
  } else if (al_is_pair(xav_a64_csp_tnames(x))) {
    if (al_truthy(xav_list_fold(
      [=](bool acc, auto nm) -> bool {
        return (acc ||
          al_truthy(al_member(al_map_get_or(vt, nm, "?"), sexp("val", "b1"))) ||
          al_has(vr, nm));
      },
      nullptr,
      xav_a64_csp_tnames(x)
    ))) {
      return std::nullopt;
    } else {
      return al_cat("the raw ", ty, " value ", al_head(xav_a64_csp_tnames(x)));
    }
  } else {
    return al_cat("a word of unproven type ", al_str(x));
  }
}

/// True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`.
// local
[[nodiscard]] bool xav_a64_csp_held_p(std::vector<AlVal> st, std::string name, std::vector<AlVal> regs, std::function<bool(int64_t)> ok_w) {
  return (al_truthy(xav_list_fold(
      [=](bool acc, auto r) -> bool {
        return (acc || xav_a64_csp_tok_has_p(al_at(st, r), name));
      },
      nullptr,
      regs
    )) ||
    al_truthy(al_map_fold([=](bool acc, int64_t k, auto t1) -> bool {
      return (acc || (xav_a64_csp_tok_has_p(t1, name) && al_truthy(ok_w(k))));
    }, nullptr, al_at_c<64>(st))));
}

/// Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_all_slots(int64_t r, std::vector<AlVal> acc) {
  if (r < int64_t{0}) {
    return acc;
  } else {
    return xav_a64_csp_all_slots(
      al_fx_sub(r, int64_t{1}),
      al_if((r == int64_t{31}), [&]() { return acc; }, [&]() { return al_cons(r, acc); })
    );
  }
}

/// A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
/// `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
/// register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
/// register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
/// the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_r1_err(std::vector<AlVal> st, int64_t j, std::vector<AlVal> lc, int64_t nn, AlMap pl, AlMap gcs, AlMap fp) {
  return al_or(
    xav_list_fold(
      [=](AlVal acc, auto nt) -> AlVal {
        const auto sl = al_map_get_or(pl, al_head(nt), int64_t{-1});
        if (!al_is_null(acc)) {
          return acc;
        } else if (al_truthy(al_member(al_tail(nt), sexp("ptr", "vec")))) {
          return al_cat("@", al_str(j), ": ", al_tail(nt), " value ", al_head(nt), " is live across a cold safepoint");
        } else if (al_equal(al_tail(nt), "val") &&
          (xav_a64_csp_held_p(
              st,
              al_head(nt),
              xav_a64_csp_all_slots(int64_t{63}, {}),
              [=]([[maybe_unused]] int64_t k) -> bool {
                return true;
              }
            ) ||
            (al_has(fp, al_head(nt)) &&
              (sl >= int64_t{19}) &&
              (sl <= int64_t{22}) &&
              (!(xav_a64_csp_gc_safe_p(al_at(st, sl), gcs))))) &&
          (!(xav_a64_csp_held_p(
            st,
            al_head(nt),
            sexp(int64_t{19}, int64_t{20}, int64_t{21}, int64_t{22}),
            [=](int64_t k) -> bool {
              return xav_a64_csp_in_fp_p(k, nn);
            }
          )))) {
          return al_cat("@", al_str(j), ": val ", al_head(nt), " live across a cold safepoint is in no root register or GC slot");
        } else {
          return nullptr;
        }
      },
      nullptr,
      lc
    ),
    [&]() -> AlVal {
      return nullptr;
    }
  );
}

/// A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_avail_err(std::vector<AlVal> st, int64_t j, std::vector<AlVal> names) {
  return xav_list_fold(
    [=](AlVal acc, auto nm) -> AlVal {
      if (!al_is_null(acc)) {
        return acc;
      } else if (xav_a64_csp_held_p(
        st,
        al_narrow<std::string>(nm),
        xav_a64_csp_all_slots(int64_t{63}, {}),
        [=]([[maybe_unused]] int64_t k) -> bool {
          return true;
        }
      )) {
        return nullptr;
      } else {
        return al_cat("@", al_str(j), ": AIR value ", nm, " used after a cold safepoint is no longer held anywhere (missing or wrong", " reload)");
      }
    },
    nullptr,
    names
  );
}

/// Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
/// register into the frame is caught where its word is used, the GC footprint rejecting it outright).
// local
[[nodiscard]] int64_t xav_a64_csp_store_src_mask(std::vector<AlVal> ins) {
  const auto d = xav_a64_dyn_index(ins);
  if (al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{31})) {
    return xav_bit(d);
  } else {
    return int64_t{0};
  }
}

/// Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
/// computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
/// (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
/// register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_clob_read_err(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, bool air_p, std::vector<AlVal> v) {
  const auto ss = xav_a64_csp_store_span(ins);
  const auto frame_p = (al_is_pair(ss) &&
    al_is_pair(xav_a64_csp_gtok(st, al_head(ss), true)) &&
    al_eq(al_head(xav_a64_csp_gtok(st, al_head(ss), true)), al_sym("f")));
  const auto gm0 = (xav_a64_csp_gpr_reads(ins) | al_if(al_eq(al_head(ins), al_sym("ret")), [&]() { return (xav_bit(int64_t{30}) | al_shl(int64_t{127}, int64_t{19})); }, [&]() { return int64_t{0}; }));
  const auto gm = [&]() -> AlVal {
    if (al_truthy(frame_p)) {
      return (xav_a64_csp_store_src_mask(ins) | al_if((al_head(ss) < int64_t{31}), [&]() { return xav_bit(al_head(ss)); }, [&]() { return int64_t{0}; }));
    } else if ((!air_p) && xav_a64_csp_sp_push_p(ins)) {
      return int64_t{0};
    } else if (al_truthy(xav_a64_csp_far_x16_save_p(v, j))) {
      return int64_t{0};
    } else {
      return gm0;
    }
  }();
  const auto fm = al_if(al_truthy(frame_p), [&]() { return int64_t{0}; }, [&]() { return xav_a64_csp_fp_reads(ins); });
  const auto g = xav_a64_csp_first_clob(st, gm, int64_t{0}, int64_t{31}, int64_t{0});
  const auto f = xav_a64_csp_first_clob(st, fm, int64_t{0}, int64_t{32}, int64_t{32});
  if (g >= int64_t{0}) {
    return al_cat("@", al_str(j), ": x", al_str(g), " read after a call clobbered it (live across the call or a label)");
  } else if (f >= int64_t{0}) {
    return al_cat("@", al_str(j), ": d", al_str(f), " read after a call clobbered it");
  } else if (xav_a64_csp_first_stale(st, gm, int64_t{0}, int64_t{31}, int64_t{0}) >= int64_t{0}) {
    return al_cat("@", al_str(j), ": x", al_str(xav_a64_csp_first_stale(st, gm, int64_t{0}, int64_t{31}, int64_t{0})), " read after a safepoint left it stale (a GC word outside the roots)");
  } else if (xav_a64_csp_first_stale(st, fm, int64_t{0}, int64_t{32}, int64_t{32}) >= int64_t{0}) {
    return al_cat("@", al_str(j), ": d", al_str(xav_a64_csp_first_stale(st, fm, int64_t{0}, int64_t{32}, int64_t{32})), " read after a safepoint left it stale (a GC word outside the roots)");
  } else {
    return std::nullopt;
  }
}

/// True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
/// lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
// local
[[nodiscard]] bool xav_a64_csp_sp_push_p(std::vector<AlVal> ins) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("stp-off"))) {
    return al_equal(xav_i3(ins), int64_t{31});
  } else if (al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-pre"))) {
    return al_equal(xav_i2(ins), int64_t{31});
  } else {
    return false;
  }
}

/// First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
/// or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_first_stale(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base) {
  if ((r >= lim) || (m == int64_t{0})) {
    return int64_t{-1};
  } else if ((!((m & xav_bit(r)) == int64_t{0})) &&
    al_eq(al_at(st, al_fx_add(base, r)), al_sym("stale"))) {
    return r;
  } else {
    return xav_a64_csp_first_stale(st, m, al_fx_add(r, int64_t{1}), lim, base);
  }
}

/// First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_first_clob(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base) {
  if ((r >= lim) || (m == int64_t{0})) {
    return int64_t{-1};
  } else if ((!((m & xav_bit(r)) == int64_t{0})) &&
    al_eq(al_at(st, al_fx_add(base, r)), al_sym("clob"))) {
    return r;
  } else {
    return xav_a64_csp_first_clob(st, m, al_fx_add(r, int64_t{1}), lim, base);
  }
}

/// Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
/// nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
/// footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
/// availability watches of the safepoint calls.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_ins_err(std::vector<AlVal> st, std::vector<AlVal> ins, int64_t j, std::vector<AlVal> k) {
  const auto nn = al_at_c<0>(k);
  const auto ss = xav_a64_csp_store_span(ins);
  const auto bt = al_if(al_is_pair(ss), [&]() { return xav_a64_csp_gtok(st, al_head(ss), true); }, [&]() { return nullptr; });
  const auto fs = al_if((al_is_pair(bt) && al_eq(al_head(bt), al_sym("f"))), [&]() { return al_cons(al_fx_add(al_tail(bt), al_head(al_tail(ss))), al_fx_add(al_tail(bt), al_tail(al_tail(ss)))); }, [&]() { return nullptr; });
  const auto ls = al_if(al_is_pair(ss), [&]() { return nullptr; }, [&]() { return xav_a64_csp_load_span(ins); });
  const auto lt = al_if(al_is_pair(ls), [&]() { return xav_a64_csp_gtok(st, al_head(ls), true); }, [&]() { return nullptr; });
  const auto lw = al_if((al_is_pair(lt) && al_eq(al_head(lt), al_sym("f"))), [&]() { return al_fx_add(al_tail(lt), al_head(al_tail(ls))); }, [&]() { return nullptr; });
  const auto pro = al_at(al_at_c<1>(k), j);
  return al_or(
    xav_a64_csp_clob_read_err(st, ins, j, (!al_is_null(al_at_c<3>(k))), al_at_c<2>(k)),
    [&]() -> AlVal {
      return al_or(
        xav_a64_csp_dyn_addr_err(st, ins, j),
        [&]() -> AlVal {
          return al_or(
            xav_a64_csp_pp_err(st, ins, j, nn),
            [&]() -> AlVal {
              return al_or(
                [&]() -> AlVal {
                  if (al_eq(bt, al_sym("fpu")) && (!(al_truthy(xav_a64_csp_far_x16_save_p(al_at_c<2>(k), j))))) {
                    return al_cat("@", al_str(j), ": store through an x29-derived register of unknown offset");
                  } else if (al_eq(lt, al_sym("fpu")) && (!(al_truthy(xav_a64_csp_far_x16_reload_p(al_at_c<2>(k), j))))) {
                    return al_cat("@", al_str(j), ": load through an x29-derived register of unknown offset");
                  } else if (al_eq(lt, al_sym("tcu"))) {
                    return al_cat("@", al_str(j), ": load through a thread-context register of unknown offset");
                  } else if (al_is_pair(fs) && (pro >= int64_t{0})) {
                    return xav_a64_csp_pro_store_err(al_at_c<2>(k), pro, j, nn, fs);
                  } else if (al_is_pair(fs)) {
                    return xav_a64_csp_body_store_err(st, ins, j, nn, fs, al_at_c<3>(k), al_at_c<5>(k));
                  } else if (al_truthy(fixnump(lw)) &&
                    (lw < int64_t{0}) &&
                    al_eq(al_map_get_or(al_at_c<64>(st), lw, al_at(st, int64_t{65})), al_sym("undef"))) {
                    return al_cat("@", al_str(j), ": load of ", (xav_a64_csp_in_fp_p(lw, nn) ? "a GC" : "a raw"), " frame slot [x29 - ", al_str(al_fx_sub(int64_t{0}, lw)), "] that no store on some path to it writes");
                  } else {
                    return nullptr;
                  }
                }(),
                [&]() -> AlVal {
                  return xav_list_fold(
                    [=](AlVal acc, auto w) -> AlVal {
                      if (!al_is_null(acc)) {
                        return acc;
                      } else if (al_eq(al_head(w), al_sym("r1"))) {
                        return xav_a64_csp_r1_err(st, j, al_tail(w), nn, al_at_c<6>(k), al_at_c<5>(k), al_at_c<7>(k));
                      } else {
                        return xav_a64_csp_avail_err(st, j, al_tail(w));
                      }
                    },
                    nullptr,
                    al_map_get_or(al_at_c<4>(k), j, nullptr)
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

/// Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
/// span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_blks(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ins_v, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> k, int64_t b, int64_t nb) {
  if (b >= nb) {
    return std::nullopt;
  } else {
    const auto st = al_at(ins_v, b);
    if (al_is_null(st)) {
      return xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_fx_add(b, int64_t{1}), nb);
    } else {
      const auto e = xav_a64_csp_check_run(
        v,
        al_at(al_at_c<0>(cfg), b),
        al_at(al_at_c<1>(cfg), b),
        st,
        cx,
        ax,
        bstart,
        k,
        al_at(al_at_c<0>(cfg), b)
      );
      if (!al_is_null(e)) {
        return al_narrow<std::optional<std::string>>(e);
      } else {
        return xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_fx_add(b, int64_t{1}), nb);
      }
    }
  }
}

/// xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
/// then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_run(std::vector<AlVal> v, int64_t j, int64_t e, std::vector<AlVal> st, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> k, int64_t s) {
  if (j >= e) {
    return std::nullopt;
  } else {
    const auto bid = al_if((j > s), [&]() { return al_map_get_or(bstart, j, int64_t{-1}); }, [&]() { return int64_t{-1}; });
    const auto st1 = al_if((bid >= int64_t{0}), [&]() { return xav_a64_csp_mid_ren(st, v, j, bid, ax); }, [&]() { return st; });
    const auto err = xav_a64_csp_ins_err(st1, al_at(v, j), j, k);
    const auto st2 = al_if(al_is_null(err), [&]() { return xav_a64_csp_step(st1, al_at(v, j), j, cx); }, [&]() { return st1; });
    const auto pw = al_if(al_is_null(err), [&]() { return al_map_get_or(al_at_c<4>(k), al_fx_sub(int64_t{-2}, j), nullptr); }, [&]() { return nullptr; });
    const auto err2 = [&]() -> AlVal {
      if (al_is_null(pw)) {
        return nullptr;
      } else {
        return xav_list_fold(
          [=](AlVal acc, auto w) -> AlVal {
            if (al_is_null(acc)) {
              return xav_a64_csp_avail_err(st2, j, al_tail(w));
            } else {
              return acc;
            }
          },
          nullptr,
          pw
        );
      }
    }();
    if (!al_is_null(err)) {
      return al_narrow<std::optional<std::string>>(err);
    } else if (!al_is_null(err2)) {
      return err2;
    } else {
      return xav_a64_csp_check_run(v, al_fx_add(j, int64_t{1}), e, st2, cx, ax, bstart, k, s);
    }
  }
}

/// Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
/// for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_spans(std::vector<AlVal> v, int64_t j, int64_t n, AlVal xb, AlVal kb, std::vector<AlVal> sa, std::vector<AlVal> la) {
  if (j >= n) {
    return std::vector<AlVal>{al_vec_from_list(al_reverse(sa)), al_vec_from_list(al_reverse(la))};
  } else {
    const auto ins = al_at(v, j);
    const auto fs = xav_a64_csp_fspan(ins, xb);
    const auto ls = xav_a64_csp_load_span(ins);
    const auto lb = al_if(al_is_pair(ls), [&]() { return xav_a64_csp_fb(al_head(ls), xb); }, [&]() { return nullptr; });
    const auto lsp = al_if(al_truthy(fixnump(lb)), [&]() { return al_cons(al_fx_add(lb, al_head(al_tail(ls))), al_tail(al_tail(ls))); }, [&]() { return nullptr; });
    const auto lbl_p = al_eq(al_head(ins), al_sym("lbl"));
    return xav_a64_csp_spans(
      v,
      al_fx_add(j, int64_t{1}),
      n,
      al_if(al_truthy(lbl_p), [&]() { return nullptr; }, [&]() { return xav_a64_csp_xb_step(ins, xb, kb); }),
      al_if(al_truthy(lbl_p), [&]() { return nullptr; }, [&]() { return xav_a64_csp_kb_step(ins, kb); }),
      al_cons(al_if(al_is_pair(fs), [&]() { return fs; }, [&]() { return nullptr; }), sa),
      al_cons(lsp, la)
    );
  }
}

/// True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across.
// local
[[nodiscard]] bool xav_a64_csp_mv_cut_p(std::vector<AlVal> ins) {
  const auto l = al_if(al_eq(al_head(ins), al_sym("lbl")), [&]() { return xav_i1(ins); }, [&]() { return xav_a64_csp_br_tgt(ins); });
  return (al_is_str(l) &&
    (al_truthy(xav_str_starts_with_p(l, ".Lmvsng_")) ||
      al_truthy(xav_str_starts_with_p(l, ".Lmvdon_")) ||
      al_truthy(xav_str_starts_with_p(l, ".Lmv8n_"))));
}

/// True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
/// epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
// local
[[nodiscard]] bool xav_a64_csp_site_cut_p(std::vector<AlVal> ins) {
  return ((xav_a64_csp_cut_p(ins) && (!xav_a64_csp_mv_cut_p(ins))) ||
    al_equal(ins, sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3})));
}

/// True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`).
// local
[[nodiscard]] bool xav_a64_csp_cs_reg_p(AlVal rg) {
  return (al_is_pair(rg) &&
    al_truthy(fixnump(al_tail(rg))) &&
    (al_tail(rg) >= int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      if (al_equal(al_head(rg), "x")) {
        return (al_tail(rg) <= int64_t{15});
      } else {
        return ((al_tail(rg) <= int64_t{31}) &&
          ((al_tail(rg) <= int64_t{7}) || (al_tail(rg) >= int64_t{16})));
      }
    }()));
}

/// `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
/// span vectors `sp`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_acc_ents(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t j, bool ld_p) {
  const auto ins = al_at(v, j);
  const auto op = al_head(ins);
  const auto s = al_if(ld_p, [&]() { return al_at(al_at_c<1>(sp), j); }, [&]() { return al_at(al_at_c<0>(sp), j); });
  const auto lo = al_if(al_is_pair(s), [&]() { return al_head(s); }, [&]() { return int64_t{0}; });
  const auto raw = [&]() -> AlVal {
    if (!al_is_pair(s)) {
      return nullptr;
    } else if (al_truthy(al_member(op, al_if(ld_p, [&]() { return sexp(al_sym("ldur-x"), al_sym("ldr-x")); }, [&]() { return sexp(al_sym("stur-x"), al_sym("str-x")); })))) {
      return al_list(al_list(al_cons("x", xav_i1(ins)), lo));
    } else if (al_truthy(al_member(op, al_if(ld_p, [&]() { return sexp(al_sym("ldur-d"), al_sym("ldr-d")); }, [&]() { return sexp(al_sym("stur-d"), al_sym("str-d")); })))) {
      return al_list(al_list(al_cons("d", xav_i1(ins)), lo));
    } else if (al_eq(op, (ld_p ? al_sym("ldp-off") : al_sym("stp-off")))) {
      return al_list(
        al_list(al_cons("x", xav_i1(ins)), lo),
        al_list(al_cons("x", xav_i2(ins)), al_fx_add(lo, int64_t{8}))
      );
    } else if (al_eq(op, (ld_p ? al_sym("ldp-d-off") : al_sym("stp-d-off")))) {
      return al_list(
        al_list(al_cons("d", xav_i1(ins)), lo),
        al_list(al_cons("d", xav_i2(ins)), al_fx_add(lo, int64_t{8}))
      );
    } else {
      return nullptr;
    }
  }();
  return xav_list_fold(
    [=](std::vector<AlVal> acc, auto e) -> std::vector<AlVal> {
      if (xav_a64_csp_cs_reg_p(al_nth(int64_t{0}, e))) {
        return al_cons(e, acc);
      } else {
        return acc;
      }
    },
    nullptr,
    raw
  );
}

/// First index of the run containing `k` (just after the previous site cut).
// local
[[nodiscard]] int64_t xav_a64_csp_run_start(std::vector<AlVal> v, int64_t k) {
  if ((k < int64_t{0}) || xav_a64_csp_site_cut_p(al_at(v, k))) {
    return al_fx_add(k, int64_t{1});
  } else {
    return xav_a64_csp_run_start(v, al_fx_sub(k, int64_t{1}));
  }
}

/// First index at or after `i` ending the site scan (a site cut), or `n`.
// local
[[nodiscard]] int64_t xav_a64_csp_run_end(std::vector<AlVal> v, int64_t i, int64_t n) {
  if (i >= n) {
    return n;
  } else if (xav_a64_csp_site_cut_p(al_at(v, i))) {
    return i;
  } else {
    return xav_a64_csp_run_end(v, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`.
// local
[[nodiscard]] bool xav_a64_csp_span_hits_p(auto s, int64_t off, bool w_p) {
  return (al_is_pair(s) &&
    (al_head(s) < al_fx_add(off, int64_t{8})) &&
    (al_if(w_p, [&]() { return al_fx_add(al_head(s), al_tail(s)); }, [&]() { return al_tail(s); }) > off));
}

/// Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`).
// local
[[nodiscard]] int64_t xav_a64_csp_last_store(std::vector<AlVal> sp, int64_t j, int64_t s, int64_t off) {
  if (j < s) {
    return int64_t{-1};
  } else if (xav_a64_csp_span_hits_p(al_at(al_at_c<0>(sp), j), off, false)) {
    return j;
  } else {
    return xav_a64_csp_last_store(sp, al_fx_sub(j, int64_t{1}), s, off);
  }
}

/// True when no load in v(i, k) reads the word `off`.
// local
[[nodiscard]] bool xav_a64_csp_no_load_p(std::vector<AlVal> sp, int64_t i, int64_t k, int64_t off) {
  if (i >= k) {
    return true;
  } else if (xav_a64_csp_span_hits_p(al_at(al_at_c<1>(sp), i), off, true)) {
    return false;
  } else {
    return xav_a64_csp_no_load_p(sp, al_fx_add(i, int64_t{1}), k, off);
  }
}

/// Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_first_touch(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t j, int64_t n, int64_t off, bool any_p) {
  if ((j >= n) || xav_a64_csp_site_cut_p(al_at(v, j))) {
    return int64_t{-1};
  } else if ((any_p && xav_a64_csp_span_hits_p(al_at(al_at_c<1>(sp), j), off, true)) ||
    xav_a64_csp_span_hits_p(al_at(al_at_c<0>(sp), j), off, false)) {
    return j;
  } else {
    return xav_a64_csp_first_touch(v, sp, al_fx_add(j, int64_t{1}), n, off, any_p);
  }
}

/// Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_word_src(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t j, int64_t off) {
  const auto ins = al_at(v, j);
  const auto s = al_at(al_at_c<0>(sp), j);
  if (!al_is_pair(s)) {
    return int64_t{-1};
  } else if (al_truthy(al_member(al_head(ins), sexp(al_sym("stur-x"), al_sym("str-x")))) &&
    (al_head(s) == off)) {
    return xav_i1(ins);
  } else if (al_eq(al_head(ins), al_sym("stp-off")) && (al_head(s) == off)) {
    return xav_i1(ins);
  } else if (al_eq(al_head(ins), al_sym("stp-off")) && (al_fx_add(al_head(s), int64_t{8}) == off)) {
    return xav_i2(ins);
  } else {
    return int64_t{-1};
  }
}

/// True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
/// instruction other than a store or a frame address computation that names `r`.
// local
[[nodiscard]] bool xav_a64_csp_nil_src_p(std::vector<AlVal> v, int64_t j, int64_t lo, int64_t r) {
  if (j <= lo) {
    return false;
  } else if (al_equal(al_at(v, j), al_list(al_sym("movz"), r, int64_t{7}, int64_t{0}))) {
    return true;
  } else if (al_is_pair(xav_a64_csp_store_span(al_at(v, j)))) {
    return xav_a64_csp_nil_src_p(v, al_fx_sub(j, int64_t{1}), lo, r);
  } else if (!((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(r)) == int64_t{0})) {
    return false;
  } else {
    return xav_a64_csp_nil_src_p(v, al_fx_sub(j, int64_t{1}), lo, r);
  }
}

/// Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
/// the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
/// after the call is the reload of `rg`.
// local
[[nodiscard]] int64_t xav_a64_csp_save_reload(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t k, int64_t s, std::vector<AlVal> e) {
  const auto off = al_nth(int64_t{1}, e);
  const auto si = xav_a64_csp_last_store(sp, al_fx_sub(k, int64_t{1}), s, off);
  const auto ri = [&]() -> AlVal {
    if ((si >= int64_t{0}) &&
      (!(al_is_null(al_member(e, xav_a64_csp_acc_ents(v, sp, si, false))))) &&
      xav_a64_csp_no_load_p(sp, al_fx_add(si, int64_t{1}), k, off)) {
      return xav_a64_csp_first_touch(v, sp, al_fx_add(k, int64_t{1}), al_len(v), off, true);
    } else {
      return int64_t{-1};
    }
  }();
  if ((ri >= int64_t{0}) && (!(al_is_null(al_member(e, xav_a64_csp_acc_ents(v, sp, ri, true)))))) {
    return ri;
  } else {
    return int64_t{-1};
  }
}

/// True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
/// call at `k`).
// local
[[nodiscard]] bool xav_a64_csp_scrubbed_p(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t ri, int64_t off, int64_t k) {
  const auto sc = xav_a64_csp_first_touch(v, sp, al_fx_add(ri, int64_t{1}), al_len(v), off, false);
  return ((sc >= int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto r = xav_a64_csp_word_src(v, sp, sc, off);
      return (((r == int64_t{16}) || (r == int64_t{17})) &&
        xav_a64_csp_nil_src_p(v, al_fx_sub(sc, int64_t{1}), k, r));
    }()));
}

/// Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise.
// local
[[nodiscard]] std::string xav_a64_csp_class(AlVal rg, int64_t off, int64_t nn) {
  if (al_equal(al_head(rg), "d")) {
    return "fp";
  } else if (xav_a64_csp_in_fp_p(off, nn)) {
    return "val";
  } else {
    return "raw";
  }
}

/// `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
/// only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
[[nodiscard]] AlVal xav_a64_csp_recognize(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t k, int64_t nn) {
  const auto s = xav_a64_csp_run_start(v, al_fx_sub(k, int64_t{1}));
  const auto ss = xav_list_fold(
    [=](std::vector<AlVal> acc, auto j) -> std::vector<AlVal> {
      return al_append(xav_a64_csp_acc_ents(v, sp, al_narrow<int64_t>(j), false), acc);
    },
    nullptr,
    xav_a64_csp_range(s, k, {})
  );
  return xav_list_fold(
    [=](AlVal acc, auto e) -> AlVal {
      const auto cls = xav_a64_csp_class(al_nth(int64_t{0}, e), al_nth(int64_t{1}, e), nn);
      const auto ent = al_list(al_nth(int64_t{0}, e), cls, al_nth(int64_t{1}, e));
      const auto ri = al_if(al_truthy(al_member(ent, al_head(acc))), [&]() { return int64_t{-1}; }, [&]() { return xav_a64_csp_save_reload(v, sp, k, s, al_narrow<std::vector<AlVal>>(e)); });
      if (ri < int64_t{0}) {
        return acc;
      } else if ((!(al_equal(cls, "val"))) || xav_a64_csp_scrubbed_p(v, sp, ri, al_nth(int64_t{1}, e), k)) {
        return al_cons(al_cons(ent, al_head(acc)), al_tail(acc));
      } else {
        return al_cons(al_head(acc), al_cons(ent, al_tail(acc)));
      }
    },
    al_cons(nullptr, nullptr),
    ss
  );
}

/// Indices [s, e) as a list.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range(int64_t s, int64_t e, std::vector<AlVal> acc) {
  if (s >= e) {
    return al_reverse(acc);
  } else {
    return xav_a64_csp_range(al_fx_add(s, int64_t{1}), e, al_cons(s, acc));
  }
}

/// True when the entry lists `a` and `b` hold the same members.
// local
[[nodiscard]] bool xav_a64_csp_set_eq_p(std::vector<AlVal> a, std::vector<AlVal> b) {
  return ((xav_list_len(a) == xav_list_len(b)) &&
    al_truthy(xav_list_fold(
      [=](bool ok, auto x) -> bool {
        return (ok && (!(al_is_null(al_member(x, b)))));
      },
      true,
      a
    )));
}

/// True when `ins` writes plan register `rg`.
// local
[[nodiscard]] bool xav_a64_csp_writes_p(std::vector<AlVal> ins, AlVal rg) {
  if (al_equal(al_head(rg), "x")) {
    return (!((xav_a64_gpr_write_mask(ins) & xav_bit(al_tail(rg))) == int64_t{0}));
  } else {
    return (al_truthy(al_member(al_head(ins), sexp(al_sym("bl"), al_sym("blr")))) ||
      (!((xav_a64_fp_dest_mask(ins) & xav_bit(al_tail(rg))) == int64_t{0})));
  }
}

/// A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
/// included: a result is captured by reading it, never by writing the saved register) is never written, except by the
/// far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_reload_err(std::vector<AlVal> v, int64_t j, int64_t ri, AlVal rg) {
  if (j >= ri) {
    return std::nullopt;
  } else if (al_equal(al_head(rg), "x") &&
    al_equal(xav_i2(al_at(v, ri)), al_tail(rg)) &&
    xav_a64_csp_addr_chain_p(v, j, ri, al_tail(rg))) {
    return std::nullopt;
  } else if (al_equal(al_head(rg), "x") &&
    (al_tail(rg) >= int64_t{1}) &&
    (al_tail(rg) <= int64_t{7}) &&
    al_equal(al_at(v, j), al_list(al_sym("csel"), al_tail(rg), al_tail(rg), int64_t{16}, "gt")) &&
    (j > int64_t{0}) &&
    al_eq(al_head(al_at(v, al_fx_sub(j, int64_t{1}))), al_sym("ccmp-i"))) {
    return xav_a64_csp_reload_err(v, al_fx_add(j, int64_t{1}), ri, rg);
  } else if (xav_a64_csp_writes_p(al_at(v, j), rg)) {
    return al_cat("@", al_str(j), ": saved ", al_head(rg), al_str(al_tail(rg)), " written between the call and its reload");
  } else {
    return xav_a64_csp_reload_err(v, al_fx_add(j, int64_t{1}), ri, rg);
  }
}

/// True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
/// subtracts into `r`, the first from x29, the others from `r`.
// local
[[nodiscard]] bool xav_a64_csp_addr_chain_p(std::vector<AlVal> v, int64_t j, int64_t ri, int64_t r) {
  if (j >= ri) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_at(v, j);
    return al_and(
      al_member(al_head(ins), sexp(al_sym("sub-i"), al_sym("sub-i12"), al_sym("add-i"), al_sym("add-i12"))),
      [&]() -> AlVal {
        return (al_equal(xav_i1(ins), r) &&
          (al_equal(xav_i2(ins), int64_t{29}) || al_equal(xav_i2(ins), r)));
      }
    );
  }())) {
    return xav_a64_csp_addr_chain_p(v, al_fx_add(j, int64_t{1}), ri, r);
  } else {
    return false;
  }
}

/// All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
/// the class and no saved register is overwritten before its reload.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_site_ents_err(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t k, std::vector<AlVal> ents, int64_t nn) {
  if (al_list_empty(ents)) {
    return std::nullopt;
  } else {
    const auto e = al_head(ents);
    const auto off = al_nth(int64_t{2}, e);
    const auto val_p = al_equal(al_nth(int64_t{1}, e), "val");
    const auto s = xav_a64_csp_run_start(v, al_fx_sub(k, int64_t{1}));
    const auto ri = xav_a64_csp_save_reload(v, sp, k, s, std::vector<AlVal>{al_nth(int64_t{0}, e), off});
    const auto area_ok = (al_truthy(val_p) ? xav_a64_csp_in_fp_p(off, nn) : (al_fx_add(off, int64_t{8}) <= al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1}))));
    const auto re = al_if((al_truthy(area_ok) && (ri >= int64_t{0})), [&]() { return xav_a64_csp_reload_err(v, al_fx_add(k, int64_t{1}), ri, al_nth(int64_t{0}, e)); }, [&]() { return nullptr; });
    if (!al_truthy(area_ok)) {
      return al_cat("plan entry ", al_str(e), " save slot does not match its class");
    } else if (ri < int64_t{0}) {
      return al_cat("plan entry ", al_str(e), " is not saved and reloaded around its call");
    } else if (!al_is_null(re)) {
      return re;
    } else {
      return xav_a64_csp_site_ents_err(v, sp, k, al_tail(ents), nn);
    }
  }
}

/// Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid.
// local
[[nodiscard]] AlVal xav_a64_csp_norm_ent(std::vector<AlVal> e) {
  const auto rg = xav_a64_csp_reg(al_nth(int64_t{0}, e));
  if (al_is_null(rg)) {
    return nullptr;
  } else {
    return al_list(rg, xav_a64_csp_atom(al_nth(int64_t{1}, e)), al_nth(int64_t{2}, e));
  }
}

/// Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name).
// local
[[nodiscard]] AlVal xav_a64_csp_sites_map(AlVal sites, AlMap m) {
  if (al_is_null(sites)) {
    return m;
  } else {
    const auto s = al_head(sites);
    const auto pl = xav_list_fold(
      [=](AlVal acc, auto e) -> AlVal {
        if (al_is_str(acc) || al_is_null(xav_a64_csp_norm_ent(al_narrow<std::vector<AlVal>>(e)))) {
          return "bad";
        } else {
          return al_cons(xav_a64_csp_norm_ent(al_narrow<std::vector<AlVal>>(e)), acc);
        }
      },
      nullptr,
      al_tail(al_nth(int64_t{2}, s))
    );
    if (al_has(m, al_nth(int64_t{1}, s))) {
      return al_cat("duplicate site record at ", al_str(al_nth(int64_t{1}, s)));
    } else if (al_is_str(pl)) {
      return al_cat("site ", al_str(al_nth(int64_t{1}, s)), " names an invalid plan register");
    } else {
      return xav_a64_csp_sites_map(
        al_tail(sites),
        al_put(m, al_nth(int64_t{1}, s), al_if(al_is_null(pl), [&]() { return al_sym("empty"); }, [&]() { return pl; }))
      );
    }
  }
}

/// True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
/// an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
/// which are roots, and needs no scrub).
// local
[[nodiscard]] bool xav_a64_csp_cold_capable_p(AlVal o) {
  const auto h = xav_a64_csp_head(o);
  return (al_equal(h, "none") ||
    (al_equal(h, "rt") &&
      al_is_pair(al_tail(o)) &&
      al_equal(xav_a64_csp_atom(al_nth(int64_t{1}, o)), "alloc")));
}

// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_sites_loop(std::vector<AlVal> v, std::vector<AlVal> sp, int64_t i, int64_t n, int64_t nn, AlMap sm, int64_t k, AlMap cm, AlMap skip) {
  if (i >= n) {
    if (k == al_len(sm)) {
      return std::nullopt;
    } else {
      return "site record names an instruction that is no bl";
    }
  } else if ((!(al_eq(al_head(al_at(v, i)), al_sym("bl")))) || (al_has(skip, i) && (!(al_has(sm, i))))) {
    return xav_a64_csp_sites_loop(v, sp, al_fx_add(i, int64_t{1}), n, nn, sm, k, cm, skip);
  } else {
    const auto rr = xav_a64_csp_recognize(v, sp, i, nn);
    const auto rec = al_head(rr);
    const auto cl0 = al_map_get_or(sm, i, nullptr);
    const auto cl = al_if(al_eq(cl0, al_sym("empty")), [&]() { return nullptr; }, [&]() { return cl0; });
    if (al_is_pair(al_tail(rr)) &&
      (al_nth(int64_t{2}, al_map_get_or(cm, i, al_list(i, sexp(al_sym("none")), int64_t{1}))) == int64_t{1}) &&
      ((!al_is_null(cl0)) ||
        xav_a64_csp_cold_capable_p(al_nth(int64_t{1}, al_map_get_or(cm, i, al_list(i, sexp(al_sym("none")), int64_t{1})))))) {
      return al_cat("@", al_str(i), ": GC slot saved and reloaded around the call without a nil scrub: ", al_str(al_tail(rr)));
    } else if (al_is_null(rec) && al_is_null(cl0)) {
      return xav_a64_csp_sites_loop(v, sp, al_fx_add(i, int64_t{1}), n, nn, sm, k, cm, skip);
    } else if (al_is_null(cl0)) {
      return al_cat("@", al_str(i), ": bl saves and reloads caller-saved registers but has no site record");
    } else if (al_tail(xav_a64_csp_origin(v, i, n)) == int64_t{0}) {
      return al_cat("@", al_str(i), ": site record on a noreturn trap call");
    } else if (!(xav_a64_csp_set_eq_p(cl, rec))) {
      return al_cat("@", al_str(i), ": site plan ", al_str(cl), " differs from the machine saves and reloads ", al_str(rec));
    } else {
      const auto ee = xav_a64_csp_site_ents_err(v, sp, i, cl, nn);
      if (al_is_str(ee)) {
        return al_cat("@", al_str(i), ": ", ee);
      } else {
        return xav_a64_csp_sites_loop(
          v,
          sp,
          al_fx_add(i, int64_t{1}),
          n,
          nn,
          sm,
          al_fx_add(k, int64_t{1}),
          cm,
          skip
        );
      }
    }
  }
}

/// Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
/// ordinary call, whose frame stores and loads around it are spills, not a save plan.
// local
[[nodiscard]] AlMap xav_a64_csp_ordinary(std::vector<AlVal> prep, auto af, AlMap cm) {
  if (!al_is_vec(af)) {
    return {};
  } else {
    return al_map_fold([=](AlMap m, int64_t j, auto r) -> AlMap {
      const auto o = al_nth(int64_t{1}, r);
      if (al_equal(xav_a64_csp_head(o), "air") &&
        (xav_list_len(o) == int64_t{4}) &&
        al_truthy(fixnump(al_nth(int64_t{1}, o))) &&
        al_truthy(fixnump(al_nth(int64_t{2}, o))) &&
        (!(xav_a64_csp_eligible_p(
          prep,
          al_narrow<std::vector<AlVal>>(af),
          al_nth(int64_t{1}, o),
          al_nth(int64_t{2}, o)
        )))) {
        return al_put(m, j, true);
      } else {
        return m;
      }
    }, AlMap{}, cm);
  }
}

/// A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
/// backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
/// plan), and every eligible AIR call's machine call has a site record.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_elig_err(std::vector<AlVal> prep, std::vector<AlVal> af, AlMap cm, AlMap sm, AlMap bound, std::vector<AlVal> ov) {
  return al_or(
    al_map_fold([=](AlVal acc, int64_t j, [[maybe_unused]] auto pl) -> AlVal {
      if (!al_is_null(acc)) {
        return acc;
      } else {
        const auto rec = al_map_get_or(cm, j, nullptr);
        const auto o = al_if(al_is_pair(rec), [&]() { return al_nth(int64_t{1}, rec); }, [&]() { return nullptr; });
        const auto ow = al_if((j < al_len(ov)), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
        if (al_equal(xav_a64_csp_head(o), "air") &&
          al_equal(xav_a64_csp_path(al_nth(int64_t{3}, o)), "main") &&
          xav_a64_csp_eligible_p(prep, af, al_nth(int64_t{1}, o), al_nth(int64_t{2}, o))) {
          return nullptr;
        } else if (al_equal(xav_a64_csp_head(o), "air")) {
          return al_cat("@", al_str(j), ": site record on a call that is no eligible cold safepoint");
        } else if (al_is_vec(ow) || al_eq(ow, al_sym("any"))) {
          return nullptr;
        } else {
          return al_cat("@", al_str(j), ": site record on a call outside every AIR instruction");
        }
      }
    }, nullptr, sm),
    [&]() -> AlVal {
      return al_map_fold([=](AlVal acc, int64_t key, auto cs) -> AlVal {
        if (!al_is_null(acc)) {
          return acc;
        } else {
          const auto bid = al_fx_sub(al_shr(key, int64_t{16}), int64_t{1});
          const auto idx = al_fx_sub((key & int64_t{65535}), int64_t{1});
          const auto m = xav_a64_csp_alist_v("main", cs);
          if (al_is_pair(m) && xav_a64_csp_eligible_p(prep, af, bid, idx) && (!(al_has(sm, al_head(m))))) {
            return al_cat("@", al_str(al_head(m)), ": eligible cold safepoint call (", al_str(bid), " ", al_str(idx), ") has no site record");
          } else {
            return nullptr;
          }
        }
      }, nullptr, bound);
    }
  );
}

/// Map `value name -> (bid idx pos)` of every instruction destination of `af`.
// local
[[nodiscard]] AlMap xav_a64_csp_def_sites(std::vector<AlVal> af) {
  return xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      return al_head(xav_list_fold(
        [=](AlVal acc, auto pi) -> AlVal {
          return al_cons(al_head(xav_list_fold(
            [=](AlVal a, auto d) -> AlVal {
              return al_cons(al_put(al_head(a), al_head(d), al_list(al_at_c<0>(b), al_tail(acc), al_tail(a))), al_fx_add(al_tail(a), int64_t{1}));
            },
            al_cons(al_head(acc), int64_t{0}),
            al_nth(int64_t{0}, pi)
          )), al_fx_add(al_tail(acc), int64_t{1}));
        },
        al_cons(m, int64_t{0}),
        al_at_c<3>(b)
      ));
    },
    AlMap{},
    al_at_c<1>(af)
  );
}

/// Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
/// anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
/// in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
/// any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
/// never by the machine call of another AIR call.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, std::vector<AlVal> sp, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, std::string loc, AlMap hm, AlMap cm) {
  if (xav_a64_csp_dup_anchor_p(a)) {
    return xav_a64_csp_dup_anchor_err(af, v, ov, nm, ds, a);
  } else {
    return xav_a64_csp_main_anchor_err(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm);
  }
}

/// Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
/// a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
/// register LOC.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a) {
  const auto j = al_nth(int64_t{1}, a);
  const auto ow = al_if(((j >= int64_t{0}) && (j < al_len(v))), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds));
  const auto slot = xav_a64_csp_loc_slot(al_nth(int64_t{3}, a));
  if (!(al_is_vec(ow) &&
    al_equal(al_at_c<2>(ow), "dup") &&
    (al_at_c<0>(ow) == al_nth(int64_t{0}, ds)) &&
    (al_at_c<1>(ow) == al_nth(int64_t{1}, ds)))) {
    return al_cat("duplicate def anchor of ", nm, " lies outside the duplicates of its AIR instruction");
  } else if (al_is_null(pi) ||
    xav_a64_csp_call_op_p(al_nth(int64_t{1}, pi)) ||
    xav_a64_csp_copy_op_p(al_nth(int64_t{1}, pi)) ||
    (!(al_nth(int64_t{2}, a) == int64_t{0})) ||
    (!(al_nth(int64_t{2}, ds) == int64_t{0}))) {
    return al_cat("duplicate def anchor of ", nm, " on no computed result");
  } else if (slot < int64_t{0}) {
    return al_cat("def location ", al_nth(int64_t{3}, a), " of ", nm, " is no register");
  } else if (al_truthy(((slot < int64_t{32}) ? ((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(slot)) == int64_t{0}) : ((xav_a64_fp_dest_mask(al_at(v, j)) & xav_bit(al_fx_sub(slot, int64_t{32}))) == int64_t{0})))) {
    return al_cat("duplicate def anchor of ", nm, " does not write ", al_nth(int64_t{3}, a));
  } else {
    return std::nullopt;
  }
}

/// xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_main_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, [[maybe_unused]] std::vector<AlVal> sp, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, std::string loc, AlMap hm, AlMap cm) {
  const auto path = xav_a64_csp_path(al_nth(int64_t{0}, a));
  const auto j = al_nth(int64_t{1}, a);
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds));
  const auto op = al_nth(int64_t{1}, pi);
  const auto slot = xav_a64_csp_loc_slot(loc);
  const auto ow = al_if(((j >= int64_t{0}) && (j < al_len(v))), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
  const auto ins = al_if(al_is_vec(ow), [&]() { return al_at(v, j); }, [&]() { return nullptr; });
  const auto fp_p = al_member(al_map_get_or(al_at_c<3>(af), nm, "val"), sexp("f64", "f32"));
  if (al_truthy(xav_str_starts_with_p(loc, "="))) {
    return xav_a64_csp_alias_err(af, v, hm, nm, ds, a, al_sub(loc, int64_t{1}, al_len(loc)));
  } else if (!(al_is_vec(ow) &&
    (al_at_c<0>(ow) == al_nth(int64_t{0}, ds)) &&
    al_equal(al_at_c<2>(ow), path) &&
    ((al_at_c<1>(ow) == al_nth(int64_t{1}, ds)) ||
      xav_a64_csp_fused_into_p(
        hm,
        v,
        al_nth(int64_t{0}, ds),
        al_nth(int64_t{1}, ds),
        al_at_c<1>(ow)
      )))) {
    return al_cat("def anchor of ", nm, " lies outside the ", path, " range of its AIR instruction");
  } else if (!(al_nth(int64_t{2}, a) == al_nth(int64_t{2}, ds))) {
    return al_cat("def anchor of ", nm, " names result position ", al_str(al_nth(int64_t{2}, a)));
  } else if (slot < int64_t{0}) {
    return al_cat("def location ", loc, " of ", nm, " is no register");
  } else if (xav_a64_csp_call_op_p(op) && (al_nth(int64_t{2}, ds) == int64_t{0})) {
    if (al_equal(xav_a64_csp_alist_v(
        path,
        al_map_get_or(bound, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds)), nullptr)
      ), al_cons(j, path)) &&
      al_equal(loc, (al_truthy(fp_p) ? "d0" : "x0"))) {
      return std::nullopt;
    } else {
      return al_cat("def of call result ", nm, " is not its machine call writing ", (al_truthy(fp_p) ? "d0" : "x0"));
    }
  } else if (xav_a64_csp_call_op_p(op) &&
    al_equal(xav_a64_csp_alist_v(
      path,
      al_map_get_or(bound, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds)), nullptr)
    ), al_cons(j, path))) {
    if (al_equal(loc, xav_a64_csp_abi_res(
      al_nth(int64_t{0}, pi),
      al_nth(int64_t{2}, ds),
      int64_t{0},
      int64_t{0},
      int64_t{0}
    ))) {
      return std::nullopt;
    } else {
      return al_cat("def of call result ", nm, " at its call is not its ABI result register");
    }
  } else if (al_truthy(al_member(al_head(ins), sexp(al_sym("bl"), al_sym("blr")))) &&
    al_equal(xav_a64_csp_head(al_nth(int64_t{1}, al_map_get_or(cm, j, al_list(j, sexp(al_sym("air")), int64_t{0})))), "air")) {
    return al_cat("def of ", nm, " is bound to the call of another AIR instruction");
  } else if (al_truthy(al_member(al_head(ins), sexp(al_sym("bl"), al_sym("blr")))) &&
    (!(al_equal(loc, "x0")))) {
    return al_cat("def of ", nm, " at a backend call is not its result x0");
  } else if (al_truthy(((slot < int64_t{32}) ? ((xav_a64_gpr_write_mask(ins) & xav_bit(slot)) == int64_t{0}) : ((xav_a64_fp_dest_mask(ins) & xav_bit(al_fx_sub(slot, int64_t{32}))) == int64_t{0})))) {
    return al_cat("def anchor of ", nm, " does not write ", loc);
  } else {
    return std::nullopt;
  }
}

/// ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
/// `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
// local
[[nodiscard]] std::string xav_a64_csp_abi_res(std::vector<AlVal> ds, int64_t pos, int64_t i, int64_t g, int64_t f) {
  const auto fp_p = al_and(
    al_is_pair(ds),
    [&]() -> AlVal {
      return al_member(al_tail(al_head(ds)), sexp("f64", "f32"));
    }
  );
  if (al_list_empty(ds)) {
    return "";
  } else if (i == pos) {
    if ((al_truthy(fp_p) ? f : g) >= int64_t{8}) {
      return "";
    } else if (al_truthy(fp_p)) {
      return al_cat("d", al_str(f));
    } else {
      return al_cat("x", al_str(g));
    }
  } else {
    return xav_a64_csp_abi_res(
      al_tail(ds),
      pos,
      al_fx_add(i, int64_t{1}),
      al_if(al_truthy(fp_p), [&]() { return g; }, [&]() { return al_fx_add(g, int64_t{1}); }),
      al_if(al_truthy(fp_p), [&]() { return al_fx_add(f, int64_t{1}); }, [&]() { return f; })
    );
  }
}

/// True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
/// holds its operand's bits (a load is no identity: it reads memory at its operand).
// local
[[nodiscard]] bool xav_a64_csp_copy_op_p(std::string op) {
  return al_truthy(al_member(op, sexp(
    "l.val.bits",
    "l.bits.val",
    "l.bitcast",
    "l.mov",
    "h.refine",
    "l.ptr.val",
    "l.val.ptr"
  )));
}

/// True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
/// only: RA glue of a copy).
// local
[[nodiscard]] bool xav_a64_csp_no_reg_write_p(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return true;
  } else if (al_equal(al_at(v, s), sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}))) {
    return xav_a64_csp_no_reg_write_p(v, al_fx_add(s, int64_t{1}), e);
  } else if (!((xav_a64_gpr_write_mask(al_at(v, s)) & al_fx_sub(al_fx_sub(int64_t{2147483647}, int64_t{65536}), int64_t{131072})) == int64_t{0})) {
    return false;
  } else if (!(xav_a64_fp_dest_mask(al_at(v, s)) == int64_t{0})) {
    return false;
  } else {
    return xav_a64_csp_no_reg_write_p(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
/// instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
/// operand is `src` (the result shares its operand's token).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_alias_err(std::vector<AlVal> af, std::vector<AlVal> v, AlMap hm, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, std::string src) {
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds));
  const auto h = al_map_get_or(hm, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds)), nullptr);
  const auto op = al_nth(int64_t{1}, pi);
  if ((al_nth(int64_t{1}, a) == int64_t{-1}) &&
    (al_nth(int64_t{2}, a) == int64_t{0}) &&
    al_is_pair(h) &&
    xav_a64_csp_no_reg_write_p(v, al_nth(int64_t{0}, h), al_nth(int64_t{1}, h)) &&
    al_equal(xav_a64_csp_uses(pi, false), al_list(src)) &&
    (xav_a64_csp_copy_op_p(op) ||
      (al_equal(op, "l.fix.word") &&
        al_truthy(xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "tag0"))))) {
    return std::nullopt;
  } else {
    return al_cat("copy binding of ", nm, " to ", src, " is no codeless identity instruction");
  }
}

/// True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
/// nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
// local
[[nodiscard]] bool xav_a64_csp_fused_into_p(AlMap hm, std::vector<AlVal> v, int64_t bid, int64_t idx, int64_t i2) {
  const auto h = al_map_get_or(hm, xav_a64_csp_pk(bid, idx), nullptr);
  return (al_is_pair(h) &&
    xav_a64_csp_nocode_p(v, al_nth(int64_t{0}, h), al_nth(int64_t{1}, h)) &&
    (((i2 > idx) && xav_a64_csp_nocode_between_p(hm, v, bid, al_fx_add(idx, int64_t{1}), i2)) ||
      ((i2 < idx) && xav_a64_csp_nocode_between_p(hm, v, bid, al_fx_add(i2, int64_t{1}), idx))));
}

/// True when v[s, e) holds no instruction but labels.
// local
[[nodiscard]] bool xav_a64_csp_nocode_p(std::vector<AlVal> v, int64_t s, int64_t e) {
  if (s >= e) {
    return true;
  } else if (!(al_eq(al_head(al_at(v, s)), al_sym("lbl")))) {
    return false;
  } else {
    return xav_a64_csp_nocode_p(v, al_fx_add(s, int64_t{1}), e);
  }
}

/// True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p).
// local
[[nodiscard]] bool xav_a64_csp_nocode_between_p(AlMap hm, std::vector<AlVal> v, int64_t bid, int64_t i, int64_t k) {
  if (i >= k) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), nullptr);
    return (al_is_pair(h) &&
      (!(xav_a64_csp_nocode_p(v, al_nth(int64_t{0}, h), al_nth(int64_t{1}, h)))));
  }())) {
    return false;
  } else {
    return xav_a64_csp_nocode_between_p(hm, v, bid, al_fx_add(i, int64_t{1}), k);
  }
}

/// True when the hot ranges of instructions [i, k) of block `bid` are all empty.
// local
[[nodiscard]] bool xav_a64_csp_empty_between_p(AlMap hm, int64_t bid, int64_t i, int64_t k) {
  if (i >= k) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), nullptr);
    return (al_is_pair(h) && (al_nth(int64_t{0}, h) < al_nth(int64_t{1}, h)));
  }())) {
    return false;
  } else {
    return xav_a64_csp_empty_between_p(hm, bid, al_fx_add(i, int64_t{1}), k);
  }
}

/// A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
/// (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
/// checks (xav-a64-csp-anchor-err) and no two values share an anchor.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, AlMap, AlMap> xav_a64_csp_defs_check(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, std::vector<AlVal> sp, std::vector<AlVal> ds0, AlMap hm, AlMap cm) {
  const auto dsites = xav_a64_csp_def_sites(af);
  const auto prm_p = [=](auto d) -> bool {
    return al_equal(al_nth(int64_t{1}, d), sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})));
  };
  const auto ds = xav_list_fold(
    [=](std::vector<AlVal> a, auto d) -> std::vector<AlVal> {
      if (al_truthy(prm_p(d))) {
        return a;
      } else {
        return al_append(a, al_list(d));
      }
    },
    nullptr,
    ds0
  );
  const auto pl = xav_a64_csp_param_locs(
    af,
    xav_list_fold(
      [=](std::vector<AlVal> a, auto d) -> std::vector<AlVal> {
        if (al_truthy(prm_p(d))) {
          return al_cons(d, a);
        } else {
          return a;
        }
      },
      nullptr,
      ds0
    )
  );
  const auto r = al_if(al_is_str(pl), [&]() { return al_list(pl, AlMap{}); }, [&]() { return xav_a64_csp_defs_fold(af, v, ov, bound, sp, ds, dsites, hm, cm); });
  return std::make_tuple(al_nth(int64_t{0}, r), al_if(al_is_str(pl), [&]() { return al_nth(int64_t{1}, r); }, [&]() { return al_put(al_nth(int64_t{1}, r), int64_t{-2}, pl); }), xav_list_fold(
    [=](AlMap m, auto d) -> AlMap {
      if (al_truthy(xav_str_starts_with_p(al_nth(int64_t{2}, d), "="))) {
        return al_put(m, al_nth(int64_t{0}, d), al_sub(al_nth(int64_t{2}, d), int64_t{1}, al_len(al_nth(int64_t{2}, d))));
      } else {
        return m;
      }
    },
    AlMap{},
    ds
  ));
}

/// Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
/// parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
// local
[[nodiscard]] AlVal xav_a64_csp_param_locs(std::vector<AlVal> af, std::vector<AlVal> ps) {
  const auto all = xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      return xav_list_fold(
        [=](AlMap m2, auto p) -> AlMap {
          return al_put(m2, al_head(p), true);
        },
        m,
        al_at_c<2>(b)
      );
    },
    AlMap{},
    al_at_c<1>(af)
  );
  return xav_list_fold(
    [=](auto acc, auto d) -> AlVal {
      if (al_is_str(acc)) {
        return acc;
      } else if (!(al_has(all, al_nth(int64_t{0}, d)))) {
        return al_cat("parameter record names no block parameter: ", al_nth(int64_t{0}, d));
      } else if (al_has(acc, al_nth(int64_t{0}, d))) {
        return al_cat("duplicate parameter record of ", al_nth(int64_t{0}, d));
      } else if (xav_a64_csp_param_loc_slot(al_nth(int64_t{2}, d)) == int64_t{-1}) {
        return al_cat("parameter location ", al_nth(int64_t{2}, d), " of ", al_nth(int64_t{0}, d), " is no register");
      } else {
        return al_put(acc, al_nth(int64_t{0}, d), xav_a64_csp_param_loc_slot(al_nth(int64_t{2}, d)));
      }
    },
    AlMap{},
    ps
  );
}

/// Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_defs_fold(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, AlMap bound, std::vector<AlVal> sp, std::vector<AlVal> ds, AlMap dsites, AlMap hm, AlMap cm) {
  return xav_list_fold(
    [=](AlVal acc, AlVal d) -> AlVal {
      const auto err = al_nth(int64_t{0}, acc);
      const auto dm = al_nth(int64_t{1}, acc);
      const auto seen = al_nth(int64_t{2}, acc);
      if (!al_is_null(err)) {
        return acc;
      } else if (al_has(seen, al_nth(int64_t{0}, d))) {
        return al_list(al_cat("duplicate def record of ", al_nth(int64_t{0}, d)), dm, seen);
      } else if (!(al_has(dsites, al_nth(int64_t{0}, d)))) {
        return al_list(al_cat("def record names no AIR-L value: ", al_nth(int64_t{0}, d)), dm, seen);
      } else {
        const auto ae = xav_list_fold(
          [=](AlVal e, auto a) -> AlVal {
            if (al_is_null(e)) {
              return xav_a64_csp_anchor_err(
                af,
                v,
                ov,
                bound,
                sp,
                al_nth(int64_t{0}, d),
                al_narrow<std::vector<AlVal>>(al_get(dsites, al_nth(int64_t{0}, d))),
                al_narrow<std::vector<AlVal>>(a),
                al_nth(int64_t{2}, d),
                hm,
                cm
              );
            } else {
              return e;
            }
          },
          nullptr,
          al_nth(int64_t{1}, d)
        );
        if (!al_is_null(ae)) {
          return al_list(ae, dm, seen);
        } else if ((!(al_truthy(xav_str_starts_with_p(al_nth(int64_t{2}, d), "=")))) &&
          al_truthy(xav_list_fold(
            [=](bool acc2, auto a) -> bool {
              return (acc2 ||
                al_truthy(xav_list_fold(
                  [=](bool x, auto w) -> bool {
                    return (x ||
                      al_equal(al_nth(int64_t{1}, w), xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(al_narrow<std::vector<AlVal>>(a), al_nth(int64_t{2}, d)))));
                  },
                  nullptr,
                  al_map_get_or(dm, al_nth(int64_t{1}, a), nullptr)
                )));
            },
            nullptr,
            al_nth(int64_t{1}, d)
          ))) {
          return al_list(al_cat("two values share the def anchor of ", al_nth(int64_t{0}, d)), dm, seen);
        } else {
          return al_list(
            nullptr,
            [&]() -> AlVal {
              if (al_truthy(xav_str_starts_with_p(al_nth(int64_t{2}, d), "="))) {
                return dm;
              } else {
                return xav_list_fold(
                  [=](AlMap m, auto a) -> AlMap {
                    return al_put(m, al_nth(int64_t{1}, a), al_cons(al_list(
                      al_nth(int64_t{0}, d),
                      xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(al_narrow<std::vector<AlVal>>(a), al_nth(int64_t{2}, d))),
                      (xav_a64_csp_dup_anchor_p(a) ||
                        xav_a64_csp_in_own_p(
                          hm,
                          al_narrow<std::vector<AlVal>>(al_get(dsites, al_nth(int64_t{0}, d))),
                          al_nth(int64_t{1}, a)
                        ))
                    ), al_map_get_or(m, al_nth(int64_t{1}, a), nullptr)));
                  },
                  dm,
                  al_nth(int64_t{1}, d)
                );
              }
            }(),
            al_put(seen, al_nth(int64_t{0}, d), true)
          );
        }
      }
    },
    al_list(nullptr, AlMap{}, AlMap{}),
    ds
  );
}

/// AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_use_pos(std::vector<AlVal> af, auto li, std::string nm) {
  return xav_list_fold(
    [=](std::vector<AlVal> acc, auto b) -> std::vector<AlVal> {
      const auto iv = al_at_c<6>(b);
      const auto a1 = xav_list_fold(
        [=](std::vector<AlVal> a, auto i) -> std::vector<AlVal> {
          if (al_truthy(al_member(nm, xav_a64_csp_uses(al_at(iv, i), false)))) {
            return al_cons(al_cons(al_at_c<0>(b), i), a);
          } else {
            return a;
          }
        },
        acc,
        xav_a64_csp_range(int64_t{0}, al_len(iv), {})
      );
      if (al_truthy(al_member(nm, xav_a64_csp_term_uses(af, li, al_at_c<4>(b))))) {
        return al_cons(al_cons(al_at_c<0>(b), al_len(iv)), a1);
      } else {
        return a1;
      }
    },
    nullptr,
    al_at_c<1>(af)
  );
}

/// Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
/// some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
/// `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
/// available after the call, at every later instruction of the call's block that reads it and,
/// when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
/// instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
/// missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
// local
[[nodiscard]] AlMap xav_a64_csp_watches(std::vector<AlVal> af, std::vector<AlVal> li, AlMap hm, AlMap cm_cold, std::vector<AlVal> sites, AlMap w, AlMap al, std::vector<AlVal> v, AlMap cs, AlMap gcs) {
  if (al_list_empty(sites)) {
    return w;
  } else {
    const auto s = al_head(sites);
    const auto j = al_nth(int64_t{0}, s);
    const auto bid = al_nth(int64_t{1}, s);
    const auto idx = al_nth(int64_t{2}, s);
    const auto la = xav_a64_csp_live_across(af, li, bid, idx);
    const auto lc0 = xav_list_fold(
      [=](std::vector<AlVal> a, auto nm) -> std::vector<AlVal> {
        if (al_has(cs, nm)) {
          return a;
        } else {
          return al_cons(xav_a64_csp_root(al, al_narrow<std::string>(nm), int64_t{16}), a);
        }
      },
      nullptr,
      la
    );
    const auto lty = xav_list_fold(
      [=](AlMap m, auto nm) -> AlMap {
        if (al_has(cs, nm)) {
          return m;
        } else {
          const auto r = xav_a64_csp_root(al, al_narrow<std::string>(nm), int64_t{16});
          const auto ty = al_if(al_truthy(al_member(al_map_get_or(gcs, r, nullptr), sexp(al_sym("b1"), al_sym("tag0")))), [&]() { return "i64"; }, [&]() { return al_map_get_or(al_at_c<3>(af), nm, "val"); });
          if (al_equal(al_map_get_or(m, r, ""), "val")) {
            return m;
          } else {
            return al_put(m, r, ty);
          }
        }
      },
      AlMap{},
      la
    );
    const auto lc = xav_list_fold(
      [=](std::vector<AlVal> a, auto nm) -> std::vector<AlVal> {
        if (al_has(al_nth(int64_t{3}, s), nm)) {
          return al_cons(nm, a);
        } else {
          return a;
        }
      },
      nullptr,
      lc0
    );
    const auto pi = xav_a64_csp_air_ins(af, bid, idx);
    const auto res = [&]() -> AlVal {
      if (xav_a64_csp_call_op_p(al_nth(int64_t{1}, pi))) {
        return xav_list_fold(
          [=](std::vector<AlVal> a, auto d) -> std::vector<AlVal> {
            return al_cons(xav_a64_csp_root(al, al_head(d), int64_t{16}), a);
          },
          nullptr,
          al_nth(int64_t{0}, pi)
        );
      } else {
        return nullptr;
      }
    }();
    const auto ni = al_len(al_at_c<6>(al_at(al_at_c<10>(af), bid)));
    const auto w1 = al_put(w, j, al_cons(al_cons(al_sym("r1"), al_map_fold([=](std::vector<AlVal> a, auto nm, auto ty) -> std::vector<AlVal> {
      return al_cons(al_cons(nm, ty), a);
    }, nullptr, lty)), al_map_get_or(w, j, nullptr)));
    const auto tr = al_map_get_or(hm, xav_a64_csp_pk(bid, ni), nullptr);
    const auto lt = xav_a64_csp_live_before(af, li, bid, al_fx_sub(ni, int64_t{1}));
    const auto lco = xav_list_fold(
      [=](std::vector<AlVal> a, auto nm) -> std::vector<AlVal> {
        if (xav_a64_csp_live_root_p(lt, al, al_narrow<std::string>(nm))) {
          return al_cons(nm, a);
        } else {
          return a;
        }
      },
      nullptr,
      al_append(res, lc)
    );
    const auto tj0 = [&]() -> AlVal {
      if (!al_is_pair(tr)) {
        return int64_t{-1};
      } else if (al_nth(int64_t{0}, tr) < al_nth(int64_t{1}, tr)) {
        return al_nth(int64_t{0}, tr);
      } else {
        return al_fx_sub(xav_a64_csp_blk_last_end(hm, bid, ni, int64_t{-1}), int64_t{1});
      }
    }();
    const auto cut = xav_a64_csp_first_cut(v, al_fx_add(j, int64_t{1}), tj0);
    const auto lbl_cut_p = (((cut >= int64_t{0}) && al_eq(al_head(al_at(v, cut)), al_sym("lbl"))) ||
      ((cut < int64_t{0}) && (tj0 > j) && al_eq(al_head(al_at(v, tj0)), al_sym("lbl"))));
    const auto tj = [&]() -> AlVal {
      if ((cut >= int64_t{0}) && al_eq(al_head(al_at(v, cut)), al_sym("lbl"))) {
        return al_fx_sub(cut, int64_t{1});
      } else if (cut >= int64_t{0}) {
        return cut;
      } else if (al_truthy(lbl_cut_p)) {
        return al_fx_sub(tj0, int64_t{1});
      } else {
        return tj0;
      }
    }();
    const auto post_p = al_or(
      lbl_cut_p,
      [&]() -> AlVal {
        return ((cut < int64_t{0}) && al_is_pair(tr) && (al_nth(int64_t{0}, tr) >= al_nth(int64_t{1}, tr)));
      }
    );
    const auto wk = al_if(al_truthy(post_p), [&]() { return al_fx_sub(int64_t{-2}, tj); }, [&]() { return tj; });
    const auto w2 = al_if(((tj > j) || (al_truthy(post_p) && (tj == j))), [&]() { return al_put(w1, wk, al_cons(al_cons(al_sym("avail"), lco), al_map_get_or(w1, wk, nullptr))); }, [&]() { return w1; });
    const auto iv = al_at_c<6>(al_at(al_at_c<10>(af), bid));
    const auto w3 = xav_a64_csp_cold_watch(v, cm_cold, bid, idx, j, lc, res, lco, iv, ni, al, w2);
    return xav_a64_csp_watches(
      af,
      li,
      hm,
      cm_cold,
      al_tail(sites),
      xav_a64_csp_blk_watches(
        iv,
        al_fx_add(idx, int64_t{1}),
        ni,
        hm,
        bid,
        idx,
        j,
        al,
        xav_a64_csp_set_of(al_append(res, lc)),
        w3
      ),
      al,
      v,
      cs,
      gcs
    );
  }
}

/// Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
/// `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
/// lowering merged into that code, which may read the value first), else `s0`.
// local
[[nodiscard]] int64_t xav_a64_csp_use_point(AlMap hm, int64_t bid, int64_t u, int64_t idx, int64_t j, int64_t s0) {
  const auto h = al_map_get_or(hm, xav_a64_csp_pk(bid, u), nullptr);
  if (al_is_pair(h) && (al_nth(int64_t{0}, h) < al_nth(int64_t{1}, h))) {
    if (al_nth(int64_t{0}, h) > j) {
      return al_nth(int64_t{0}, h);
    } else {
      return s0;
    }
  } else if (u <= al_fx_add(idx, int64_t{1})) {
    return s0;
  } else {
    const auto p = xav_a64_csp_use_point(hm, bid, al_fx_sub(u, int64_t{1}), idx, j, s0);
    if (p > j) {
      return p;
    } else {
      return s0;
    }
  }
}

/// Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
/// bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
/// their uses.
// local
[[nodiscard]] AlMap xav_a64_csp_consts(std::vector<AlVal> af) {
  return xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      return xav_list_fold(
        [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
          const auto ds = al_nth(int64_t{0}, pi);
          if (al_is_pair(ds) &&
            al_is_null(al_tail(ds)) &&
            al_is_pair(al_head(ds)) &&
            al_list_empty(xav_a64_csp_uses(pi, false)) &&
            (al_equal(al_nth(int64_t{1}, pi), "h.const") ||
              xav_a64_csp_copy_op_p(al_nth(int64_t{1}, pi)))) {
            return al_put(m2, al_head(al_head(ds)), xav_a64_csp_const_word(pi));
          } else {
            return m2;
          }
        },
        m,
        al_at_c<3>(b)
      );
    },
    AlMap{},
    al_at_c<1>(af)
  );
}

/// Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none.
// local
[[nodiscard]] AlMap xav_a64_csp_held_names(auto st) {
  if (!al_is_vec(st)) {
    return {};
  } else {
    const auto add = [=](AlMap m, auto x) -> AlMap {
      return xav_list_fold(
        [=](AlMap m2, auto nm) -> AlMap {
          return al_put(m2, nm, true);
        },
        m,
        xav_a64_csp_tnames(x)
      );
    };
    return al_map_fold([=](AlMap m, [[maybe_unused]] int64_t k, auto x) -> AlMap {
      return add(m, x);
    }, xav_list_fold(
      [=](AlMap m, auto r) -> AlMap {
        return add(m, al_at(st, r));
      },
      AlMap{},
      xav_a64_csp_all_slots(int64_t{63}, {})
    ), al_at_c<64>(st));
  }
}

/// Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
/// line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
// local
[[nodiscard]] int64_t xav_a64_csp_first_cut(std::vector<AlVal> v, int64_t i, int64_t e) {
  if (i >= e) {
    return int64_t{-1};
  } else if (xav_a64_csp_site_cut_p(al_at(v, i))) {
    return i;
  } else {
    return xav_a64_csp_first_cut(v, al_fx_add(i, int64_t{1}), e);
  }
}

/// End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1.
// local
[[nodiscard]] int64_t xav_a64_csp_blk_last_end(AlMap hm, int64_t bid, int64_t i, int64_t best) {
  if (i < int64_t{0}) {
    return best;
  } else {
    const auto h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), nullptr);
    return xav_a64_csp_blk_last_end(
      hm,
      bid,
      al_fx_sub(i, int64_t{1}),
      [&]() -> AlVal {
        if (al_is_pair(h) &&
          (al_nth(int64_t{0}, h) < al_nth(int64_t{1}, h)) &&
          (al_nth(int64_t{1}, h) > best)) {
          return al_nth(int64_t{1}, h);
        } else {
          return best;
        }
      }()
    );
  }
}

/// AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_use_pos_root(std::vector<AlVal> af, auto li, std::string nm, AlMap al) {
  return al_map_fold([=](std::vector<AlVal> acc, std::string k, [[maybe_unused]] auto ty) -> std::vector<AlVal> {
    if (al_equal(xav_a64_csp_root(al, k, int64_t{16}), nm)) {
      return al_append(xav_a64_csp_use_pos(af, li, k), acc);
    } else {
      return acc;
    }
  }, xav_a64_csp_use_pos(af, li, nm), al_at_c<3>(af));
}

/// `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
/// dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
// local
[[nodiscard]] AlVal xav_a64_csp_bind_fn(std::vector<AlVal> prep, AlVal im, AlVal ds) {
  const auto fnf = al_if(al_is_pair(al_tail(im)), [&]() { return al_nth(int64_t{1}, im); }, [&]() { return nullptr; });
  const auto named = (al_is_pair(fnf) &&
    al_equal(xav_a64_csp_head(fnf), "fn") &&
    (xav_list_len(fnf) == int64_t{2}));
  const auto nm = al_if(al_truthy(named), [&]() { return xav_a64_csp_atom(al_nth(int64_t{1}, fnf)); }, [&]() { return ""; });
  const auto af = al_if(al_truthy(named), [&]() { return al_map_get_or(al_at_c<2>(prep), nm, nullptr); }, [&]() { return nullptr; });
  if (al_is_null(al_at_c<1>(prep))) {
    if (al_is_null(al_tail(im)) && al_is_null(ds)) {
      return std::vector<AlVal>{nullptr, nullptr};
    } else {
      return "imap/def bindings in a dump without AIR-L";
    }
  } else if (!al_truthy(named)) {
    return "csp-v1 imap does not name its AIR-L function";
  } else if (al_is_null(af)) {
    return al_cat("csp-v1 imap names no AIR-L function of the dump: ", nm);
  } else if (al_truthy(xav_air_list_has_id_p(al_at_c<5>(af), "a64-aead-hw"))) {
    if (al_is_null(al_tail(al_tail(im))) && al_is_null(ds)) {
      return std::vector<AlVal>{nullptr, nullptr};
    } else {
      return "an a64-aead-hw leaf carries no AIR binding";
    }
  } else {
    return std::vector<AlVal>{af, al_tail(al_tail(im))};
  }
}

/// Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
/// when every csp-v1 record checks.
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_ev(std::vector<AlVal> prep, std::vector<AlVal> fent, AlVal ev, std::vector<AlVal> v) {
  const auto sec = al_if((al_is_pair(ev) && (xav_list_len(ev) >= int64_t{3})), [&]() { return xav_a64_csp_find_sec(al_tail(al_tail(ev)), nullptr); }, [&]() { return "malformed evidence"; });
  const auto ok_shape = al_and(
    al_is_pair(sec),
    [&]() -> AlVal {
      return al_and(
        (xav_list_len(sec) >= int64_t{7}),
        [&]() -> AlVal {
          return al_and(
            fixnump(al_nth(int64_t{1}, sec)),
            [&]() -> AlVal {
              return al_and(
                fixnump(al_nth(int64_t{2}, sec)),
                [&]() -> AlVal {
                  return ((al_nth(int64_t{1}, sec) >= int64_t{0}) &&
                    (al_nth(int64_t{2}, sec) >= int64_t{-1}) &&
                    al_equal(xav_a64_csp_head(al_nth(int64_t{3}, sec)), "imap") &&
                    al_equal(xav_a64_csp_head(al_nth(int64_t{4}, sec)), "def") &&
                    al_equal(al_nth(int64_t{5}, sec), sexp(al_sym("use"))) &&
                    al_equal(xav_a64_csp_head(al_nth(int64_t{6}, sec)), "calls"));
                }
              );
            }
          );
        }
      );
    }
  );
  if (al_is_str(sec)) {
    return sec;
  } else if (!al_truthy(ok_shape)) {
    return "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section";
  } else if (!(al_is_null(xav_a64_csp_calls_shape_err(al_tail(al_nth(int64_t{6}, sec)))))) {
    return xav_a64_csp_calls_shape_err(al_tail(al_nth(int64_t{6}, sec)));
  } else if (!(al_is_null(xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, int64_t{7}))))) {
    return xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, int64_t{7}));
  } else if (!(al_is_null(xav_a64_csp_def_shape_err(al_tail(al_nth(int64_t{4}, sec)))))) {
    return xav_a64_csp_def_shape_err(al_tail(al_nth(int64_t{4}, sec)));
  } else {
    const auto bf = xav_a64_csp_bind_fn(prep, al_nth(int64_t{3}, sec), al_tail(al_nth(int64_t{4}, sec)));
    if (al_is_str(bf)) {
      return bf;
    } else if (!al_is_null(xav_a64_csp_imap_shape_err(al_at_c<1>(bf)))) {
      return xav_a64_csp_imap_shape_err(al_at_c<1>(bf));
    } else {
      return xav_a64_csp_check_body(prep, fent, sec, al_at_c<0>(bf), al_at_c<1>(bf), v);
    }
  }
}

/// Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free).
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_body(std::vector<AlVal> prep, std::vector<AlVal> fent, std::vector<AlVal> sec, auto af, std::vector<AlVal> es, std::vector<AlVal> v) {
  const auto n = al_len(v);
  const auto nn = al_nth(int64_t{1}, sec);
  const auto fr = xav_a64_csp_frame(v);
  const auto cm = xav_a64_csp_calls_map(al_tail(al_nth(int64_t{6}, sec)), AlMap{});
  const auto sm = xav_a64_csp_sites_map(xav_a64_csp_drop(sec, int64_t{7}), {});
  if (!((al_head(fr) == nn) && (al_tail(fr) == al_nth(int64_t{2}, sec)))) {
    return al_cat("csp-v1 frame (N ", al_str(nn), ", PEND ", al_str(al_nth(int64_t{2}, sec)), ") differs from the prologue (N ", al_str(al_head(fr)), ", PEND ", al_str(al_tail(fr)), ")");
  } else if ((nn > int64_t{0}) && (!(al_equal(al_nth(int64_t{1}, fent), nn)))) {
    return al_cat("csp-v1 N ", al_str(nn), " differs from the entry's counted slots ", al_str(al_nth(int64_t{1}, fent)));
  } else if (al_is_str(cm)) {
    return cm;
  } else if (al_is_str(sm)) {
    return sm;
  } else if (al_is_null(af)) {
    return xav_a64_csp_check_full(
      prep,
      nullptr,
      v,
      cm,
      sm,
      nullptr,
      al_tail(al_nth(int64_t{4}, sec)),
      nn,
      fent
    );
  } else {
    const auto [e1, b] = xav_a64_csp_imap_check(es, af, v);
    if (!al_is_null(e1)) {
      return e1;
    } else {
      return xav_a64_csp_check_full(
        prep,
        af,
        v,
        cm,
        sm,
        b,
        al_tail(al_nth(int64_t{4}, sec)),
        nn,
        fent
      );
    }
  }
}

/// Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
/// AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
/// does not match is a rejection.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_full(std::vector<AlVal> prep, auto af, std::vector<AlVal> v, AlMap cm, AlMap sm, auto b, std::vector<AlVal> ds, int64_t nn, std::vector<AlVal> fent) {
  const auto n = al_len(v);
  const auto ov = al_if(al_is_vec(b), [&]() { return al_at_c<0>(b); }, [&]() { return al_vec_from_list(xav_a64_csp_nils(n, nullptr)); });
  const auto [e2, bound] = xav_a64_csp_calls_loop(prep, af, v, int64_t{0}, n, cm, ov, int64_t{0}, AlMap{});
  const auto sp = xav_a64_csp_spans(v, int64_t{0}, n, nullptr, nullptr, {}, {});
  const auto e2m = al_if((al_is_null(e2) && al_is_vec(af)), [&]() { return xav_a64_csp_missing_calls(prep, af, v, al_at_c<1>(b), al_at_c<2>(b), bound, int64_t{0}); }, [&]() { return nullptr; });
  if (!al_is_null(e2)) {
    return e2;
  } else if (!al_is_null(e2m)) {
    return e2m;
  } else if (al_is_vec(af) &&
    al_truthy(xav_a64_csp_elig_err(prep, al_narrow<std::vector<AlVal>>(af), cm, sm, bound, ov))) {
    return xav_a64_csp_elig_err(prep, al_narrow<std::vector<AlVal>>(af), cm, sm, bound, ov);
  } else if (al_truthy(xav_a64_csp_sites_loop(
    v,
    sp,
    int64_t{0},
    n,
    nn,
    sm,
    int64_t{0},
    cm,
    xav_a64_csp_ordinary(prep, af, cm)
  ))) {
    return xav_a64_csp_sites_loop(
      v,
      sp,
      int64_t{0},
      n,
      nn,
      sm,
      int64_t{0},
      cm,
      xav_a64_csp_ordinary(prep, af, cm)
    );
  } else if (al_is_null(af)) {
    return xav_a64_csp_tokens(prep, nullptr, v, cm, sm, nullptr, {}, {}, nn, fent, sp, {});
  } else {
    const auto [e3, dm, al] = xav_a64_csp_defs_check(
      al_narrow<std::vector<AlVal>>(af),
      v,
      ov,
      bound,
      sp,
      ds,
      al_at_c<1>(b),
      cm
    );
    if (!al_is_null(e3)) {
      return e3;
    } else {
      return xav_a64_csp_tokens(prep, af, v, cm, sm, b, bound, dm, nn, fent, sp, al);
    }
  }
}

/// Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
/// whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
/// whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
/// their words alone (xav-a64-csp-stale).
// local
[[nodiscard]] AlMap xav_a64_csp_raw_roots(std::vector<AlVal> af, AlMap cm, std::vector<AlVal> ov, AlMap eqv, AlMap gcs) {
  const auto li = xav_a64_csp_live_in(af);
  const auto pf = al_map_fold([=](AlMap a, auto nm, [[maybe_unused]] auto ty) -> AlMap {
    if (al_truthy(al_member(al_map_get_or(gcs, xav_a64_csp_root(eqv, al_narrow<std::string>(nm), int64_t{16}), nullptr), sexp(al_sym("b1"), al_sym("tag0"))))) {
      return al_put(a, nm, true);
    } else {
      return a;
    }
  }, AlMap{}, al_at_c<3>(af));
  return al_map_fold([=](AlMap m, int64_t j, auto r) -> AlMap {
    const auto ow = al_if(((j >= int64_t{0}) && (j < al_len(ov))), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
    if (al_is_vec(ow) && (al_nth(int64_t{2}, r) == int64_t{1})) {
      const auto ty = xav_list_fold(
        [=](AlMap t1, auto nm) -> AlMap {
          const auto rt = xav_a64_csp_root(eqv, al_narrow<std::string>(nm), int64_t{16});
          if (al_equal(al_map_get_or(t1, rt, ""), "val")) {
            return t1;
          } else {
            return al_put(t1, rt, al_map_get_or(al_at_c<3>(af), nm, "val"));
          }
        },
        AlMap{},
        xav_a64_csp_live_across(af, li, al_at_c<0>(ow), al_at_c<1>(ow))
      );
      return al_put(m, j, al_map_fold([=](AlMap a, auto rt, auto t2) -> AlMap {
        if (al_equal(t2, "val") &&
          (!(al_truthy(al_member(al_map_get_or(gcs, rt, nullptr), sexp(al_sym("b1"), al_sym("tag0"))))))) {
          return a;
        } else {
          return al_put(a, rt, true);
        }
      }, pf, ty));
    } else {
      return m;
    }
  }, AlMap{}, cm);
}

/// The token abstract interpretation and its check pass (A-CSP-2..6) for one entry.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_tokens([[maybe_unused]] std::vector<AlVal> prep, auto af, std::vector<AlVal> v, AlMap cm, [[maybe_unused]] AlMap sm, auto b, [[maybe_unused]] AlMap bound, AlMap dm, int64_t nn, std::vector<AlVal> fent, [[maybe_unused]] std::vector<AlVal> sp, AlMap al) {
  const auto n = al_len(v);
  const auto ov = al_if(al_is_vec(b), [&]() { return al_at_c<0>(b); }, [&]() { return al_vec_from_list(xav_a64_csp_nils(n, nullptr)); });
  const auto cfg = xav_a64_csp_cfg(
    v,
    al_if((xav_list_len(fent) >= int64_t{6}), [&]() { return al_nth(int64_t{5}, fent); }, [&]() { return nullptr; })
  );
  const auto nb = al_len(al_at_c<0>(cfg));
  const auto facts = al_map_fold([=](AlMap m, int64_t j, auto r) -> AlMap {
    return al_put(m, j, xav_a64_csp_call_fact(af, al_narrow<std::vector<AlVal>>(r)));
  }, AlMap{}, cm);
  const auto eqv = xav_a64_csp_eqv(af, al);
  const auto gcs = xav_a64_csp_gc_names(eqv, af);
  const auto cdm0 = xav_a64_csp_canon_defs(
    al_if(al_has(dm, int64_t{-2}), [&]() { return al_del(dm, int64_t{-2}); }, [&]() { return dm; }),
    eqv
  );
  const auto cdm = al_if(al_is_vec(af), [&]() { return xav_a64_csp_dup_val_defs(af, v, ov, eqv, cdm0, int64_t{0}, n); }, [&]() { return cdm0; });
  const auto cx0 = std::vector<AlVal>{
    cdm,
    facts,
    al_if(al_is_vec(af), [&]() { return al_at_c<3>(af); }, [&]() { return nullptr; }),
    nn,
    AlMap{},
    al_if(al_is_vec(af), [&]() { return xav_a64_csp_raw_roots(al_narrow<std::vector<AlVal>>(af), cm, ov, eqv, gcs); }, [&]() { return AlMap{}; }),
    gcs,
  };
  const auto li = al_if(al_is_vec(af), [&]() { return xav_a64_csp_live_in(al_narrow<std::vector<AlVal>>(af)); }, [&]() { return nullptr; });
  const auto ax = std::vector<AlVal>{
    af,
    al_if(al_is_vec(af), [&]() { return xav_a64_csp_param_ren(al_at_c<4>(af), int64_t{0}, int64_t{0}, {}, eqv); }, [&]() { return nullptr; }),
    ov,
    eqv,
    al_if(al_is_vec(b), [&]() { return al_at_c<1>(b); }, [&]() { return AlMap{}; }),
    v,
    al_map_get_or(dm, int64_t{-2}, AlMap{}),
    al_if(al_is_vec(af), [&]() { return xav_a64_csp_param_tc(al_at_c<4>(af), int64_t{0}, int64_t{0}, int64_t{0}, {}, eqv); }, [&]() { return nullptr; }),
    gcs,
    al_if(al_is_vec(af), [&]() { return xav_a64_csp_consts(al_narrow<std::vector<AlVal>>(af)); }, [&]() { return AlMap{}; }),
    li,
  };
  const auto bstart = [&]() -> AlVal {
    if (al_is_vec(b)) {
      return xav_a64_csp_dup_starts(
        ov,
        int64_t{1},
        n,
        xav_a64_csp_bstarts(al_narrow<std::vector<AlVal>>(af), al_at_c<1>(b))
      );
    } else {
      return AlMap{};
    }
  }();
  const auto fx0 = xav_a64_csp_fix(
    v,
    cfg,
    cx0,
    ax,
    bstart,
    std::vector<AlVal>{int64_t{0}},
    {},
    {},
    xav_a64_csp_fix_sweeps()
  );
  const auto sg = al_if(al_is_vec(fx0), [&]() { return xav_a64_csp_move_names(v, cfg, al_at_c<0>(fx0), cx0, ax, bstart); }, [&]() { return AlMap{}; });
  const auto cx = al_if((al_len(sg) == int64_t{0}), [&]() { return cx0; }, [&]() { return al_put(cx0, int64_t{4}, sg); });
  const auto fx = [&]() -> AlVal {
    if (al_len(sg) == int64_t{0}) {
      return fx0;
    } else {
      return xav_a64_csp_fix(
        v,
        cfg,
        cx,
        ax,
        bstart,
        std::vector<AlVal>{int64_t{0}},
        {},
        {},
        xav_a64_csp_fix_sweeps()
      );
    }
  }();
  const auto sites = [&]() -> AlVal {
    if (al_is_vec(fx)) {
      return al_map_fold([=](std::vector<AlVal> acc, int64_t j, auto r) -> std::vector<AlVal> {
        const auto ow = al_at(ov, j);
        if (al_is_vec(ow) && (al_nth(int64_t{2}, r) == int64_t{1})) {
          return al_cons(al_list(
            j,
            al_at_c<0>(ow),
            al_at_c<1>(ow),
            xav_a64_csp_held_names(xav_a64_csp_state_at(v, cfg, al_at_c<0>(fx), cx, ax, bstart, j))
          ), acc);
        } else {
          return acc;
        }
      }, nullptr, cm);
    } else {
      return nullptr;
    }
  }();
  const auto watch = [&]() -> AlVal {
    if (al_is_vec(af)) {
      return xav_a64_csp_watches(
        al_narrow<std::vector<AlVal>>(af),
        li,
        al_at_c<1>(b),
        al_at_c<2>(b),
        sites,
        {},
        eqv,
        v,
        al_at_c<9>(ax),
        gcs
      );
    } else {
      return AlMap{};
    }
  }();
  const auto k = std::vector<AlVal>{
    nn,
    xav_a64_csp_pro_map(v, int64_t{0}, n, {}, int64_t{-1}, int64_t{-1}),
    v,
    cx,
    watch,
  };
  if (!al_is_vec(fx)) {
    return "the token fixpoint does not converge";
  } else {
    return xav_a64_csp_check_blks(
      v,
      cfg,
      al_at_c<0>(fx),
      cx,
      ax,
      bstart,
      std::vector<AlVal>{
        nn,
        al_at_c<1>(k),
        v,
        al_at_c<2>(cx),
        watch,
        al_if(al_is_vec(af), [&]() { return al_at_c<8>(ax); }, [&]() { return AlMap{}; }),
        al_at_c<6>(ax),
        [&]() -> AlVal {
          if (al_is_vec(af)) {
            return xav_list_fold(
              [=](AlMap m, auto p) -> AlMap {
                return al_put(m, xav_a64_csp_root(eqv, al_head(p), int64_t{16}), true);
              },
              AlMap{},
              al_at_c<4>(af)
            );
          } else {
            return AlMap{};
          }
        }(),
      },
      int64_t{0},
      nb
    );
  }
}

/// Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
/// fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
/// computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
// local
[[nodiscard]] AlMap xav_a64_csp_move_names(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ins, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart) {
  return al_map_fold([=](AlMap m, int64_t j, auto ws) -> AlMap {
    const auto op = al_head(al_at(v, j));
    const auto st = [&]() -> AlVal {
      if (al_truthy(al_member(op, sexp(
        al_sym("mov-rr"),
        al_sym("fmov-dd"),
        al_sym("fmov-xd"),
        al_sym("fmov-dx"),
        al_sym("ldur-x"),
        al_sym("ldr-x"),
        al_sym("ldur-d"),
        al_sym("ldr-d")
      )))) {
        return xav_a64_csp_state_at(v, cfg, ins, cx, ax, bstart, j);
      } else {
        return nullptr;
      }
    }();
    const auto t0 = [&]() -> AlVal {
      if (al_is_null(st)) {
        return nullptr;
      } else {
        return xav_a64_csp_copy_src(
          st,
          al_at(v, j),
          al_if(al_is_pair(ws), [&]() { return al_head(al_tail(al_head(ws))); }, [&]() { return int64_t{-1}; })
        );
      }
    }();
    if (al_is_pair(t0) && al_eq(al_head(t0), al_sym("i")) && al_is_pair(ws)) {
      const auto jj = al_shr(al_tail(t0), int64_t{6});
      return al_put(m, jj, al_cons(al_cons(t0, al_head(al_head(ws))), al_map_get_or(m, jj, nullptr)));
    } else {
      return m;
    }
  }, AlMap{}, al_at_c<0>(cx));
}

/// The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached.
// local
[[nodiscard]] AlVal xav_a64_csp_state_at(std::vector<AlVal> v, std::vector<AlVal> cfg, std::vector<AlVal> ins, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, int64_t j) {
  const auto b = al_at(al_at_c<2>(cfg), j);
  const auto s0 = al_if(al_is_null(b), [&]() { return nullptr; }, [&]() { return al_at(ins, b); });
  if (al_is_null(s0)) {
    return nullptr;
  } else {
    return xav_a64_csp_run_blk(
      v,
      al_at(al_at_c<0>(cfg), b),
      j,
      s0,
      cx,
      ax,
      bstart,
      al_at(al_at_c<0>(cfg), b)
    );
  }
}

/// GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
/// value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
/// `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
/// too (xav-a64-csp-fxk-p).
// local
[[nodiscard]] AlMap xav_a64_csp_gc_names(AlMap eqv, auto af) {
  if (al_is_vec(af)) {
    return xav_a64_csp_tag0_prop(
      af,
      eqv,
      xav_a64_csp_entry_fix_names(
        af,
        eqv,
        int64_t{0},
        int64_t{16},
        xav_list_fold(
          [=](AlMap m, auto b) -> AlMap {
            return xav_list_fold(
              [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
                if (al_is_pair(al_nth(int64_t{0}, pi)) &&
                  al_is_pair(al_head(al_nth(int64_t{0}, pi))) &&
                  ((al_equal(al_nth(int64_t{1}, pi), "l.fix.word") &&
                      al_truthy(xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "tag0"))) ||
                    al_truthy(xav_a64_csp_air_tag0_p(pi)))) {
                  return al_put(m2, xav_a64_csp_root(eqv, al_head(al_head(al_nth(int64_t{0}, pi))), int64_t{16}), al_sym("tag0"));
                } else {
                  return m2;
                }
              },
              m,
              al_at_c<3>(b)
            );
          },
          al_map_fold([=](AlMap m, std::string nm, [[maybe_unused]] auto x) -> AlMap {
            return al_put(m, xav_a64_csp_root(eqv, nm, int64_t{16}), al_sym("tag0"));
          }, al_map_fold([=](AlMap m, std::string nm, auto ty) -> AlMap {
            if (al_equal(ty, "b1")) {
              return al_put(m, nm, al_sym("b1"));
            } else {
              return m;
            }
          }, xav_a64_csp_val_roots(eqv, al_at_c<3>(af)), al_at_c<3>(af)), al_at_c<11>(af)),
          al_at_c<1>(af)
        )
      ),
      int64_t{3}
    );
  } else {
    return {};
  }
}

/// Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
/// `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
// local
[[nodiscard]] AlMap xav_a64_csp_val_roots(AlMap eqv, auto vt) {
  if (al_is_map(vt)) {
    return al_map_fold([=](AlMap m, std::string nm, auto ty) -> AlMap {
      if (al_equal(ty, "val")) {
        return al_put(m, xav_a64_csp_root(eqv, nm, int64_t{16}), true);
      } else {
        return m;
      }
    }, AlMap{}, vt);
  } else {
    return {};
  }
}

/// Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
/// `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
/// class root (xav-a64-csp-root) names its token.
// local
[[nodiscard]] AlMap xav_a64_csp_eqv(auto af, AlMap al) {
  if (!al_is_vec(af)) {
    return al;
  } else {
    return xav_list_fold(
      [=](AlMap m, auto b) -> AlMap {
        return xav_list_fold(
          [=](AlMap m2, auto pi) -> AlMap {
            const auto vs = xav_a64_csp_uses(al_narrow<std::vector<AlVal>>(pi), false);
            if (al_is_pair(al_nth(int64_t{0}, pi)) &&
              al_is_null(al_tail(al_nth(int64_t{0}, pi))) &&
              (xav_list_len(vs) == int64_t{1}) &&
              (xav_a64_csp_copy_op_p(al_nth(int64_t{1}, pi)) ||
                (al_equal(al_nth(int64_t{1}, pi), "l.fix.word") &&
                  al_truthy(xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "tag0"))))) {
              return al_put(m2, al_head(al_head(al_nth(int64_t{0}, pi))), al_head(vs));
            } else {
              return m2;
            }
          },
          m,
          al_at_c<3>(b)
        );
      },
      al,
      al_at_c<1>(af)
    );
  }
}

/// Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
/// anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
/// weak token proves availability but carries no type), ROOT the name's identity-class root.
// local
[[nodiscard]] AlMap xav_a64_csp_canon_defs(AlMap dm, AlMap eqv) {
  return al_map_fold([=](AlMap m, int64_t j, auto ws) -> AlMap {
    return al_put(m, j, xav_list_fold(
      [=](std::vector<AlVal> a, auto w) -> std::vector<AlVal> {
        return al_cons(al_cons(al_cons((al_truthy(al_nth(int64_t{2}, w)) ? al_sym("v") : al_sym("w")), xav_a64_csp_root(eqv, al_nth(int64_t{0}, w), int64_t{16})), al_cons(al_nth(int64_t{1}, w), al_equal(xav_a64_csp_root(eqv, al_nth(int64_t{0}, w), int64_t{16}), al_nth(int64_t{0}, w)))), a);
      },
      nullptr,
      ws
    ));
  }, AlMap{}, dm);
}

/// True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
/// position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
/// this position, computes the next instruction's result: the binding is then weak).
// local
[[nodiscard]] bool xav_a64_csp_in_own_p(AlMap hm, std::vector<AlVal> ds, int64_t j) {
  const auto h = al_map_get_or(hm, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds)), nullptr);
  const auto h2 = al_map_get_or(hm, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_fx_add(al_nth(int64_t{1}, ds), int64_t{1})), nullptr);
  return (al_is_pair(h) &&
    (j >= al_nth(int64_t{0}, h)) &&
    (j < al_nth(int64_t{1}, h)) &&
    (!(al_is_pair(h2) && (al_nth(int64_t{0}, h2) == al_nth(int64_t{1}, h2)))));
}

/// True when some value of the live set `live` has `nm` as its alias root.
// local
[[nodiscard]] bool xav_a64_csp_live_root_p(AlMap live, AlMap al, std::string nm) {
  return al_truthy(al_map_fold([=](bool acc, std::string k, [[maybe_unused]] auto x) -> bool {
    return (acc || al_equal(xav_a64_csp_root(al, k, int64_t{16}), nm));
  }, nullptr, live));
}

/// `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
/// AIR call, all eight of each otherwise) and whether the call is a safepoint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_call_fact(auto af, std::vector<AlVal> r) {
  const auto o = al_nth(int64_t{1}, r);
  if (al_is_vec(af) && al_equal(xav_a64_csp_head(o), "air")) {
    const auto pi = xav_a64_csp_air_ins(
      al_narrow<std::vector<AlVal>>(af),
      al_nth(int64_t{1}, o),
      al_nth(int64_t{2}, o)
    );
    if (al_is_pair(pi) && (xav_list_len(al_nth(int64_t{0}, pi)) <= int64_t{1})) {
      return std::vector<AlVal>{int64_t{1}, int64_t{1}, (al_nth(int64_t{2}, r) == int64_t{1})};
    } else {
      return std::vector<AlVal>{int64_t{8}, int64_t{8}, (al_nth(int64_t{2}, r) == int64_t{1})};
    }
  } else {
    return std::vector<AlVal>{int64_t{8}, int64_t{8}, (al_nth(int64_t{2}, r) == int64_t{1})};
  }
}

/// Root of value name `nm` through the alias map `al` (at most 16 steps).
// local
[[nodiscard]] std::string xav_a64_csp_root(AlMap al, std::string nm, int64_t k) {
  if ((k <= int64_t{0}) || (!(al_has(al, nm)))) {
    return nm;
  } else {
    return xav_a64_csp_root(al, al_narrow<std::string>(al_get(al, nm)), al_fx_sub(k, int64_t{1}));
  }
}

/// `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
/// predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
/// edge renames apply there, a pass placed the copy after other code without a label).
// local
[[nodiscard]] AlMap xav_a64_csp_dup_starts(std::vector<AlVal> ov, int64_t j, int64_t n, AlMap m) {
  if (j >= n) {
    return m;
  } else {
    const auto o = al_at(ov, j);
    const auto p = al_at(ov, al_fx_sub(j, int64_t{1}));
    return xav_a64_csp_dup_starts(
      ov,
      al_fx_add(j, int64_t{1}),
      n,
      [&]() -> AlVal {
        if (al_is_vec(o) &&
          al_equal(al_at_c<2>(o), "dup") &&
          (!(al_is_vec(p) && al_equal(al_at_c<2>(p), "dup") && (al_at_c<0>(p) == al_at_c<0>(o)))) &&
          (!(al_has(m, j)))) {
          return al_put(m, j, al_at_c<0>(o));
        } else {
          return m;
        }
      }()
    );
  }
}

/// Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass).
// local
[[nodiscard]] AlMap xav_a64_csp_bstarts(std::vector<AlVal> af, AlMap hm) {
  return xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      const auto bid = al_at_c<0>(b);
      const auto h0 = al_map_get_or(hm, xav_a64_csp_pk(bid, int64_t{0}), nullptr);
      const auto ht = al_map_get_or(hm, xav_a64_csp_pk(bid, al_len(al_at_c<6>(b))), nullptr);
      if (al_is_pair(h0) &&
        al_is_pair(ht) &&
        (al_nth(int64_t{0}, h0) < al_nth(int64_t{1}, ht)) &&
        (!(al_has(m, al_nth(int64_t{0}, h0))))) {
        return al_put(m, al_nth(int64_t{0}, h0), bid);
      } else {
        return m;
      }
    },
    AlMap{},
    al_at_c<1>(af)
  );
}

/// Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
/// safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
/// entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
[[nodiscard]] std::tuple<bool, std::string> xav_a64_csp_check(std::vector<AlVal> fent, auto imap, [[maybe_unused]] auto cfg, auto lmod) {
  if (!(xav_list_len(fent) == int64_t{7})) {
    return std::make_tuple(true, "OK");
  } else {
    const auto prep = [&]() -> AlVal {
      if (al_is_vec(lmod) &&
        (al_len(lmod) > int64_t{1}) &&
        al_eq(al_at_c<0>(lmod), al_sym("csp-prep"))) {
        return lmod;
      } else {
        return xav_a64_csp_prep(lmod, nullptr, {});
      }
    }();
    const auto ev = al_nth(int64_t{6}, fent);
    if (al_truthy(al_at_c<4>(prep)) &&
      al_is_pair(ev) &&
      (xav_list_len(ev) >= int64_t{3}) &&
      al_equal(xav_a64_csp_find_sec(al_tail(al_tail(ev)), nullptr), "evidence lacks its (csp-v1 ...) section")) {
      return std::make_tuple(true, "OK");
    } else {
      const auto err = xav_a64_csp_check_ev(
        prep,
        fent,
        ev,
        al_if(al_is_vec(imap), [&]() { return imap; }, [&]() { return al_vec_from_list(al_nth(int64_t{4}, fent)); })
      );
      if (al_is_null(err)) {
        return std::make_tuple(true, "OK");
      } else {
        return std::make_tuple(false, al_cat(al_str(al_nth(int64_t{0}, fent)), ": [A-CSP] ", err));
      }
    }
  }
}

