// [Alien pure view (cpp) | 134 fns, 0 structs | 0 effectful]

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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

[[nodiscard]] std::tuple<bool, int64_t> xav_a64_tc_base_off(int64_t base, XaiIntIntMap tc_ptrs);
[[nodiscard]] bool xav_a64_cd_stp_pre_p(std::vector<AlVal> ins);
[[nodiscard]] bool xav_a64_match_jtbl_br_p(std::vector<AlVal> imap, int64_t i, auto r);
[[nodiscard]] int64_t xav_a64_dead_bits(int64_t m);
[[nodiscard]] bool xav_a64_dead_spill_p(std::vector<AlVal> ins, std::vector<AlVal> st);
[[nodiscard]] std::string xav_a64_unwind_deliver_err(auto tgt, std::vector<AlVal> st);
[[nodiscard]] int64_t xav_a64_catch_unwind_len(std::vector<AlVal> imap, int64_t s, int64_t e);
[[nodiscard]] std::vector<AlVal> xav_a64_hdlv_post(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst);
[[nodiscard]] int64_t xav_a64_hdlv_dead(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] bool xav_a64_hdlv_revive_p(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] int64_t xav_a64_hdlv_next(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] bool xav_a64_hdlv_mv_store_p(std::vector<AlVal> ins, std::vector<AlVal> st);
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_hdlv_loads(std::vector<AlVal> ins, std::vector<AlVal> st, auto fresh, int64_t mr, int64_t cr);
[[nodiscard]] int64_t xav_a64_hdlv_flags(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t h);
[[nodiscard]] std::string xav_a64_sa_param_store_err(std::string tgt, std::vector<AlVal> st, std::vector<AlVal> ctx, std::string fn_name, int64_t idx);
[[nodiscard]] std::string xav_a64_sa_ind_store_err(std::vector<AlVal> st, std::vector<AlVal> ctx, int64_t arg_mask, std::string fn_name, int64_t idx, std::string who);
[[nodiscard]] std::string xav_a64_sa_ind_disp_err(std::string tgt, std::vector<AlVal> st, std::vector<AlVal> ctx, int64_t creg, int64_t areg, int64_t skip, std::string fn_name, int64_t idx);
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_sa_loadw(int64_t b, int64_t off, int64_t w, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off, int64_t tc_probe);
[[nodiscard]] int64_t xav_a64_spm_pack(int64_t spm31, int64_t z0, int64_t wr, int64_t z11, int64_t okw);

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
    (r == int64_t{30}) ||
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

/// Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`).
// local
[[nodiscard]] int64_t xav_t2_a64_count_gprs(auto tys, int64_t n) {
  if ((!al_is_pair(tys)) || (n >= int64_t{8})) {
    return n;
  } else if (al_truthy(xav_t2_rep_fp_p(al_head(tys))) || al_truthy(xav_t2_rep_simd_p(al_head(tys)))) {
    return xav_t2_a64_count_gprs(al_tail(tys), n);
  } else {
    return xav_t2_a64_count_gprs(al_tail(tys), al_fx_add(n, int64_t{1}));
  }
}

/// Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
/// its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
/// `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
// local
[[nodiscard]] std::tuple<XaiStrIntMap, XaiStrIntMap> xav_t2_a64_air_maps_loop(auto fents, auto pos_afns, auto fmap, XaiStrIntMap rmv_m, XaiStrIntMap pm_m) {
  if (!al_is_pair(fents)) {
    return std::make_tuple(rmv_m, pm_m);
  } else {
    const auto fe = al_head(fents);
    const auto pafn = al_if(al_is_pair(pos_afns), [&]() { return al_head(pos_afns); }, [&]() { return nullptr; });
    const auto next_p = al_if(al_is_pair(pos_afns), [&]() { return al_tail(pos_afns); }, [&]() { return nullptr; });
    const auto fn_name = al_if((al_is_pair(fe) && al_is_str(al_nth(int64_t{0}, fe))), [&]() { return al_nth(int64_t{0}, fe); }, [&]() { return nullptr; });
    if (!al_is_str(fn_name)) {
      return xav_t2_a64_air_maps_loop(al_tail(fents), next_p, fmap, rmv_m, pm_m);
    } else {
      const auto [ok, _msg, afn] = xav_t2_bind_one_air_fn(fe, fn_name, fmap, pafn, true);
      if ((!al_truthy(ok)) || al_is_null(afn)) {
        return xav_t2_a64_air_maps_loop(al_tail(fents), next_p, fmap, rmv_m, pm_m);
      } else {
        const auto parts = xav_t2_air_fn_parts(afn);
        const auto ng = al_if(al_is_null(parts), [&]() { return int64_t{8}; }, [&]() { return xav_t2_a64_count_gprs(al_nth(int64_t{0}, parts), int64_t{0}); });
        const auto pm = al_fx_sub(xav_bit(ng), int64_t{1});
        const auto conv = al_if(al_is_null(parts), [&]() { return "legacy"; }, [&]() { return xav_t2_air_conv(al_nth(int64_t{2}, parts)); });
        const auto kr = al_if(((!al_is_null(parts)) && al_truthy(xav_t2_conv_has_p(conv, "raw-mv"))), [&]() { return xav_t2_a64_count_gprs(al_nth(int64_t{1}, parts), int64_t{0}); }, [&]() { return int64_t{0}; });
        return xav_t2_a64_air_maps_loop(
          al_tail(fents),
          next_p,
          fmap,
          al_if((kr >= int64_t{2}), [&]() { return al_put(rmv_m, fn_name, al_fx_sub(xav_bit(kr), int64_t{1})); }, [&]() { return rmv_m; }),
          al_put(pm_m, fn_name, pm)
        );
      }
    }
  }
}

/// Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent).
[[nodiscard]] std::tuple<XaiStrIntMap, XaiStrIntMap> xav_t2_a64_air_maps(auto fents, auto lmod) {
  const auto afns = al_if(al_is_null(lmod), [&]() { return nullptr; }, [&]() { return xav_t2_lmod_funcs(lmod); });
  if (al_is_null(afns) || (!al_is_pair(fents))) {
    return std::make_tuple(AlMap{}, AlMap{});
  } else {
    return xav_t2_a64_air_maps_loop(
      fents,
      al_if((xav_list_len(fents) == xav_list_len(afns)), [&]() { return afns; }, [&]() { return nullptr; }),
      xav_t2_air_fn_map(afns, AlMap{}),
      AlMap{},
      AlMap{}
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
          (lo < al_fx_add(al_at_c<3>(st), int64_t{16})) &&
          (hi > al_at_c<3>(st))) ||
        ((al_at_c<21>(st) < int64_t{0}) &&
          (lo < al_fx_add(al_at_c<21>(st), int64_t{16})) &&
          (hi > al_at_c<21>(st))) ||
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
    } else if ((b == int64_t{29}) || (b == int64_t{30}) || xav_a64_unk_ptr_reg_p(b, st)) {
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

/// Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
/// `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
// local
[[nodiscard]] std::string xav_a64_unwritten_read_err(std::vector<AlVal> ins, std::vector<AlVal> st, std::string fn_name, int64_t idx) {
  const auto u = al_at_c<32>(st);
  if (al_is_null(u)) {
    return "";
  } else {
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off")) || al_equal(xar_case_k, al_sym("ldar-x")) || al_equal(xar_case_k, al_sym("ldar-w")) || al_equal(xar_case_k, al_sym("ldar-h")) || al_equal(xar_case_k, al_sym("ldar-b")) || al_equal(xar_case_k, al_sym("ldaxr-x")) || al_equal(xar_case_k, al_sym("ldaxr-w")) || al_equal(xar_case_k, al_sym("ldaxr-h")) || al_equal(xar_case_k, al_sym("ldaxr-b"))) {
      if (al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2})) ||
        al_equal(ins, sexp(al_sym("ldp-post"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{2}))) {
        return "";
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
        const auto w = xav_a64_load_width(op);
        const auto [is_stk, boff] = xav_a64_stk_base_off(b, st);
        if (!al_truthy(is_stk)) {
          return "";
        } else {
          const auto lo = al_fx_add(boff, off);
          const auto hi = al_fx_add(lo, w);
          if (al_truthy(xav_us_hit_p(u, lo, hi))) {
            return al_cat(fn_name, "@", al_str(idx), ": read of unwritten stack bytes [", al_str(lo), "..", al_str(hi), ")");
          } else {
            return "";
          }
        }
      }
    } else {
      return "";
    }
  }
}

/// Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
/// or `-1` when `r` has no proven bound.
// local
[[nodiscard]] int64_t xav_a64_staged_max_cnt(std::vector<AlVal> st, int64_t r) {
  const auto has_u = (!((al_at_c<7>(st) & xav_bit(r)) == int64_t{0}));
  const auto u1 = al_if(al_truthy(has_u), [&]() { return al_fx_sub(al_get(al_at_c<6>(st), r), int64_t{1}); }, [&]() { return int64_t{-1}; });
  const auto has_c = (al_has(al_at_c<13>(st), r) &&
    (al_get(al_at_c<13>(st), r) >= int64_t{0}) &&
    (al_get(al_at_c<13>(st), r) <= int64_t{65536}));
  const auto u2 = al_if(al_truthy(has_c), [&]() { return al_get(al_at_c<13>(st), r); }, [&]() { return int64_t{-1}; });
  if (al_truthy(has_u) && al_truthy(has_c)) {
    if (u1 < u2) {
      return u1;
    } else {
      return u2;
    }
  } else if (al_truthy(has_u)) {
    return u1;
  } else if (al_truthy(has_c)) {
    return u2;
  } else {
    return int64_t{-1};
  }
}

/// Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
/// `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
/// `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
/// lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
/// (`eslots` bits 4 or 8). "" or why.
[[nodiscard]] std::string xav_a64_staged_window_err(std::vector<AlVal> st, int64_t cnt_reg, int64_t base_reg, std::string tgt, std::string fn_name, int64_t idx) {
  const auto pm = (xav_a64_all_ptr_mask(st) | al_at_c<33>(st));
  const auto max_cnt = xav_a64_staged_max_cnt(st, cnt_reg);
  if (!((pm & xav_bit(cnt_reg)) == int64_t{0})) {
    return al_cat(fn_name, "@", al_str(idx), ": frame/stack/TC pointer passed as staged-array count in x", al_str(cnt_reg), " to ", tgt);
  } else if (max_cnt < int64_t{0}) {
    return al_cat(fn_name, "@", al_str(idx), ": staged-array count in x", al_str(cnt_reg), " has no proven upper bound for ", tgt);
  } else if (max_cnt <= int64_t{0}) {
    return "";
  } else {
    const auto [is_stk, boff] = xav_a64_stk_base_off(base_reg, st);
    if (!al_truthy(is_stk)) {
      return al_cat(fn_name, "@", al_str(idx), ": staged-array base in x", al_str(base_reg), " is not a tracked own-stack pointer for ", tgt);
    } else {
      const auto end = al_fx_add(boff, al_fx_mul(int64_t{8}, max_cnt));
      const auto lim = al_if((al_truthy(al_at_c<1>(st)) || al_truthy(al_at_c<2>(st))), [&]() { return al_at_c<3>(st); }, [&]() { return int64_t{0}; });
      const auto x9s = al_at_c<21>(st);
      if (!((boff & int64_t{7}) == int64_t{0})) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array base [", al_str(boff), "] is not 8-byte aligned for ", tgt);
      } else if (boff < al_at_c<0>(st)) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array base [", al_str(boff), "] below allocated stack sp for ", tgt);
      } else if (end > lim) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array footprint [", al_str(boff), "..", al_str(end), ") overlaps saved x29/x30 or caller frame for ", tgt);
      } else if ((x9s < int64_t{0}) && (boff < al_fx_add(x9s, int64_t{16})) && (end > x9s)) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array footprint [", al_str(boff), "..", al_str(end), ") overlaps saved x9/x30 spill for ", tgt);
      } else if (al_truthy(xav_us_hit_p(al_at_c<32>(st), boff, end))) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array footprint [", al_str(boff), "..", al_str(end), ") contains unwritten stack bytes for ", tgt);
      } else if (al_truthy(xav_a64_word_bit_overlap_p(al_at_c<23>(st), boff, end, int64_t{12}))) {
        return al_cat(fn_name, "@", al_str(idx), ": staged-array footprint [", al_str(boff), "..", al_str(end), ") contains dead scratch spill for ", tgt);
      } else {
        return "";
      }
    }
  }
}

/// Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`.
// local
[[nodiscard]] std::string xav_a64_arg_bad_msg(int64_t bad, int64_t pm_ptr, std::string tgt, std::string fn_name, int64_t idx) {
  const auto r = xav_first_bit_loop(bad, int64_t{0});
  return al_cat(fn_name, "@", al_str(idx), ": ", ((!((pm_ptr & xav_bit(r)) == int64_t{0})) ? "frame/stack/TC pointer passed in x" : "call-clobbered dead register passed in x"), al_str(r), " to ", tgt);
}

/// Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
/// enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
/// rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
/// helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
// local
[[nodiscard]] std::string xav_a64_rt_arg_err(std::string tgt, std::vector<AlVal> st, std::vector<AlVal> ctx, std::string fn_name, int64_t idx) {
  const auto pm_ptr = xav_a64_all_ptr_mask(st);
  const auto pm = (pm_ptr | (al_at_c<33>(st) & int64_t{2147483647}));
  const auto pm8 = (pm & int64_t{255});
  if (!(al_truthy(xav_str_starts_with_p(tgt, "rt_")))) {
    const auto pe = [&]() -> AlVal {
      if (pm8 == int64_t{0}) {
        return "";
      } else {
        const auto am = al_at_c<0>(ctx);
        const auto rmv_m = al_at_c<1>(ctx);
        const auto cfgm = al_at_c<2>(ctx);
        const auto t2_pm = al_at_c<5>(ctx);
        const auto has_t2 = ((!al_is_null(t2_pm)) && al_has(t2_pm, tgt));
        const auto pm_cap = al_if(al_truthy(has_t2), [&]() { return al_get(t2_pm, tgt); }, [&]() { return int64_t{255}; });
        const auto need = [&]() -> AlVal {
          if (al_truthy(has_t2) && (!al_is_null(rmv_m)) && al_has(rmv_m, tgt)) {
            return pm_cap;
          } else if ((!al_is_null(am)) && al_has(am, tgt)) {
            return (al_get(am, tgt) & pm_cap);
          } else if (al_is_null(am) && (!al_is_null(cfgm)) && al_has(cfgm, tgt)) {
            if ((pm8 & pm_cap) == int64_t{0}) {
              return int64_t{0};
            } else {
              return (xav_a64_arg_mask_for(tgt, cfgm) & pm_cap);
            }
          } else {
            return pm_cap;
          }
        }();
        const auto bad = (pm8 & need);
        if (bad == int64_t{0}) {
          return "";
        } else {
          return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx);
        }
      }
    }();
    if (al_equal(pe, "")) {
      return xav_a64_sa_param_store_err(tgt, st, ctx, fn_name, idx);
    } else {
      return pe;
    }
  } else if (al_equal(tgt, "rt_call_clo")) {
    const auto we = xav_a64_staged_window_err(st, int64_t{1}, int64_t{2}, tgt, fn_name, idx);
    if (!(al_equal(we, ""))) {
      return we;
    } else if (!((pm8 & int64_t{1}) == int64_t{0})) {
      return xav_a64_arg_bad_msg(int64_t{1}, pm_ptr, tgt, fn_name, idx);
    } else {
      return xav_a64_sa_ind_disp_err(tgt, st, ctx, int64_t{1}, int64_t{2}, int64_t{0}, fn_name, idx);
    }
  } else if (al_truthy(xav_rt_variadic_name_p(tgt))) {
    const auto we = xav_a64_staged_window_err(st, int64_t{0}, int64_t{1}, tgt, fn_name, idx);
    if (al_equal(we, "") && (al_equal(tgt, "rt_b_funcall") || al_equal(tgt, "rt_b_apply"))) {
      return xav_a64_sa_ind_disp_err(tgt, st, ctx, int64_t{0}, int64_t{1}, int64_t{1}, fn_name, idx);
    } else {
      return we;
    }
  } else if (al_equal(tgt, "rt_arena_unwind_to")) {
    if ((!((al_at_c<20>(st) & int64_t{2}) == int64_t{0})) &&
      (!((al_at_c<17>(st) & int64_t{2}) == int64_t{0}))) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": rt_arena_unwind_to called without verified non-null catch top in x1");
    }
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    const auto bad = (pm8 & int64_t{15});
    if (bad == int64_t{0}) {
      return "";
    } else {
      return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx);
    }
  } else if (al_equal(tgt, "rt_tail_guard_chk")) {
    const auto bad = (pm & int64_t{2049});
    if (bad == int64_t{0}) {
      return "";
    } else {
      return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx);
    }
  } else if (pm8 == int64_t{0}) {
    return "";
  } else if (al_equal(tgt, "rt_err_i64_val")) {
    if ((pm8 & int64_t{1}) == int64_t{0}) {
      return "";
    } else {
      return xav_a64_arg_bad_msg(int64_t{1}, pm_ptr, tgt, fn_name, idx);
    }
  } else if (al_equal(tgt, "rt_tail_guard") ||
    al_equal(tgt, "rt_unwind_return") ||
    al_truthy(xav_a64_trap_lbl_p(tgt))) {
    return "";
  } else {
    const auto ar = xav_amir_rt_arity(tgt);
    const auto bad = al_if((ar <= int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (pm8 & al_fx_sub(al_shl(int64_t{1}, ar), int64_t{1})); });
    if (bad == int64_t{0}) {
      return "";
    } else {
      return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx);
    }
  }
}

/// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
/// (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
// local
[[nodiscard]] bool xav_a64_clo_elig_ok_p(int64_t k, std::vector<AlVal> st) {
  if (k == int64_t{1}) {
    return al_truthy(xav_a64_elig_reg_p(int64_t{0}, al_at_c<22>(st)));
  } else {
    return ((al_has(al_at_c<13>(st), int64_t{0}) && (al_get(al_at_c<13>(st), int64_t{0}) == int64_t{0})) ||
      (al_has(al_at_c<15>(st), int64_t{1}) &&
        ((al_map_get_or(al_at_c<23>(st), al_get(al_at_c<15>(st), int64_t{1}), int64_t{0}) & int64_t{1}) == int64_t{1})));
  }
}

/// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
/// staged-array window (used for `rt_tail_guard` targets).
[[nodiscard]] bool xav_a64_clo_disp_ok_p(int64_t k, std::vector<AlVal> st) {
  return (xav_a64_clo_elig_ok_p(k, st) &&
    al_truthy([&]() -> AlVal {
      if (k == int64_t{1}) {
        return ((((xav_a64_all_ptr_mask(st) | al_at_c<33>(st)) & int64_t{1}) == int64_t{0}) &&
          al_equal(xav_a64_staged_window_err(st, int64_t{1}, int64_t{2}, "rt_call_clo", "", int64_t{0}), ""));
      } else {
        return al_equal(xav_a64_staged_window_err(st, int64_t{0}, int64_t{1}, "rt_b_funcall", "", int64_t{0}), "");
      }
    }()));
}

/// Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
/// checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
// local
[[nodiscard]] std::string xav_a64_tg_arg_err(std::vector<AlVal> st, std::vector<AlVal> ctx, int64_t m10, std::string fn_name, int64_t idx) {
  const auto pm_ptr = xav_a64_all_ptr_mask(st);
  const auto pm = (pm_ptr | (al_at_c<33>(st) & int64_t{2147483647}));
  const auto pm8 = (pm & int64_t{255});
  if (!((pm & int64_t{2048}) == int64_t{0})) {
    return xav_a64_arg_bad_msg(int64_t{2048}, pm_ptr, "rt_tail_guard", fn_name, idx);
  } else if (m10 == xav_a64_disp_mark(int64_t{1})) {
    return xav_a64_sa_ind_disp_err(
      "rt_call_clo",
      st,
      ctx,
      int64_t{1},
      int64_t{2},
      int64_t{0},
      fn_name,
      idx
    );
  } else if (m10 == xav_a64_disp_mark(int64_t{2})) {
    return xav_a64_sa_ind_disp_err(
      "rt_b_funcall",
      st,
      ctx,
      int64_t{0},
      int64_t{1},
      int64_t{1},
      fn_name,
      idx
    );
  } else if ((!((al_at_c<12>(st) & xav_bit(int64_t{10})) == int64_t{0})) &&
    (!((al_at_c<11>(st) & xav_bit(int64_t{9})) == int64_t{0})) &&
    al_truthy(xav_a64_env_wr_p(st, int64_t{10}))) {
    const auto am = [&]() -> AlVal {
      if ((!(pm8 == int64_t{0})) || (!(al_at_c<4>(al_at_c<9>(ctx)) == int64_t{0}))) {
        return xav_env_a_clo_use(
          al_at_c<3>(ctx),
          al_fx_sub(idx, int64_t{1}),
          int64_t{32},
          int64_t{10},
          true
        );
      } else {
        return int64_t{0};
      }
    }();
    const auto bad = (pm8 & am);
    if (!(bad == int64_t{0})) {
      return xav_a64_arg_bad_msg(bad, pm_ptr, "rt_tail_guard", fn_name, idx);
    } else {
      return xav_a64_sa_ind_store_err(st, ctx, am, fn_name, idx, "rt_tail_guard");
    }
  } else {
    const auto tg = [&]() -> AlVal {
      if (al_is_null(al_at_c<3>(ctx))) {
        return nullptr;
      } else {
        return xav_a64_blk_reg_src(
          al_at_c<3>(ctx),
          al_fx_sub(idx, int64_t{1}),
          int64_t{10},
          int64_t{256},
          true
        );
      }
    }();
    if (al_is_str(tg)) {
      return xav_a64_rt_arg_err(tg, st, ctx, fn_name, idx);
    } else if (!(pm8 == int64_t{0})) {
      return xav_a64_arg_bad_msg(pm8, pm_ptr, "rt_tail_guard", fn_name, idx);
    } else {
      return xav_a64_sa_ind_store_err(st, ctx, int64_t{255}, fn_name, idx, "rt_tail_guard");
    }
  }
}

/// Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args).
[[nodiscard]] std::string xav_a64_sink_err(auto tgt, std::vector<AlVal> st, XaiStrSet fn_entries, std::vector<AlVal> ctx, std::string fn_name, int64_t idx) {
  const auto consts = al_at_c<13>(st);
  if (!al_is_str(tgt)) {
    return "";
  } else if (al_truthy(xav_a64_env_fn_p(tgt, fn_entries)) &&
    (!(al_equal(tgt, fn_name) && al_truthy(xav_a64_env_en_p(st))))) {
    return al_cat(fn_name, "@", al_str(idx), ": function ", tgt, " reads x9 as its closure environment but is entered ", xav_a64_env_entry_why(st, al_equal(tgt, fn_name)));
  } else if (al_equal(tgt, "rt_tail_guard") &&
    (al_map_get_or(consts, int64_t{10}, int64_t{0}) == xav_a64_env_entry_mark()) &&
    al_truthy(xav_a64_env_x9_ok_p(st))) {
    return al_cat(fn_name, "@", al_str(idx), ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure", " environment, entered directly, not through the code word of its own closure");
  } else if (xav_a64_clo_disp_kind(tgt) > int64_t{0}) {
    if (!(xav_a64_clo_elig_ok_p(xav_a64_clo_disp_kind(tgt), st))) {
      return al_cat(fn_name, "@", al_str(idx), ": closure dispatcher ", tgt, " called with an unverified closure value in ", ((xav_a64_clo_disp_kind(tgt) == int64_t{1}) ? "x0" : "argv[0]"));
    } else {
      return xav_a64_rt_arg_err(al_narrow<std::string>(tgt), st, ctx, fn_name, idx);
    }
  } else if (al_equal(tgt, "rt_alloc_clo")) {
    const auto ae = xav_a64_rt_arg_err(al_narrow<std::string>(tgt), st, ctx, fn_name, idx);
    if (!(al_equal(ae, ""))) {
      return ae;
    } else if (al_has(consts, int64_t{0}) &&
      ((al_get(consts, int64_t{0}) == xav_a64_fn_entry_mark()) ||
        (al_get(consts, int64_t{0}) == xav_a64_env_entry_mark()) ||
        (al_get(consts, int64_t{0}) == xav_a64_self_entry_mark()))) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": rt_alloc_clo code pointer x0 is not a verified function entry");
    }
  } else if (al_equal(tgt, "rt_tail_guard") &&
    (!((al_at_c<12>(st) & xav_bit(int64_t{10})) == int64_t{0})) &&
    (!((al_at_c<11>(st) & xav_bit(int64_t{9})) == int64_t{0})) &&
    (!(al_truthy(xav_a64_env_wr_p(st, int64_t{10}))))) {
    return al_cat(fn_name, "@", al_str(idx), ": rt_tail_guard through x10 with the code word of a guarded closure other than the", " closure environment x9 (mixed closure code word and environment)");
  } else if (al_equal(tgt, "rt_tail_guard")) {
    const auto m10 = al_map_get_or(consts, int64_t{10}, int64_t{0});
    if (((!((al_at_c<12>(st) & xav_bit(int64_t{10})) == int64_t{0})) &&
        (!((al_at_c<11>(st) & xav_bit(int64_t{9})) == int64_t{0})) &&
        al_truthy(xav_a64_env_wr_p(st, int64_t{10}))) ||
      (m10 == xav_a64_fn_entry_mark()) ||
      ((m10 == xav_a64_self_entry_mark()) && al_truthy(xav_a64_env_en_p(st))) ||
      ((m10 == xav_a64_disp_mark(int64_t{1})) && xav_a64_clo_disp_ok_p(int64_t{1}, st)) ||
      ((m10 == xav_a64_disp_mark(int64_t{2})) && xav_a64_clo_disp_ok_p(int64_t{2}, st))) {
      return xav_a64_tg_arg_err(st, ctx, m10, fn_name, idx);
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": rt_tail_guard target x10 is not a verified closure code word or function entry");
    }
  } else {
    return xav_a64_rt_arg_err(al_narrow<std::string>(tgt), st, ctx, fn_name, idx);
  }
}

/// True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
/// an own aligned stack word inside `[sp, lim)`.
[[nodiscard]] bool xav_a64_cd_own_spill_p(std::vector<AlVal> ins, std::vector<AlVal> st) {
  const auto op = al_head(ins);
  return ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("stp-off"))) &&
    al_truthy([&]() -> AlVal {
      const auto cd = al_at_c<33>(st);
      const auto r1 = xav_i1(ins);
      return (((r1 >= int64_t{0}) && (r1 < int64_t{31}) && (!((cd & xav_bit(r1)) == int64_t{0}))) ||
        (al_eq(op, al_sym("stp-off")) &&
          (xav_i2(ins) >= int64_t{0}) &&
          (xav_i2(ins) < int64_t{31}) &&
          (!((cd & xav_bit(xav_i2(ins))) == int64_t{0}))));
    }()) &&
    al_truthy([&]() -> AlVal {
      const auto [is_st, sb, lo, hi] = xav_a64_store_span(ins);
      return al_and(
        is_st,
        [&]() -> AlVal {
          return al_and(
            fixnump(sb),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto [is_stk, boff] = xav_a64_stk_base_off(sb, st);
                const auto elo = al_fx_add(boff, lo);
                const auto ehi = al_fx_add(boff, hi);
                const auto lim = al_if((al_truthy(al_at_c<1>(st)) || al_truthy(al_at_c<2>(st))), [&]() { return al_at_c<3>(st); }, [&]() { return int64_t{0}; });
                return al_and(
                  is_stk,
                  [&]() -> AlVal {
                    return (((elo & int64_t{7}) == int64_t{0}) && (elo >= al_at_c<0>(st)) && (ehi <= lim));
                  }
                );
              }();
            }
          );
        }
      );
    }()));
}

/// Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_mark_cd_own(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst) {
  const auto [_s, sb, lo, _hi] = xav_a64_store_span(ins);
  const auto [_k, boff] = xav_a64_stk_base_off(sb, st);
  const auto cd = al_at_c<33>(st);
  const auto w0 = al_fx_add(boff, lo);
  const auto es0 = al_at_c<23>(nst);
  const auto r1 = xav_i1(ins);
  const auto es1 = al_if(((r1 < int64_t{31}) && (!((cd & xav_bit(r1)) == int64_t{0}))), [&]() { return al_put(es0, w0, (al_map_get_or(es0, w0, int64_t{0}) | int64_t{8})); }, [&]() { return es0; });
  const auto es2 = [&]() -> AlVal {
    if (al_eq(al_head(ins), al_sym("stp-off")) &&
      (xav_i2(ins) < int64_t{31}) &&
      (!((cd & xav_bit(xav_i2(ins))) == int64_t{0}))) {
      return al_put(es1, al_fx_add(w0, int64_t{8}), (al_map_get_or(es1, al_fx_add(w0, int64_t{8}), int64_t{0}) | int64_t{8}));
    } else {
      return es1;
    }
  }();
  if (al_eq(es2, es0)) {
    return nst;
  } else {
    return al_put(al_put(nst, int64_t{23}, es2), int64_t{33}, (al_at_c<33>(nst) | int64_t{2147483648LL}));
  }
}

/// Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
/// into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
[[nodiscard]] std::string xav_a64_check_ptr_escape(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t base, int64_t lo, std::string fn_name, int64_t idx) {
  const auto op = al_head(ins);
  const auto vrm = [&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("casal-x")) || al_equal(xar_case_k, al_sym("casal-w")) || al_equal(xar_case_k, al_sym("casal-h")) || al_equal(xar_case_k, al_sym("casal-b"))) {
      return xav_a64_reg_bit(xav_i2(ins), nullptr);
    } else {
      return xav_a64_gpr_val_read_mask(ins);
    }
  }();
  const auto pm = xav_a64_all_ptr_mask(st);
  const auto esc = (vrm & pm);
  const auto cd_esc = (vrm & al_at_c<33>(st));
  if ((esc == int64_t{0}) && (cd_esc == int64_t{0})) {
    return "";
  } else if ((esc == int64_t{0}) && (xav_a64_cd_stp_pre_p(ins) || xav_a64_cd_own_spill_p(ins, st))) {
    return "";
  } else if (esc == int64_t{0}) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden store of call-clobbered dead register to memory");
  } else {
    const auto tc_ptrs = al_at_c<14>(st);
    const auto crec_m = al_at_c<19>(st);
    const auto is_tc = ((base == int64_t{28}) || al_has(tc_ptrs, base));
    const auto tc_off = al_if(al_truthy(is_tc), [&]() { return al_fx_add(al_if((base == int64_t{28}), [&]() { return int64_t{0}; }, [&]() { return al_get(tc_ptrs, base); }), lo); }, [&]() { return int64_t{-1}; });
    const auto is_crec = al_or(
      ((base < int64_t{31}) && (!((crec_m & xav_bit(base)) == int64_t{0}))),
      [&]() -> AlVal {
        return al_and(
          is_tc,
          [&]() -> AlVal {
            return ((tc_off >= int64_t{8704}) && (tc_off <= int64_t{8728}));
          }
        );
      }
    );
    if (al_eq(al_head(ins), al_sym("stp-pre")) &&
      al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))) {
      return "";
    } else if (al_eq(al_head(ins), al_sym("stp-pre")) &&
      al_equal(ins, sexp(al_sym("stp-pre"), int64_t{9}, int64_t{30}, int64_t{31}, int64_t{-2})) &&
      (!((al_at_c<20>(st) & int64_t{2}) == int64_t{0}))) {
      return "";
    } else if (al_eq(op, al_sym("str-x")) &&
      al_truthy(is_tc) &&
      (tc_off == int64_t{224}) &&
      (al_has(al_at_c<15>(st), xav_i1(ins)) ||
        (xav_i1(ins) == int64_t{29}) ||
        xav_a64_unk_ptr_reg_p(xav_i1(ins), st))) {
      return "";
    } else if (al_eq(op, al_sym("str-x")) &&
      al_truthy(is_tc) &&
      (tc_off == int64_t{208}) &&
      ((!(((crec_m | al_at_c<17>(st)) & xav_bit(xav_i1(ins))) == int64_t{0})) ||
        (al_has(tc_ptrs, xav_i1(ins)) && (al_get(tc_ptrs, xav_i1(ins)) == int64_t{8704})))) {
      return "";
    } else if (al_eq(op, al_sym("str-x")) &&
      al_truthy(is_crec) &&
      (((lo == int64_t{0}) && (!((al_at_c<17>(st) & xav_bit(xav_i1(ins))) == int64_t{0}))) ||
        ((lo == int64_t{8}) && (xav_i1(ins) == int64_t{29})) ||
        ((lo == int64_t{16}) && al_has(al_at_c<15>(st), xav_i1(ins))))) {
      return "";
    } else if (xav_a64_dead_spill_p(ins, st)) {
      return "";
    } else if (al_eq(op, al_sym("stp-off")) &&
      al_truthy(is_crec) &&
      (((lo == int64_t{0}) &&
          (xav_i2(ins) == int64_t{29}) &&
          (!((al_at_c<17>(st) & xav_bit(xav_i1(ins))) == int64_t{0}))) ||
        ((lo == int64_t{16}) &&
          al_has(al_at_c<15>(st), xav_i1(ins)) &&
          al_has(al_at_c<13>(st), xav_i2(ins)) &&
          (al_get(al_at_c<13>(st), xav_i2(ins)) == xav_a64_code_lbl_mark())))) {
      return "";
    } else {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden store escaping TC/frame/stack pointer to memory");
    }
  }
}

/// True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`).
[[nodiscard]] bool xav_a64_cd_stp_pre_p(std::vector<AlVal> ins) {
  return (al_eq(al_head(ins), al_sym("stp-pre")) &&
    al_equal(xav_i3(ins), int64_t{31}) &&
    al_equal(xav_i4(ins), int64_t{-2}) &&
    ((al_equal(xav_i1(ins), int64_t{0}) && al_equal(xav_i2(ins), int64_t{1})) ||
      (al_equal(xav_i1(ins), int64_t{2}) && al_equal(xav_i2(ins), int64_t{3})) ||
      (al_equal(xav_i1(ins), int64_t{4}) && al_equal(xav_i2(ins), int64_t{5})) ||
      (al_equal(xav_i1(ins), int64_t{6}) && al_equal(xav_i2(ins), int64_t{7}))));
}

/// Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
/// for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
[[nodiscard]] std::string xav_a64_check_store(std::vector<AlVal> ins, std::vector<AlVal> st, bool strict_p, std::string fn_name, int64_t idx, bool in_pat, bool raw_mv_p) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm"))) {
    return "";
  } else {
    const auto tc_ptrs = al_at_c<14>(st);
    const auto stk_ptrs = al_at_c<15>(st);
    const auto unk_m = al_at_c<16>(st);
    const auto crec_m = al_at_c<19>(st);
    const auto dbase = xav_a64_dyn_store_base(ins);
    const auto didx = al_if((dbase >= int64_t{0}), [&]() { return xav_a64_dyn_index(ins); }, [&]() { return int64_t{-1}; });
    const auto sa_raw = al_at_c<25>(st);
    const auto sa_all = al_if((sa_raw == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return ((sa_raw & int64_t{1073741823}) | al_shr(sa_raw, int64_t{30})); });
    if ((didx >= int64_t{0}) &&
      (didx < int64_t{31}) &&
      (!((sa_all & xav_bit(didx)) == int64_t{0}))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden store through static code/data label address x", al_str(didx));
    } else if ((didx >= int64_t{0}) &&
      (didx < int64_t{31}) &&
      (!((al_at_c<33>(st) & xav_bit(didx)) == int64_t{0}))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden store through call-clobbered dead register x", al_str(didx));
    } else if ((didx >= int64_t{0}) &&
      (didx < int64_t{31}) &&
      al_truthy(xav_a64_frame_ptr_reg_p(didx, st))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden indexed store with frame/stack/TC index x", al_str(didx));
    } else if (dbase >= int64_t{0}) {
      if ((dbase < int64_t{31}) && (!((sa_all & xav_bit(dbase)) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden store through static code/data label address x", al_str(dbase));
      } else if ((dbase < int64_t{31}) && (!((al_at_c<33>(st) & xav_bit(dbase)) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden store through call-clobbered dead register x", al_str(dbase));
      } else if ((dbase == int64_t{31}) || al_truthy(xav_a64_frame_ptr_reg_p(dbase, st))) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden indexed/atomic store through frame/stack/TC base x", al_str(dbase));
      } else {
        return xav_a64_check_ptr_escape(ins, st, dbase, int64_t{0}, fn_name, idx);
      }
    } else {
      const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
      if (!al_truthy(is_st)) {
        return "";
      } else if ((base >= int64_t{0}) &&
        (base < int64_t{31}) &&
        (!((sa_all & xav_bit(base)) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden store through static code/data label address x", al_str(base));
      } else {
        const auto e_esc = xav_a64_check_ptr_escape(ins, st, base, lo, fn_name, idx);
        if (!(al_equal(e_esc, ""))) {
          return e_esc;
        } else if (al_eq(op, al_sym("stp-pre")) &&
          al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}))) {
          return "";
        } else if (al_eq(op, al_sym("stp-pre")) && (base == int64_t{31})) {
          const auto nsp = al_fx_add(al_at_c<0>(st), lo);
          const auto lim = al_if((al_truthy(al_at_c<1>(st)) || al_truthy(al_at_c<2>(st))), [&]() { return al_at_c<3>(st); }, [&]() { return int64_t{0}; });
          if ((lo < int64_t{0}) &&
            ((nsp & int64_t{15}) == int64_t{0}) &&
            (al_fx_add(nsp, int64_t{16}) <= lim)) {
            return "";
          } else {
            return al_cat(fn_name, "@", al_str(idx), ": unbalanced or out-of-frame stp-pre on sp");
          }
        } else if ((base == int64_t{31}) || (base == int64_t{29}) || al_has(stk_ptrs, base)) {
          if ((base == int64_t{29}) && (!al_truthy(al_at_c<1>(st)))) {
            return al_cat(fn_name, "@", al_str(idx), ": store through x29 in unframed function");
          } else {
            const auto [okb, boff] = xav_a64_stk_base_off(base, st);
            const auto elo = al_fx_add(boff, lo);
            const auto ehi = al_fx_add(boff, hi);
            const auto lim = al_if((al_truthy(al_at_c<1>(st)) || al_truthy(al_at_c<2>(st))), [&]() { return al_at_c<3>(st); }, [&]() { return int64_t{0}; });
            if ((base == int64_t{31}) && (!((al_at_c<0>(st) & int64_t{15}) == int64_t{0}))) {
              return al_cat(fn_name, "@", al_str(idx), ": unaligned stack pointer sp on sp-relative store");
            } else if (elo < al_at_c<0>(st)) {
              return al_cat(fn_name, "@", al_str(idx), ": write below stack pointer sp at offset ", al_str(elo));
            } else if (ehi > lim) {
              return al_cat(fn_name, "@", al_str(idx), ": store overwrites saved x29/x30 or caller frame");
            } else {
              return "";
            }
          }
        } else if ((base == int64_t{28}) || al_has(tc_ptrs, base)) {
          const auto boff = al_if((base == int64_t{28}), [&]() { return int64_t{0}; }, [&]() { return al_get(tc_ptrs, base); });
          const auto elo = al_fx_add(boff, lo);
          const auto ehi = al_fx_add(boff, hi);
          if ((!(base == int64_t{28})) && (elo < int64_t{232}) && (ehi > int64_t{216})) {
            return al_cat(fn_name, "@", al_str(idx), ": forbidden MV count/marker store through non-x28 TC copy [x28 + ", al_str(elo), "]");
          } else if (raw_mv_p && (!(base == int64_t{28})) && (elo < int64_t{264}) && (ehi > int64_t{216})) {
            return al_cat(fn_name, "@", al_str(idx), ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + ", al_str(elo), "]");
          } else if ((elo < int64_t{232}) &&
            (ehi > int64_t{216}) &&
            (!(al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))))) {
            return al_cat(fn_name, "@", al_str(idx), ": forbidden non-qword-GPR store to MV count/marker [x28 + ", al_str(elo), "]");
          } else if (!(al_truthy(xav_a64_tc_store_span_ok_p(elo, ehi, strict_p)))) {
            return al_cat(fn_name, "@", al_str(idx), ": forbidden write to private TC slot [x28 + ", al_str(elo), "]");
          } else if ((elo < int64_t{336}) &&
            (ehi > int64_t{328}) &&
            (!(al_truthy(xav_a64_fuel_store_ok_p(ins, st, elo))))) {
            return al_cat(fn_name, "@", al_str(idx), ": sandbox fuel [x28 + 328] written with a value that is not the current", " fuel minus a positive immediate");
          } else if ((elo < int64_t{8736}) &&
            (ehi > int64_t{8704}) &&
            (!(al_truthy(xav_a64_crec_store_ok_p(ins, al_fx_sub(elo, int64_t{8704}), st))))) {
            return al_cat(fn_name, "@", al_str(idx), ": unverified catch record field store at [x28 + ", al_str(elo), "]");
          } else if ((elo < int64_t{8736}) && (ehi > int64_t{8704}) && (!in_pat)) {
            return al_cat(fn_name, "@", al_str(idx), ": catch record field store outside the verified catch-enter sequence");
          } else if ((elo < int64_t{216}) &&
            (ehi > int64_t{208}) &&
            ((!(elo == int64_t{208})) ||
              (!(ehi == int64_t{216})) ||
              (!(al_truthy(xav_a64_catch_top_src_ok_p(ins, st)))))) {
            return al_cat(fn_name, "@", al_str(idx), ": catch top [x28 + 208] set to an unverified catch record");
          } else if ((elo == int64_t{208}) &&
            (!in_pat) &&
            al_truthy(xav_a64_crec_install_src_p(xav_i1(ins), st))) {
            return al_cat(fn_name, "@", al_str(idx), ": catch record installed outside the verified catch-enter sequence");
          } else {
            return "";
          }
        } else if ((base < int64_t{31}) && (!((crec_m & xav_bit(base)) == int64_t{0}))) {
          if (!(al_truthy(xav_a64_crec_store_ok_p(ins, lo, st)))) {
            return al_cat(fn_name, "@", al_str(idx), ": unverified catch record field store at offset ", al_str(lo));
          } else if (!in_pat) {
            return al_cat(fn_name, "@", al_str(idx), ": catch record field store outside the verified catch-enter sequence");
          } else {
            return "";
          }
        } else if ((base < int64_t{31}) &&
          ((base == int64_t{30}) ||
            (!(((unk_m | (al_at_c<17>(st) | al_at_c<18>(st))) & xav_bit(base)) == int64_t{0})))) {
          return al_cat(fn_name, "@", al_str(idx), ": store through unknown-offset frame/TC pointer x", al_str(base));
        } else if ((base >= int64_t{0}) &&
          (base < int64_t{31}) &&
          (!((al_at_c<33>(st) & xav_bit(base)) == int64_t{0}))) {
          return al_cat(fn_name, "@", al_str(idx), ": forbidden store through call-clobbered dead register x", al_str(base));
        } else {
          return "";
        }
      }
    }
  }
}

/// Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
/// reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
// local
[[nodiscard]] std::string xav_a64_cd_load_err(std::vector<AlVal> ins, std::vector<AlVal> st, std::string fn_name, int64_t idx) {
  const auto cd = al_at_c<33>(st);
  if (cd == int64_t{0}) {
    return "";
  } else {
    const auto op = al_head(ins);
    const auto w = xav_a64_load_width(op);
    if (w == int64_t{0}) {
      return "";
    } else {
      const auto di = xav_a64_dyn_index(ins);
      const auto b = [&]() -> AlVal {
        if ((di < int64_t{0}) &&
          (al_eq(op, al_sym("ldp-off")) ||
            al_eq(op, al_sym("ldp-post")) ||
            al_eq(op, al_sym("ldp-d-off")) ||
            al_eq(op, al_sym("ldp-q-off")))) {
          return xav_i3(ins);
        } else {
          return xav_i2(ins);
        }
      }();
      if ((b >= int64_t{0}) && (b < int64_t{31}) && (!((cd & xav_bit(b)) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": memory load through call-clobbered dead register x", al_str(b));
      } else if ((di >= int64_t{0}) && (di < int64_t{31}) && (!((cd & xav_bit(di)) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": memory load through call-clobbered dead index register x", al_str(di));
      } else if ((di < int64_t{0}) &&
        (!((cd & int64_t{2147483648LL}) == int64_t{0})) &&
        xav_a64_fp_load_op_p(op)) {
        const auto [is_stk, boff] = xav_a64_stk_base_off(b, st);
        const auto lo = al_fx_add(boff, xav_a64_load_off(ins));
        if (al_truthy(is_stk) &&
          al_truthy(xav_a64_word_bit_overlap_p(al_at_c<23>(st), lo, al_fx_add(lo, w), int64_t{8}))) {
          return al_cat(fn_name, "@", al_str(idx), ": call-clobbered dead register escapes into an FP/SIMD register");
        } else {
          return "";
        }
      } else {
        return "";
      }
    }
  }
}

/// Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
/// sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
/// marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
/// plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
[[nodiscard]] int64_t xav_a64_step_cd(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t wmask, XaiStrIntMap rmv_m) {
  const auto op = al_head(ins);
  const auto cd0 = al_at_c<33>(st);
  if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
    const auto cd_hi = ((cd0 & int64_t{2147483648LL}) | (cd0 & (int64_t{262143} ^ int64_t{2147483647})));
    const auto tgt = al_if(al_eq(op, al_sym("bl")), [&]() { return xav_i1(ins); }, [&]() { return nullptr; });
    const auto ret_m = [&]() -> AlVal {
      if (!al_is_str(tgt)) {
        return int64_t{1};
      } else if (al_equal(tgt, "rt_arena_enter") || al_equal(tgt, "rt_arena_unwind_to")) {
        return int64_t{0};
      } else if (al_has(rmv_m, tgt)) {
        return al_get(rmv_m, tgt);
      } else {
        return int64_t{1};
      }
    }();
    const auto cd_lo = (int64_t{65535} & (ret_m ^ int64_t{65535}));
    return (cd_hi | cd_lo);
  } else if (cd0 == int64_t{0}) {
    return int64_t{0};
  } else if ((wmask & int64_t{2147483647}) == int64_t{0}) {
    return cd0;
  } else {
    const auto sp_bit = (cd0 & int64_t{2147483648LL});
    const auto cd_gpr = (cd0 & int64_t{2147483647});
    const auto cd_keep = (sp_bit | (cd_gpr & (wmask ^ int64_t{2147483647})));
    if (sp_bit == int64_t{0}) {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("fmov-xs")) || al_equal(xar_case_k, al_sym("fcvtzs-xd")) || al_equal(xar_case_k, al_sym("v-umov-b")) || al_equal(xar_case_k, al_sym("v-umov-h")) || al_equal(xar_case_k, al_sym("v-umov-s")) || al_equal(xar_case_k, al_sym("v-umov-d"))) {
        return cd_keep;
      } else if (al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r"))) {
        const auto s = xav_i2(ins);
        if ((s >= int64_t{0}) && (s < int64_t{31}) && (!((cd_gpr & xav_bit(s)) == int64_t{0}))) {
          return (cd_keep | (wmask & int64_t{2147483647}));
        } else {
          return cd_keep;
        }
      } else if (al_equal(xar_case_k, al_sym("movk"))) {
        const auto s = xav_i1(ins);
        if ((s >= int64_t{0}) && (s < int64_t{31}) && (!((cd_gpr & xav_bit(s)) == int64_t{0}))) {
          return (cd_keep | (wmask & int64_t{2147483647}));
        } else {
          return cd_keep;
        }
      } else if (al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("mul"))) {
        const auto s1 = xav_i2(ins);
        const auto s2 = xav_i3(ins);
        if ((al_eq(op, al_sym("eor-r")) || al_eq(op, al_sym("sub-r"))) && al_equal(s1, s2)) {
          return cd_keep;
        } else if (((s1 >= int64_t{0}) && (s1 < int64_t{31}) && (!((cd_gpr & xav_bit(s1)) == int64_t{0}))) ||
          ((s2 >= int64_t{0}) && (s2 < int64_t{31}) && (!((cd_gpr & xav_bit(s2)) == int64_t{0})))) {
          return (cd_keep | (wmask & int64_t{2147483647}));
        } else {
          return cd_keep;
        }
      } else {
        if (!((xav_a64_gpr_val_read_mask(ins) & cd_gpr) == int64_t{0})) {
          return (cd_keep | (wmask & int64_t{2147483647}));
        } else {
          return cd_keep;
        }
      }
    } else if (al_eq(op, al_sym("ldp-post")) || al_eq(op, al_sym("ldp-off"))) {
      const auto [is_stk, boff] = xav_a64_stk_base_off(xav_i3(ins), st);
      if (!al_truthy(is_stk)) {
        return cd_keep;
      } else {
        const auto es = al_at_c<23>(st);
        const auto lo = al_fx_add(boff, al_if(al_eq(op, al_sym("ldp-off")), [&]() { return al_fx_mul(int64_t{8}, xav_i4(ins)); }, [&]() { return int64_t{0}; }));
        const auto r1 = xav_i1(ins);
        const auto r2 = xav_i2(ins);
        const auto b1 = [&]() -> AlVal {
          if ((r1 >= int64_t{0}) &&
            (r1 < int64_t{31}) &&
            al_truthy(xav_a64_word_bit_overlap_p(es, lo, al_fx_add(lo, int64_t{8}), int64_t{8}))) {
            return xav_bit(r1);
          } else {
            return int64_t{0};
          }
        }();
        const auto b2 = [&]() -> AlVal {
          if ((r2 >= int64_t{0}) &&
            (r2 < int64_t{31}) &&
            al_truthy(xav_a64_word_bit_overlap_p(
              es,
              al_fx_add(lo, int64_t{8}),
              al_fx_add(lo, int64_t{16}),
              int64_t{8}
            ))) {
            return xav_bit(r2);
          } else {
            return int64_t{0};
          }
        }();
        return (cd_keep | (b1 | b2));
      }
    } else if ((xav_a64_load_width(op) > int64_t{0}) && (xav_a64_dyn_index(ins) < int64_t{0})) {
      const auto [is_stk, boff] = xav_a64_stk_base_off(xav_i2(ins), st);
      const auto lo = al_fx_add(boff, xav_a64_load_off(ins));
      if (al_truthy(is_stk) &&
        al_truthy(xav_a64_word_bit_overlap_p(
          al_at_c<23>(st),
          lo,
          al_fx_add(lo, xav_a64_load_width(op)),
          int64_t{8}
        ))) {
        return (cd_keep | (wmask & int64_t{2147483647}));
      } else {
        return cd_keep;
      }
    } else if (cd_gpr == int64_t{0}) {
      return sp_bit;
    } else if ((al_eq(op, al_sym("eor-r")) || al_eq(op, al_sym("sub-r"))) &&
      al_equal(xav_i2(ins), xav_i3(ins))) {
      return cd_keep;
    } else if (!((xav_a64_gpr_val_read_mask(ins) & cd_gpr) == int64_t{0})) {
      return (cd_keep | (wmask & int64_t{2147483647}));
    } else {
      return cd_keep;
    }
  }
}

/// Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
/// unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
/// delivery, and `xav-a64-check-inst-policy`. "" or why.
[[nodiscard]] std::string xav_a64_inst_policy_err(std::vector<AlVal> ins, std::vector<AlVal> st, XaiStrSet fn_entries, XaiStrSet local_lbls, bool strict_p, std::string fn_name, int64_t idx, int64_t t2_in_b, std::vector<AlVal> ctx) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("bic-r"))) {
    return "";
  } else if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add")) || al_equal(xar_case_k, al_sym("adr-ldr-x")) || al_equal(xar_case_k, al_sym("adr-str-x")) || al_equal(xar_case_k, al_sym("fmov-dx")) || al_equal(xar_case_k, al_sym("fmov-sx")) || al_equal(xar_case_k, al_sym("scvtf-dx")) || al_equal(xar_case_k, al_sym("v-dup-gpr"))) {
    if (al_eq(op, al_sym("bl")) && (!(al_equal(xav_a64_unwind_deliver_err(xav_i1(ins), st), "")))) {
      return al_cat(fn_name, "@", al_str(idx), ": ", xav_a64_unwind_deliver_err(xav_i1(ins), st));
    } else {
      return xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx, ctx);
    }
  } else if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldar-x")) || al_equal(xar_case_k, al_sym("ldar-w")) || al_equal(xar_case_k, al_sym("ldar-h")) || al_equal(xar_case_k, al_sym("ldar-b")) || al_equal(xar_case_k, al_sym("ldaxr-x")) || al_equal(xar_case_k, al_sym("ldaxr-w")) || al_equal(xar_case_k, al_sym("ldaxr-h")) || al_equal(xar_case_k, al_sym("ldaxr-b"))) {
    const auto ue = al_if(al_is_null(al_at_c<32>(st)), [&]() { return ""; }, [&]() { return xav_a64_unwritten_read_err(ins, st, fn_name, idx); });
    const auto b = xav_i2(ins);
    if (!(al_equal(ue, ""))) {
      return ue;
    } else if ((b >= int64_t{0}) &&
      (b < int64_t{31}) &&
      (!((al_at_c<33>(st) & xav_bit(b)) == int64_t{0}))) {
      return al_cat(fn_name, "@", al_str(idx), ": memory load through call-clobbered dead register x", al_str(b));
    } else {
      return "";
    }
  } else if (al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-post"))) {
    const auto ue = al_if(al_is_null(al_at_c<32>(st)), [&]() { return ""; }, [&]() { return xav_a64_unwritten_read_err(ins, st, fn_name, idx); });
    const auto b = xav_i3(ins);
    if (!(al_equal(ue, ""))) {
      return ue;
    } else if ((b >= int64_t{0}) &&
      (b < int64_t{31}) &&
      (!((al_at_c<33>(st) & xav_bit(b)) == int64_t{0}))) {
      return al_cat(fn_name, "@", al_str(idx), ": memory load through call-clobbered dead register x", al_str(b));
    } else {
      return "";
    }
  } else if (al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx"))) {
    if (al_at_c<33>(st) == int64_t{0}) {
      return "";
    } else {
      return xav_a64_cd_load_err(ins, st, fn_name, idx);
    }
  } else if (al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off"))) {
    const auto ue = al_if(al_is_null(al_at_c<32>(st)), [&]() { return ""; }, [&]() { return xav_a64_unwritten_read_err(ins, st, fn_name, idx); });
    const auto ce = al_if((al_at_c<33>(st) == int64_t{0}), [&]() { return ""; }, [&]() { return xav_a64_cd_load_err(ins, st, fn_name, idx); });
    const auto k = xav_a64_link_load_kind(ins, st, t2_in_b);
    if (!(al_equal(ue, ""))) {
      return ue;
    } else if (k == int64_t{1}) {
      return al_cat(fn_name, "@", al_str(idx), ": saved frame link escapes into an FP/SIMD register");
    } else if (k == int64_t{2}) {
      return al_cat(fn_name, "@", al_str(idx), ": private thread-context word escapes into an FP/SIMD register");
    } else if (!(al_equal(ce, ""))) {
      return ce;
    } else {
      return "";
    }
  } else if (al_equal(xar_case_k, al_sym("mrs-sysreg")) || al_equal(xar_case_k, al_sym("msr-sysreg")) || al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc")) || al_equal(xar_case_k, al_sym("wfi")) || al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau")) || al_equal(xar_case_k, al_sym("tlbi-aside1is")) || al_equal(xar_case_k, al_sym("tlbi-vae1is")) || al_equal(xar_case_k, al_sym("msr-daifset")) || al_equal(xar_case_k, al_sym("msr-daifclr"))) {
    if (strict_p) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(op));
    } else if ((al_eq(op, al_sym("msr-sysreg")) ||
        al_eq(op, al_sym("tlbi-aside1is")) ||
        al_eq(op, al_sym("tlbi-vae1is"))) &&
      (xav_a64_tc_reg_p(xav_i1(ins), st) || xav_a64_unk_ptr_reg_p(xav_i1(ins), st))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden ", al_str(op), " from TC/unknown pointer x", al_str(xav_i1(ins)));
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
/// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
/// or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
/// published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
/// `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
/// `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
[[nodiscard]] std::string xav_a64_exit_ptr_err(std::vector<AlVal> st, std::string what, int64_t ret_m) {
  if (!(al_equal(what, "ret"))) {
    if ((al_at_c<20>(st) & int64_t{98336}) == int64_t{0}) {
      return "";
    } else {
      return al_cat(what, " after unchecked multi-value marker [x28 + 224] publication");
    }
  } else {
    const auto fl = al_at_c<20>(st);
    const auto bad_pub = (((ret_m & int64_t{255}) <= int64_t{1}) && (!((fl & int64_t{32}) == int64_t{0})));
    const auto pub_p = (!((fl & int64_t{32768}) == int64_t{0}));
    const auto k = al_if(al_truthy(pub_p), [&]() { return (al_shr(fl, int64_t{6}) & int64_t{15}); }, [&]() { return int64_t{0}; });
    const auto pub_m = [&]() -> AlVal {
      if (!al_truthy(pub_p)) {
        return int64_t{0};
      } else if ((k >= int64_t{1}) && (k <= int64_t{8})) {
        return al_fx_sub(xav_bit(k), int64_t{1});
      } else {
        return int64_t{255};
      }
    }();
    const auto fwd_m = al_if((!((fl & int64_t{65536}) == int64_t{0})), [&]() { return (al_shr(fl, int64_t{17}) & int64_t{255}); }, [&]() { return int64_t{0}; });
    const auto mv_m = (pub_m | fwd_m);
    const auto chk_m = ((int64_t{1} | (ret_m & int64_t{255})) | mv_m);
    const auto pm = (chk_m & xav_a64_all_ptr_mask(st));
    const auto cm = ((int64_t{1} | mv_m) & al_at_c<33>(st));
    if (!(pm == int64_t{0})) {
      return al_cat(what, " returns a frame/stack/TC pointer in x", al_str(xav_first_bit_loop(pm, int64_t{0})));
    } else if (!(cm == int64_t{0})) {
      return al_cat(what, " returns a call-clobbered dead register in x", al_str(xav_first_bit_loop(cm, int64_t{0})));
    } else if (al_truthy(bad_pub)) {
      return "ret returns after unverified multi-value marker [x28 + 224] publication";
    } else {
      return "";
    }
  }
}

/// Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
/// non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
/// collect local tail-call targets `(values direct-pub tail-tgts)`.
// local
[[nodiscard]] std::tuple<bool, std::vector<AlVal>> xav_a64_scan_mv_pub(std::vector<AlVal> imap, int64_t i, int64_t n, XaiStrIntMap l2b, AlMap cfgm, bool pub, std::vector<AlVal> ttgts) {
  if (pub || (i >= n)) {
    return std::make_tuple(pub, ttgts);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x"))) {
      if (al_equal(xav_i3(ins), int64_t{224}) && (!(al_equal(xav_i1(ins), int64_t{31})))) {
        return std::make_tuple(true, ttgts);
      } else {
        return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
      }
    } else if (al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-b"))) {
      const auto [is_st, b, lo, hi] = xav_a64_store_span(ins);
      if (al_truthy(is_st) && al_equal(b, int64_t{28}) && (lo < int64_t{232}) && (hi > int64_t{224})) {
        return std::make_tuple(true, ttgts);
      } else {
        return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
      }
    } else if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
      const auto tgt = [&]() -> AlVal {
        const auto xar_case_k_2 = op;
        if (al_equal(xar_case_k_2, al_sym("b"))) {
          return xav_i1(ins);
        } else if (al_equal(xar_case_k_2, al_sym("tbz")) || al_equal(xar_case_k_2, al_sym("tbnz"))) {
          return xav_i3(ins);
        } else {
          return xav_i2(ins);
        }
      }();
      if (al_is_str(tgt) &&
        (!(al_has(l2b, xav_lbl_key(tgt)))) &&
        (!al_truthy(xav_a64_trap_lbl_p(tgt)))) {
        const auto tg = al_if(al_equal(tgt, "rt_tail_guard"), [&]() { return xav_a64_blk_reg_src(imap, al_fx_sub(i, int64_t{1}), int64_t{10}, int64_t{256}, true); }, [&]() { return tgt; });
        if ((!al_is_str(tg)) ||
          al_equal(tg, "rt_call_clo") ||
          al_equal(tg, "rt_b_funcall") ||
          al_equal(tg, "rt_b_apply") ||
          al_equal(tg, "rt_tail_guard")) {
          return std::make_tuple(true, ttgts);
        } else if (al_truthy(xav_str_starts_with_p(tg, "rt_"))) {
          return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
        } else if (!(al_has(cfgm, tg))) {
          return std::make_tuple(true, ttgts);
        } else {
          return xav_a64_scan_mv_pub(
            imap,
            al_fx_add(i, int64_t{1}),
            n,
            l2b,
            cfgm,
            pub,
            al_cons(tg, ttgts)
          );
        }
      } else {
        return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
      }
    } else if (al_equal(xar_case_k, al_sym("br"))) {
      if (xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)) ||
        (xav_a64_catch_unwind_len(
          imap,
          al_if((i > int64_t{5}), [&]() { return al_fx_sub(i, int64_t{5}); }, [&]() { return int64_t{0}; }),
          al_fx_add(i, int64_t{1})
        ) > int64_t{0})) {
        return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
      } else {
        return std::make_tuple(true, ttgts);
      }
    } else {
      return xav_a64_scan_mv_pub(imap, al_fx_add(i, int64_t{1}), n, l2b, cfgm, pub, ttgts);
    }
  }
}

/// Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup.
// local
[[nodiscard]] std::tuple<XaiStrSet, std::vector<AlVal>> xav_a64_mv_pub_init(std::vector<AlVal> cfgs, AlMap cfgm, XaiStrSet pubs, std::vector<AlVal> edges) {
  if (al_list_empty(cfgs)) {
    return std::make_tuple(pubs, edges);
  } else {
    const auto c = al_head(cfgs);
    const auto nm = al_head(c);
    const auto cfg = al_tail(c);
    if (!al_is_pair(cfg)) {
      return xav_a64_mv_pub_init(al_tail(cfgs), cfgm, al_put(pubs, nm, true), edges);
    } else {
      const auto [pub, tt] = xav_a64_scan_mv_pub(
        al_nth(int64_t{0}, cfg),
        int64_t{0},
        al_len(al_nth(int64_t{0}, cfg)),
        al_nth(int64_t{3}, cfg),
        cfgm,
        false,
        {}
      );
      return xav_a64_mv_pub_init(
        al_tail(cfgs),
        cfgm,
        al_if(al_truthy(pub), [&]() { return al_put(pubs, nm, true); }, [&]() { return pubs; }),
        al_if((al_truthy(pub) || al_is_null(tt)), [&]() { return edges; }, [&]() { return al_cons(al_cons(nm, tt), edges); })
      );
    }
  }
}

/// True when any target in `ts` is already in `pubs`.
// local
[[nodiscard]] bool xav_a64_any_in_set_p(std::vector<AlVal> ts, XaiStrSet pubs) {
  if (al_list_empty(ts)) {
    return false;
  } else if (al_has(pubs, al_head(ts))) {
    return true;
  } else {
    return xav_a64_any_in_set_p(al_tail(ts), pubs);
  }
}

/// One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`.
// local
[[nodiscard]] std::tuple<XaiStrSet, std::vector<AlVal>, bool> xav_a64_mv_pub_pass(std::vector<AlVal> edges, XaiStrSet pubs, std::vector<AlVal> rem, bool chg) {
  if (al_list_empty(edges)) {
    return std::make_tuple(pubs, rem, chg);
  } else {
    const auto e = al_head(edges);
    if (xav_a64_any_in_set_p(al_tail(e), pubs)) {
      return xav_a64_mv_pub_pass(al_tail(edges), al_put(pubs, al_head(e), true), rem, true);
    } else {
      return xav_a64_mv_pub_pass(al_tail(edges), pubs, al_cons(e, rem), chg);
    }
  }
}

/// Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion).
// local
[[nodiscard]] XaiStrSet xav_a64_mv_pub_fix(std::vector<AlVal> edges, XaiStrSet pubs, int64_t k) {
  if (al_list_empty(edges)) {
    return pubs;
  } else if (k <= int64_t{0}) {
    return xav_list_fold(
      [=](XaiStrSet acc, auto e) -> XaiStrSet {
        return al_put(acc, al_head(e), true);
      },
      pubs,
      edges
    );
  } else {
    const auto [p2, r2, chg] = xav_a64_mv_pub_pass(edges, pubs, {}, false);
    if (al_truthy(chg)) {
      return xav_a64_mv_pub_fix(r2, p2, al_fx_sub(k, int64_t{1}));
    } else {
      return p2;
    }
  }
}

/// Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
/// through a chain of tail calls.
[[nodiscard]] XaiStrSet xav_a64_build_mv_pub_set(std::vector<AlVal> cfgs, AlMap cfgm) {
  const auto [pubs, edges] = xav_a64_mv_pub_init(cfgs, cfgm, AlMap{}, {});
  return xav_a64_mv_pub_fix(edges, pubs, al_fx_add(int64_t{2}, xav_list_len(edges)));
}

/// True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
/// `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
[[nodiscard]] bool xav_a64_fn_reads_mv_p(std::vector<AlVal> imap, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("ldp-off")) && al_equal(xav_i4(ins), int64_t{27})) {
      return true;
    } else if ((al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x"))) &&
      al_equal(xav_i3(ins), int64_t{224})) {
      return true;
    } else {
      return xav_a64_fn_reads_mv_p(imap, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start).
// local
[[nodiscard]] bool xav_a64_match_jtbl_br_p(std::vector<AlVal> imap, int64_t i, auto r) {
  const auto [jt, _l, _r] = xav_a64_match_jtbl_br(
    imap,
    al_if((i > int64_t{16}), [&]() { return al_fx_sub(i, int64_t{16}); }, [&]() { return int64_t{0}; }),
    i,
    r
  );
  return al_truthy(jt);
}

/// Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
/// `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
/// `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
[[nodiscard]] int64_t xav_a64_flags_merge(int64_t fa, int64_t fb, bool same_x9s) {
  const auto lo0 = ((fa & fb) & int64_t{31});
  const auto lo1 = al_if(same_x9s, [&]() { return lo0; }, [&]() { return (lo0 & (int64_t{4} ^ int64_t{31})); });
  const auto bad = ((fa | fb) & int64_t{32});
  const auto pub = ((fa | fb) & int64_t{32768});
  const auto fwd = ((fa | fb) & int64_t{33488896});
  const auto ca = (al_shr(fa, int64_t{6}) & int64_t{15});
  const auto cb = (al_shr(fb, int64_t{6}) & int64_t{15});
  const auto cnt = [&]() -> AlVal {
    if (ca == cb) {
      return ca;
    } else if (!(pub == int64_t{0})) {
      if (ca > cb) {
        return ca;
      } else {
        return cb;
      }
    } else {
      return int64_t{0};
    }
  }();
  const auto ra = (al_shr(fa, int64_t{10}) & int64_t{31});
  const auto rb = (al_shr(fb, int64_t{10}) & int64_t{31});
  const auto cr = al_if((ra == rb), [&]() { return ra; }, [&]() { return int64_t{31}; });
  return (lo1 | (bad | (pub | (fwd | (al_shl(cnt, int64_t{6}) | al_shl(cr, int64_t{10}))))));
}

/// True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`.
// local
[[nodiscard]] bool xav_a64_tgt_may_mv_p(auto tgt, XaiStrSet mv_pub, AlVal cfgm) {
  if (!al_is_str(tgt)) {
    return true;
  } else if (al_equal(tgt, "rt_call_clo") ||
    al_equal(tgt, "rt_b_funcall") ||
    al_equal(tgt, "rt_b_apply") ||
    al_equal(tgt, "rt_tail_guard")) {
    return true;
  } else if (al_truthy(xav_str_starts_with_p(tgt, "rt_"))) {
    return false;
  } else if (al_has(mv_pub, tgt)) {
    return true;
  } else if ((!al_is_null(cfgm)) && al_has(cfgm, tgt)) {
    return false;
  } else {
    return true;
  }
}

/// Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
/// (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
// local
[[nodiscard]] bool xav_a64_rt_mv_clr_p(auto lbl) {
  return (al_is_str(lbl) &&
    (al_len(lbl) >= int64_t{6}) &&
    (al_at_c<0>(lbl) == int64_t{114}) &&
    (al_at_c<1>(lbl) == int64_t{116}) &&
    (al_at_c<2>(lbl) == int64_t{95}) &&
    al_truthy([&]() -> AlVal {
      const auto xar_case_k = al_at_c<3>(lbl);
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{97}:
          {
            return (al_equal(lbl, "rt_add2") ||
              al_equal(lbl, "rt_add2_fold") ||
              al_equal(lbl, "rt_alloc") ||
              al_equal(lbl, "rt_alloc_slow"));
          }
          case int64_t{98}:
          {
            return (al_equal(lbl, "rt_b_vec_ref") ||
              al_equal(lbl, "rt_b_at") ||
              al_equal(lbl, "rt_b_cons") ||
              al_equal(lbl, "rt_b_equal") ||
              al_equal(lbl, "rt_b_bytes_skip_ws") ||
              al_equal(lbl, "rt_b_bytes_find_html_special") ||
              al_equal(lbl, "rt_b_bytes_scan_atom") ||
              al_equal(lbl, "rt_b_bytes_find_byte") ||
              al_equal(lbl, "rt_b_map_get") ||
              al_equal(lbl, "rt_b_map_put") ||
              al_equal(lbl, "rt_b_map_get_raw") ||
              al_equal(lbl, "rt_b_map_get_sym_raw") ||
              al_equal(lbl, "rt_b_map_get_id_sub") ||
              al_equal(lbl, "rt_b_map_get_str_sub") ||
              al_equal(lbl, "rt_b_map_has") ||
              al_equal(lbl, "rt_b_map_del") ||
              al_equal(lbl, "rt_b_map_keys") ||
              al_equal(lbl, "rt_b_make_map") ||
              al_equal(lbl, "rt_b_reverse") ||
              al_equal(lbl, "rt_b_substring") ||
              al_equal(lbl, "rt_b_lt") ||
              al_equal(lbl, "rt_b_gt") ||
              al_equal(lbl, "rt_b_le") ||
              al_equal(lbl, "rt_b_ge") ||
              al_equal(lbl, "rt_b_num_eq") ||
              al_equal(lbl, "rt_b_char_code_at") ||
              al_equal(lbl, "rt_b_char_code") ||
              al_equal(lbl, "rt_b_int") ||
              al_equal(lbl, "rt_b_string_ref") ||
              al_equal(lbl, "rt_b_car") ||
              al_equal(lbl, "rt_b_cdr") ||
              al_equal(lbl, "rt_b_bytes_concat") ||
              al_equal(lbl, "rt_b_string_append") ||
              al_equal(lbl, "rt_b_string_downcase") ||
              al_equal(lbl, "rt_b_format_sexp") ||
              al_equal(lbl, "rt_b_str") ||
              al_equal(lbl, "rt_b_sym") ||
              al_equal(lbl, "rt_b_len") ||
              al_equal(lbl, "rt_b_length") ||
              al_equal(lbl, "rt_b_nth") ||
              al_equal(lbl, "rt_b_elt") ||
              al_equal(lbl, "rt_b_member") ||
              al_equal(lbl, "rt_b_append") ||
              al_equal(lbl, "rt_b_assoc") ||
              al_equal(lbl, "rt_b_put"));
          }
          case int64_t{99}:
          {
            return al_equal(lbl, "rt_cmp");
          }
          case int64_t{100}:
          {
            return al_equal(lbl, "rt_div2");
          }
          case int64_t{101}:
          {
            return al_equal(lbl, "rt_equal_bool");
          }
          case int64_t{102}:
          {
            return (al_equal(lbl, "rt_fbip_reverse") || al_equal(lbl, "rt_fbip_map_put"));
          }
          case int64_t{109}:
          {
            return (al_equal(lbl, "rt_mul2") || al_equal(lbl, "rt_mod2") || al_equal(lbl, "rt_mul2_fold"));
          }
          case int64_t{110}:
          {
            return al_equal(lbl, "rt_neg");
          }
          case int64_t{115}:
          {
            return (al_equal(lbl, "rt_sub2") ||
              al_equal(lbl, "rt_str_append2") ||
              al_equal(lbl, "rt_sub2_fold") ||
              al_equal(lbl, "rt_str_range_to_sym") ||
              al_equal(lbl, "rt_str_range_to_str"));
          }
          case int64_t{116}:
          {
            return (al_equal(lbl, "rt_tail_guard_chk") || al_equal(lbl, "rt_tail_guard"));
          }
          default: break;
        }
      }
      return nullptr;
    }()));
}

/// Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
/// returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
// local
[[nodiscard]] std::tuple<bool, bool, bool> xav_a64_mv_clr_blk(std::vector<AlVal> imap, int64_t s, int64_t i, int64_t e, XaiStrIntMap l2b, XaiStrSet sv, bool clr) {
  if (i >= e) {
    return std::make_tuple(true, clr, false);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("ret"))) {
      return std::make_tuple(clr, clr, true);
    } else if (al_equal(xar_case_k, al_sym("brk"))) {
      return std::make_tuple(true, clr, true);
    } else if (al_equal(xar_case_k, al_sym("bl"))) {
      const auto tgt = xav_i1(ins);
      if (al_is_str(tgt) && al_truthy(xav_a64_trap_lbl_p(tgt))) {
        return std::make_tuple(true, clr, true);
      } else if (xav_a64_rt_mv_clr_p(tgt) || (al_is_str(tgt) && al_has(sv, tgt))) {
        return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, true);
      } else {
        return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, false);
      }
    } else if (al_equal(xar_case_k, al_sym("blr"))) {
      return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, false);
    } else if (al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x"))) {
      if (al_equal(xav_i3(ins), int64_t{224})) {
        return xav_a64_mv_clr_blk(
          imap,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          l2b,
          sv,
          (al_equal(xav_i1(ins), int64_t{31}) && al_equal(xav_i2(ins), int64_t{28}))
        );
      } else {
        return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, clr);
      }
    } else if (al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-b"))) {
      const auto [is_st, b, lo, hi] = xav_a64_store_span(ins);
      if (al_truthy(is_st) && al_equal(b, int64_t{28}) && (lo < int64_t{232}) && (hi > int64_t{224})) {
        return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, false);
      } else {
        return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, clr);
      }
    } else if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
      const auto tgt = [&]() -> AlVal {
        const auto xar_case_k_2 = op;
        if (al_equal(xar_case_k_2, al_sym("b"))) {
          return xav_i1(ins);
        } else if (al_equal(xar_case_k_2, al_sym("tbz")) || al_equal(xar_case_k_2, al_sym("tbnz"))) {
          return xav_i3(ins);
        } else {
          return xav_i2(ins);
        }
      }();
      if (al_is_str(tgt) &&
        (!(al_has(l2b, xav_lbl_key(tgt)))) &&
        (!al_truthy(xav_a64_trap_lbl_p(tgt)))) {
        const auto tg = al_if(al_equal(tgt, "rt_tail_guard"), [&]() { return xav_a64_blk_reg_src(imap, al_fx_sub(i, int64_t{1}), int64_t{10}, int64_t{256}, true); }, [&]() { return tgt; });
        if (al_is_str(tg) && (xav_a64_rt_mv_clr_p(tg) || al_has(sv, tg))) {
          return std::make_tuple(true, clr, al_eq(op, al_sym("b")));
        } else {
          return std::make_tuple(false, clr, true);
        }
      } else {
        return std::make_tuple(true, clr, al_eq(op, al_sym("b")));
      }
    } else if (al_equal(xar_case_k, al_sym("br"))) {
      if (xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)) ||
        (xav_a64_catch_unwind_len(imap, s, al_fx_add(i, int64_t{1})) > int64_t{0})) {
        return std::make_tuple(true, clr, true);
      } else {
        return std::make_tuple(false, clr, true);
      }
    } else {
      return xav_a64_mv_clr_blk(imap, s, al_fx_add(i, int64_t{1}), e, l2b, sv, clr);
    }
  }
}

/// Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil).
// local
[[nodiscard]] std::tuple<AlMap, std::vector<AlVal>> xav_a64_mv_clr_push(std::vector<AlVal> succs, bool out, std::vector<AlVal> addr, AlMap in_m, std::vector<AlVal> wl) {
  if (al_list_empty(succs)) {
    return std::make_tuple(in_m, wl);
  } else {
    const auto sb = al_head(succs);
    const auto v = al_if(al_truthy(xav_amir_has_blk_p(addr, sb)), [&]() { return nullptr; }, [&]() { return out; });
    if (!(al_has(in_m, sb))) {
      return xav_a64_mv_clr_push(al_tail(succs), out, addr, al_put(in_m, sb, v), al_cons(sb, wl));
    } else {
      const auto ov = al_get(in_m, sb);
      if (al_truthy(ov) && (!al_truthy(v))) {
        return xav_a64_mv_clr_push(
          al_tail(succs),
          out,
          addr,
          al_put(in_m, sb, nullptr),
          al_cons(sb, wl)
        );
      } else {
        return xav_a64_mv_clr_push(al_tail(succs), out, addr, in_m, wl);
      }
    }
  }
}

/// Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`.
// local
[[nodiscard]] bool xav_a64_mv_clr_wl(std::vector<AlVal> wl, AlMap in_m, std::vector<AlVal> cfg, XaiStrSet sv, int64_t fuel) {
  if (al_list_empty(wl)) {
    return true;
  } else if (fuel <= int64_t{0}) {
    return false;
  } else {
    const auto b = al_head(wl);
    const auto imap = al_nth(int64_t{0}, cfg);
    const auto bmap = al_nth(int64_t{1}, cfg);
    const auto br = al_at(bmap, b);
    const auto [ok, out, dead] = xav_a64_mv_clr_blk(
      imap,
      al_head(br),
      al_head(br),
      al_tail(br),
      al_nth(int64_t{3}, cfg),
      sv,
      al_truthy(al_get(in_m, b))
    );
    if (!al_truthy(ok)) {
      return false;
    } else if (al_truthy(dead)) {
      return xav_a64_mv_clr_wl(al_tail(wl), in_m, cfg, sv, al_fx_sub(fuel, int64_t{1}));
    } else {
      const auto succs = xav_a64_x9_succs(
        imap,
        bmap,
        b,
        al_nth(int64_t{2}, cfg),
        al_nth(int64_t{3}, cfg),
        al_nth(int64_t{4}, cfg),
        al_nth(int64_t{5}, cfg)
      );
      const auto [m1, w1] = xav_a64_mv_clr_push(succs, al_truthy(out), al_nth(int64_t{4}, cfg), in_m, al_tail(wl));
      return xav_a64_mv_clr_wl(w1, m1, cfg, sv, al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too.
// local
[[nodiscard]] std::tuple<AlMap, std::vector<AlVal>> xav_a64_mv_clr_seed(std::vector<AlVal> addr, AlMap in_m, std::vector<AlVal> wl) {
  if (al_list_empty(addr)) {
    return std::make_tuple(in_m, wl);
  } else {
    const auto b = al_head(addr);
    if (al_has(in_m, b)) {
      return xav_a64_mv_clr_seed(al_tail(addr), in_m, wl);
    } else {
      return xav_a64_mv_clr_seed(al_tail(addr), al_put(in_m, b, nullptr), al_cons(b, wl));
    }
  }
}

/// One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
/// After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
// local
[[nodiscard]] std::tuple<XaiStrSet, XaiStrSet> xav_a64_mv_clr_pass(std::vector<AlVal> cfgs, XaiStrSet sv, AlVal dirty, XaiStrSet dropped) {
  if (al_list_empty(cfgs)) {
    return std::make_tuple(sv, dropped);
  } else {
    const auto c = al_head(cfgs);
    const auto nm = al_head(c);
    const auto cfg = al_tail(c);
    if (!(al_has(sv, nm))) {
      return xav_a64_mv_clr_pass(al_tail(cfgs), sv, dirty, dropped);
    } else if ((!al_is_pair(cfg)) || (al_nth(int64_t{2}, cfg) <= int64_t{0})) {
      return xav_a64_mv_clr_pass(al_tail(cfgs), al_del(sv, nm), dirty, al_put(dropped, nm, true));
    } else if ((!al_is_null(dirty)) && (!(xav_a64_any_in_set_p(al_nth(int64_t{6}, cfg), dirty)))) {
      return xav_a64_mv_clr_pass(al_tail(cfgs), sv, dirty, dropped);
    } else {
      const auto [im0, wl0] = xav_a64_mv_clr_seed(
        al_nth(int64_t{4}, cfg),
        al_put(AlMap{}, int64_t{0}, nullptr),
        std::vector<AlVal>{int64_t{0}}
      );
      if (xav_a64_mv_clr_wl(
        wl0,
        im0,
        cfg,
        sv,
        al_fx_add(int64_t{32}, al_fx_mul(al_nth(int64_t{2}, cfg), int64_t{8}))
      )) {
        return xav_a64_mv_clr_pass(al_tail(cfgs), sv, dirty, dropped);
      } else {
        return xav_a64_mv_clr_pass(al_tail(cfgs), al_del(sv, nm), dirty, al_put(dropped, nm, true));
      }
    }
  }
}

/// Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion).
// local
[[nodiscard]] XaiStrSet xav_a64_mv_clr_fix(std::vector<AlVal> cfgs, XaiStrSet sv, AlVal dirty, int64_t k) {
  if (k <= int64_t{0}) {
    return AlMap{};
  } else {
    const auto [sv2, dropped] = xav_a64_mv_clr_pass(cfgs, sv, dirty, AlMap{});
    if (al_len(dropped) > int64_t{0}) {
      return xav_a64_mv_clr_fix(cfgs, sv2, dropped, al_fx_sub(k, int64_t{1}));
    } else {
      return sv2;
    }
  }
}

/// Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
/// functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
/// reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
[[nodiscard]] std::vector<AlVal> xav_a64_build_mv_sets(std::vector<AlVal> cfgs, AlMap cfgm) {
  const auto pubs = xav_a64_build_mv_pub_set(cfgs, cfgm);
  const auto rds = xav_list_fold(
    [=](XaiStrSet acc, auto c) -> XaiStrSet {
      if (al_is_pair(al_tail(c)) &&
        xav_a64_fn_reads_mv_p(
          al_nth(int64_t{0}, al_tail(c)),
          int64_t{0},
          al_len(al_nth(int64_t{0}, al_tail(c)))
        )) {
        return al_put(acc, al_head(c), true);
      } else {
        return acc;
      }
    },
    AlMap{},
    cfgs
  );
  if (al_len(rds) == int64_t{0}) {
    return std::vector<AlVal>{pubs, AlMap{}, rds};
  } else {
    const auto cand = xav_list_fold(
      [=](XaiStrSet acc, auto c) -> XaiStrSet {
        if (al_is_pair(al_tail(c)) && (!(al_has(pubs, al_head(c))))) {
          return al_put(acc, al_head(c), true);
        } else {
          return acc;
        }
      },
      AlMap{},
      cfgs
    );
    return std::vector<AlVal>{pubs, xav_a64_mv_clr_fix(cfgs, cand, nullptr, int64_t{16}), rds};
  }
}

/// Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
/// `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
/// re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
/// proven `mv-clr`/`rt-mv-clr` call.
[[nodiscard]] int64_t xav_a64_step_mv_flags(std::vector<AlVal> ins, std::vector<AlVal> st, int64_t f1, int64_t wmask, std::vector<AlVal> mv_sets, AlVal cfgm) {
  const auto op = al_head(ins);
  const auto cr0 = (al_shr(f1, int64_t{10}) & int64_t{31});
  const auto cr1 = [&]() -> AlVal {
    if ((al_eq(op, al_sym("ldr-x")) || al_eq(op, al_sym("ldur-x"))) &&
      al_truthy(al_at_c<1>(st)) &&
      al_truthy(al_at_c<2>(st)) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_equal(xav_i3(ins), int64_t{0}) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      (xav_i1(ins) < int64_t{30})) {
      return xav_i1(ins);
    } else if (al_eq(op, al_sym("ldp-post")) &&
      al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
      return int64_t{31};
    } else if ((cr0 < int64_t{30}) && (!((wmask & xav_bit(cr0)) == int64_t{0}))) {
      return int64_t{31};
    } else {
      return cr0;
    }
  }();
  const auto f2 = al_if((cr1 == cr0), [&]() { return f1; }, [&]() { return ((f1 & int64_t{67077119}) | al_shl(cr1, int64_t{10})); });
  const auto w8 = (wmask & int64_t{255});
  const auto f2b = al_if(((!((f2 & int64_t{65536}) == int64_t{0})) && (!(w8 == int64_t{0}))), [&]() { return (f2 | al_shl(w8, int64_t{17})); }, [&]() { return f2; });
  if (al_eq(op, al_sym("blr"))) {
    return (f2b & (int64_t{16} ^ int64_t{67108863}));
  } else if (al_eq(op, al_sym("bl"))) {
    const auto tgt = xav_i1(ins);
    const auto mv_pub = al_at_c<0>(mv_sets);
    const auto mv_clr = al_at_c<1>(mv_sets);
    if (xav_a64_rt_mv_clr_p(tgt) || (al_is_str(tgt) && al_has(mv_clr, tgt))) {
      return ((f2 & (int64_t{33522656} ^ int64_t{67108863})) | int64_t{16});
    } else if ((!((f2b & int64_t{16}) == int64_t{0})) && xav_a64_tgt_may_mv_p(tgt, mv_pub, cfgm)) {
      return (f2b & (int64_t{16} ^ int64_t{67108863}));
    } else {
      return f2b;
    }
  } else if ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) &&
    al_equal(xav_i2(ins), int64_t{28}) &&
    al_equal(xav_i3(ins), int64_t{216})) {
    const auto r = xav_i1(ins);
    const auto k = al_if((al_truthy(fixnump(r)) && al_has(al_at_c<13>(st), r)), [&]() { return al_get(al_at_c<13>(st), r); }, [&]() { return int64_t{0}; });
    const auto kc = al_if(((k >= int64_t{1}) && (k <= int64_t{8})), [&]() { return k; }, [&]() { return int64_t{0}; });
    if (!((f2b & int64_t{65536}) == int64_t{0})) {
      return ((f2b & (int64_t{960} ^ int64_t{67108863})) | (int64_t{960} | int64_t{33423360}));
    } else if ((f2b & int64_t{32768}) == int64_t{0}) {
      return ((f2b & (int64_t{33728} ^ int64_t{67108863})) | al_shl(kc, int64_t{6}));
    } else {
      const auto ko = (al_shr(f2b, int64_t{6}) & int64_t{15});
      const auto kn = [&]() -> AlVal {
        if ((kc == int64_t{0}) || (ko == int64_t{0})) {
          return int64_t{15};
        } else if (kc > ko) {
          return kc;
        } else {
          return ko;
        }
      }();
      return ((f2b & (int64_t{960} ^ int64_t{67108863})) | al_shl(kn, int64_t{6}));
    }
  } else if ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) &&
    al_equal(xav_i2(ins), int64_t{28}) &&
    al_equal(xav_i3(ins), int64_t{224})) {
    const auto r = xav_i1(ins);
    const auto is_cfp = al_or(
      ((!al_truthy(al_at_c<1>(st))) && (!al_truthy(al_at_c<2>(st))) && al_equal(r, int64_t{29})),
      [&]() -> AlVal {
        return al_and(
          al_at_c<1>(st),
          [&]() -> AlVal {
            return al_and(al_at_c<2>(st), [&]() -> AlVal { return ((cr0 < int64_t{30}) && al_equal(r, cr0)); });
          }
        );
      }
    );
    if (al_equal(r, int64_t{31})) {
      return ((f2 & (int64_t{33522672} ^ int64_t{67108863})) | int64_t{16});
    } else if (al_truthy(is_cfp) && ((al_shr(f2, int64_t{6}) & int64_t{15}) > int64_t{0})) {
      return ((f2 & (int64_t{33488944} ^ int64_t{67108863})) | int64_t{32768});
    } else if (al_truthy(is_cfp) &&
      ((al_at_c<31>(st) & int64_t{768}) == int64_t{768}) &&
      al_truthy([&]() -> AlVal {
        const auto ovw = (int64_t{255} & ((al_at_c<31>(st) & int64_t{254}) ^ int64_t{255}));
        return ((ovw & (xav_a64_all_ptr_mask(st) | al_at_c<33>(st))) == int64_t{0});
      }())) {
      const auto ovw = (int64_t{255} & ((al_at_c<31>(st) & int64_t{254}) ^ int64_t{255}));
      return ((f2 & (int64_t{33522672} ^ int64_t{67108863})) | (int64_t{65536} | al_shl(ovw, int64_t{17})));
    } else {
      return ((f2 & (int64_t{33522672} ^ int64_t{67108863})) | int64_t{32});
    }
  } else {
    return f2b;
  }
}

/// Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
/// an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
/// layout/slot mismatches are never masked while staying strictly fail-closed.
[[nodiscard]] std::string xav_a64_mir_fail_msg(std::vector<AlVal> mir_fns, auto lmod, bool v2_p, std::string mode, std::string msg_m) {
  if ((!al_is_null(lmod)) &&
    (al_string_find(msg_m, ": read of unwritten stack bytes ", int64_t{0}) >= int64_t{0})) {
    const auto [ok_t2, msg_t2] = xav_a64_tier2_verify_mod(mir_fns, lmod, v2_p);
    if (al_truthy(ok_t2)) {
      return al_cat("[", mode, " A64-MIR] ", msg_m);
    } else {
      return al_cat("[", mode, " A64-MIR-T2] ", msg_t2);
    }
  } else {
    return al_cat("[", mode, " A64-MIR] ", msg_m);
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
  const auto km = (trap_p ? int64_t{268435201} : int64_t{268435200});
  const auto sa = al_at_c<25>(st);
  return (int64_t{65536} | ((sa & km) | al_shl((al_shr(sa, int64_t{30}) & km), int64_t{30})));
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
  } else if (!((int64_t{1} & al_at_c<33>(st)) == int64_t{0})) {
    return "catch-return value x0 is a call-clobbered dead register";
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

/// Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown.
// local
[[nodiscard]] int64_t xav_a64_catch_deliv_mask(std::vector<AlVal> imap, int64_t s, int64_t i, int64_t acc) {
  if (i < s) {
    return acc;
  } else {
    const auto ins = al_at(imap, i);
    if (al_is_pair(ins) &&
      (al_eq(al_head(ins), al_sym("str-x")) || al_eq(al_head(ins), al_sym("stur-x"))) &&
      al_equal(xav_i2(ins), int64_t{28}) &&
      al_equal(xav_i3(ins), int64_t{216})) {
      const auto k = al_if((i > s), [&]() { return xav_a64_blk_reg_src(imap, al_fx_sub(i, int64_t{1}), xav_i1(ins), int64_t{64}, nullptr); }, [&]() { return nullptr; });
      if (al_truthy(fixnump(k)) && (k >= int64_t{1}) && (k <= int64_t{8})) {
        return al_fx_sub(xav_bit(k), int64_t{1});
      } else {
        return int64_t{255};
      }
    } else {
      return xav_a64_catch_deliv_mask(imap, s, al_fx_sub(i, int64_t{1}), acc);
    }
  }
}

/// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
/// transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
/// frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
/// call-clobbered dead register.
[[nodiscard]] std::string xav_a64_catch_tail_err(std::vector<AlVal> st, std::vector<AlVal> imap, int64_t s, int64_t body_end) {
  const auto pm = (int64_t{255} & xav_a64_all_ptr_mask(st));
  const auto cm = (xav_a64_catch_deliv_mask(imap, s, al_fx_sub(body_end, int64_t{1}), int64_t{255}) & al_at_c<33>(st));
  const auto fm = xav_a64_forged_lanes(st, int64_t{0}, int64_t{0});
  if (!((!((al_at_c<20>(st) & int64_t{2}) == int64_t{0})) &&
    (!((al_at_c<17>(st) & xav_bit(int64_t{9})) == int64_t{0})))) {
    return "catch unwind tail without verified non-null catch-top in x9";
  } else if (al_truthy(xav_a64_hstk_live_p(al_at_c<26>(st)))) {
    return "catch unwind tail with own catch record still installed";
  } else if (!(pm == int64_t{0})) {
    return al_cat("catch unwind tail delivers a frame/stack/TC pointer in x", al_str(xav_first_bit_loop(pm, int64_t{0})));
  } else if (!(cm == int64_t{0})) {
    return al_cat("catch unwind tail delivers a call-clobbered dead register in x", al_str(xav_first_bit_loop(cm, int64_t{0})));
  } else if (!(fm == int64_t{0})) {
    return al_cat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", al_str(xav_first_bit_loop(fm, int64_t{0})));
  } else {
    return "";
  }
}

/// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
/// `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_mark_cd_stp(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst) {
  const auto cd = al_at_c<33>(st);
  const auto es0 = al_at_c<23>(nst);
  const auto nsp = al_at_c<0>(nst);
  const auto r1 = xav_i1(ins);
  const auto r2 = xav_i2(ins);
  const auto es1 = al_if((!((cd & xav_bit(r1)) == int64_t{0})), [&]() { return al_put(es0, nsp, (al_map_get_or(es0, nsp, int64_t{0}) | int64_t{8})); }, [&]() { return es0; });
  const auto es2 = al_if((!((cd & xav_bit(r2)) == int64_t{0})), [&]() { return al_put(es1, al_fx_add(nsp, int64_t{8}), (al_map_get_or(es1, al_fx_add(nsp, int64_t{8}), int64_t{0}) | int64_t{8})); }, [&]() { return es1; });
  if (al_eq(es2, es0)) {
    return nst;
  } else {
    return al_put(al_put(nst, int64_t{23}, es2), int64_t{33}, (al_at_c<33>(nst) | int64_t{2147483648LL}));
  }
}

/// Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`).
[[nodiscard]] std::string xav_a64_rmv_tail_err(auto tgt, XaiStrIntMap rmv_m, int64_t ret_m, std::string fn_name, int64_t idx) {
  if ((ret_m <= int64_t{1}) || (al_is_str(tgt) && al_truthy(xav_a64_trap_lbl_p(tgt)))) {
    return "";
  } else if (al_is_str(tgt) && al_has(rmv_m, tgt) && ((al_get(rmv_m, tgt) & ret_m) == ret_m)) {
    return "";
  } else {
    return al_cat(fn_name, "@", al_str(idx), ": raw-mv function tail-transfers to target ", al_str(tgt), " that does not return all required GPR lanes");
  }
}

/// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
/// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
/// its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
/// as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
/// `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
[[nodiscard]] std::vector<AlVal> xav_a64_step_post(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> nst, bool mv_en) {
  const auto op = al_head(ins);
  if ((al_at_c<31>(st) == int64_t{0}) &&
    (!(al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x"))) {
        return true;
      } else {
        return nullptr;
      }
    }())))) {
    return nst;
  } else {
    const auto n0 = [&]() -> AlVal {
      if (al_at_c<33>(st) == int64_t{0}) {
        return nst;
      } else if (xav_a64_cd_stp_pre_p(ins)) {
        return xav_a64_mark_cd_stp(ins, st, nst);
      } else if (xav_a64_cd_own_spill_p(ins, st)) {
        return xav_a64_mark_cd_own(ins, st, nst);
      } else {
        return nst;
      }
    }();
    const auto n1 = [&]() -> AlVal {
      if (xav_a64_dead_spill_p(ins, st)) {
        const auto [_s, boff] = xav_a64_stk_base_off(xav_i2(ins), st);
        const auto w = al_fx_add(boff, xav_i3(ins));
        return al_put(n0, int64_t{23}, al_put(al_at_c<23>(n0), w, (al_map_get_or(al_at_c<23>(n0), w, int64_t{0}) | int64_t{4})));
      } else {
        return n0;
      }
    }();
    const auto n2 = xav_a64_hdlv_post(ins, st, n1);
    if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
      const auto cd7 = al_if((mv_en && (!((al_at_c<20>(st) & int64_t{16}) == int64_t{0}))), [&]() { return (al_at_c<33>(n2) & int64_t{254}); }, [&]() { return int64_t{0}; });
      const auto h0 = (al_at_c<31>(n2) | xav_a64_dead_bits(int64_t{196608}));
      const auto h1 = al_if((cd7 == int64_t{0}), [&]() { return h0; }, [&]() { return ((cd7 | int64_t{256}) | (h0 & (int64_t{2251799813685247LL} ^ int64_t{-1}))); });
      return al_put(al_put(n2, int64_t{16}, (al_at_c<16>(n2) | int64_t{196608})), int64_t{31}, h1);
    } else {
      return n2;
    }
  }
}

/// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
/// multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
/// left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
/// proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
/// `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
/// the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
/// (xav-a64-dead-m, xav-a64-hdlv-dead).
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
      const auto clr = (xav_bit(xav_i1(ins)) ^ int64_t{2147483647});
      return al_put(al_put(al_put(n2, int64_t{16}, (al_at_c<16>(n2) & clr)), int64_t{33}, (al_at_c<33>(n2) & clr)), int64_t{22}, al_if(al_truthy(xav_a64_elig_reg_p(xav_i3(ins), al_at_c<22>(st))), [&]() { return (al_at_c<22>(n2) | xav_bit(d)); }, [&]() { return al_at_c<22>(n2); }));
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
                                        (((xav_a64_all_ptr_mask(st) | (al_at_c<25>(st) | al_at_c<33>(st))) & xav_bit(s)) == int64_t{0}));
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

/// Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
// local
[[nodiscard]] int64_t xav_a64_disc_uniq_slot(XaiIntIntMap ea, XaiIntIntMap eb) {
  return al_map_fold([=](int64_t acc, int64_t k, int64_t v) -> int64_t {
    if ((acc == int64_t{1}) ||
      (k >= int64_t{0}) ||
      ((v & int64_t{2}) == int64_t{0}) ||
      (!((al_map_get_or(eb, k, int64_t{0}) & int64_t{2}) == int64_t{0}))) {
      return acc;
    } else if (acc == int64_t{0}) {
      return k;
    } else {
      return int64_t{1};
    }
  }, int64_t{0}, ea);
}

/// xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
/// tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_refine_branch_mv(std::vector<AlVal> imap, int64_t s, int64_t e, std::vector<AlVal> st, std::vector<AlVal> sa_info) {
  const auto [st_t0, st_f0] = xav_a64_refine_branch(imap, s, e, st);
  const auto i0 = al_fx_sub(e, int64_t{1});
  const auto ins0 = al_at(imap, i0);
  const auto is_bc = al_eq(al_head(ins0), al_sym("bcond"));
  const auto cc = al_if(al_truthy(is_bc), [&]() { return xav_i1(ins0); }, [&]() { return ""; });
  const auto [dm, sw] = [&]() -> std::tuple<AlVal, AlVal> {
    if (al_truthy(is_bc) && (al_equal(cc, "eq") || al_equal(cc, "ne"))) {
      return xav_a64_sa_disc_clear(imap, s, i0, st, al_at_c<0>(sa_info));
    } else {
      return std::make_tuple(int64_t{0}, int64_t{0});
    }
  }();
  const auto st_t1 = al_if((((!(dm == int64_t{0})) || (sw < int64_t{0})) && al_equal(cc, "eq")), [&]() { return xav_a64_st_drop_sa_mask(st_t0, dm, sw); }, [&]() { return st_t0; });
  const auto st_f1 = al_if((((!(dm == int64_t{0})) || (sw < int64_t{0})) && al_equal(cc, "ne")), [&]() { return xav_a64_st_drop_sa_mask(st_f0, dm, sw); }, [&]() { return st_f0; });
  const auto [tr, tk] = [&]() -> std::tuple<AlVal, AlVal> {
    if (al_truthy(is_bc) &&
      (al_equal(cc, "eq") || al_equal(cc, "ne")) &&
      ((!(al_shr(al_at_c<25>(st), int64_t{30}) == int64_t{0})) ||
        (al_len(al_at_c<23>(st)) > int64_t{0}))) {
      return xav_a64_tag_test_info(imap, s, i0);
    } else {
      return std::make_tuple(int64_t{-1}, int64_t{-1});
    }
  }();
  const auto pr = [&]() -> AlVal {
    if (al_truthy(is_bc) &&
      (al_equal(cc, "eq") || al_equal(cc, "ne")) &&
      (tk < int64_t{0}) &&
      (i0 >= al_fx_add(s, int64_t{2})) &&
      (!(al_shr(al_at_c<25>(st), int64_t{30}) == int64_t{0})) &&
      al_truthy([&]() -> AlVal {
        const auto p1 = al_at(imap, al_fx_sub(i0, int64_t{1}));
        const auto p2 = al_at(imap, al_fx_sub(i0, int64_t{2}));
        return (al_eq(al_head(p1), al_sym("cmp-i")) &&
          al_equal(xav_i1(p1), int64_t{0}) &&
          al_equal(xav_i2(p1), int64_t{7}) &&
          al_eq(al_head(p2), al_sym("bl")) &&
          al_is_str(xav_i1(p2)) &&
          al_has(al_at_c<6>(sa_info), xav_i1(p2)));
      }())) {
      return xav_a64_t5_pred_arg_reg(
        imap,
        al_fx_sub(i0, int64_t{3}),
        al_if((al_fx_sub(i0, int64_t{10}) > s), [&]() { return al_fx_sub(i0, int64_t{10}); }, [&]() { return s; }),
        int64_t{0}
      );
    } else {
      return int64_t{-1};
    }
  }();
  const auto st_t = [&]() -> AlVal {
    if (((tk == int64_t{5}) || (tk == int64_t{1})) && al_equal(cc, "eq")) {
      return xav_a64_st_drop_slot_from_ld(
        xav_a64_st_drop_hi(st_t1, tr),
        imap,
        al_fx_sub(i0, int64_t{3}),
        tr,
        nullptr
      );
    } else if ((pr >= int64_t{0}) && al_equal(cc, "ne")) {
      return xav_a64_st_drop_hi(st_t1, pr);
    } else {
      return st_t1;
    }
  }();
  const auto st_f = [&]() -> AlVal {
    if (((tk == int64_t{5}) || (tk == int64_t{1})) && al_equal(cc, "ne")) {
      return xav_a64_st_drop_slot_from_ld(
        xav_a64_st_drop_hi(st_f1, tr),
        imap,
        al_fx_sub(i0, int64_t{3}),
        tr,
        nullptr
      );
    } else if ((pr >= int64_t{0}) && al_equal(cc, "eq")) {
      return xav_a64_st_drop_hi(st_f1, pr);
    } else {
      return st_f1;
    }
  }();
  if ((!al_truthy(is_bc)) || ((al_at_c<31>(st) & int64_t{1024}) == int64_t{0})) {
    return std::make_tuple(st_t, st_f);
  } else if (al_equal(cc, "ne")) {
    return std::make_tuple(al_if(((al_at_c<31>(st) & int64_t{256}) == int64_t{0}), [&]() { return st_t; }, [&]() { return xav_a64_st_set_bit(st_t, int64_t{20}, int64_t{16}); }), xav_a64_st_set_bit(st_f, int64_t{31}, int64_t{512}));
  } else if (al_equal(cc, "eq")) {
    return std::make_tuple(xav_a64_st_set_bit(st_t, int64_t{31}, int64_t{512}), al_if(((al_at_c<31>(st) & int64_t{256}) == int64_t{0}), [&]() { return st_f; }, [&]() { return xav_a64_st_set_bit(st_f, int64_t{20}, int64_t{16}); }));
  } else {
    return std::make_tuple(st_t, st_f);
  }
}

/// Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
// local
[[nodiscard]] int64_t xav_a64_sa_fn_ret_m(std::string nm, std::vector<AlVal> mv_sets, XaiStrIntMap rmv_m) {
  if (al_has(al_at_c<0>(mv_sets), nm)) {
    return int64_t{255};
  } else {
    return al_narrow<int64_t>(al_map_get_or(rmv_m, nm, int64_t{1}));
  }
}

/// Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
// local
[[nodiscard]] int64_t xav_a64_rt_sa_pass_mask(auto lbl) {
  if (!(al_is_str(lbl) &&
    (al_len(lbl) >= int64_t{6}) &&
    (al_at_c<0>(lbl) == int64_t{114}) &&
    (al_at_c<1>(lbl) == int64_t{116}) &&
    (al_at_c<2>(lbl) == int64_t{95}))) {
    return int64_t{0};
  } else {
    const auto xar_case_k = al_at_c<3>(lbl);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{98}:
        {
          if (al_equal(lbl, "rt_b_car") ||
            al_equal(lbl, "rt_b_cdr") ||
            al_equal(lbl, "rt_b_caar") ||
            al_equal(lbl, "rt_b_cadr") ||
            al_equal(lbl, "rt_b_cdar") ||
            al_equal(lbl, "rt_b_cddr") ||
            al_equal(lbl, "rt_b_vec_ref") ||
            al_equal(lbl, "rt_b_at") ||
            al_equal(lbl, "rt_b_elt") ||
            al_equal(lbl, "rt_b_reverse") ||
            al_equal(lbl, "rt_b_vecx_tail") ||
            al_equal(lbl, "rt_b_vecx_take") ||
            al_equal(lbl, "rt_b_vecx_drop") ||
            al_equal(lbl, "rt_b_vecx_sub") ||
            al_equal(lbl, "rt_b_map_get") ||
            al_equal(lbl, "rt_b_map_get_raw") ||
            al_equal(lbl, "rt_b_map_get_sym_raw") ||
            al_equal(lbl, "rt_b_map_get_id_sub") ||
            al_equal(lbl, "rt_b_map_get_str_sub") ||
            al_equal(lbl, "rt_b_get") ||
            al_equal(lbl, "rt_b_str") ||
            al_equal(lbl, "rt_b_force")) {
            return int64_t{1};
          } else if (al_equal(lbl, "rt_b_nth") || al_equal(lbl, "rt_b_assoc") || al_equal(lbl, "rt_b_member")) {
            return int64_t{2};
          } else if (al_equal(lbl, "rt_b_append") ||
            al_equal(lbl, "rt_b_vecx_append") ||
            al_equal(lbl, "rt_b_vecx_push")) {
            return int64_t{3};
          } else {
            return int64_t{0};
          }
        }
        case int64_t{102}:
        {
          if (al_equal(lbl, "rt_fbip_reverse")) {
            return int64_t{1};
          } else {
            return int64_t{0};
          }
        }
        case int64_t{109}:
        {
          if (al_equal(lbl, "rt_map_get_str_range")) {
            return int64_t{1};
          } else {
            return int64_t{0};
          }
        }
        default: break;
      }
    }
    return int64_t{0};
  }
}

/// Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
/// `lbl` into `(ataken, ext-clo)`.
// local
[[nodiscard]] std::tuple<AlMap, bool> xav_a64_sa_add_ataken(auto lbl, int64_t ar, AlMap cfgm, AlMap ataken, bool ext_clo) {
  if (!al_is_str(lbl)) {
    return std::make_tuple(ataken, ext_clo);
  } else if (al_has(cfgm, lbl)) {
    return std::make_tuple(xav_a64_sa_ataken_put(ataken, lbl, ar), ext_clo);
  } else if (al_truthy(xav_sclo_lbl_p(lbl))) {
    const auto ls = xav_sclo_code_lbls(lbl);
    const auto res = xav_list_fold(
      [=](auto acc, std::string fn) -> AlVal {
        if (al_has(cfgm, fn)) {
          return al_cons(xav_a64_sa_ataken_put(al_head(acc), fn, int64_t{-1}), true);
        } else {
          return acc;
        }
      },
      al_cons(ataken, nullptr),
      ls
    );
    return std::make_tuple(al_head(res), (ext_clo || ((!al_truthy(al_tail(res))) && (!al_truthy(xav_sclo_same_unit_p(lbl))))));
  } else {
    return std::make_tuple(ataken, ext_clo);
  }
}

/// Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
/// bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
/// direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
// local
[[nodiscard]] std::tuple<int64_t, AlMap, bool> xav_a64_sa_scan_fn(std::vector<AlVal> imap, int64_t i, int64_t n, int64_t m, std::string nm, AlMap cfgm, AlMap ataken, bool ext_clo) {
  if (i >= n) {
    return std::make_tuple(m, ataken, ext_clo);
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("adr-lbl")) || al_eq(op, al_sym("adr-lbl-add"))) {
      const auto lbl = xav_i2(ins);
      const auto ar = [&]() -> AlVal {
        if (al_eq(op, al_sym("adr-lbl")) && al_equal(xav_i1(ins), int64_t{0})) {
          return xav_a64_sa_alloc_clo_arity(
            imap,
            al_fx_add(i, int64_t{1}),
            al_if((al_fx_add(i, int64_t{7}) < n), [&]() { return al_fx_add(i, int64_t{7}); }, [&]() { return n; }),
            int64_t{-1}
          );
        } else {
          return int64_t{-1};
        }
      }();
      const auto ro_adr = [&]() -> AlVal {
        if (al_is_str(lbl) &&
          ((al_eq(op, al_sym("adr-lbl")) && al_truthy(xav_amir_user_ns_p(lbl, "xba_dfk_"))) ||
            (al_eq(op, al_sym("adr-lbl-add")) &&
              al_equal(xav_i3(ins), int64_t{2}) &&
              al_truthy(xav_amir_user_ns_p(lbl, "xstr_"))))) {
          return int64_t{64};
        } else {
          return int64_t{0};
        }
      }();
      const auto [at1, ex1] = xav_a64_sa_add_ataken(lbl, ar, cfgm, ataken, ext_clo);
      return xav_a64_sa_scan_fn(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        (m | (int64_t{1} | ro_adr)),
        nm,
        cfgm,
        at1,
        al_truthy(ex1)
      );
    } else {
      const auto m1 = [&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("bic-r")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("sdiv")) || al_equal(xar_case_k, al_sym("udiv")) || al_equal(xar_case_k, al_sym("cset")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("brk")) || al_equal(xar_case_k, al_sym("nop"))) {
          return m;
        } else if (al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("br"))) {
          return (m | int64_t{2});
        } else if (al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldr-rh"))) {
          return (m | int64_t{8});
        } else if (al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d"))) {
          return (m | int64_t{12});
        } else if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("b"))) {
          const auto tgt = xav_i1(ins);
          const auto m0 = [&]() -> AlVal {
            if (al_equal(tgt, "rt_call_clo") ||
              al_equal(tgt, "rt_b_funcall") ||
              al_equal(tgt, "rt_b_apply") ||
              al_equal(tgt, "rt_tail_guard")) {
              return (m | int64_t{2});
            } else {
              return m;
            }
          }();
          const auto m2 = al_if(al_equal(tgt, nm), [&]() { return (m0 | int64_t{16}); }, [&]() { return m0; });
          if (al_eq(op, al_sym("bl")) && al_equal(tgt, "rt_w1d_vec_writable")) {
            return (m2 | int64_t{32});
          } else {
            return m2;
          }
        } else {
          if (((m & int64_t{4}) == int64_t{0}) &&
            (al_truthy(xav_a64_fp_to_gpr_op_p(op)) ||
              al_truthy(xav_a64_fp_store_op_p(op)) ||
              (!(xav_a64_fp_dest_mask(ins) == int64_t{0})))) {
            return (m | int64_t{4});
          } else {
            return m;
          }
        }
      }();
      return xav_a64_sa_scan_fn(imap, al_fx_add(i, int64_t{1}), n, m1, nm, cfgm, ataken, ext_clo);
    }
  }
}

/// Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
/// either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
// local
[[nodiscard]] std::string xav_a64_sa_param_store_err(std::string tgt, std::vector<AlVal> st, std::vector<AlVal> ctx, std::string fn_name, int64_t idx) {
  const auto sa_raw = al_at_c<25>(st);
  const auto sa8 = (((sa_raw & int64_t{1073741823}) | al_shr(sa_raw, int64_t{30})) & int64_t{255});
  const auto fsa = (al_at_c<28>(st) & int64_t{4294902015LL});
  const auto tcf = al_at_c<24>(st);
  if ((sa8 == int64_t{0}) && (fsa == int64_t{0}) && (al_len(tcf) == int64_t{0})) {
    return "";
  } else {
    const auto sv = al_map_get_or(al_at_c<0>(al_at_c<9>(ctx)), tgt, nullptr);
    const auto stin = al_if(al_is_null(sv), [&]() { return int64_t{0}; }, [&]() { return (al_at_c<5>(sv) & int64_t{1023}); });
    if (stin == int64_t{0}) {
      return "";
    } else {
      const auto tr = al_if((al_len(sv) >= int64_t{8}), [&]() { return al_at_c<7>(sv); }, [&]() { return int64_t{8589934591LL}; });
      const auto tsink = xav_a64_sa_tsink_mask(tr);
      const auto tcin = (((!((stin & int64_t{512}) == int64_t{0})) && al_truthy(xav_a64_tcf_hits_rd_p(tcf, tsink))) ? int64_t{512} : int64_t{0});
      const auto hit = ((sa8 | (((fsa == int64_t{0}) ? int64_t{0} : int64_t{256}) | tcin)) & stin);
      if (hit == int64_t{0}) {
        return "";
      } else {
        return xav_a64_sa_sink_msg(hit, tgt, fn_name, idx);
      }
    }
  }
}

/// Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
/// argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
/// carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
[[nodiscard]] std::string xav_a64_sa_ind_store_err(std::vector<AlVal> st, std::vector<AlVal> ctx, int64_t arg_mask, std::string fn_name, int64_t idx, std::string who) {
  const auto sa_info = al_at_c<9>(ctx);
  const auto cstin0 = al_at_c<4>(sa_info);
  if (cstin0 == int64_t{0}) {
    return "";
  } else {
    const auto imap = al_at_c<3>(ctx);
    const auto c9 = al_map_get_or(al_at_c<13>(st), int64_t{9}, int64_t{0});
    const auto sc_ok = xav_a64_sclo_mark_p(c9);
    const auto ar = [&]() -> AlVal {
      if ((!al_truthy(sc_ok)) && al_is_vec(imap)) {
        return xav_a64_sa_ind_call_arity(
          imap,
          al_fx_sub(idx, int64_t{1}),
          al_if((al_fx_sub(idx, int64_t{16}) > int64_t{0}), [&]() { return al_fx_sub(idx, int64_t{16}); }, [&]() { return int64_t{0}; })
        );
      } else {
        return int64_t{-1};
      }
    }();
    const auto cstin = al_if(al_truthy(sc_ok), [&]() { return al_fx_sub(int64_t{-281474976711000LL}, c9); }, [&]() { return xav_a64_sa_cstin_for(cstin0, al_at_c<5>(sa_info), ar); });
    if (cstin == int64_t{0}) {
      return "";
    } else {
      const auto sa_raw = al_at_c<25>(st);
      const auto sa8 = ((((sa_raw & int64_t{1073741823}) | al_shr(sa_raw, int64_t{30})) & int64_t{255}) & arg_mask);
      const auto fsa = (((al_at_c<28>(st) & int64_t{4294902015LL}) == int64_t{0}) ? int64_t{0} : int64_t{256});
      const auto tcin = (al_truthy(xav_a64_tcf_has_sa_p(al_at_c<24>(st))) ? int64_t{512} : int64_t{0});
      const auto hit = ((sa8 | (fsa | tcin)) & cstin);
      if (hit == int64_t{0}) {
        return "";
      } else {
        return xav_a64_sa_sink_msg(hit, who, fn_name, idx);
      }
    }
  }
}

/// Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
/// bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
// local
[[nodiscard]] bool xav_a64_sa_staged_hit_p(XaiIntIntMap es, int64_t boff, int64_t skip, int64_t j, int64_t narg, int64_t cstin) {
  if (j >= narg) {
    return false;
  } else if (al_truthy(((j < int64_t{8}) ? (!((cstin & xav_bit(j)) == int64_t{0})) : (!((cstin & int64_t{512}) == int64_t{0})))) &&
    al_truthy(xav_a64_word_bit_overlap_p(
      es,
      al_fx_add(boff, al_fx_mul(al_fx_add(skip, j), int64_t{8})),
      al_fx_add(boff, al_fx_mul(al_fx_add(al_fx_add(skip, j), int64_t{1}), int64_t{8})),
      int64_t{18}
    ))) {
    return true;
  } else {
    return xav_a64_sa_staged_hit_p(es, boff, skip, al_fx_add(j, int64_t{1}), narg, cstin);
  }
}

/// Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
/// any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
// local
[[nodiscard]] std::string xav_a64_sa_ind_disp_err(std::string tgt, std::vector<AlVal> st, std::vector<AlVal> ctx, int64_t creg, int64_t areg, int64_t skip, std::string fn_name, int64_t idx) {
  const auto sa_info = al_at_c<9>(ctx);
  const auto cstin0 = al_at_c<4>(sa_info);
  if (cstin0 == int64_t{0}) {
    return "";
  } else {
    const auto has_k = (al_has(al_at_c<13>(st), creg) && (al_get(al_at_c<13>(st), creg) >= int64_t{0}));
    const auto k = al_if(al_truthy(has_k), [&]() { return al_get(al_at_c<13>(st), creg); }, [&]() { return int64_t{8}; });
    const auto narg = al_fx_sub(k, skip);
    const auto c0 = [&]() -> AlVal {
      if (al_equal(tgt, "rt_call_clo")) {
        return al_map_get_or(al_at_c<13>(st), int64_t{0}, int64_t{0});
      } else if (al_has(al_at_c<15>(st), areg) && al_truthy(al_at_c<1>(st))) {
        const auto xo = al_fx_sub(al_get(al_at_c<15>(st), areg), al_at_c<3>(st));
        if ((xo < int64_t{0}) && (xo >= int64_t{-1000})) {
          return al_map_get_or(al_at_c<13>(st), al_fx_add(int64_t{4000}, xo), int64_t{0});
        } else {
          return int64_t{0};
        }
      } else {
        return int64_t{0};
      }
    }();
    const auto sc_ok = xav_a64_sclo_mark_p(c0);
    const auto ar = [&]() -> AlVal {
      if ((!al_truthy(sc_ok)) &&
        (!(al_equal(tgt, "rt_b_apply"))) &&
        al_truthy(has_k) &&
        (narg >= int64_t{0})) {
        return narg;
      } else {
        return int64_t{-1};
      }
    }();
    const auto cstin = al_if(al_truthy(sc_ok), [&]() { return al_fx_sub(int64_t{-281474976711000LL}, c0); }, [&]() { return xav_a64_sa_cstin_for(cstin0, al_at_c<5>(sa_info), ar); });
    if (cstin == int64_t{0}) {
      return "";
    } else {
      const auto fsa = (((al_at_c<28>(st) & int64_t{4294902015LL}) == int64_t{0}) ? int64_t{0} : int64_t{256});
      const auto tcin = (al_truthy(xav_a64_tcf_has_sa_p(al_at_c<24>(st))) ? int64_t{512} : int64_t{0});
      const auto hit0 = ((fsa | tcin) & cstin);
      if (!(hit0 == int64_t{0})) {
        return xav_a64_sa_sink_msg(hit0, tgt, fn_name, idx);
      } else if (((cstin & int64_t{767}) == int64_t{0}) || (!(al_has(al_at_c<15>(st), areg)))) {
        return "";
      } else {
        const auto boff = al_get(al_at_c<15>(st), areg);
        const auto hit = [&]() -> AlVal {
          if ((!(al_equal(tgt, "rt_b_apply"))) &&
            al_truthy(has_k) &&
            (narg >= int64_t{0}) &&
            (narg <= int64_t{32})) {
            return xav_a64_sa_staged_hit_p(al_at_c<23>(st), boff, skip, int64_t{0}, narg, cstin);
          } else {
            return al_and(
              (narg > int64_t{0}),
              [&]() -> AlVal {
                return al_and(
                  (!((cstin & int64_t{255}) == int64_t{0})),
                  [&]() -> AlVal {
                    return xav_a64_word_bit_overlap_p(
                      al_at_c<23>(st),
                      al_fx_add(boff, al_fx_mul(skip, int64_t{8})),
                      al_fx_add(boff, al_fx_mul(al_if((k < int64_t{8}), [&]() { return k; }, [&]() { return int64_t{8}; }), int64_t{8})),
                      int64_t{18}
                    );
                  }
                );
              }
            );
          }
        }();
        if (!al_truthy(hit)) {
          return "";
        } else {
          return al_cat(fn_name, "@", al_str(idx), ": forbidden static code/data label address in staged arguments to ", tgt, " (stores through parameter)");
        }
      }
    }
  }
}

/// Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
[[nodiscard]] int64_t xav_a64_sa_find_movz(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t r) {
  if (j < lim) {
    return int64_t{-1};
  } else {
    const auto ins = al_at(imap, j);
    if (al_eq(al_head(ins), al_sym("movz")) &&
      al_equal(xav_i1(ins), r) &&
      al_equal(xav_i3(ins), int64_t{0})) {
      return xav_i2(ins);
    } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(r)) == int64_t{0})) {
      return int64_t{-1};
    } else {
      return xav_a64_sa_find_movz(imap, al_fx_sub(j, int64_t{1}), lim, r);
    }
  }
}

/// Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
// local
[[nodiscard]] int64_t xav_a64_sa_staged_loop(auto sp_sa, int64_t sp_unk, int64_t boff, int64_t skip, int64_t j, int64_t narg, int64_t m10, int64_t acc) {
  if (j >= narg) {
    return acc;
  } else {
    const auto hit = ((j < int64_t{8}) ? (!((m10 & xav_bit(j)) == int64_t{0})) : (!((m10 & int64_t{512}) == int64_t{0})));
    return xav_a64_sa_staged_loop(
      sp_sa,
      sp_unk,
      boff,
      skip,
      al_fx_add(j, int64_t{1}),
      narg,
      m10,
      [&]() -> AlVal {
        if (al_truthy(hit)) {
          return (acc | xav_a64_sa_stk_read(
            sp_sa,
            sp_unk,
            al_fx_add(boff, al_fx_mul(al_fx_add(skip, j), int64_t{8})),
            int64_t{8}
          ));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
/// falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
// local
[[nodiscard]] int64_t xav_a64_sa_staged_prov(AlVal tgt, std::vector<AlVal> imap, int64_t s, int64_t i, int64_t m10, auto sp_sa, int64_t sp_unk, auto sp_off) {
  if ((m10 & int64_t{767}) == int64_t{0}) {
    return int64_t{0};
  } else {
    const auto is_cc = al_equal(tgt, "rt_call_clo");
    const auto is_fc = al_equal(tgt, "rt_b_funcall");
    const auto creg = (al_truthy(is_cc) ? int64_t{1} : int64_t{0});
    const auto areg = (al_truthy(is_cc) ? int64_t{2} : int64_t{1});
    const auto skip = (al_truthy(is_cc) ? int64_t{0} : int64_t{1});
    const auto lim = al_if((al_fx_sub(i, int64_t{8}) > s), [&]() { return al_fx_sub(i, int64_t{8}); }, [&]() { return s; });
    const auto k = al_if((al_truthy(is_cc) || al_truthy(is_fc)), [&]() { return xav_a64_sa_find_movz(imap, al_fx_sub(i, int64_t{1}), lim, creg); }, [&]() { return int64_t{-1}; });
    if ((al_truthy(is_cc) || al_truthy(is_fc)) &&
      (k >= skip) &&
      (k <= int64_t{32}) &&
      (!al_is_null(sp_off)) &&
      al_has(sp_off, areg)) {
      return xav_a64_sa_staged_loop(
        sp_sa,
        sp_unk,
        al_narrow<int64_t>(al_get(sp_off, areg)),
        skip,
        int64_t{0},
        al_fx_sub(k, skip),
        m10,
        int64_t{0}
      );
    } else if ((m10 & int64_t{255}) == int64_t{0}) {
      return int64_t{0};
    } else {
      return xav_a64_sa_stk_all(sp_sa, sp_unk);
    }
  }
}

/// Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
/// parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
// local
[[nodiscard]] std::tuple<AlVal, int64_t, AlVal, int64_t> xav_a64_sa_step_store(std::vector<AlVal> ins, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t fp0, int64_t fp1, int64_t fph, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off) {
  const auto op = al_head(ins);
  const auto dbase = xav_a64_dyn_store_base(ins);
  if (dbase >= int64_t{0}) {
    const auto didx = xav_a64_dyn_index(ins);
    const auto st_b = [&]() -> AlVal {
      if ((dbase == int64_t{31}) ||
        (dbase == int64_t{29}) ||
        (dbase == int64_t{28}) ||
        (!(((spm | tcm) & xav_a64_reg_bit(dbase, nullptr)) == int64_t{0}))) {
        return int64_t{0};
      } else {
        return xav_a64_p_get(dbase, p0, p1, p2, p3, p4, p5);
      }
    }();
    const auto st_i = al_if(((didx >= int64_t{0}) && (didx < int64_t{30})), [&]() { return xav_a64_p_get(didx, p0, p1, p2, p3, p4, p5); }, [&]() { return int64_t{0}; });
    const auto st_m = (st_b | st_i);
    const auto dp = al_if(al_truthy(xav_a64_fp_store_op_p(op)), [&]() { return xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph); }, [&]() { return xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5); });
    const auto is_sp = ((dbase == int64_t{31}) ||
      (dbase == int64_t{29}) ||
      (!((spm & xav_a64_reg_bit(dbase, nullptr)) == int64_t{0})));
    const auto is_tc = ((dbase == int64_t{28}) || (!((tcm & xav_a64_reg_bit(dbase, nullptr)) == int64_t{0})));
    return std::make_tuple(sp_sa, al_if(al_truthy(is_sp), [&]() { return (sp_unk | dp); }, [&]() { return sp_unk; }), al_if(al_truthy(is_tc), [&]() { return xav_a64_sa_tc_or_unk(tc, dp); }, [&]() { return tc; }), (st_m & int64_t{3071}));
  } else {
    const auto [is_st, base, lo, _hi] = xav_a64_store_span(ins);
    if (!al_truthy(is_st)) {
      return std::make_tuple(sp_sa, sp_unk, tc, int64_t{0});
    } else {
      const auto is_fp = xav_a64_fp_store_op_p(op);
      const auto v1 = al_if(al_truthy(is_fp), [&]() { return xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph); }, [&]() { return xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5); });
      const auto is_pr = (al_eq(op, al_sym("stp-off")) ||
        al_eq(op, al_sym("stp-pre")) ||
        al_eq(op, al_sym("stp-d-off")) ||
        al_eq(op, al_sym("stp-q-off")));
      const auto v2 = [&]() -> AlVal {
        if (al_truthy(is_pr)) {
          if (al_truthy(is_fp)) {
            return xav_a64_fp_get(xav_i2(ins), fp0, fp1, fph);
          } else {
            return xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5);
          }
        } else {
          return int64_t{0};
        }
      }();
      const auto vall = (v1 | v2);
      const auto is_sp_exact = ((base == int64_t{31}) && (sp_rel <= int64_t{0}));
      const auto is_x29 = al_or(
        (base == int64_t{29}),
        [&]() -> AlVal {
          return al_or(
            is_sp_exact,
            [&]() -> AlVal {
              return ((!al_is_null(sp_off)) && al_has(sp_off, base));
            }
          );
        }
      );
      const auto xlo = [&]() -> AlVal {
        if (base == int64_t{29}) {
          return lo;
        } else if (al_truthy(is_sp_exact)) {
          return al_fx_add(sp_rel, lo);
        } else if (al_truthy(is_x29)) {
          return al_fx_add(al_get(sp_off, base), lo);
        } else {
          return lo;
        }
      }();
      if (al_truthy(is_x29) &&
        (al_eq(op, al_sym("str-x")) ||
          al_eq(op, al_sym("stur-x")) ||
          al_eq(op, al_sym("str-d")) ||
          al_eq(op, al_sym("stur-d")))) {
        return std::make_tuple(xav_a64_sa_stk_put(sp_sa, xlo, v1), sp_unk, tc, int64_t{0});
      } else if (al_truthy(is_x29) &&
        (al_eq(op, al_sym("stp-off")) ||
          al_eq(op, al_sym("stp-pre")) ||
          al_eq(op, al_sym("stp-d-off")))) {
        return std::make_tuple(xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_fx_add(xlo, int64_t{8}), v2), sp_unk, tc, int64_t{0});
      } else if (al_truthy(is_x29) && (al_eq(op, al_sym("str-q")) || al_eq(op, al_sym("stur-q")))) {
        return std::make_tuple(xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_fx_add(xlo, int64_t{8}), v1), sp_unk, tc, int64_t{0});
      } else if (al_truthy(is_x29) && al_eq(op, al_sym("stp-q-off"))) {
        const auto s1 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_fx_add(xlo, int64_t{8}), v1);
        const auto s2 = xav_a64_sa_stk_put(
          xav_a64_sa_stk_put(s1, al_fx_add(xlo, int64_t{16}), v2),
          al_fx_add(xlo, int64_t{24}),
          v2
        );
        return std::make_tuple(s2, sp_unk, tc, int64_t{0});
      } else if ((base == int64_t{31}) ||
        al_truthy(is_x29) ||
        ((base >= int64_t{0}) && (base < int64_t{31}) && (!((spm & xav_bit(base)) == int64_t{0})))) {
        return std::make_tuple(sp_sa, (sp_unk | vall), tc, int64_t{0});
      } else if ((base == int64_t{28}) &&
        (lo >= int64_t{512}) &&
        (lo < int64_t{8704}) &&
        (al_eq(op, al_sym("str-x")) ||
          al_eq(op, al_sym("stur-x")) ||
          al_eq(op, al_sym("str-d")) ||
          al_eq(op, al_sym("stur-d")))) {
        return std::make_tuple(sp_sa, sp_unk, xav_a64_sa_tc_put(tc, lo, v1), int64_t{0});
      } else if ((base == int64_t{28}) &&
        (lo >= int64_t{512}) &&
        (lo < int64_t{8696}) &&
        (al_eq(op, al_sym("stp-off")) || al_eq(op, al_sym("stp-d-off")))) {
        return std::make_tuple(sp_sa, sp_unk, xav_a64_sa_tc_put(xav_a64_sa_tc_put(tc, lo, v1), al_fx_add(lo, int64_t{8}), v2), int64_t{0});
      } else if ((base == int64_t{28}) ||
        ((base >= int64_t{0}) && (base < int64_t{31}) && (!((tcm & xav_bit(base)) == int64_t{0})))) {
        return std::make_tuple(sp_sa, sp_unk, xav_a64_sa_tc_or_unk(tc, vall), int64_t{0});
      } else {
        return std::make_tuple(sp_sa, sp_unk, tc, (xav_a64_p_get(base, p0, p1, p2, p3, p4, p5) & int64_t{3071}));
      }
    }
  }
}

/// Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
/// instruction `ins`, returning `(values next-st-vec stin tcrd)`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, int64_t, int64_t> xav_a64_sa_step_generic(std::vector<AlVal> ins, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t fp0, int64_t fp1, int64_t fph, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off, int64_t tc_probe, bool xstr_b) {
  const auto op = al_head(ins);
  const auto w30 = (xav_a64_gpr_write_mask(ins) & int64_t{1073741823});
  const auto dm = xav_a64_fp_dest_mask(ins);
  const auto vrm = xav_a64_gpr_val_read_mask(ins);
  const auto spm1 = [&]() -> AlVal {
    if (w30 == int64_t{0}) {
      return spm;
    } else {
      const auto s0 = ((spm & (w30 ^ int64_t{2147483647})) | int64_t{536870912});
      const auto s1 = al_if((!((vrm & (spm & int64_t{2147483647})) == int64_t{0})), [&]() { return (s0 | w30); }, [&]() { return s0; });
      const auto z0 = ((((w30 & int64_t{1}) == int64_t{0}) && (!((spm & int64_t{2147483648LL}) == int64_t{0}))) ? int64_t{1} : int64_t{0});
      const auto wr0 = (al_shr(spm, int64_t{32}) & int64_t{31});
      const auto wr = al_if(((wr0 >= int64_t{31}) || (!((w30 & (int64_t{1} | xav_bit(wr0))) == int64_t{0}))), [&]() { return int64_t{31}; }, [&]() { return wr0; });
      const auto z11 = [&]() -> AlVal {
        if (((w30 & int64_t{2048}) == int64_t{0}) &&
          (!((spm & int64_t{137438953472LL}) == int64_t{0}))) {
          return int64_t{1};
        } else {
          return int64_t{0};
        }
      }();
      const auto okw0 = (al_shr(spm, int64_t{38}) & int64_t{31});
      const auto okw = al_if(((okw0 >= int64_t{31}) || (!((w30 & xav_bit(okw0)) == int64_t{0}))), [&]() { return int64_t{31}; }, [&]() { return okw0; });
      return (xav_a64_spm_pack(s1, z0, wr, z11, okw) | (al_if(((w30 & int64_t{1}) == int64_t{0}), [&]() { return (spm & int64_t{8796093022208LL}); }, [&]() { return int64_t{0}; }) | al_if(((w30 & int64_t{2}) == int64_t{0}), [&]() { return (spm & int64_t{17592186044416LL}); }, [&]() { return int64_t{0}; })));
    }
  }();
  const auto tcm1 = [&]() -> AlVal {
    if (w30 == int64_t{0}) {
      return tcm;
    } else {
      const auto tlo0 = (((tcm & int64_t{1073741823}) & (w30 ^ int64_t{1073741823})) | int64_t{268435456});
      const auto tlo = al_if((!(((vrm & int64_t{1073741823}) & (tcm & int64_t{1073741823})) == int64_t{0})), [&]() { return (tlo0 | w30); }, [&]() { return tlo0; });
      const auto nhi = (al_shr(tcm, int64_t{30}) & ((w30 & int64_t{536870911}) ^ int64_t{536870911}));
      return (tlo | al_shl(nhi, int64_t{30}));
    }
  }();
  const auto sr1 = [&]() -> AlVal {
    if (al_eq(op, al_sym("stp-pre")) && al_equal(xav_i3(ins), int64_t{31})) {
      if (sp_rel <= int64_t{0}) {
        return al_fx_add(sp_rel, al_fx_mul(int64_t{8}, xav_i4(ins)));
      } else {
        return int64_t{1};
      }
    } else {
      return sp_rel;
    }
  }();
  const auto so1 = al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del_mask(sp_off, w30); });
  const auto w = xav_a64_load_width(op);
  const auto [gv, tr1] = [&]() -> std::tuple<AlVal, AlVal> {
    if (w30 == int64_t{0}) {
      return std::make_tuple(int64_t{0}, int64_t{0});
    } else if (al_truthy(xav_a64_fp_to_gpr_op_p(op))) {
      return std::make_tuple(xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, int64_t{0}), int64_t{0});
    } else if (w > int64_t{0}) {
      const auto di = xav_a64_dyn_index(ins);
      const auto b = al_if((al_eq(op, al_sym("ldp-off")) || al_eq(op, al_sym("ldp-post"))), [&]() { return xav_i3(ins); }, [&]() { return xav_i2(ins); });
      if (di >= int64_t{0}) {
        const auto tc_p = ((b == int64_t{28}) ||
          (!((tcm & xav_a64_reg_bit(b, nullptr)) == int64_t{0})) ||
          (!((tcm & xav_a64_reg_bit(di, nullptr)) == int64_t{0})));
        return std::make_tuple(([&]() -> AlVal {
          if ((b == int64_t{31}) ||
            (!((spm & xav_a64_reg_bit(b, nullptr)) == int64_t{0})) ||
            (!((spm & xav_a64_reg_bit(di, nullptr)) == int64_t{0}))) {
            return xav_a64_sa_stk_all(sp_sa, sp_unk);
          } else {
            return int64_t{0};
          }
        }() | (al_if(al_truthy(tc_p), [&]() { return (int64_t{512} | xav_a64_sa_tc_out(tc)); }, [&]() { return int64_t{0}; }) | (al_if(xstr_b, [&]() { return int64_t{0}; }, [&]() { return xav_a64_p_get(b, p0, p1, p2, p3, p4, p5); }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (al_truthy(tc_p) ? int64_t{4294967296LL} : int64_t{0}));
      } else {
        return xav_a64_sa_loadw(
          b,
          xav_a64_load_off(ins),
          w,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          tc_probe
        );
      }
    } else {
      return std::make_tuple(xav_a64_p_read_mask((vrm & int64_t{1073741823}), p0, p1, p2, p3, p4, p5, int64_t{0}), int64_t{0});
    }
  }();
  const auto [sp1, su1, tc1, st1] = [&]() -> std::tuple<AlVal, AlVal, AlVal, AlVal> {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("csel")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("sdiv")) || al_equal(xar_case_k, al_sym("udiv")) || al_equal(xar_case_k, al_sym("madd")) || al_equal(xar_case_k, al_sym("msub")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsr")) || al_equal(xar_case_k, al_sym("add-r-asr")) || al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("add-ext")) || al_equal(xar_case_k, al_sym("sub-ext")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("fcmp-d")) || al_equal(xar_case_k, al_sym("fadd-d")) || al_equal(xar_case_k, al_sym("fsub-d")) || al_equal(xar_case_k, al_sym("fmul-d")) || al_equal(xar_case_k, al_sym("fdiv-d")) || al_equal(xar_case_k, al_sym("fmov-dd")) || al_equal(xar_case_k, al_sym("fmov-di")) || al_equal(xar_case_k, al_sym("v-movi0")) || al_equal(xar_case_k, al_sym("fmov-dx")) || al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("scvtf-dx")) || al_equal(xar_case_k, al_sym("fcvtzs-xd")) || al_equal(xar_case_k, al_sym("v-dup-gpr"))) {
      return std::make_tuple(sp_sa, sp_unk, tc, int64_t{0});
    } else {
      return xav_a64_sa_step_store(
        ins,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off
      );
    }
  }();
  const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set_mask(w30, gv, p0, p1, p2, p3, p4, p5);
  if (dm == int64_t{0}) {
    return std::make_tuple(std::vector<AlVal>{
      q0,
      q1,
      q2,
      q3,
      q4,
      q5,
      fp0,
      fp1,
      fph,
      spm1,
      tcm1,
      tc1,
      sp1,
      su1,
      sr1,
      so1,
    }, st1, tr1);
  } else if (al_eq(op, al_sym("ldp-d-off")) &&
    (al_equal(xav_i3(ins), int64_t{29}) ||
      (al_equal(xav_i3(ins), int64_t{31}) && (sp_rel <= int64_t{0})) ||
      ((!al_is_null(sp_off)) && al_has(sp_off, xav_i3(ins))))) {
    const auto b = xav_i3(ins);
    const auto bo = [&]() -> AlVal {
      if (al_equal(b, int64_t{29})) {
        return int64_t{0};
      } else if (al_equal(b, int64_t{31})) {
        return sp_rel;
      } else {
        return al_get(sp_off, b);
      }
    }();
    const auto lo = al_fx_add(bo, al_fx_mul(int64_t{8}, xav_i4(ins)));
    const auto v1 = xav_a64_sa_stk_read(sp_sa, sp_unk, lo, int64_t{8});
    const auto v2 = xav_a64_sa_stk_read(sp_sa, sp_unk, al_fx_add(lo, int64_t{8}), int64_t{8});
    const auto [a0, a1, ah] = xav_a64_fp_set(xav_i1(ins), v1, fp0, fp1, fph);
    const auto [n0, n1, nh] = xav_a64_fp_set(xav_i2(ins), v2, a0, a1, ah);
    return std::make_tuple(std::vector<AlVal>{
      q0,
      q1,
      q2,
      q3,
      q4,
      q5,
      n0,
      n1,
      nh,
      spm1,
      tcm1,
      tc1,
      sp1,
      su1,
      sr1,
      so1,
    }, st1, tr1);
  } else {
    const auto [fv, tr2] = [&]() -> std::tuple<AlVal, AlVal> {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("fmov-dx")) || al_equal(xar_case_k, al_sym("fmov-sx")) || al_equal(xar_case_k, al_sym("scvtf-dx"))) {
        return std::make_tuple(xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5), int64_t{0});
      } else if (al_equal(xar_case_k, al_sym("v-dup-gpr"))) {
        return std::make_tuple(xav_a64_p_get(xav_i3(ins), p0, p1, p2, p3, p4, p5), int64_t{0});
      } else if (al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("ldp-q-off"))) {
        const auto b = al_nth(((al_eq(op, al_sym("ldp-d-off")) || al_eq(op, al_sym("ldp-q-off"))) ? int64_t{3} : int64_t{2}), ins);
        const auto di = xav_a64_dyn_index(ins);
        const auto ro_f64 = xav_a64_ro_sa_load_ok_p(ins, sp_off);
        if (al_truthy(ro_f64) && (di < int64_t{0})) {
          return std::make_tuple(int64_t{0}, int64_t{0});
        } else if (di >= int64_t{0}) {
          const auto tc_p = ((b == int64_t{28}) ||
            (!((tcm & xav_a64_reg_bit(b, nullptr)) == int64_t{0})) ||
            (!((tcm & xav_a64_reg_bit(di, nullptr)) == int64_t{0})));
          return std::make_tuple(([&]() -> AlVal {
            if ((b == int64_t{31}) ||
              (!((spm & xav_a64_reg_bit(b, nullptr)) == int64_t{0})) ||
              (!((spm & xav_a64_reg_bit(di, nullptr)) == int64_t{0}))) {
              return xav_a64_sa_stk_all(sp_sa, sp_unk);
            } else {
              return int64_t{0};
            }
          }() | (al_if(al_truthy(tc_p), [&]() { return (int64_t{512} | xav_a64_sa_tc_out(tc)); }, [&]() { return int64_t{0}; }) | (al_if(al_truthy(ro_f64), [&]() { return int64_t{0}; }, [&]() { return xav_a64_p_get(b, p0, p1, p2, p3, p4, p5); }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (al_truthy(tc_p) ? int64_t{4294967296LL} : int64_t{0}));
        } else {
          return xav_a64_sa_loadw(
            b,
            xav_a64_load_off(ins),
            w,
            p0,
            p1,
            p2,
            p3,
            p4,
            p5,
            spm,
            tcm,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            sp_off,
            tc_probe
          );
        }
      } else {
        return std::make_tuple(xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, int64_t{0}), int64_t{0});
      }
    }();
    const auto [n0, n1, nh] = xav_a64_fp_set_mask(dm, fv, fp0, fp1, fph);
    return std::make_tuple(std::vector<AlVal>{
      q0,
      q1,
      q2,
      q3,
      q4,
      q5,
      n0,
      n1,
      nh,
      spm1,
      tcm1,
      tc1,
      sp1,
      su1,
      sr1,
      so1,
    }, st1, (tr1 | tr2));
  }
}

/// Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
/// unwritten TC slot read bit into `tcrd`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_sa_loadw(int64_t b, int64_t off, int64_t w, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off, int64_t tc_probe) {
  if (b == int64_t{29}) {
    return std::make_tuple(xav_a64_sa_stk_read(sp_sa, sp_unk, off, w), int64_t{0});
  } else if ((b == int64_t{31}) && (sp_rel <= int64_t{0})) {
    return std::make_tuple(xav_a64_sa_stk_read(sp_sa, sp_unk, al_fx_add(sp_rel, off), w), int64_t{0});
  } else if ((!al_is_null(sp_off)) && al_has(sp_off, b)) {
    return std::make_tuple(xav_a64_sa_stk_read(sp_sa, sp_unk, al_fx_add(al_get(sp_off, b), off), w), int64_t{0});
  } else if ((b == int64_t{31}) ||
    ((b >= int64_t{0}) && (b < int64_t{31}) && (!((spm & xav_bit(b)) == int64_t{0})))) {
    return std::make_tuple(xav_a64_sa_stk_all(sp_sa, sp_unk), int64_t{0});
  } else if (b == int64_t{28}) {
    return xav_a64_sa_tc_read_info(tc, off, w, tc_probe);
  } else if ((b >= int64_t{0}) && (b < int64_t{31}) && (!((tcm & xav_bit(b)) == int64_t{0}))) {
    return std::make_tuple((int64_t{512} | xav_a64_sa_tc_out(tc)), int64_t{4294967296LL});
  } else {
    return std::make_tuple(xav_a64_p_get(b, p0, p1, p2, p3, p4, p5), int64_t{0});
  }
}

/// Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
// local
[[nodiscard]] std::tuple<int64_t, AlVal> xav_a64_sa_step_sp_alu(AlSym op, std::vector<AlVal> ins, int64_t d, int64_t sr, int64_t sp_rel, auto sp_off, int64_t fn_fl) {
  if ((d == int64_t{29}) && al_eq(op, al_sym("mov-rr")) && al_equal(sr, int64_t{31})) {
    return std::make_tuple(int64_t{0}, sp_off);
  } else if ((d == int64_t{31}) && al_eq(op, al_sym("mov-rr")) && al_equal(sr, int64_t{29})) {
    return std::make_tuple(int64_t{0}, sp_off);
  } else if ((d == int64_t{31}) &&
    (al_eq(op, al_sym("add-i")) ||
      al_eq(op, al_sym("sub-i")) ||
      al_eq(op, al_sym("add-i12")) ||
      al_eq(op, al_sym("sub-i12"))) &&
    al_equal(sr, int64_t{31}) &&
    (sp_rel <= int64_t{0})) {
    return std::make_tuple(al_fx_add(sp_rel, [&]() -> AlVal {
      if (al_eq(op, al_sym("add-i"))) {
        return xav_i3(ins);
      } else if (al_eq(op, al_sym("sub-i"))) {
        return al_fx_sub(int64_t{0}, xav_i3(ins));
      } else if (al_eq(op, al_sym("add-i12"))) {
        return al_fx_mul(int64_t{4096}, xav_i3(ins));
      } else {
        return al_fx_mul(int64_t{-4096}, xav_i3(ins));
      }
    }()), sp_off);
  } else if (d == int64_t{31}) {
    return std::make_tuple(int64_t{1}, sp_off);
  } else if ((al_eq(op, al_sym("mov-rr")) ||
      al_eq(op, al_sym("add-i")) ||
      al_eq(op, al_sym("sub-i")) ||
      al_eq(op, al_sym("add-i12")) ||
      al_eq(op, al_sym("sub-i12"))) &&
    (al_equal(sr, int64_t{29}) ||
      (al_equal(sr, int64_t{31}) && (sp_rel <= int64_t{0})) ||
      ((!al_is_null(sp_off)) && al_has(sp_off, sr)))) {
    const auto bo = [&]() -> AlVal {
      if (al_equal(sr, int64_t{29})) {
        return int64_t{0};
      } else if (al_equal(sr, int64_t{31})) {
        return sp_rel;
      } else {
        return al_get(sp_off, sr);
      }
    }();
    const auto dl = [&]() -> AlVal {
      if (al_eq(op, al_sym("mov-rr"))) {
        return int64_t{0};
      } else if (al_eq(op, al_sym("add-i"))) {
        return xav_i3(ins);
      } else if (al_eq(op, al_sym("sub-i"))) {
        return al_fx_sub(int64_t{0}, xav_i3(ins));
      } else if (al_eq(op, al_sym("add-i12"))) {
        return al_fx_mul(int64_t{4096}, xav_i3(ins));
      } else {
        return al_fx_mul(int64_t{-4096}, xav_i3(ins));
      }
    }();
    const auto s0 = al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del(sp_off, d); });
    return std::make_tuple(sp_rel, al_put(al_if(al_is_null(s0), [&]() { return AlMap{}; }, [&]() { return s0; }), d, al_fx_add(bo, dl)));
  } else if (al_eq(op, al_sym("sub-i")) &&
    (d == int64_t{0}) &&
    al_equal(xav_i3(ins), int64_t{5}) &&
    al_truthy(fixnump(sr)) &&
    (sr >= int64_t{0}) &&
    (sr < int64_t{19}) &&
    (!al_is_null(sp_off)) &&
    al_has(sp_off, al_fx_add(int64_t{100}, sr))) {
    const auto v = al_get(sp_off, al_fx_add(int64_t{100}, sr));
    const auto s0 = xav_a64_spoff_del(sp_off, int64_t{0});
    return std::make_tuple(sp_rel, al_put(al_if(al_is_null(s0), [&]() { return AlMap{}; }, [&]() { return s0; }), int64_t{201}, v));
  } else if ((al_eq(op, al_sym("add-i")) || al_eq(op, al_sym("add-i12"))) &&
    al_truthy(fixnump(d)) &&
    (d >= int64_t{0}) &&
    (d < int64_t{30}) &&
    al_truthy(fixnump(sr)) &&
    (!al_is_null(sp_off)) &&
    (!(xav_a64_xstr_step_add(
      op,
      ins,
      al_map_get_or(sp_off, al_fx_add(int64_t{300}, sr), int64_t{0})
    ) == int64_t{0}))) {
    const auto nm = xav_a64_xstr_step_add(
      op,
      ins,
      al_map_get_or(sp_off, al_fx_add(int64_t{300}, sr), int64_t{0})
    );
    const auto s0 = xav_a64_spoff_del(sp_off, d);
    return std::make_tuple(sp_rel, al_put(al_if(al_is_null(s0), [&]() { return AlMap{}; }, [&]() { return s0; }), al_fx_add(int64_t{300}, d), nm));
  } else if (al_eq(op, al_sym("mov-rr")) &&
    al_truthy(fixnump(d)) &&
    (d >= int64_t{0}) &&
    (d < int64_t{30}) &&
    al_truthy(fixnump(sr)) &&
    (!al_is_null(sp_off)) &&
    al_has(sp_off, al_fx_add(int64_t{300}, sr))) {
    const auto s0 = xav_a64_spoff_del(sp_off, d);
    return std::make_tuple(sp_rel, al_put(al_if(al_is_null(s0), [&]() { return AlMap{}; }, [&]() { return s0; }), al_fx_add(int64_t{300}, d), al_get(sp_off, al_fx_add(int64_t{300}, sr))));
  } else if ((!((fn_fl & int64_t{2}) == int64_t{0})) &&
    al_eq(op, al_sym("mov-rr")) &&
    (d >= int64_t{19}) &&
    (d <= int64_t{25}) &&
    al_truthy(fixnump(sr)) &&
    (sr >= int64_t{0}) &&
    (sr < int64_t{19})) {
    const auto s0 = xav_a64_spoff_del(sp_off, d);
    return std::make_tuple(sp_rel, al_put(al_if(al_is_null(s0), [&]() { return AlMap{}; }, [&]() { return s0; }), al_fx_add(int64_t{100}, sr), d));
  } else if (al_is_null(sp_off)) {
    return std::make_tuple(sp_rel, nullptr);
  } else {
    return std::make_tuple(sp_rel, xav_a64_spoff_del(sp_off, d));
  }
}

/// Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
/// proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
/// paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
// local
[[nodiscard]] int64_t xav_a64_spm_pack(int64_t spm31, int64_t z0, int64_t wr, int64_t z11, int64_t okw) {
  return ((spm31 & int64_t{2147483647}) | (((z0 == int64_t{0}) ? int64_t{0} : int64_t{2147483648LL}) | (al_shl((wr & int64_t{31}), int64_t{32}) | (((z11 == int64_t{0}) ? int64_t{0} : int64_t{137438953472LL}) | al_shl((okw & int64_t{31}), int64_t{38})))));
}

/// Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
/// with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
/// `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
// local
[[nodiscard]] int64_t xav_a64_spm_meta_step(AlSym op, std::vector<AlVal> ins, std::vector<AlVal> imap, int64_t s, int64_t i, int64_t spm, int64_t d) {
  const auto z0 = (((spm & int64_t{2147483648LL}) == int64_t{0}) ? int64_t{0} : int64_t{1});
  const auto wr = (al_shr(spm, int64_t{32}) & int64_t{31});
  const auto z11 = (((spm & int64_t{137438953472LL}) == int64_t{0}) ? int64_t{0} : int64_t{1});
  const auto okw = (al_shr(spm, int64_t{38}) & int64_t{31});
  const auto okw1 = al_if((d == okw), [&]() { return int64_t{31}; }, [&]() { return okw; });
  const auto nt5 = (spm & int64_t{8796093022208LL});
  const auto nt5_1 = (spm & int64_t{17592186044416LL});
  if (d == int64_t{0}) {
    const auto nt5b = [&]() -> AlVal {
      if (al_eq(op, al_sym("movz")) &&
        al_equal(xav_i3(ins), int64_t{0}) &&
        al_truthy(fixnump(xav_i2(ins))) &&
        (!((xav_i2(ins) & int64_t{7}) == int64_t{5})) &&
        (!((xav_i2(ins) & int64_t{7}) == int64_t{1}))) {
        return int64_t{8796093022208LL};
      } else {
        return int64_t{0};
      }
    }();
    return ((nt5b | nt5_1) | [&]() -> AlVal {
      if (al_eq(op, al_sym("movz")) &&
        al_equal(xav_i2(ins), int64_t{0}) &&
        al_equal(xav_i3(ins), int64_t{0})) {
        return xav_a64_spm_pack(spm, int64_t{1}, int64_t{31}, z11, okw1);
      } else if (al_eq(op, al_sym("movz")) &&
        al_equal(xav_i2(ins), int64_t{1}) &&
        al_equal(xav_i3(ins), int64_t{0})) {
        return xav_a64_spm_pack(spm, int64_t{0}, okw1, z11, okw1);
      } else if (al_eq(op, al_sym("mov-rr")) && al_equal(xav_i2(ins), int64_t{11}) && (z11 == int64_t{1})) {
        return xav_a64_spm_pack(spm, int64_t{1}, int64_t{31}, z11, okw1);
      } else if (al_eq(op, al_sym("mov-rr")) &&
        al_truthy(fixnump(xav_i2(ins))) &&
        (xav_i2(ins) >= int64_t{0}) &&
        (xav_i2(ins) < int64_t{30}) &&
        (xav_a64_sa_find_k48(
          imap,
          al_fx_sub(i, int64_t{1}),
          al_if((al_fx_sub(i, int64_t{20}) > int64_t{0}), [&]() { return al_fx_sub(i, int64_t{20}); }, [&]() { return int64_t{0}; }),
          xav_i2(ins)
        ) == int64_t{0})) {
        return xav_a64_spm_pack(spm, int64_t{1}, int64_t{31}, z11, okw1);
      } else if (al_eq(op, al_sym("cset")) &&
        al_equal(xav_i2(ins), "ne") &&
        (wr < int64_t{31}) &&
        (i > s) &&
        al_truthy([&]() -> AlVal {
          const auto pv = al_at(imap, al_fx_sub(i, int64_t{1}));
          return (al_eq(al_head(pv), al_sym("cmp-i")) &&
            al_equal(xav_i1(pv), int64_t{0}) &&
            al_equal(xav_i2(pv), int64_t{0}));
        }())) {
        return xav_a64_spm_pack(spm, int64_t{0}, wr, z11, okw1);
      } else if (al_eq(op, al_sym("and-r")) &&
        (wr < int64_t{31}) &&
        (al_equal(xav_i2(ins), int64_t{0}) || al_equal(xav_i3(ins), int64_t{0}))) {
        return xav_a64_spm_pack(spm, int64_t{0}, wr, z11, okw1);
      } else {
        return xav_a64_spm_pack(spm, int64_t{0}, int64_t{31}, z11, okw1);
      }
    }());
  } else if (d == int64_t{1}) {
    return (spm & int64_t{17592186044415LL});
  } else if (d == int64_t{11}) {
    return ((nt5 | nt5_1) | xav_a64_spm_pack(
      spm,
      z0,
      al_if((d == wr), [&]() { return int64_t{31}; }, [&]() { return wr; }),
      [&]() -> AlVal {
        if (al_eq(op, al_sym("movz")) &&
          al_equal(xav_i2(ins), int64_t{0}) &&
          al_equal(xav_i3(ins), int64_t{0})) {
          return int64_t{1};
        } else {
          return int64_t{0};
        }
      }(),
      okw1
    ));
  } else if ((d == wr) || (d == okw)) {
    return ((nt5 | nt5_1) | xav_a64_spm_pack(
      spm,
      z0,
      al_if((d == wr), [&]() { return int64_t{31}; }, [&]() { return wr; }),
      z11,
      okw1
    ));
  } else {
    return spm;
  }
}

/// Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
/// returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
/// spilled `x29` frame slot.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_sa_bl_wr_info(AlVal tgt, std::vector<AlVal> imap, int64_t s, int64_t i, auto sp_off) {
  if (al_equal(tgt, "rt_w1d_vec_writable") && (i > s)) {
    const auto pv = al_at(imap, al_fx_sub(i, int64_t{1}));
    if (al_eq(al_head(pv), al_sym("sub-i")) &&
      al_equal(xav_i1(pv), int64_t{0}) &&
      al_equal(xav_i3(pv), int64_t{5}) &&
      al_truthy(fixnump(xav_i2(pv)))) {
      const auto r = xav_i2(pv);
      if ((r >= int64_t{19}) && (r <= int64_t{25})) {
        return std::make_tuple(r, int64_t{0});
      } else if ((!al_is_null(sp_off)) && al_has(sp_off, int64_t{201})) {
        const auto v = al_get(sp_off, int64_t{201});
        if (v < int64_t{0}) {
          return std::make_tuple(int64_t{31}, v);
        } else {
          return std::make_tuple(v, int64_t{0});
        }
      } else if ((r >= int64_t{0}) &&
        (r < int64_t{19}) &&
        (!al_is_null(sp_off)) &&
        al_has(sp_off, al_fx_add(int64_t{100}, r))) {
        const auto v = al_get(sp_off, al_fx_add(int64_t{100}, r));
        if (v < int64_t{0}) {
          return std::make_tuple(int64_t{31}, v);
        } else {
          return std::make_tuple(v, int64_t{0});
        }
      } else {
        return std::make_tuple(int64_t{31}, int64_t{0});
      }
    } else {
      return std::make_tuple(int64_t{31}, int64_t{0});
    }
  } else {
    return std::make_tuple(int64_t{31}, int64_t{0});
  }
}

/// Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
/// else `31` (none).
[[nodiscard]] int64_t xav_a64_sa_bl_wr_reg(AlVal tgt, std::vector<AlVal> imap, int64_t s, int64_t i) {
  const auto [wr, _sl] = xav_a64_sa_bl_wr_info(tgt, imap, s, i, nullptr);
  return wr;
}

/// Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_sa_step_call(std::vector<AlVal> fctx, AlSym op, std::vector<AlVal> ins, int64_t s, int64_t i, int64_t p0, int64_t p1, int64_t fp0, int64_t fp1, int64_t fph, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, auto sp_off, std::vector<AlVal> acc) {
  const auto imap = al_at_c<0>(fctx);
  const auto is_bl = al_eq(op, al_sym("bl"));
  const auto tgt = al_if(al_truthy(is_bl), [&]() { return xav_i1(ins); }, [&]() { return nullptr; });
  const auto [_u, sv, rt_pm] = [&]() -> std::tuple<AlVal, AlVal, AlVal> {
    if (al_truthy(is_bl)) {
      return xav_a64_sa_resolve_tgt(
        tgt,
        al_at_c<2>(fctx),
        al_at_c<3>(fctx),
        al_at_c<5>(fctx),
        al_at_c<7>(fctx),
        imap,
        i
      );
    } else {
      const auto ar = xav_a64_sa_ind_call_arity(
        imap,
        al_fx_sub(i, int64_t{1}),
        al_if((al_fx_sub(i, int64_t{16}) > s), [&]() { return al_fx_sub(i, int64_t{16}); }, [&]() { return s; })
      );
      const auto cs = xav_a64_sa_cstin_for(al_at_c<5>(fctx), al_at_c<7>(fctx), ar);
      return std::make_tuple(nullptr, std::vector<AlVal>{
        al_at_c<3>(fctx),
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        cs,
        int64_t{-281474976710657LL},
        (((cs & int64_t{512}) == int64_t{0}) ? int64_t{0} : int64_t{8589934591LL}),
      }, int64_t{0});
    }
  }();
  const auto st_p = al_and(
    is_bl,
    [&]() -> AlVal {
      return (al_equal(tgt, "rt_call_clo") ||
        al_equal(tgt, "rt_b_funcall") ||
        al_equal(tgt, "rt_b_apply"));
    }
  );
  const auto [np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    [&]() -> AlVal {
      if (al_truthy(st_p)) {
        return xav_a64_sa_staged_prov(
          tgt,
          imap,
          s,
          i,
          al_if(al_is_null(sv), [&]() { return int64_t{0}; }, [&]() { return (al_at_c<5>(sv) & int64_t{1023}); }),
          sp_sa,
          sp_unk,
          sp_off
        );
      } else {
        return int64_t{0};
      }
    }(),
    al_at_c<6>(fctx)
  );
  const auto np0 = [&]() -> AlVal {
    if (al_truthy(is_bl) &&
      (al_equal(tgt, "rt_b_at") || al_equal(tgt, "rt_b_vec_ref")) &&
      ((p0 & int64_t{1023}) == int64_t{0}) &&
      ((!((spm & int64_t{8796093022208LL}) == int64_t{0})) ||
        al_truthy(xav_a64_tcm_nt5_p(tcm, int64_t{0})))) {
      return int64_t{0};
    } else {
      return np0a;
    }
  }();
  const auto [wr, wsl] = [&]() -> std::tuple<AlVal, AlVal> {
    if (al_truthy(is_bl)) {
      return xav_a64_sa_bl_wr_info(tgt, imap, s, i, sp_off);
    } else {
      return std::make_tuple(int64_t{31}, int64_t{0});
    }
  }();
  const auto acc0 = al_if((nstin == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | nstin)); });
  const auto acc1 = al_if((ptcr == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | ptcr)); });
  const auto nt5 = [&]() -> AlVal {
    if (al_is_vec(sv) &&
      ((al_at_c<0>(sv) & int64_t{2199023255552LL}) == int64_t{0}) &&
      al_truthy(xav_a64_sa_in_nt5_p((al_at_c<1>(sv) & int64_t{1023}), p0, p1, fp0, fp1, fph, tc, tcm))) {
      return int64_t{8796093022208LL};
    } else {
      return int64_t{0};
    }
  }();
  const auto nt5_1 = [&]() -> AlVal {
    if (al_is_vec(sv) &&
      ((al_at_c<0>(sv) & int64_t{4398046511104LL}) == int64_t{0}) &&
      al_truthy(xav_a64_sa_in_nt5_p(
        (al_shr(al_at_c<1>(sv), int64_t{10}) & int64_t{1023}),
        p0,
        p1,
        fp0,
        fp1,
        fph,
        tc,
        tcm
      ))) {
      return int64_t{17592186044416LL};
    } else {
      return int64_t{0};
    }
  }();
  const auto spm1 = (xav_a64_spm_pack(
    ((spm & int64_t{1073217536}) | int64_t{536870912}),
    int64_t{0},
    wr,
    int64_t{0},
    (al_shr(spm, int64_t{38}) & int64_t{31})
  ) | (nt5 | nt5_1));
  const auto nhi = ((al_shr(tcm, int64_t{30}) & int64_t{536346624}) | ((((!(nt5 == int64_t{0})) || ((np0 & int64_t{2047}) == int64_t{0})) ? int64_t{1} : int64_t{0}) | (((!(nt5_1 == int64_t{0})) || ((al_shr(np0, int64_t{12}) & int64_t{2047}) == int64_t{0})) ? int64_t{2} : int64_t{0})));
  const auto tcm1 = ((((tcm & int64_t{1073741823}) & int64_t{1073217536}) | int64_t{268435456}) | al_shl(nhi, int64_t{30}));
  const auto so0 = al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del_mask(sp_off, int64_t{524287}); });
  const auto so1 = al_if((wsl < int64_t{0}), [&]() { return al_put(al_if(al_is_null(so0), [&]() { return AlMap{}; }, [&]() { return so0; }), int64_t{200}, wsl); }, [&]() { return so0; });
  return std::make_tuple(std::vector<AlVal>{np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1}, acc1);
}

/// Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
/// direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>, bool> xav_a64_sa_step_branch(std::vector<AlVal> fctx, AlSym op, std::vector<AlVal> ins, int64_t s, int64_t i, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t fp0, int64_t fp1, int64_t fph, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off, int64_t x0k, std::vector<AlVal> acc) {
  const auto imap = al_at_c<0>(fctx);
  const auto st_out = std::vector<AlVal>{
    p0,
    p1,
    p2,
    p3,
    p4,
    p5,
    fp0,
    fp1,
    fph,
    spm,
    tcm,
    tc,
    sp_sa,
    sp_unk,
    sp_rel,
    sp_off,
    x0k,
  };
  if (al_eq(op, al_sym("br"))) {
    if (xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)) ||
      (xav_a64_catch_unwind_len(imap, s, al_fx_add(i, int64_t{1})) > int64_t{0})) {
      return std::make_tuple(st_out, acc, true);
    } else {
      const auto ar = xav_a64_sa_ind_call_arity(
        imap,
        al_fx_sub(i, int64_t{1}),
        al_if((al_fx_sub(i, int64_t{16}) > s), [&]() { return al_fx_sub(i, int64_t{16}); }, [&]() { return s; })
      );
      const auto cs = xav_a64_sa_cstin_for(al_at_c<5>(fctx), al_at_c<7>(fctx), ar);
      const auto [np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xav_a64_sa_call_effect(
        std::vector<AlVal>{
          al_at_c<3>(fctx),
          int64_t{0},
          int64_t{0},
          int64_t{0},
          int64_t{0},
          cs,
          int64_t{-281474976710657LL},
          (((cs & int64_t{512}) == int64_t{0}) ? int64_t{0} : int64_t{8589934591LL}),
        },
        int64_t{0},
        p0,
        p1,
        fp0,
        fp1,
        fph,
        tc,
        nullptr,
        int64_t{0},
        al_at_c<6>(fctx)
      );
      const auto acc0 = al_if((nstin == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | nstin)); });
      const auto acc0b = al_if((ptcr == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | ptcr)); });
      const auto nt5 = (((al_at_c<3>(fctx) & int64_t{2199023255552LL}) == int64_t{0}) &&
        ((np0 & int64_t{1023}) == int64_t{0}));
      const auto nt5_1 = (((al_at_c<3>(fctx) & int64_t{4398046511104LL}) == int64_t{0}) &&
        ((al_shr(np0, int64_t{12}) & int64_t{1023}) == int64_t{0}));
      const auto acc1 = xav_a64_sa_acc_ret(
        np0,
        np1,
        nfp0,
        nfp1,
        nfph,
        ntc,
        int64_t{-281474976710657LL},
        nt5,
        nt5_1,
        al_at_c<4>(fctx),
        acc0b
      );
      return std::make_tuple(st_out, acc1, true);
    }
  } else {
    const auto tgt = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b"))) {
        return xav_i1(ins);
      } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
        return xav_i3(ins);
      } else {
        return xav_i2(ins);
      }
    }();
    if (al_is_str(tgt) &&
      (!(al_has(al_at_c<1>(fctx), xav_lbl_key(tgt)))) &&
      (!al_truthy(xav_a64_trap_lbl_p(tgt)))) {
      const auto [_u, sv, rt_pm] = xav_a64_sa_resolve_tgt(
        tgt,
        al_at_c<2>(fctx),
        al_at_c<3>(fctx),
        al_at_c<5>(fctx),
        al_at_c<7>(fctx),
        imap,
        i
      );
      const auto st_p = (al_equal(tgt, "rt_call_clo") ||
        al_equal(tgt, "rt_b_funcall") ||
        al_equal(tgt, "rt_b_apply"));
      const auto [np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr] = xav_a64_sa_call_effect(
        sv,
        rt_pm,
        p0,
        p1,
        fp0,
        fp1,
        fph,
        tc,
        st_p,
        [&]() -> AlVal {
          if (al_truthy(st_p)) {
            return xav_a64_sa_staged_prov(
              tgt,
              imap,
              s,
              i,
              al_if(al_is_null(sv), [&]() { return int64_t{0}; }, [&]() { return (al_at_c<5>(sv) & int64_t{1023}); }),
              sp_sa,
              sp_unk,
              sp_off
            );
          } else {
            return int64_t{0};
          }
        }(),
        al_at_c<6>(fctx)
      );
      const auto acc0 = al_if((nstin == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | nstin)); });
      const auto acc0b = al_if((ptcr == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | ptcr)); });
      const auto tk = al_if((al_is_vec(sv) && (al_len(sv) >= int64_t{7})), [&]() { return al_at_c<6>(sv); }, [&]() { return int64_t{-281474976710657LL}; });
      const auto nt5 = al_and(
        al_is_vec(sv),
        [&]() -> AlVal {
          return al_and(
            ((al_at_c<0>(sv) & int64_t{2199023255552LL}) == int64_t{0}),
            [&]() -> AlVal {
              return xav_a64_sa_in_nt5_p((al_at_c<1>(sv) & int64_t{1023}), p0, p1, fp0, fp1, fph, tc, tcm);
            }
          );
        }
      );
      const auto nt5_1 = al_and(
        al_is_vec(sv),
        [&]() -> AlVal {
          return al_and(
            ((al_at_c<0>(sv) & int64_t{4398046511104LL}) == int64_t{0}),
            [&]() -> AlVal {
              return xav_a64_sa_in_nt5_p(
                (al_shr(al_at_c<1>(sv), int64_t{10}) & int64_t{1023}),
                p0,
                p1,
                fp0,
                fp1,
                fph,
                tc,
                tcm
              );
            }
          );
        }
      );
      const auto acc1 = xav_a64_sa_acc_ret(
        np0,
        np1,
        nfp0,
        nfp1,
        nfph,
        ntc,
        tk,
        nt5,
        nt5_1,
        al_at_c<4>(fctx),
        acc0b
      );
      return std::make_tuple(st_out, acc1, al_eq(op, al_sym("b")));
    } else {
      return std::make_tuple(st_out, acc, (al_eq(op, al_sym("b")) && al_is_str(tgt) && al_truthy(xav_a64_trap_lbl_p(tgt))));
    }
  }
}

/// Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
// local
[[nodiscard]] std::tuple<int64_t, AlVal, int64_t> xav_a64_sa_step_adr(AlSym op, std::vector<AlVal> ins, std::vector<AlVal> imap, int64_t s, int64_t i, int64_t spm, auto sp_off, int64_t tcm, XaiStrIntMap xlens, int64_t fn_fl) {
  const auto d = xav_i1(ins);
  const auto spm0 = [&]() -> AlVal {
    if ((!((fn_fl & int64_t{2}) == int64_t{0})) ||
      al_equal(d, int64_t{0}) ||
      al_equal(d, int64_t{1}) ||
      al_equal(d, int64_t{11})) {
      return xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d);
    } else {
      return spm;
    }
  }();
  const auto nt_ok = (al_eq(op, al_sym("adr-lbl")) ||
    ((!((xav_i3(ins) & int64_t{7}) == int64_t{5})) &&
      (!((xav_i3(ins) & int64_t{7}) == int64_t{1}))));
  const auto spm1 = [&]() -> AlVal {
    if (al_equal(d, int64_t{0})) {
      if (al_truthy(nt_ok)) {
        return (spm0 | int64_t{8796093022208LL});
      } else {
        return (spm0 & int64_t{26388279066623LL});
      }
    } else if (al_equal(d, int64_t{1})) {
      if (al_truthy(nt_ok)) {
        return (spm0 | int64_t{17592186044416LL});
      } else {
        return (spm0 & int64_t{17592186044415LL});
      }
    } else {
      return spm0;
    }
  }();
  const auto so0 = al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del(sp_off, d); });
  const auto so1 = [&]() -> AlVal {
    if (al_eq(op, al_sym("adr-lbl-add")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{30}) &&
      al_equal(xav_i3(ins), int64_t{2}) &&
      al_is_str(xav_i2(ins)) &&
      al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xstr_"))) {
      const auto bl = al_map_get_or(xlens, xav_i2(ins), int64_t{-1});
      if ((bl > int64_t{0}) && (bl <= int64_t{16777215})) {
        return al_put(al_if(al_is_null(so0), [&]() { return AlMap{}; }, [&]() { return so0; }), al_fx_add(int64_t{300}, d), al_fx_sub(int64_t{-281474976720000LL}, bl));
      } else {
        return so0;
      }
    } else if (al_eq(op, al_sym("adr-lbl")) &&
      al_truthy(fixnump(d)) &&
      (d >= int64_t{0}) &&
      (d < int64_t{30}) &&
      al_is_str(xav_i2(ins)) &&
      al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xba_dfk_"))) {
      return al_put(al_if(al_is_null(so0), [&]() { return AlMap{}; }, [&]() { return so0; }), al_fx_add(int64_t{300}, d), int64_t{-281474976710667LL});
    } else {
      return so0;
    }
  }();
  const auto tcm1 = al_if(al_truthy(fixnump(d)), [&]() { return xav_a64_tcm_set_nt5(tcm, d, nt_ok); }, [&]() { return tcm; });
  return std::make_tuple(spm1, so1, tcm1);
}

/// Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, AlVal, int64_t> xav_a64_sa_step_alu2(auto op, std::vector<AlVal> ins, std::vector<AlVal> imap, int64_t s, int64_t i, int64_t d, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t spm, int64_t tcm, auto sp_off, int64_t x0k, bool has_wr) {
  const auto s1 = xav_i2(ins);
  const auto s2 = xav_i3(ins);
  const auto db = xav_bit(d);
  const auto k = (db ^ int64_t{2147483647});
  const auto bm = (al_if((al_truthy(fixnump(s1)) && (s1 >= int64_t{0}) && (s1 < int64_t{31})), [&]() { return xav_bit(s1); }, [&]() { return int64_t{0}; }) | al_if((al_truthy(fixnump(s2)) && (s2 >= int64_t{0}) && (s2 < int64_t{31})), [&]() { return xav_bit(s2); }, [&]() { return int64_t{0}; }));
  const auto v = (xav_a64_p_get(s1, p0, p1, p2, p3, p4, p5) | xav_a64_p_get(s2, p0, p1, p2, p3, p4, p5));
  const auto ns0 = ((spm & (k | int64_t{35182224605184LL})) | int64_t{536870912});
  const auto ns1 = al_if(((!((spm & bm) == int64_t{0})) || al_equal(s1, int64_t{31}) || al_equal(s2, int64_t{31})), [&]() { return (ns0 | db); }, [&]() { return ns0; });
  const auto ns = al_if((has_wr || (d == int64_t{0}) || (d == int64_t{1}) || (d == int64_t{11})), [&]() { return xav_a64_spm_meta_step(al_narrow<AlSym>(op), ins, imap, s, i, ns1, d); }, [&]() { return ns1; });
  const auto nt0 = (((tcm & int64_t{1073741823}) & k) | (int64_t{268435456} | (tcm & int64_t{576460751229681664LL})));
  const auto tcm1 = xav_a64_sa_csel_tcm(
    op,
    d,
    s1,
    s2,
    p0,
    p1,
    p2,
    p3,
    p4,
    p5,
    al_if((!(((tcm & int64_t{1073741823}) & bm) == int64_t{0})), [&]() { return (nt0 | db); }, [&]() { return nt0; })
  );
  return std::make_tuple(v, ns, tcm1, al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del(sp_off, d); }), ((d == int64_t{0}) ? int64_t{-281474976710657LL} : x0k));
}

/// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
// local
[[nodiscard]] int64_t xav_a64_sa_alu1_x0k(AlSym op, int64_t d, auto sr, std::vector<AlVal> imap, int64_t i, auto sp_off, int64_t x0k) {
  if (!(d == int64_t{0})) {
    return x0k;
  } else if (al_eq(op, al_sym("mov-rr")) &&
    al_equal(sr, int64_t{1}) &&
    (!al_is_null(sp_off)) &&
    al_has(sp_off, int64_t{390})) {
    return al_narrow<int64_t>(al_get(sp_off, int64_t{390}));
  } else if (al_eq(op, al_sym("mov-rr")) &&
    al_truthy(fixnump(sr)) &&
    (sr >= int64_t{0}) &&
    (sr < int64_t{30})) {
    return xav_a64_sa_find_k48(
      imap,
      al_fx_sub(i, int64_t{1}),
      al_if((al_fx_sub(i, int64_t{12}) > int64_t{0}), [&]() { return al_fx_sub(i, int64_t{12}); }, [&]() { return int64_t{0}; }),
      sr
    );
  } else {
    return int64_t{-281474976710657LL};
  }
}

/// Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
// local
[[nodiscard]] int64_t xav_a64_sa_ret_errk(int64_t x0k, auto sp_off) {
  if (xav_a64_k48_p(x0k)) {
    return x0k;
  } else if ((!al_is_null(sp_off)) &&
    al_has(sp_off, int64_t{391}) &&
    al_has(sp_off, int64_t{392}) &&
    (al_map_get_or(sp_off, int64_t{393}, int64_t{1}) == int64_t{0}) &&
    (!((al_get(sp_off, int64_t{392}) & int64_t{2}) == int64_t{0}))) {
    return al_narrow<int64_t>(al_get(sp_off, int64_t{391}));
  } else {
    return x0k;
  }
}

/// Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
/// accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>, bool> xav_a64_sa_blk_step(std::vector<AlVal> fctx, int64_t s, int64_t i, int64_t e, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5, int64_t fp0, int64_t fp1, int64_t fph, int64_t spm, int64_t tcm, auto tc, auto sp_sa, int64_t sp_unk, int64_t sp_rel, auto sp_off, int64_t x0k, std::vector<AlVal> acc) {
  if (i >= e) {
    return std::make_tuple(std::vector<AlVal>{
      p0,
      p1,
      p2,
      p3,
      p4,
      p5,
      fp0,
      fp1,
      fph,
      spm,
      tcm,
      tc,
      sp_sa,
      sp_unk,
      sp_rel,
      sp_off,
      x0k,
    }, acc, false);
  } else {
    const auto imap = al_at_c<0>(fctx);
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto fn_fl = al_at_c<9>(fctx);
    const auto is_ro = (!((fn_fl & int64_t{1}) == int64_t{0}));
    const auto has_wr = (!((fn_fl & int64_t{2}) == int64_t{0}));
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("cmp-sp")) || al_equal(xar_case_k, al_sym("ccmp-i")) || al_equal(xar_case_k, al_sym("nop")) || al_equal(xar_case_k, al_sym("align32")) || al_equal(xar_case_k, al_sym("fcmp-d")) || al_equal(xar_case_k, al_sym("fcmp-s")) || al_equal(xar_case_k, al_sym("cmn-i")) || al_equal(xar_case_k, al_sym("cmn-r")) || al_equal(xar_case_k, al_sym("tst-r")) || al_equal(xar_case_k, al_sym("cmp-r-lsl"))) {
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        x0k,
        acc
      );
    } else if (al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r"))) {
      const auto d = xav_i1(ins);
      const auto sr = xav_i2(ins);
      const auto [sr1, so1a] = xav_a64_sa_step_sp_alu(op, ins, d, sr, sp_rel, sp_off, fn_fl);
      const auto so1b = al_if((al_eq(op, al_sym("mov-rr")) && al_equal(d, int64_t{1})), [&]() { return xav_a64_sa_alu1_spoff(op, imap, i, d, sr, so1a); }, [&]() { return so1a; });
      const auto so1 = al_if(al_truthy(is_ro), [&]() { return xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1b); }, [&]() { return so1b; });
      if (al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{30})) {
        const auto db = xav_bit(d);
        const auto k = (db ^ int64_t{2147483647});
        const auto sb = al_if((al_truthy(fixnump(sr)) && (sr >= int64_t{0}) && (sr < int64_t{31})), [&]() { return xav_bit(sr); }, [&]() { return int64_t{0}; });
        const auto v = [&]() -> AlVal {
          if (al_eq(op, al_sym("and-bm")) &&
            (xav_i4(ins) <= int64_t{7}) &&
            (al_fx_add(xav_i4(ins), (al_fx_sub(int64_t{64}, xav_i3(ins)) & int64_t{63})) < int64_t{12})) {
            return int64_t{0};
          } else {
            return xav_a64_p_get(sr, p0, p1, p2, p3, p4, p5);
          }
        }();
        const auto is_bm = (al_eq(op, al_sym("and-bm")) || al_eq(op, al_sym("ubfm")) || al_eq(op, al_sym("sbfm")));
        const auto ns0 = ((spm & (k | int64_t{35182224605184LL})) | int64_t{536870912});
        const auto ns1 = al_if(((!((spm & sb) == int64_t{0})) || (al_equal(sr, int64_t{31}) && (!al_truthy(is_bm)))), [&]() { return (ns0 | db); }, [&]() { return ns0; });
        const auto ns = al_if((al_truthy(has_wr) || (d == int64_t{0}) || (d == int64_t{1}) || (d == int64_t{11})), [&]() { return xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d); }, [&]() { return ns1; });
        const auto nt = [&]() -> AlVal {
          if ((v == int64_t{0}) &&
            (((tcm & int64_t{1073741823}) & (db | sb)) == int64_t{0}) &&
            ((d >= int64_t{29}) || (!((al_shr(tcm, int64_t{30}) & db) == int64_t{0})))) {
            return tcm;
          } else {
            return xav_a64_sa_alu1_tcm(op, ins, d, sr, v, is_bm, tcm);
          }
        }();
        const auto xk1 = xav_a64_sa_alu1_x0k(op, d, sr, imap, i, sp_off, x0k);
        if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            p0,
            p1,
            p2,
            p3,
            p4,
            p5,
            fp0,
            fp1,
            fph,
            ns,
            nt,
            tc,
            sp_sa,
            sp_unk,
            sr1,
            so1,
            xk1,
            acc
          );
        } else {
          const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            fp0,
            fp1,
            fph,
            ns,
            nt,
            tc,
            sp_sa,
            sp_unk,
            sr1,
            so1,
            xk1,
            acc
          );
        }
      } else {
        return xav_a64_sa_blk_step(
          fctx,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sr1,
          so1,
          x0k,
          acc
        );
      }
    } else if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x"))) {
      const auto d = xav_i1(ins);
      if (al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{30})) {
        const auto k = (xav_bit(d) ^ int64_t{2147483647});
        const auto w = al_if((al_eq(op, al_sym("ldur-x")) || al_eq(op, al_sym("ldr-x"))), [&]() { return int64_t{8}; }, [&]() { return xav_a64_load_width(op); });
        const auto off = al_if((al_eq(op, al_sym("ldur-x")) || al_eq(op, al_sym("ldr-x"))), [&]() { return xav_i3(ins); }, [&]() { return xav_a64_load_off(ins); });
        const auto ns0 = ((spm & (k | int64_t{35182224605184LL})) | int64_t{536870912});
        const auto spm1a = al_if((al_truthy(has_wr) || (d == int64_t{0}) || (d == int64_t{1}) || (d == int64_t{11})), [&]() { return xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d); }, [&]() { return ns0; });
        const auto tcm1a = (((tcm & int64_t{1073741823}) & k) | (int64_t{268435456} | (tcm & int64_t{576460751229681664LL})));
        const auto xk1 = ((d == int64_t{0}) ? int64_t{-281474976710657LL} : x0k);
        const auto [so1a, spm1, tcm1] = xav_a64_sa_ld_spoff(op, ins, d, off, sp_off, spm1a, tcm1a, has_wr);
        const auto so1 = al_if(al_truthy(is_ro), [&]() { return xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a); }, [&]() { return so1a; });
        const auto [v, tr] = xav_a64_sa_loadw(
          xav_i2(ins),
          off,
          w,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          al_at_c<6>(fctx)
        );
        const auto acc1 = al_if((tr == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{7}, (al_at_c<7>(acc) | tr)); });
        if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            p0,
            p1,
            p2,
            p3,
            p4,
            p5,
            fp0,
            fp1,
            fph,
            spm1,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc1
          );
        } else {
          const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            fp0,
            fp1,
            fph,
            spm1,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc1
          );
        }
      } else {
        return xav_a64_sa_blk_step(
          fctx,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          x0k,
          acc
        );
      }
    } else if (al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("stur-q")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("str-rh"))) {
      const auto [sp1, su1, tc1, st1] = xav_a64_sa_step_store(
        ins,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off
      );
      const auto st_m = ((st1 & int64_t{1023}) | (((st1 & int64_t{2048}) == int64_t{0}) ? int64_t{0} : int64_t{512}));
      const auto acc0 = al_if((st_m == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | st_m)); });
      const auto acc1 = al_if(((st1 & int64_t{2048}) == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | int64_t{4294967296LL})); });
      const auto so1 = xav_a64_sa_spoff_store(op, ins, sp_rel, sp_off, spm, tcm, p0, p1, p2, p3, p4, p5);
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc1,
        sp1,
        su1,
        sp_rel,
        so1,
        x0k,
        acc1
      );
    } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("br"))) {
      return xav_a64_sa_step_branch(
        fctx,
        op,
        ins,
        s,
        i,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        x0k,
        acc
      );
    } else if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("cset"))) {
      const auto d = xav_i1(ins);
      if (al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{30})) {
        const auto k = (xav_bit(d) ^ int64_t{2147483647});
        const auto so0 = al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del(sp_off, d); });
        const auto so1a = [&]() -> AlVal {
          if ((d == int64_t{1}) &&
            al_eq(op, al_sym("movz")) &&
            (xav_i3(ins) <= int64_t{2}) &&
            (xav_i2(ins) >= int64_t{256})) {
            return al_put(al_if(al_is_null(so0), [&]() { return AlMap{}; }, [&]() { return so0; }), int64_t{390}, al_shl(xav_i2(ins), al_fx_mul(xav_i3(ins), int64_t{16})));
          } else {
            return so0;
          }
        }();
        const auto so1 = al_if(al_truthy(is_ro), [&]() { return xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a); }, [&]() { return so1a; });
        const auto ns0 = ((spm & (k | int64_t{35182224605184LL})) | int64_t{536870912});
        const auto spm1 = al_if((al_truthy(has_wr) || (d == int64_t{0}) || (d == int64_t{1}) || (d == int64_t{11})), [&]() { return xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d); }, [&]() { return ns0; });
        const auto tcm1 = [&]() -> AlVal {
          if ((((tcm & int64_t{1073741823}) & xav_bit(d)) == int64_t{0}) &&
            ((d >= int64_t{29}) || (!((al_shr(tcm, int64_t{30}) & xav_bit(d)) == int64_t{0})))) {
            return tcm;
          } else {
            return xav_a64_tcm_set_nt5(
              (((tcm & int64_t{1073741823}) & k) | (int64_t{268435456} | (tcm & int64_t{576460751229681664LL}))),
              d,
              true
            );
          }
        }();
        const auto xk1 = al_if((d == int64_t{0}), [&]() { return xav_a64_sa_step_x0k(op, ins, x0k); }, [&]() { return x0k; });
        if (xav_a64_p_get(d, p0, p1, p2, p3, p4, p5) == int64_t{0}) {
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            p0,
            p1,
            p2,
            p3,
            p4,
            p5,
            fp0,
            fp1,
            fph,
            spm1,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc
          );
        } else {
          const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(d, int64_t{0}, p0, p1, p2, p3, p4, p5);
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            fp0,
            fp1,
            fph,
            spm1,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc
          );
        }
      } else {
        return xav_a64_sa_blk_step(
          fctx,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          x0k,
          acc
        );
      }
    } else if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr"))) {
      if (al_eq(op, al_sym("bl")) &&
        al_is_str(xav_i1(ins)) &&
        al_truthy(xav_a64_trap_lbl_p(xav_i1(ins)))) {
        return std::make_tuple(std::vector<AlVal>{
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          x0k,
        }, acc, true);
      } else {
        const auto [cv, acc1] = xav_a64_sa_step_call(
          fctx,
          op,
          ins,
          s,
          i,
          p0,
          p1,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_off,
          acc
        );
        return xav_a64_sa_blk_step(
          fctx,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          al_at_c<0>(cv),
          al_at_c<1>(cv),
          int64_t{0},
          (p3 & int64_t{1152640029630136320LL}),
          p4,
          p5,
          al_at_c<2>(cv),
          al_at_c<3>(cv),
          al_at_c<4>(cv),
          al_at_c<5>(cv),
          al_at_c<6>(cv),
          al_at_c<7>(cv),
          sp_sa,
          sp_unk,
          sp_rel,
          al_at_c<8>(cv),
          int64_t{-281474976710657LL},
          acc1
        );
      }
    } else if (al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-post"))) {
      const auto r1 = xav_i1(ins);
      const auto r2 = xav_i2(ins);
      const auto b = xav_i3(ins);
      const auto off = al_if(al_eq(op, al_sym("ldp-off")), [&]() { return al_fx_mul(int64_t{8}, xav_i4(ins)); }, [&]() { return int64_t{0}; });
      const auto k = ((xav_a64_reg_bit(r1, nullptr) | xav_a64_reg_bit(r2, nullptr)) ^ int64_t{2147483647});
      const auto sr1 = al_if((al_eq(op, al_sym("ldp-post")) && al_equal(b, int64_t{31}) && (sp_rel <= int64_t{0})), [&]() { return al_fx_add(sp_rel, al_fx_mul(int64_t{8}, xav_i4(ins))); }, [&]() { return sp_rel; });
      const auto so1 = xav_a64_sa_ldp_spoff(
        op,
        ins,
        al_if(al_is_null(sp_off), [&]() { return nullptr; }, [&]() { return xav_a64_spoff_del(xav_a64_spoff_del(sp_off, r1), r2); }),
        sp_off
      );
      const auto tcm1 = xav_a64_sa_ldp_tcm(
        op,
        r1,
        r2,
        b,
        off,
        sp_off,
        (((tcm & int64_t{1073741823}) & k) | (int64_t{268435456} | (tcm & int64_t{576460751229681664LL})))
      );
      const auto ns0 = ((spm & (k | int64_t{35182224605184LL})) | int64_t{536870912});
      const auto spm1 = [&]() -> AlVal {
        if (al_truthy(has_wr) ||
          al_equal(r1, int64_t{0}) ||
          al_equal(r2, int64_t{0}) ||
          al_equal(r1, int64_t{1}) ||
          al_equal(r2, int64_t{1}) ||
          al_equal(r1, int64_t{11}) ||
          al_equal(r2, int64_t{11})) {
          return xav_a64_spm_meta_step(
            op,
            ins,
            imap,
            s,
            i,
            xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, r1),
            r2
          );
        } else {
          return ns0;
        }
      }();
      const auto xk1 = ((al_equal(r1, int64_t{0}) || al_equal(r2, int64_t{0})) ? int64_t{-281474976710657LL} : x0k);
      const auto [v1, tr1] = xav_a64_sa_loadw(
        b,
        off,
        int64_t{8},
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        al_at_c<6>(fctx)
      );
      const auto [v2, tr2] = xav_a64_sa_loadw(
        b,
        al_fx_add(off, int64_t{8}),
        int64_t{8},
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        al_at_c<6>(fctx)
      );
      const auto acc1 = al_if(((tr1 | tr2) == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{7}, (al_at_c<7>(acc) | (tr1 | tr2))); });
      const auto [a0, a1, a2, a3, a4, a5] = xav_a64_p_set(r1, v1, p0, p1, p2, p3, p4, p5);
      const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(r2, v2, a0, a1, a2, a3, a4, a5);
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        q0,
        q1,
        q2,
        q3,
        q4,
        q5,
        fp0,
        fp1,
        fph,
        spm1,
        tcm1,
        tc,
        sp_sa,
        sp_unk,
        sr1,
        so1,
        xk1,
        acc1
      );
    } else if (al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("adds-r")) || al_equal(xar_case_k, al_sym("subs-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("bic-r")) || al_equal(xar_case_k, al_sym("mul")) || al_equal(xar_case_k, al_sym("sdiv")) || al_equal(xar_case_k, al_sym("udiv")) || al_equal(xar_case_k, al_sym("lsl-r")) || al_equal(xar_case_k, al_sym("lsr-r")) || al_equal(xar_case_k, al_sym("asr-r")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsr")) || al_equal(xar_case_k, al_sym("add-r-asr")) || al_equal(xar_case_k, al_sym("sub-r-lsl")) || al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("add-ext")) || al_equal(xar_case_k, al_sym("sub-ext")) || al_equal(xar_case_k, al_sym("csel"))) {
      const auto d = xav_i1(ins);
      if (al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{30})) {
        const auto [v, ns, tcm1, so1, xk1] = xav_a64_sa_step_alu2(
          op,
          ins,
          imap,
          s,
          i,
          d,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          spm,
          tcm,
          sp_off,
          x0k,
          al_truthy(has_wr)
        );
        if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            p0,
            p1,
            p2,
            p3,
            p4,
            p5,
            fp0,
            fp1,
            fph,
            ns,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc
          );
        } else {
          const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
          return xav_a64_sa_blk_step(
            fctx,
            s,
            al_fx_add(i, int64_t{1}),
            e,
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            fp0,
            fp1,
            fph,
            ns,
            tcm1,
            tc,
            sp_sa,
            sp_unk,
            sp_rel,
            so1,
            xk1,
            acc
          );
        }
      } else {
        return xav_a64_sa_blk_step(
          fctx,
          s,
          al_fx_add(i, int64_t{1}),
          e,
          p0,
          p1,
          p2,
          p3,
          p4,
          p5,
          fp0,
          fp1,
          fph,
          spm,
          tcm,
          tc,
          sp_sa,
          sp_unk,
          sp_rel,
          sp_off,
          x0k,
          acc
        );
      }
    } else if (al_equal(xar_case_k, al_sym("ret"))) {
      return std::make_tuple(std::vector<AlVal>{
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        x0k,
      }, xav_a64_sa_acc_ret(
        p0,
        p1,
        fp0,
        fp1,
        fph,
        tc,
        xav_a64_sa_ret_errk(x0k, sp_off),
        al_or(
          (!((spm & int64_t{8796093022208LL}) == int64_t{0})),
          [&]() -> AlVal {
            return xav_a64_tcm_nt5_p(tcm, int64_t{0});
          }
        ),
        al_or(
          (!((spm & int64_t{17592186044416LL}) == int64_t{0})),
          [&]() -> AlVal {
            return xav_a64_tcm_nt5_p(tcm, int64_t{1});
          }
        ),
        al_at_c<4>(fctx),
        acc
      ), true);
    } else if (al_equal(xar_case_k, al_sym("brk"))) {
      return std::make_tuple(std::vector<AlVal>{
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        x0k,
      }, acc, true);
    } else if (al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add"))) {
      const auto d = xav_i1(ins);
      const auto [spm1, so1, tcm1] = xav_a64_sa_step_adr(op, ins, imap, s, i, spm, sp_off, tcm, al_at_c<8>(fctx), fn_fl);
      const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(d, int64_t{1024}, p0, p1, p2, p3, p4, p5);
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        q0,
        q1,
        q2,
        q3,
        q4,
        q5,
        fp0,
        fp1,
        fph,
        spm1,
        tcm1,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        so1,
        (al_equal(d, int64_t{0}) ? int64_t{-281474976710657LL} : x0k),
        acc
      );
    } else if (al_equal(xar_case_k, al_sym("movk"))) {
      const auto d = xav_i1(ins);
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        [&]() -> AlVal {
          if (al_truthy(fixnump(d)) &&
            (al_truthy(has_wr) || (d == int64_t{0}) || (d == int64_t{1}) || (d == int64_t{11}))) {
            return xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d);
          } else {
            return spm;
          }
        }(),
        al_if((al_truthy(fixnump(d)) && al_equal(xav_i3(ins), int64_t{0})), [&]() { return xav_a64_tcm_set_nt5(tcm, d, nullptr); }, [&]() { return tcm; }),
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        xav_a64_sa_movk_spoff(ins, d, sp_off),
        xav_a64_sa_step_x0k(op, ins, x0k),
        acc
      );
    } else {
      const auto [nv, st1, tr1] = xav_a64_sa_step_generic(
        ins,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        fp0,
        fp1,
        fph,
        spm,
        tcm,
        tc,
        sp_sa,
        sp_unk,
        sp_rel,
        sp_off,
        al_at_c<6>(fctx),
        ((al_eq(op, al_sym("ldr-rb")) ||
            al_eq(op, al_sym("ldr-rx")) ||
            al_eq(op, al_sym("ldr-rw")) ||
            al_eq(op, al_sym("ldr-rh"))) &&
          al_truthy(xav_a64_ro_sa_load_ok_p(ins, sp_off)))
      );
      const auto st_m = ((st1 & int64_t{1023}) | (((st1 & int64_t{2048}) == int64_t{0}) ? int64_t{0} : int64_t{512}));
      const auto tr_m = al_if(((st1 & int64_t{2048}) == int64_t{0}), [&]() { return tr1; }, [&]() { return (tr1 | int64_t{4294967296LL}); });
      const auto acc0 = al_if((st_m == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | st_m)); });
      const auto acc1 = al_if((tr_m == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | tr_m)); });
      const auto so1 = al_if(al_truthy(is_ro), [&]() { return xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at_c<15>(nv)); }, [&]() { return al_at_c<15>(nv); });
      const auto xk1 = (((xav_a64_gpr_write_mask(ins) & int64_t{1}) == int64_t{0}) ? x0k : int64_t{-281474976710657LL});
      return xav_a64_sa_blk_step(
        fctx,
        s,
        al_fx_add(i, int64_t{1}),
        e,
        al_at_c<0>(nv),
        al_at_c<1>(nv),
        al_at_c<2>(nv),
        al_at_c<3>(nv),
        al_at_c<4>(nv),
        al_at_c<5>(nv),
        al_at_c<6>(nv),
        al_at_c<7>(nv),
        al_at_c<8>(nv),
        al_at_c<9>(nv),
        al_at_c<10>(nv),
        al_at_c<11>(nv),
        al_at_c<12>(nv),
        al_at_c<13>(nv),
        al_at_c<14>(nv),
        so1,
        xk1,
        acc1
      );
    }
  }
}

/// Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
// local
[[nodiscard]] std::tuple<AlMap, std::vector<AlVal>> xav_a64_sa_push_q(std::vector<AlVal> succs, std::vector<AlVal> sv, AlMap in_m, std::vector<AlVal> inq) {
  if (al_list_empty(succs)) {
    return std::make_tuple(in_m, inq);
  } else {
    const auto sb = al_head(succs);
    if (!(al_has(in_m, sb))) {
      return xav_a64_sa_push_q(al_tail(succs), sv, al_put(in_m, sb, sv), xav_a64_sa_ins_blk(sb, inq));
    } else {
      const auto ov = al_get(in_m, sb);
      if (al_eq(ov, sv)) {
        return xav_a64_sa_push_q(al_tail(succs), sv, in_m, inq);
      } else {
        const auto n0 = (al_at_c<0>(ov) | al_at_c<0>(sv));
        const auto n1 = (al_at_c<1>(ov) | al_at_c<1>(sv));
        const auto n2 = (al_at_c<2>(ov) | al_at_c<2>(sv));
        const auto n3 = (al_at_c<3>(ov) | al_at_c<3>(sv));
        const auto n4 = (al_at_c<4>(ov) | al_at_c<4>(sv));
        const auto n5 = (al_at_c<5>(ov) | al_at_c<5>(sv));
        const auto nf0 = (al_at_c<6>(ov) | al_at_c<6>(sv));
        const auto nf1 = (al_at_c<7>(ov) | al_at_c<7>(sv));
        const auto nfh = (al_at_c<8>(ov) | al_at_c<8>(sv));
        const auto nsp0 = ((al_at_c<9>(ov) & int64_t{2147483647}) | (al_at_c<9>(sv) & int64_t{2147483647}));
        const auto z0_a = (!((al_at_c<9>(ov) & int64_t{2147483648LL}) == int64_t{0}));
        const auto z0_b = (!((al_at_c<9>(sv) & int64_t{2147483648LL}) == int64_t{0}));
        const auto nz0 = ((al_truthy(z0_a) && al_truthy(z0_b)) ? int64_t{1} : int64_t{0});
        const auto wr1 = (al_shr(al_at_c<9>(ov), int64_t{32}) & int64_t{31});
        const auto wr2 = (al_shr(al_at_c<9>(sv), int64_t{32}) & int64_t{31});
        const auto nwr = [&]() -> AlVal {
          if (wr1 == wr2) {
            return wr1;
          } else if (al_truthy(z0_a)) {
            return wr2;
          } else if (al_truthy(z0_b)) {
            return wr1;
          } else {
            return int64_t{31};
          }
        }();
        const auto nz11 = [&]() -> AlVal {
          if ((!((al_at_c<9>(ov) & int64_t{137438953472LL}) == int64_t{0})) &&
            (!((al_at_c<9>(sv) & int64_t{137438953472LL}) == int64_t{0}))) {
            return int64_t{1};
          } else {
            return int64_t{0};
          }
        }();
        const auto okw1 = (al_shr(al_at_c<9>(ov), int64_t{38}) & int64_t{31});
        const auto okw2 = (al_shr(al_at_c<9>(sv), int64_t{38}) & int64_t{31});
        const auto nsp = (xav_a64_spm_pack(
          nsp0,
          nz0,
          nwr,
          nz11,
          al_if((okw1 == okw2), [&]() { return okw1; }, [&]() { return int64_t{31}; })
        ) | ((al_at_c<9>(ov) & al_at_c<9>(sv)) & int64_t{26388279066624LL}));
        const auto ntc0 = xav_a64_tcm_join(ov, sv);
        const auto ntc = xav_a64_sa_tc_join(al_at_c<11>(ov), al_at_c<11>(sv));
        const auto nsps = xav_a64_sa_stk_join(al_at_c<12>(ov), al_at_c<12>(sv));
        const auto nsu = (al_at_c<13>(ov) | al_at_c<13>(sv));
        const auto nsr = al_if((al_at_c<14>(ov) == al_at_c<14>(sv)), [&]() { return al_at_c<14>(ov); }, [&]() { return int64_t{1}; });
        const auto nso = [&]() -> AlVal {
          if (al_is_null(al_at_c<15>(ov)) &&
            al_is_null(al_at_c<15>(sv)) &&
            (al_at_c<16>(ov) == int64_t{-281474976710657LL}) &&
            (al_at_c<16>(sv) == int64_t{-281474976710657LL})) {
            return nullptr;
          } else {
            return xav_a64_sa_merge_x1d(
              xav_a64_spoff_join(al_at_c<15>(ov), al_at_c<15>(sv)),
              al_at_c<15>(ov),
              al_at_c<15>(sv),
              ov,
              sv
            );
          }
        }();
        const auto nxk = al_if((al_at_c<16>(ov) == al_at_c<16>(sv)), [&]() { return al_at_c<16>(ov); }, [&]() { return int64_t{-281474976710657LL}; });
        if ((n0 == al_at_c<0>(ov)) &&
          (n1 == al_at_c<1>(ov)) &&
          (n2 == al_at_c<2>(ov)) &&
          (n3 == al_at_c<3>(ov)) &&
          (n4 == al_at_c<4>(ov)) &&
          (n5 == al_at_c<5>(ov)) &&
          (nf0 == al_at_c<6>(ov)) &&
          (nf1 == al_at_c<7>(ov)) &&
          (nfh == al_at_c<8>(ov)) &&
          (nsp == al_at_c<9>(ov)) &&
          (ntc0 == al_at_c<10>(ov)) &&
          (nsu == al_at_c<13>(ov)) &&
          (nsr == al_at_c<14>(ov)) &&
          (nxk == al_at_c<16>(ov)) &&
          al_truthy(xav_a64_sa_tc_eq_p(ntc, al_at_c<11>(ov))) &&
          al_truthy(xav_a64_sa_stk_eq_p(nsps, al_at_c<12>(ov))) &&
          al_truthy(xav_a64_sa_stk_eq_p(nso, al_at_c<15>(ov)))) {
          return xav_a64_sa_push_q(al_tail(succs), sv, in_m, inq);
        } else {
          return xav_a64_sa_push_q(
            al_tail(succs),
            sv,
            al_put(in_m, sb, std::vector<AlVal>{
              n0,
              n1,
              n2,
              n3,
              n4,
              n5,
              nf0,
              nf1,
              nfh,
              nsp,
              ntc0,
              ntc,
              nsps,
              nsu,
              nsr,
              nso,
              nxk,
            }),
            xav_a64_sa_ins_blk(sb, inq)
          );
        }
      }
    }
  }
}

/// Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_st_clear_reg(std::vector<AlVal> sv, int64_t r, int64_t off, bool rec_ok) {
  const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(
    r,
    int64_t{0},
    al_at_c<0>(sv),
    al_at_c<1>(sv),
    al_at_c<2>(sv),
    al_at_c<3>(sv),
    al_at_c<4>(sv),
    al_at_c<5>(sv)
  );
  const auto s9 = al_at_c<9>(sv);
  const auto s9b = [&]() -> AlVal {
    if (rec_ok) {
      return (xav_a64_spm_pack(
        s9,
        (((s9 & int64_t{2147483648LL}) == int64_t{0}) ? int64_t{0} : int64_t{1}),
        (al_shr(s9, int64_t{32}) & int64_t{31}),
        (((s9 & int64_t{137438953472LL}) == int64_t{0}) ? int64_t{0} : int64_t{1}),
        r
      ) | (s9 & int64_t{8796093022208LL}));
    } else {
      return s9;
    }
  }();
  return std::vector<AlVal>{
    q0,
    q1,
    q2,
    q3,
    q4,
    q5,
    al_at_c<6>(sv),
    al_at_c<7>(sv),
    al_at_c<8>(sv),
    s9b,
    al_at_c<10>(sv),
    al_at_c<11>(sv),
    al_if((off < int64_t{0}), [&]() { return xav_a64_sa_stk_put(al_at_c<12>(sv), off, int64_t{0}); }, [&]() { return al_at_c<12>(sv); }),
    al_at_c<13>(sv),
    al_at_c<14>(sv),
    al_at_c<15>(sv),
    al_at_c<16>(sv),
  };
}

/// On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
/// a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_ft_refine(std::vector<AlVal> imap, [[maybe_unused]] int64_t s, int64_t e, std::vector<AlVal> st_out) {
  const auto ins = al_at(imap, al_fx_sub(e, int64_t{1}));
  const auto wr = (al_shr(al_at_c<9>(st_out), int64_t{32}) & int64_t{31});
  const auto so = al_at_c<15>(st_out);
  const auto wsl = al_if(((!al_is_null(so)) && al_has(so, int64_t{200})), [&]() { return al_get(so, int64_t{200}); }, [&]() { return int64_t{0}; });
  if (al_eq(al_head(ins), al_sym("cbz")) &&
    al_equal(xav_i1(ins), int64_t{0}) &&
    (wr < int64_t{29})) {
    return xav_a64_sa_st_clear_reg(st_out, wr, int64_t{0}, true);
  } else if (al_eq(al_head(ins), al_sym("cbz")) &&
    al_equal(xav_i1(ins), int64_t{0}) &&
    (wsl < int64_t{0})) {
    return xav_a64_sa_st_clear_reg(st_out, int64_t{31}, wsl, false);
  } else {
    return st_out;
  }
}

/// Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
/// 0..9) on summary state vector `sv`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t, int64_t, int64_t> xav_a64_p_clr_gen_mask(int64_t rm, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5) {
  if (rm == int64_t{0}) {
    return std::make_tuple(p0, p1, p2, p3, p4, p5);
  } else {
    const auto r = xav_a64_first_bit(rm, int64_t{0});
    const auto v = (xav_a64_p_get(r, p0, p1, p2, p3, p4, p5) & int64_t{1023});
    const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_set(r, v, p0, p1, p2, p3, p4, p5);
    return xav_a64_p_clr_gen_mask((rm & al_fx_sub(rm, int64_t{1})), q0, q1, q2, q3, q4, q5);
  }
}

/// Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_st_clear_mask(std::vector<AlVal> sv, int64_t rm, int64_t soff) {
  const auto m = (rm & int64_t{1073741823});
  const auto sp0 = al_at_c<12>(sv);
  const auto sp1 = al_if(((soff < int64_t{0}) && (!al_is_null(sp0)) && al_has(sp0, soff)), [&]() { return al_put(sp0, soff, (al_get(sp0, soff) & int64_t{1023})); }, [&]() { return sp0; });
  if ((m == int64_t{0}) && al_eq(sp1, sp0)) {
    return sv;
  } else {
    const auto [q0, q1, q2, q3, q4, q5] = xav_a64_p_clr_gen_mask(
      m,
      al_at_c<0>(sv),
      al_at_c<1>(sv),
      al_at_c<2>(sv),
      al_at_c<3>(sv),
      al_at_c<4>(sv),
      al_at_c<5>(sv)
    );
    return std::vector<AlVal>{
      q0,
      q1,
      q2,
      q3,
      q4,
      q5,
      al_at_c<6>(sv),
      al_at_c<7>(sv),
      al_at_c<8>(sv),
      al_at_c<9>(sv),
      al_at_c<10>(sv),
      al_at_c<11>(sv),
      sp1,
      al_at_c<13>(sv),
      al_at_c<14>(sv),
      al_at_c<15>(sv),
      al_at_c<16>(sv),
    };
  }
}

/// Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
/// `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
// local
[[nodiscard]] int64_t xav_a64_sa_disc_clear_sum(std::vector<AlVal> imap, int64_t s, int64_t i0, AlMap sums) {
  if (i0 < al_fx_add(s, int64_t{2})) {
    return int64_t{0};
  } else {
    const auto ins1 = al_at(imap, al_fx_sub(i0, int64_t{1}));
    if (!(al_eq(al_head(ins1), al_sym("cmp-r")))) {
      return int64_t{0};
    } else {
      const auto a = xav_i1(ins1);
      const auto b = xav_i2(ins1);
      const auto rc = [&]() -> AlVal {
        if (al_equal(a, int64_t{0})) {
          return b;
        } else if (al_equal(b, int64_t{0})) {
          return a;
        } else {
          return int64_t{-1};
        }
      }();
      const auto k_test = al_if((rc >= int64_t{0}), [&]() { return xav_a64_sa_imm_before(imap, s, al_fx_sub(i0, int64_t{1}), rc); }, [&]() { return int64_t{-281474976710657LL}; });
      if (!xav_a64_k48_p(k_test)) {
        return int64_t{0};
      } else {
        const auto lim = al_if((al_fx_sub(i0, int64_t{18}) > s), [&]() { return al_fx_sub(i0, int64_t{18}); }, [&]() { return s; });
        const auto bi = xav_a64_sa_disc_find_bl(imap, al_fx_sub(i0, int64_t{2}), lim);
        if (bi < int64_t{0}) {
          return int64_t{0};
        } else {
          const auto tgt = xav_i1(al_at(imap, bi));
          const auto sv = al_if(al_is_str(tgt), [&]() { return al_map_get_or(sums, tgt, nullptr); }, [&]() { return nullptr; });
          if (al_is_vec(sv) &&
            (al_len(sv) >= int64_t{7}) &&
            xav_a64_k48_p(al_at_c<6>(sv)) &&
            (!(al_at_c<6>(sv) == k_test))) {
            const auto [rm, _so] = xav_a64_sa_disc_fwd(
              imap,
              al_fx_add(bi, int64_t{1}),
              al_fx_sub(i0, int64_t{1}),
              int64_t{2},
              int64_t{0},
              int64_t{0}
            );
            return rm;
          } else {
            return int64_t{0};
          }
        }
      }
    }
  }
}

/// Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
/// `(tr & 7) == tk != 1 && != 5` on this edge.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_mark_nt5(std::vector<AlVal> sv, std::vector<AlVal> imap, int64_t s, int64_t i0, bool eq_edge) {
  if (!eq_edge) {
    return sv;
  } else {
    const auto [tr, tk] = xav_a64_tag_test_info(imap, s, i0);
    if ((tr >= int64_t{0}) &&
      (tr < int64_t{29}) &&
      (tk >= int64_t{0}) &&
      (!((tk & int64_t{7}) == int64_t{5})) &&
      (!((tk & int64_t{7}) == int64_t{1}))) {
      const auto nt = xav_a64_tcm_set_nt5(al_at_c<10>(sv), tr, true);
      if (nt == al_at_c<10>(sv)) {
        return sv;
      } else {
        return al_put(sv, int64_t{10}, nt);
      }
    } else {
      return sv;
    }
  }
}

/// Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
/// or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
// local
[[nodiscard]] bool xav_a64_sa_edge_nt5_p(std::vector<AlVal> imap, int64_t s, int64_t i0, bool eq_edge) {
  return (eq_edge &&
    (i0 >= al_fx_add(s, int64_t{1})) &&
    al_truthy([&]() -> AlVal {
      const auto p1 = al_at(imap, al_fx_sub(i0, int64_t{1}));
      return al_or(
        al_and(
          al_eq(al_head(p1), al_sym("cmp-i")),
          [&]() -> AlVal {
            return al_and(
              al_equal(xav_i1(p1), int64_t{0}),
              [&]() -> AlVal {
                return al_and(
                  fixnump(xav_i2(p1)),
                  [&]() -> AlVal {
                    return ((!((xav_i2(p1) & int64_t{7}) == int64_t{5})) &&
                      (!((xav_i2(p1) & int64_t{7}) == int64_t{1})));
                  }
                );
              }
            );
          }
        ),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto [tr, tk] = xav_a64_tag_test_info(imap, s, i0);
            return ((tr == int64_t{0}) &&
              (tk >= int64_t{0}) &&
              (!((tk & int64_t{7}) == int64_t{5})) &&
              (!((tk & int64_t{7}) == int64_t{1})));
          }();
        }
      );
    }()));
}

/// Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_top_sum(int64_t rm) {
  return std::vector<AlVal>{
    (rm | (al_shl(int64_t{4294902015LL}, int64_t{8}) | (int64_t{1099511627776LL} | int64_t{6597069766656LL}))),
    int64_t{1099511627775LL},
    int64_t{1099511627775LL},
    int64_t{1099511627775LL},
    int64_t{1099511627775LL},
    (int64_t{1048575} | (al_shl(int64_t{1023}, int64_t{20}) | al_shl(int64_t{65535}, int64_t{30}))),
    int64_t{-281474976710657LL},
    int64_t{8589934591LL},
  };
}

/// Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
/// and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_solve(std::vector<AlVal> inq, AlMap in_m, std::vector<AlVal> cfg, std::vector<AlVal> fctx, std::vector<AlVal> acc, int64_t fuel) {
  if (al_list_empty(inq)) {
    return acc;
  } else if (fuel <= int64_t{0}) {
    return xav_a64_sa_top_sum(al_at_c<4>(fctx));
  } else {
    const auto b = al_head(inq);
    const auto inq1 = al_tail(inq);
    const auto imap = al_nth(int64_t{0}, cfg);
    const auto bmap = al_nth(int64_t{1}, cfg);
    const auto br = al_at(bmap, b);
    const auto sv = al_get(in_m, b);
    const auto [st_out, acc1, dead] = xav_a64_sa_blk_step(
      fctx,
      al_head(br),
      al_head(br),
      al_tail(br),
      al_at_c<0>(sv),
      al_at_c<1>(sv),
      al_at_c<2>(sv),
      al_at_c<3>(sv),
      al_at_c<4>(sv),
      al_at_c<5>(sv),
      al_at_c<6>(sv),
      al_at_c<7>(sv),
      al_at_c<8>(sv),
      al_at_c<9>(sv),
      al_at_c<10>(sv),
      al_at_c<11>(sv),
      al_at_c<12>(sv),
      al_at_c<13>(sv),
      al_at_c<14>(sv),
      al_at_c<15>(sv),
      al_at_c<16>(sv),
      acc
    );
    if (al_truthy(dead)) {
      return xav_a64_sa_solve(inq1, in_m, cfg, fctx, acc1, al_fx_sub(fuel, int64_t{1}));
    } else {
      const auto last_ins = al_at(imap, al_fx_sub(al_tail(br), int64_t{1}));
      const auto lop = al_head(last_ins);
      const auto is_bc = al_eq(lop, al_sym("bcond"));
      const auto ft = al_fx_add(b, int64_t{1});
      if (!(al_truthy(is_bc) || al_eq(lop, al_sym("cbz")) || al_eq(lop, al_sym("cbnz")))) {
        const auto [m1, inq2] = xav_a64_sa_push_q(
          xav_a64_x9_succs(
            imap,
            bmap,
            b,
            al_nth(int64_t{2}, cfg),
            al_nth(int64_t{3}, cfg),
            al_nth(int64_t{4}, cfg),
            al_nth(int64_t{5}, cfg)
          ),
          st_out,
          in_m,
          inq1
        );
        return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_fx_sub(fuel, int64_t{1}));
      } else {
        const auto z0_dead = (al_eq(lop, al_sym("cbnz")) &&
          al_equal(xav_i1(last_ins), int64_t{0}) &&
          (!((al_at_c<9>(st_out) & int64_t{2147483648LL}) == int64_t{0})));
        const auto succs = [&]() -> AlVal {
          if (al_truthy(z0_dead) && (ft < al_nth(int64_t{2}, cfg))) {
            return al_list(ft);
          } else {
            return xav_a64_x9_succs(
              imap,
              bmap,
              b,
              al_nth(int64_t{2}, cfg),
              al_nth(int64_t{3}, cfg),
              al_nth(int64_t{4}, cfg),
              al_nth(int64_t{5}, cfg)
            );
          }
        }();
        const auto bcc = al_if(al_truthy(is_bc), [&]() { return xav_i1(last_ins); }, [&]() { return ""; });
        const auto is_eq_ne = al_and(is_bc, [&]() -> AlVal { return (al_equal(bcc, "eq") || al_equal(bcc, "ne")); });
        const auto has_gen = (!(((al_at_c<0>(st_out) | (al_at_c<1>(st_out) | (al_at_c<2>(st_out) | (al_at_c<3>(st_out) | (al_at_c<4>(st_out) | al_at_c<5>(st_out)))))) & int64_t{1126174883218432LL}) == int64_t{0}));
        const auto dm0a = [&]() -> AlVal {
          if (al_truthy(is_eq_ne) && (!((al_at_c<0>(st_out) & int64_t{4194304}) == int64_t{0}))) {
            return xav_a64_sa_disc_clear_sum(
              imap,
              al_head(br),
              al_fx_sub(al_tail(br), int64_t{1}),
              al_at_c<2>(fctx)
            );
          } else {
            return int64_t{0};
          }
        }();
        const auto so_out = al_at_c<15>(st_out);
        const auto dm0 = [&]() -> AlVal {
          if (al_truthy(is_eq_ne) &&
            al_truthy(has_gen) &&
            (!al_is_null(so_out)) &&
            al_has(so_out, int64_t{391}) &&
            al_has(so_out, int64_t{392}) &&
            (al_fx_sub(al_tail(br), int64_t{1}) >= al_fx_add(al_head(br), int64_t{2}))) {
            const auto p1 = al_at(imap, al_fx_sub(al_tail(br), int64_t{2}));
            const auto dr = al_map_get_or(so_out, int64_t{393}, int64_t{1});
            if (al_eq(al_head(p1), al_sym("cmp-r")) &&
              (al_equal(xav_i1(p1), dr) || al_equal(xav_i2(p1), dr))) {
              const auto rc = al_if(al_equal(xav_i1(p1), dr), [&]() { return xav_i2(p1); }, [&]() { return xav_i1(p1); });
              const auto kt = al_if(al_truthy(fixnump(rc)), [&]() { return xav_a64_sa_imm_before(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{2}), rc); }, [&]() { return int64_t{-281474976710657LL}; });
              if (xav_a64_k48_p(kt) && (!(kt == al_get(so_out, int64_t{391})))) {
                return (dm0a | al_get(so_out, int64_t{392}));
              } else {
                return dm0a;
              }
            } else {
              return dm0a;
            }
          } else {
            return dm0a;
          }
        }();
        const auto d_off = [&]() -> AlVal {
          if (al_truthy(is_eq_ne) && (!((dm0a & int64_t{2}) == int64_t{0}))) {
            return xav_a64_sa_find_x1_spill(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{2}));
          } else if (al_truthy(is_eq_ne) &&
            al_truthy(has_gen) &&
            (!al_is_null(so_out)) &&
            al_has(so_out, int64_t{380})) {
            const auto [tr, tk] = xav_a64_tag_test_info(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}));
            if (((tk == int64_t{5}) || (tk == int64_t{1})) &&
              (al_fx_sub(al_tail(br), int64_t{4}) >= al_head(br)) &&
              al_truthy([&]() -> AlVal {
                const auto p3 = al_at(imap, al_fx_sub(al_tail(br), int64_t{4}));
                return ((al_eq(al_head(p3), al_sym("stur-x")) || al_eq(al_head(p3), al_sym("str-x"))) &&
                  al_equal(xav_i1(p3), tr) &&
                  al_equal(xav_i2(p3), int64_t{29}) &&
                  al_equal(xav_i3(p3), al_get(so_out, int64_t{380})));
              }())) {
              return al_get(so_out, int64_t{380});
            } else {
              return int64_t{0};
            }
          } else {
            return int64_t{0};
          }
        }();
        const auto tcm_out = al_at_c<10>(st_out);
        const auto dm = [&]() -> AlVal {
          if (al_truthy(is_eq_ne) &&
            al_truthy(has_gen) &&
            (!(al_shr(tcm_out, int64_t{30}) == int64_t{0}))) {
            const auto [tr, tk] = xav_a64_tag_test_info(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}));
            if (((tk == int64_t{5}) || (tk == int64_t{1})) && (tr >= int64_t{0}) && (tr < int64_t{29})) {
              const auto m1 = al_if(al_truthy(xav_a64_tcm_nt5_p(tcm_out, tr)), [&]() { return (dm0 | xav_bit(tr)); }, [&]() { return dm0; });
              const auto m2 = [&]() -> AlVal {
                if (al_fx_sub(al_tail(br), int64_t{4}) >= al_head(br)) {
                  const auto p3 = al_at(imap, al_fx_sub(al_tail(br), int64_t{4}));
                  if (al_eq(al_head(p3), al_sym("mov-rr")) &&
                    al_equal(xav_i2(p3), tr) &&
                    al_truthy(fixnump(xav_i1(p3))) &&
                    al_truthy(xav_a64_tcm_nt5_p(tcm_out, xav_i1(p3)))) {
                    return (m1 | xav_bit(xav_i1(p3)));
                  } else {
                    return m1;
                  }
                } else {
                  return m1;
                }
              }();
              return m2;
            } else {
              return dm0;
            }
          } else {
            return dm0;
          }
        }();
        const auto is_ro = (!((al_at_c<9>(fctx) & int64_t{1}) == int64_t{0}));
        const auto st_ft0 = [&]() -> AlVal {
          const auto f0 = al_if(al_eq(lop, al_sym("cbz")), [&]() { return xav_a64_sa_ft_refine(imap, al_head(br), al_tail(br), st_out); }, [&]() { return st_out; });
          const auto f1 = al_if((((!(dm == int64_t{0})) || (d_off < int64_t{0})) && al_equal(bcc, "ne")), [&]() { return xav_a64_sa_st_clear_mask(f0, dm, d_off); }, [&]() { return f0; });
          const auto f2a = [&]() -> AlVal {
            if (al_truthy(is_bc) &&
              al_equal(bcc, "ne") &&
              (!((al_at_c<0>(f1) & int64_t{1024}) == int64_t{0})) &&
              xav_a64_sa_edge_nt5_p(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}), true)) {
              return al_put(f1, int64_t{9}, (al_at_c<9>(f1) | int64_t{8796093022208LL}));
            } else {
              return f1;
            }
          }();
          const auto f2b = [&]() -> AlVal {
            if (al_truthy(is_bc) && al_truthy(has_gen) && al_equal(bcc, "ne")) {
              return xav_a64_sa_eq_small_clear(
                f2a,
                imap,
                al_head(br),
                al_fx_sub(al_tail(br), int64_t{1}),
                true
              );
            } else {
              return f2a;
            }
          }();
          const auto f2 = al_if((al_truthy(is_bc) && al_truthy(has_gen) && al_equal(bcc, "ne")), [&]() { return xav_a64_sa_mark_nt5(f2b, imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}), true); }, [&]() { return f2b; });
          if (al_eq(lop, al_sym("cbnz")) &&
            al_equal(xav_i1(last_ins), int64_t{0}) &&
            ((al_at_c<9>(f2) & int64_t{2147483648LL}) == int64_t{0})) {
            return al_put(f2, int64_t{9}, (al_at_c<9>(f2) | int64_t{2147483648LL}));
          } else {
            return f2;
          }
        }();
        const auto st_ft = [&]() -> AlVal {
          if (al_truthy(is_ro)) {
            return xav_a64_sa_refine_ro_ubnd(
              st_ft0,
              imap,
              al_head(br),
              al_fx_sub(al_tail(br), int64_t{1}),
              nullptr
            );
          } else {
            return st_ft0;
          }
        }();
        const auto st_tk0 = [&]() -> AlVal {
          if (((!(dm == int64_t{0})) || (d_off < int64_t{0})) && al_equal(bcc, "eq")) {
            return xav_a64_sa_st_clear_mask(st_out, dm, d_off);
          } else if (al_eq(lop, al_sym("cbz")) &&
            al_equal(xav_i1(last_ins), int64_t{0}) &&
            ((al_at_c<9>(st_out) & int64_t{2147483648LL}) == int64_t{0})) {
            return al_put(st_out, int64_t{9}, (al_at_c<9>(st_out) | int64_t{2147483648LL}));
          } else if (al_eq(lop, al_sym("cbnz")) &&
            al_equal(xav_i1(last_ins), int64_t{0}) &&
            ((al_shr(al_at_c<9>(st_out), int64_t{32}) & int64_t{31}) < int64_t{29})) {
            return xav_a64_sa_st_clear_reg(
              st_out,
              (al_shr(al_at_c<9>(st_out), int64_t{32}) & int64_t{31}),
              int64_t{0},
              true
            );
          } else if (al_eq(lop, al_sym("cbnz")) &&
            al_equal(xav_i1(last_ins), int64_t{0}) &&
            (!al_is_null(so_out)) &&
            al_has(so_out, int64_t{200}) &&
            (al_get(so_out, int64_t{200}) < int64_t{0})) {
            return xav_a64_sa_st_clear_reg(
              st_out,
              int64_t{31},
              al_narrow<int64_t>(al_get(so_out, int64_t{200})),
              false
            );
          } else {
            return st_out;
          }
        }();
        const auto st_tk1 = [&]() -> AlVal {
          if (al_truthy(is_bc) &&
            al_equal(bcc, "eq") &&
            (!((al_at_c<0>(st_tk0) & int64_t{1024}) == int64_t{0})) &&
            xav_a64_sa_edge_nt5_p(imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}), true)) {
            return al_put(st_tk0, int64_t{9}, (al_at_c<9>(st_tk0) | int64_t{8796093022208LL}));
          } else {
            return st_tk0;
          }
        }();
        const auto st_tk2 = [&]() -> AlVal {
          if (al_truthy(is_bc) && al_truthy(has_gen) && al_equal(bcc, "eq")) {
            return xav_a64_sa_eq_small_clear(
              st_tk1,
              imap,
              al_head(br),
              al_fx_sub(al_tail(br), int64_t{1}),
              true
            );
          } else {
            return st_tk1;
          }
        }();
        const auto st_tk3 = al_if((al_truthy(is_bc) && al_truthy(has_gen) && al_equal(bcc, "eq")), [&]() { return xav_a64_sa_mark_nt5(st_tk2, imap, al_head(br), al_fx_sub(al_tail(br), int64_t{1}), true); }, [&]() { return st_tk2; });
        const auto st_tk = [&]() -> AlVal {
          if (al_truthy(is_ro)) {
            return xav_a64_sa_refine_ro_ubnd(
              st_tk3,
              imap,
              al_head(br),
              al_fx_sub(al_tail(br), int64_t{1}),
              true
            );
          } else {
            return st_tk3;
          }
        }();
        if (((!(al_eq(st_ft, st_out))) || (!(al_eq(st_tk, st_out)))) && (ft < al_nth(int64_t{2}, cfg))) {
          const auto [m0, inq0] = xav_a64_sa_push_q(std::vector<AlVal>{ft}, st_ft, in_m, inq1);
          const auto other = [&]() -> AlVal {
            if (al_is_pair(succs) && (al_head(succs) == ft)) {
              return al_tail(succs);
            } else if (al_is_pair(succs) && al_is_pair(al_tail(succs)) && (al_head(al_tail(succs)) == ft)) {
              return al_list(al_head(succs));
            } else {
              return succs;
            }
          }();
          const auto [m1, inq2] = xav_a64_sa_push_q(other, st_tk, m0, inq0);
          return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_fx_sub(fuel, int64_t{1}));
        } else {
          const auto [m1, inq2] = xav_a64_sa_push_q(succs, st_tk, in_m, inq1);
          return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_fx_sub(fuel, int64_t{1}));
        }
      }
    }
  }
}

/// Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
/// exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_eval_fn(std::vector<AlVal> cfg, AlMap sums, int64_t clo_gen, int64_t clo_stin, XaiIntIntMap clo_astin, int64_t ret_m, bool has_fp, XaiStrIntMap xlens, int64_t fn_fl) {
  if ((!al_is_pair(cfg)) || (al_nth(int64_t{2}, cfg) <= int64_t{0})) {
    return std::vector<AlVal>{
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{-281474976710658LL},
      int64_t{0},
    };
  } else {
    const auto p0 = int64_t{4504149450301441LL};
    const auto p1 = int64_t{2147745824LL};
    const auto fp0 = (has_fp ? int64_t{72075190519988480LL} : int64_t{0});
    const auto fp1 = (has_fp ? int64_t{17596482060544LL} : int64_t{0});
    const auto fph = (has_fp ? int64_t{4294901760LL} : int64_t{0});
    const auto spm0 = xav_a64_spm_pack(int64_t{536870912}, int64_t{0}, int64_t{31}, int64_t{0}, int64_t{31});
    const auto fctx = std::vector<AlVal>{
      al_nth(int64_t{0}, cfg),
      al_nth(int64_t{3}, cfg),
      sums,
      clo_gen,
      ret_m,
      clo_stin,
      int64_t{0},
      clo_astin,
      xlens,
      fn_fl,
    };
    const auto acc0 = std::vector<AlVal>{
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{-281474976710658LL},
      int64_t{0},
    };
    const auto tcm0 = int64_t{576460751498117120LL};
    const auto res = [&]() -> AlVal {
      if (al_nth(int64_t{2}, cfg) == int64_t{1}) {
        const auto br = al_at_c<0>(al_nth(int64_t{1}, cfg));
        const auto [_st, acc1, _d] = xav_a64_sa_blk_step(
          fctx,
          al_head(br),
          al_head(br),
          al_tail(br),
          p0,
          p1,
          int64_t{0},
          int64_t{0},
          int64_t{0},
          int64_t{0},
          fp0,
          fp1,
          fph,
          spm0,
          tcm0,
          nullptr,
          nullptr,
          int64_t{0},
          int64_t{1},
          nullptr,
          int64_t{-281474976710657LL},
          acc0
        );
        return acc1;
      } else {
        const auto st0 = std::vector<AlVal>{
          p0,
          p1,
          int64_t{0},
          int64_t{0},
          int64_t{0},
          int64_t{0},
          fp0,
          fp1,
          fph,
          spm0,
          tcm0,
          nullptr,
          nullptr,
          int64_t{0},
          int64_t{1},
          nullptr,
          int64_t{-281474976710657LL},
        };
        return xav_a64_sa_solve(
          std::vector<AlVal>{int64_t{0}},
          al_put(AlMap{}, int64_t{0}, st0),
          cfg,
          fctx,
          acc0,
          al_fx_add(int64_t{256}, al_fx_mul(al_nth(int64_t{2}, cfg), int64_t{48}))
        );
      }
    }();
    const auto tr0 = al_at_c<7>(res);
    const auto tr8 = (tr0 & int64_t{255});
    const auto tr1 = [&]() -> AlVal {
      if (((tr0 & int64_t{4294967296LL}) == int64_t{0}) &&
        (!(tr8 == int64_t{0})) &&
        (!((tr8 & al_fx_sub(tr8, int64_t{1})) == int64_t{0}))) {
        if (((al_at_c<5>(res) & int64_t{537395712}) == int64_t{0}) &&
          (((al_at_c<1>(res) | (al_at_c<2>(res) | (al_at_c<3>(res) | al_at_c<4>(res)))) & int64_t{550293209600LL}) == int64_t{0})) {
          return ((tr0 & int64_t{8589934336LL}) | int64_t{2199023255552LL});
        } else {
          const auto fctx2 = std::vector<AlVal>{
            al_nth(int64_t{0}, cfg),
            al_nth(int64_t{3}, cfg),
            sums,
            clo_gen,
            ret_m,
            clo_stin,
            int64_t{1},
            clo_astin,
            xlens,
            fn_fl,
          };
          const auto acc2 = std::vector<AlVal>{
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{-281474976710658LL},
            int64_t{0},
          };
          const auto pr = [&]() -> AlVal {
            if (al_nth(int64_t{2}, cfg) == int64_t{1}) {
              const auto br = al_at_c<0>(al_nth(int64_t{1}, cfg));
              const auto [_st, a1, _d] = xav_a64_sa_blk_step(
                fctx2,
                al_head(br),
                al_head(br),
                al_tail(br),
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                spm0,
                int64_t{268435456},
                nullptr,
                nullptr,
                int64_t{0},
                int64_t{1},
                nullptr,
                int64_t{-281474976710657LL},
                acc2
              );
              return a1;
            } else {
              const auto st2 = std::vector<AlVal>{
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                spm0,
                int64_t{268435456},
                nullptr,
                nullptr,
                int64_t{0},
                int64_t{1},
                nullptr,
                int64_t{-281474976710657LL},
              };
              return xav_a64_sa_solve(
                std::vector<AlVal>{int64_t{0}},
                al_put(AlMap{}, int64_t{0}, st2),
                cfg,
                fctx2,
                acc2,
                al_fx_add(int64_t{256}, al_fx_mul(al_nth(int64_t{2}, cfg), int64_t{48}))
              );
            }
          }();
          const auto u8 = xav_a64_sa_sum_used8(pr);
          const auto s8 = (al_at_c<5>(pr) & int64_t{255});
          return (((tr0 & int64_t{8589934336LL}) | (tr8 & u8)) | (int64_t{2199023255552LL} | al_shl((tr8 & s8), int64_t{33})));
        }
      } else {
        return tr0;
      }
    }();
    const auto trh = (al_shr(tr0, int64_t{8}) & int64_t{255});
    const auto tr2 = [&]() -> AlVal {
      if (((tr0 & int64_t{4294967296LL}) == int64_t{0}) && (!(trh == int64_t{0}))) {
        if ((al_at_c<5>(res) & int64_t{512}) == int64_t{0}) {
          return (tr1 | int64_t{1125899906842624LL});
        } else {
          const auto fctx3 = std::vector<AlVal>{
            al_nth(int64_t{0}, cfg),
            al_nth(int64_t{3}, cfg),
            sums,
            clo_gen,
            ret_m,
            clo_stin,
            int64_t{2},
            clo_astin,
            xlens,
            fn_fl,
          };
          const auto acc3 = std::vector<AlVal>{
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{0},
            int64_t{-281474976710658LL},
            int64_t{0},
          };
          const auto prh = [&]() -> AlVal {
            if (al_nth(int64_t{2}, cfg) == int64_t{1}) {
              const auto br = al_at_c<0>(al_nth(int64_t{1}, cfg));
              const auto [_st, a1, _d] = xav_a64_sa_blk_step(
                fctx3,
                al_head(br),
                al_head(br),
                al_tail(br),
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                spm0,
                int64_t{268435456},
                nullptr,
                nullptr,
                int64_t{0},
                int64_t{1},
                nullptr,
                int64_t{-281474976710657LL},
                acc3
              );
              return a1;
            } else {
              const auto st3 = std::vector<AlVal>{
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                int64_t{0},
                spm0,
                int64_t{268435456},
                nullptr,
                nullptr,
                int64_t{0},
                int64_t{1},
                nullptr,
                int64_t{-281474976710657LL},
              };
              return xav_a64_sa_solve(
                std::vector<AlVal>{int64_t{0}},
                al_put(AlMap{}, int64_t{0}, st3),
                cfg,
                fctx3,
                acc3,
                al_fx_add(int64_t{256}, al_fx_mul(al_nth(int64_t{2}, cfg), int64_t{48}))
              );
            }
          }();
          const auto sh = (al_at_c<5>(prh) & int64_t{255});
          return (tr1 | (int64_t{1125899906842624LL} | al_shl((trh & sh), int64_t{42})));
        }
      } else {
        return tr1;
      }
    }();
    if (tr2 == tr0) {
      return res;
    } else {
      return al_put(res, int64_t{7}, tr2);
    }
  }
}

/// Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_sa_sum_or(std::vector<AlVal> a, std::vector<AlVal> b) {
  const auto ta = al_at_c<7>(a);
  const auto tb = al_at_c<7>(b);
  const auto tlo = ((ta & int64_t{8589934591LL}) | (tb & int64_t{8589934591LL}));
  const auto pa = (!((ta & int64_t{2199023255552LL}) == int64_t{0}));
  const auto pb = (!((tb & int64_t{2199023255552LL}) == int64_t{0}));
  const auto qa = (!((ta & int64_t{1125899906842624LL}) == int64_t{0}));
  const auto qb = (!((tb & int64_t{1125899906842624LL}) == int64_t{0}));
  const auto t7a = al_if((al_truthy(pa) && al_truthy(pb) && ((tlo & int64_t{4294967296LL}) == int64_t{0})), [&]() { return (tlo | (int64_t{2199023255552LL} | al_shl(((al_shr(ta, int64_t{33}) & int64_t{255}) | (al_shr(tb, int64_t{33}) & int64_t{255})), int64_t{33}))); }, [&]() { return tlo; });
  const auto t7 = al_if((al_truthy(qa) && al_truthy(qb) && ((tlo & int64_t{4294967296LL}) == int64_t{0})), [&]() { return (t7a | (int64_t{1125899906842624LL} | al_shl(((al_shr(ta, int64_t{42}) & int64_t{255}) | (al_shr(tb, int64_t{42}) & int64_t{255})), int64_t{42}))); }, [&]() { return t7a; });
  return std::vector<AlVal>{
    (al_at_c<0>(a) | al_at_c<0>(b)),
    (al_at_c<1>(a) | al_at_c<1>(b)),
    (al_at_c<2>(a) | al_at_c<2>(b)),
    (al_at_c<3>(a) | al_at_c<3>(b)),
    (al_at_c<4>(a) | al_at_c<4>(b)),
    (al_at_c<5>(a) | al_at_c<5>(b)),
    xav_a64_sa_errk_join(al_at_c<6>(a), al_at_c<6>(b)),
    t7,
  };
}

/// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
// local
[[nodiscard]] std::tuple<AlMap, int64_t, int64_t, XaiIntIntMap> xav_a64_sa_fail_closed(std::vector<AlVal> order, AlMap sums) {
  const auto top = xav_a64_sa_top_sum(int64_t{255});
  return std::make_tuple(xav_list_fold(
    [=](AlMap acc, auto nm) -> AlMap {
      return al_put(acc, nm, top);
    },
    sums,
    order
  ), al_at_c<0>(top), int64_t{1023}, al_put(AlMap{}, int64_t{-1}, int64_t{1023}));
}

/// Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
/// chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
// local
[[nodiscard]] std::tuple<AlMap, int64_t, int64_t, XaiIntIntMap> xav_a64_sa_wl(std::vector<AlVal> qf, std::vector<AlVal> qb, XaiStrSet inq, AlMap cfgm, AlMap callers, AlMap sums, int64_t clo_gen, int64_t clo_stin, XaiIntIntMap clo_astin, std::vector<AlVal> mv_sets, XaiStrIntMap rmv_m, std::vector<AlVal> icall_ls, XaiStrSet fpfns, AlMap ataken, std::vector<AlVal> order, std::vector<AlVal> wmeta, int64_t fuel) {
  if (al_list_empty(qf) && al_list_empty(qb)) {
    return std::make_tuple(sums, clo_gen, clo_stin, clo_astin);
  } else if (fuel <= int64_t{0}) {
    return xav_a64_sa_fail_closed(order, sums);
  } else if (al_list_empty(qf)) {
    return xav_a64_sa_wl(
      al_reverse(qb),
      {},
      inq,
      cfgm,
      callers,
      sums,
      clo_gen,
      clo_stin,
      clo_astin,
      mv_sets,
      rmv_m,
      icall_ls,
      fpfns,
      ataken,
      order,
      wmeta,
      fuel
    );
  } else {
    const auto nm = al_head(qf);
    const auto qf1 = al_tail(qf);
    const auto inq1 = al_del(inq, nm);
    const auto cfg = al_map_get_or(cfgm, nm, nullptr);
    if ((!al_is_pair(cfg)) || (al_nth(int64_t{2}, cfg) <= int64_t{0})) {
      return xav_a64_sa_wl(
        qf1,
        qb,
        inq1,
        cfgm,
        callers,
        sums,
        clo_gen,
        clo_stin,
        clo_astin,
        mv_sets,
        rmv_m,
        icall_ls,
        fpfns,
        ataken,
        order,
        wmeta,
        al_fx_sub(fuel, int64_t{1})
      );
    } else {
      const auto old = al_map_get_or(sums, nm, nullptr);
      const auto fn_fl = ((al_has(al_at_c<1>(wmeta), nm) ? int64_t{1} : int64_t{0}) | (al_has(al_at_c<2>(wmeta), nm) ? int64_t{2} : int64_t{0}));
      const auto raw = xav_a64_sa_eval_fn(
        cfg,
        sums,
        clo_gen,
        clo_stin,
        clo_astin,
        xav_a64_sa_fn_ret_m(nm, mv_sets, rmv_m),
        al_has(fpfns, nm),
        al_at_c<0>(wmeta),
        fn_fl
      );
      const auto nv = al_if(al_is_null(old), [&]() { return raw; }, [&]() { return xav_a64_sa_sum_or(old, raw); });
      if ((al_is_null(old) && al_truthy(xav_a64_sa_sum_zero_p(nv))) ||
        ((!al_is_null(old)) && al_truthy(xav_a64_sa_sum_eq_p(nv, old)))) {
        return xav_a64_sa_wl(
          qf1,
          qb,
          inq1,
          cfgm,
          callers,
          sums,
          clo_gen,
          clo_stin,
          clo_astin,
          mv_sets,
          rmv_m,
          icall_ls,
          fpfns,
          ataken,
          order,
          wmeta,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        const auto has_at = (al_len(ataken) > int64_t{0});
        const auto cg1 = al_if(((!al_truthy(has_at)) || al_has(ataken, nm)), [&]() { return (clo_gen | al_at_c<0>(nv)); }, [&]() { return clo_gen; });
        const auto st_m = (al_at_c<5>(nv) & int64_t{1023});
        const auto cs1 = al_if(al_has(ataken, nm), [&]() { return (clo_stin | st_m); }, [&]() { return clo_stin; });
        const auto ca1 = [&]() -> AlVal {
          if (al_has(ataken, nm) && (!(st_m == int64_t{0}))) {
            const auto ar = al_get(ataken, nm);
            const auto ov = al_map_get_or(clo_astin, ar, int64_t{0});
            const auto nv2 = (ov | st_m);
            if (nv2 == ov) {
              return clo_astin;
            } else {
              return al_put(clo_astin, ar, nv2);
            }
          } else {
            return clo_astin;
          }
        }();
        const auto cs_wl = al_if(al_has(al_at_c<3>(wmeta), nm), [&]() { return al_cons(nm, al_map_get_or(callers, nm, nullptr)); }, [&]() { return al_map_get_or(callers, nm, nullptr); });
        const auto [qb1, inq2] = xav_a64_sa_wl_enq(cs_wl, al_at_c<4>(wmeta), qb, inq1);
        const auto [qb2, inq3] = [&]() -> std::tuple<AlVal, AlVal> {
          if (((!(cg1 == clo_gen)) || (!(cs1 == clo_stin)) || (!(al_eq(ca1, clo_astin)))) &&
            al_is_pair(icall_ls)) {
            return xav_a64_sa_wl_enq(icall_ls, al_at_c<4>(wmeta), qb1, inq2);
          } else {
            return std::make_tuple(qb1, inq2);
          }
        }();
        return xav_a64_sa_wl(
          qf1,
          qb2,
          inq3,
          cfgm,
          callers,
          al_put(sums, nm, nv),
          cg1,
          cs1,
          ca1,
          mv_sets,
          rmv_m,
          icall_ls,
          fpfns,
          ataken,
          order,
          wmeta,
          al_fx_sub(fuel, int64_t{1})
        );
      }
    }
  }
}

/// Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, XaiStrSet, XaiStrSet, AlMap, bool, XaiStrIntMap, std::vector<AlVal>> xav_a64_sa_collect(std::vector<AlVal> cfgs, AlMap cfgm, std::vector<AlVal> adr_fns, XaiStrSet icalls, XaiStrSet fpfns, AlMap ataken, bool ext_clo, XaiStrIntMap t5p, XaiStrSet ro_set, XaiStrSet selfrec, XaiStrSet wr_set) {
  if (al_list_empty(cfgs)) {
    return std::make_tuple(adr_fns, icalls, fpfns, ataken, ext_clo, t5p, std::vector<AlVal>{ro_set, selfrec, wr_set});
  } else {
    const auto c = al_head(cfgs);
    const auto cfg = al_tail(c);
    if (!al_is_pair(cfg)) {
      return xav_a64_sa_collect(
        al_tail(cfgs),
        cfgm,
        adr_fns,
        icalls,
        fpfns,
        ataken,
        ext_clo,
        t5p,
        ro_set,
        selfrec,
        wr_set
      );
    } else {
      const auto nm = al_head(c);
      const auto tk = xav_a64_sa_t5_pred_kind(cfg);
      const auto [fl, at1, ex1] = xav_a64_sa_scan_fn(
        al_nth(int64_t{0}, cfg),
        int64_t{0},
        al_len(al_nth(int64_t{0}, cfg)),
        int64_t{0},
        nm,
        cfgm,
        ataken,
        ext_clo
      );
      return xav_a64_sa_collect(
        al_tail(cfgs),
        cfgm,
        al_if(((fl & int64_t{1}) == int64_t{0}), [&]() { return adr_fns; }, [&]() { return al_cons(nm, adr_fns); }),
        al_if(((fl & int64_t{2}) == int64_t{0}), [&]() { return icalls; }, [&]() { return al_put(icalls, nm, true); }),
        al_if(((fl & int64_t{4}) == int64_t{0}), [&]() { return fpfns; }, [&]() { return al_put(fpfns, nm, true); }),
        at1,
        al_truthy(ex1),
        al_if((tk == int64_t{0}), [&]() { return t5p; }, [&]() { return al_put(t5p, nm, tk); }),
        al_if(((fl & int64_t{72}) == int64_t{72}), [&]() { return al_put(ro_set, nm, true); }, [&]() { return ro_set; }),
        al_if(((fl & int64_t{16}) == int64_t{0}), [&]() { return selfrec; }, [&]() { return al_put(selfrec, nm, true); }),
        al_if(((fl & int64_t{32}) == int64_t{0}), [&]() { return wr_set; }, [&]() { return al_put(wr_set, nm, true); })
      );
    }
  }
}

/// Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
/// per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
[[nodiscard]] std::vector<AlVal> xav_a64_build_sa_ret(std::vector<AlVal> cfgs, AlMap cfgm, std::vector<AlVal> mv_sets, XaiStrIntMap rmv_m, std::vector<AlVal> mir_fns, auto lmod) {
  const auto [adr_fns, icalls, fpfns0, ataken, ext_clo, t5p, sets3] = xav_a64_sa_collect(
    cfgs,
    cfgm,
    {},
    AlMap{},
    AlMap{},
    {},
    false,
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{}
  );
  const auto ro_set = al_at_c<0>(sets3);
  const auto selfrec = al_at_c<1>(sets3);
  const auto wr_set = al_at_c<2>(sets3);
  if (al_is_null(adr_fns) && (!al_truthy(ext_clo))) {
    return std::vector<AlVal>{
      AlMap{},
      int64_t{0},
      icalls,
      fpfns0,
      int64_t{0},
      AlMap{},
      t5p,
      ro_set,
      nullptr,
      AlMap{},
    };
  } else {
    const auto [order0, callers] = xav_a64_cg_order_callers(cfgs, cfgm);
    const auto xlens = xav_a64_build_xstr_lens(mir_fns, lmod, ro_set);
    const auto icall_ls = al_map_keys(icalls);
    const auto [order, need] = xav_a64_sa_prune_order(
      order0,
      adr_fns,
      callers,
      cfgm,
      icalls,
      icall_ls,
      ataken,
      ext_clo
    );
    const auto wmeta = std::vector<AlVal>{xlens, ro_set, wr_set, selfrec, need};
    const auto fp_seeds = al_if((al_len(fpfns0) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_append(al_map_keys(fpfns0), icall_ls); });
    const auto fpfns1 = xav_list_fold(
      [=](XaiStrSet acc, auto nm) -> XaiStrSet {
        return al_put(acc, nm, true);
      },
      fpfns0,
      fp_seeds
    );
    const auto fpfns = al_if(al_list_empty(fp_seeds), [&]() { return fpfns1; }, [&]() { return xav_a64_sa_fp_bfs(fp_seeds, nullptr, callers, fpfns1); });
    const auto inq0 = xav_list_fold(
      [=](XaiStrSet acc, auto nm) -> XaiStrSet {
        return al_put(acc, nm, true);
      },
      AlMap{},
      order
    );
    const auto cg0 = al_if(al_truthy(ext_clo), [&]() { return al_at_c<0>(xav_a64_sa_top_sum(int64_t{255})); }, [&]() { return int64_t{0}; });
    const auto cs0 = (al_truthy(ext_clo) ? int64_t{1023} : int64_t{0});
    const auto ca0 = al_if(al_truthy(ext_clo), [&]() { return al_put(AlMap{}, int64_t{-1}, int64_t{1023}); }, [&]() { return AlMap{}; });
    const auto [sums, clo_gen, clo_stin, clo_astin] = xav_a64_sa_wl(
      order,
      {},
      inq0,
      cfgm,
      callers,
      {},
      cg0,
      cs0,
      ca0,
      mv_sets,
      rmv_m,
      icall_ls,
      fpfns,
      ataken,
      order,
      wmeta,
      al_fx_add(int64_t{256}, al_fx_mul(int64_t{32}, xav_list_len(order)))
    );
    const auto has_tco = al_or(
      (!((clo_gen & int64_t{1099511627776LL}) == int64_t{0})),
      [&]() -> AlVal {
        return al_map_fold([=](bool b, [[maybe_unused]] auto _k, std::vector<AlVal> v) -> bool {
          return (b || (!((al_at_c<0>(v) & int64_t{1099511627776LL}) == int64_t{0})));
        }, nullptr, sums);
      }
    );
    return std::vector<AlVal>{
      sums,
      clo_gen,
      icalls,
      fpfns,
      clo_stin,
      clo_astin,
      t5p,
      ro_set,
      has_tco,
      xlens,
    };
  }
}

/// Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
/// the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
/// to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
[[nodiscard]] int64_t xav_a64_call_sa_pack(std::vector<AlVal> ins, std::vector<AlVal> st, std::vector<AlVal> ctx) {
  const auto op = al_head(ins);
  const auto sa_info = al_at_c<9>(ctx);
  const auto sums = al_at_c<0>(sa_info);
  const auto clo_gen = al_at_c<1>(sa_info);
  if (al_eq(op, al_sym("blr"))) {
    return clo_gen;
  } else {
    const auto tgt = xav_i1(ins);
    if (!al_is_str(tgt)) {
      return clo_gen;
    } else if (al_equal(tgt, "rt_call_clo") ||
      al_equal(tgt, "rt_b_funcall") ||
      al_equal(tgt, "rt_b_apply")) {
      return clo_gen;
    } else if (al_truthy(xav_str_starts_with_p(tgt, "rt_"))) {
      const auto pm = xav_a64_rt_sa_pass_mask(tgt);
      const auto sa_all = ((al_at_c<25>(st) & int64_t{1073741823}) | al_shr(al_at_c<25>(st), int64_t{30}));
      if ((!(pm == int64_t{0})) && (!((sa_all & pm) == int64_t{0}))) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else {
      const auto sv = al_map_get_or(sums, tgt, nullptr);
      const auto fsa_cs = (al_at_c<28>(st) & int64_t{4294902015LL});
      const auto fp_keep = al_if(((!(fsa_cs == int64_t{0})) && (!(al_has(al_at_c<3>(sa_info), tgt)))), [&]() { return al_shl(fsa_cs, int64_t{8}); }, [&]() { return int64_t{0}; });
      if (al_is_null(sv)) {
        return fp_keep;
      } else {
        const auto sa_raw = al_at_c<25>(st);
        const auto t5_trap = (al_map_get_or(al_at_c<6>(sa_info), tgt, int64_t{0}) == int64_t{2});
        const auto sa_hi = al_if(al_truthy(t5_trap), [&]() { return (al_shr(sa_raw, int64_t{30}) & int64_t{1073741822}); }, [&]() { return al_shr(sa_raw, int64_t{30}); });
        const auto sa8 = (((sa_raw & int64_t{1073741823}) | sa_hi) & int64_t{255});
        const auto fin = ((fsa_cs == int64_t{0}) ? int64_t{0} : int64_t{256});
        const auto tcin = [&]() -> AlVal {
          if (al_truthy(xav_a64_tcf_hits_rd_p(
            al_at_c<24>(st),
            al_if((al_len(sv) >= int64_t{8}), [&]() { return (al_at_c<7>(sv) & int64_t{8589934591LL}); }, [&]() { return int64_t{8589934591LL}; })
          ))) {
            return int64_t{512};
          } else {
            return int64_t{0};
          }
        }();
        const auto in10 = (sa8 | (fin | tcin));
        const auto x1_gen_only = [&]() -> AlVal {
          if ((!((al_at_c<0>(sv) & int64_t{2}) == int64_t{0})) &&
            (((al_shr(al_at_c<1>(sv), int64_t{10}) & int64_t{1023}) & in10) == int64_t{0})) {
            return int64_t{2199023255552LL};
          } else {
            return int64_t{0};
          }
        }();
        const auto x0_hi = [&]() -> AlVal {
          if ((!((al_at_c<0>(sv) & int64_t{1}) == int64_t{0})) &&
            (((al_at_c<1>(sv) & int64_t{1023}) & in10) == int64_t{0}) &&
            ((al_at_c<0>(sv) & int64_t{2199023255552LL}) == int64_t{0})) {
            return int64_t{8796093022208LL};
          } else {
            return int64_t{0};
          }
        }();
        const auto x1_hi = [&]() -> AlVal {
          if ((!(x1_gen_only == int64_t{0})) &&
            ((al_at_c<0>(sv) & int64_t{4398046511104LL}) == int64_t{0})) {
            return int64_t{4398046511104LL};
          } else {
            return int64_t{0};
          }
        }();
        return (x0_hi | (x1_hi | (x1_gen_only | (fp_keep | (xav_a64_sa_eval_sum(sv, in10) & int64_t{1152914907537080319LL})))));
      }
    }
  }
}

