// [Alien pure view (cpp) | 216 fns, 0 structs | 0 effectful]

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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlMap xav_a64_csp_op_atoms(std::vector<AlVal> v, int64_t i, int64_t n, AlMap m);
[[nodiscard]] AlMap xav_a64_csp_atoms(auto x, AlMap m);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ends(std::vector<AlVal> sv, int64_t i, int64_t nb, int64_t n, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_blk_ranges(std::vector<AlVal> sv, std::vector<AlVal> ev, int64_t b, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_succ_list(std::vector<AlVal> v, std::vector<AlVal> sv, std::vector<AlVal> ev, std::vector<AlVal> bo, AlMap lm, AlVal jl, int64_t b, int64_t nb, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_br_table(std::vector<AlVal> v, int64_t j, int64_t s, AlVal jl);
[[nodiscard]] AlMap xav_a64_csp_preds(std::vector<AlVal> su, int64_t b, int64_t nb, AlMap pm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_jt_lbls(AlVal x, std::vector<AlVal> acc);
[[nodiscard]] AlVal xav_a64_csp_edge_path(std::vector<AlVal> ax, int64_t x, int64_t bid, int64_t fuel);
[[nodiscard]] bool xav_a64_csp_lbls_only_p(std::vector<AlVal> v, int64_t s, int64_t e);
[[nodiscard]] int64_t xav_a64_csp_edges_to(std::vector<AlVal> es, int64_t bid, int64_t k);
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
[[nodiscard]] bool xav_a64_csp_arena_uw_push_p(std::vector<AlVal> v, int64_t j);
[[nodiscard]] bool xav_a64_csp_sp_push_p(std::vector<AlVal> ins);
[[nodiscard]] int64_t xav_a64_csp_first_stale(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base);
[[nodiscard]] int64_t xav_a64_csp_first_clob(std::vector<AlVal> st, int64_t m, int64_t r, int64_t lim, int64_t base);
[[nodiscard]] std::optional<std::string> xav_a64_csp_check_run(std::vector<AlVal> v, int64_t j, int64_t e, std::vector<AlVal> st, std::vector<AlVal> cx, std::vector<AlVal> ax, AlMap bstart, std::vector<AlVal> k, int64_t s);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_range(int64_t s, int64_t e, std::vector<AlVal> acc);
[[nodiscard]] bool xav_a64_csp_addr_chain_p(std::vector<AlVal> v, int64_t j, int64_t ri, int64_t r);
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, AlMap hm);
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
[[nodiscard]] AlMap xav_a64_csp_gc_names(AlMap eqv, auto af, AlMap air_fix, AlMap fix_vecs);
[[nodiscard]] AlMap xav_a64_csp_val_roots(AlMap eqv, auto vt);
[[nodiscard]] AlMap xav_a64_csp_eqv(auto af, AlMap al);
[[nodiscard]] AlMap xav_a64_csp_canon_defs(AlMap dm, AlMap eqv);
[[nodiscard]] bool xav_a64_csp_in_own_p(AlMap hm, std::vector<AlVal> ds, int64_t j);
[[nodiscard]] bool xav_a64_csp_live_root_p(AlMap live, AlMap al, std::string nm);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_call_fact(auto af, std::vector<AlVal> r);
[[nodiscard]] std::string xav_a64_csp_root(AlMap al, std::string nm, int64_t k);
[[nodiscard]] AlMap xav_a64_csp_dup_starts(std::vector<AlVal> ov, int64_t j, int64_t n, AlMap m);
[[nodiscard]] AlMap xav_a64_csp_bstarts(std::vector<AlVal> af, AlMap hm);
[[nodiscard]] bool xav_a64_xq_bkt_scan_p(AlMap s, int64_t adj, int64_t bkt, int64_t end);
[[nodiscard]] AlMap xav_a64_fv_sm_scan(AlMap sm, int64_t bkt, int64_t end, AlMap acc);
[[nodiscard]] AlVal xav_t2_drop_pc_loop(auto ks, auto tmap);
[[nodiscard]] AlVal xav_t2_air_us_wl(auto bmap, auto in_m, auto wl, auto succs_fn, int64_t steps);
[[nodiscard]] std::tuple<AlVal, AlVal> xav_t2_air_us_succs(auto succs, auto out_us, auto in_m, auto wl);
[[nodiscard]] AlVal xav_t2_air_pc_wl(auto bmap, auto seeds, auto in_m, auto wl, auto writes_fn, auto succs_fn, int64_t steps);
[[nodiscard]] std::tuple<AlVal, AlVal> xav_t2_air_pc_succs(auto succs, auto out_pc, auto seeds, auto in_m, auto wl);
[[nodiscard]] AlMap xav_a64_csp_entry_fix_filt(std::vector<AlVal> af, AlMap eqv, int64_t bid, int64_t fuel, AlMap skip, AlMap m);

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
      al_truthy(xav_a64_csp_br_p(al_at(v, i))),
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
      nullptr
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
    const auto s1 = al_if((al_truthy(xav_a64_csp_uncond_p(li)) || (al_fx_add(b, int64_t{1}) >= nb)), [&]() { return nullptr; }, [&]() { return al_list(al_fx_add(b, int64_t{1})); });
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
      return xav_a64_csp_rename(s1, pairs, gcs);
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
          const auto acc0 = al_if(al_truthy(fixnump(kw)), [&]() { return al_cons(al_if((!(sl == int64_t{-1})), [&]() { return al_cons(sl, al_cons(al_cons(al_sym("k"), kw), al_cons(al_sym("w"), tp))); }, [&]() { return al_cons(al_cons(al_sym("k"), kw), al_cons(al_sym("w"), tp)); }), acc); }, [&]() { return acc; });
          if ((!(sl == int64_t{-1})) && al_has(al_at_c<8>(ax), tp)) {
            const auto gt = al_get(al_at_c<8>(ax), tp);
            const auto ck = [&]() -> AlVal {
              if (al_eq(gt, al_sym("tag0"))) {
                return al_sym("c0");
              } else if (al_eq(gt, al_sym("b1"))) {
                return al_sym("cf");
              } else {
                return al_sym("c");
              }
            }();
            const auto a1 = al_cons(al_cons(sl, al_cons(al_cons(ck, al_at_c<8>(ax)), al_cons(al_sym("w"), tp))), al_cons(al_cons(sl, al_cons(al_cons(al_sym("v"), fa), al_cons(al_sym("v"), tp))), al_cons(al_cons(sl, al_cons(al_cons(al_sym("w"), fa), al_cons(al_sym("w"), tp))), acc0)));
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
        } else if (al_is_pair(al_head(as)) &&
          al_eq(al_head(al_head(as)), al_sym("i")) &&
          al_is_pair(al_tail(al_head(as))) &&
          al_truthy(fixnump(al_head(al_tail(al_head(as)))))) {
          const auto al = al_at_c<3>(ax);
          const auto pty = al_tail(al_head(ps));
          const auto n = al_head(al_tail(al_head(as)));
          const auto kw = [&]() -> AlVal {
            if (al_equal(pty, "val")) {
              const auto s = al_shl(n, int64_t{3});
              if (al_shr(s, int64_t{3}) == n) {
                return s;
              } else {
                return nullptr;
              }
            } else if (al_truthy(al_member(pty, sexp("i64", "i32", "i16", "i8", "b1")))) {
              return n;
            } else {
              return nullptr;
            }
          }();
          const auto tp = xav_a64_csp_root(al, al_head(al_head(ps)), int64_t{16});
          const auto sl = al_map_get_or(al_at_c<6>(ax), al_head(al_head(ps)), int64_t{-1});
          const auto a0 = al_if((uniq && al_truthy(fixnump(kw))), [&]() { return al_cons(al_cons(al_cons(al_sym("k"), kw), al_cons(al_sym("w"), tp)), acc); }, [&]() { return acc; });
          if ((!(sl == int64_t{-1})) && al_truthy(fixnump(kw))) {
            return al_cons(al_cons(sl, al_cons(al_cons(al_sym("k"), kw), al_cons(al_sym("v"), tp))), a0);
          } else {
            return a0;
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
        const auto r = al_if((bid >= int64_t{0}), [&]() { return xav_a64_csp_edge_mov_sync(r0, v, cfg, p, al_at_c<8>(ax)); }, [&]() { return r0; });
        if (al_is_null(acc)) {
          return r;
        } else {
          return xav_a64_csp_st_join(acc, r, al_at_c<8>(ax));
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
        al_vec_from_list(xav_a64_csp_map_list(ins, al_fx_sub(nb, int64_t{1}), nullptr, nullptr)),
        al_vec_from_list(xav_a64_csp_map_list(outs, al_fx_sub(nb, int64_t{1}), nullptr, nullptr)),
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
      if ((!al_is_null(o0)) && al_truthy(xav_a64_csp_st_eq_p(o, o0))) {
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
  } else if (!(al_truthy(xav_a64_csp_xstore_p(op)) &&
    ((al_fx_sub(int64_t{0}, al_head(fs)) & int64_t{7}) == int64_t{0}))) {
    return al_cat("@", al_str(i), ": ", al_str(op), " writes a raw, partial or misaligned word into the GC slot footprint");
  } else {
    const auto bad = xav_list_fold(
      [=](AlVal acc, auto w) -> AlVal {
        if ((!al_is_null(acc)) || (!(al_truthy(xav_a64_csp_in_fp_p(al_head(w), nn))))) {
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
      al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), nullptr)),
      al_cons(al_fx_add(lo, int64_t{8}), xav_a64_csp_gtok(st, xav_i2(ins), nullptr)),
    };
  } else {
    return std::vector<AlVal>{al_cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), nullptr))};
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
  if (al_truthy(xav_a64_csp_frame_tok_p(x))) {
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
        return (acc || al_truthy(xav_a64_csp_tok_has_p(al_at(st, r), name)));
      },
      nullptr,
      regs
    )) ||
    al_truthy(al_map_fold([=](bool acc, int64_t k, auto t1) -> bool {
      return (acc || (al_truthy(xav_a64_csp_tok_has_p(t1, name)) && al_truthy(ok_w(k))));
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
              (!(al_truthy(xav_a64_csp_gc_safe_p(al_at(st, sl), gcs)))))) &&
          (!(xav_a64_csp_held_p(
            st,
            al_head(nt),
            sexp(int64_t{19}, int64_t{20}, int64_t{21}, int64_t{22}),
            [=](int64_t k) -> bool {
              return al_truthy(xav_a64_csp_in_fp_p(k, nn));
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
    } else if (xav_a64_csp_arena_uw_push_p(v, j)) {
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

/// True when `v[j]` is one of the 5 `stp-pre` saves of the exact 13-instruction `h.catch-ret` `rt_arena_unwind_to`
/// save/restore bracket (xav-a64-arena-uw-bracket-p): `stp-pre`/`ldp-post` preserves any clobbered tokens verbatim.
// local
[[nodiscard]] bool xav_a64_csp_arena_uw_push_p(std::vector<AlVal> v, int64_t j) {
  const auto n = al_len(v);
  return ((j >= int64_t{0}) &&
    (j < n) &&
    al_eq(al_head(al_at(v, j)), al_sym("stp-pre")) &&
    (al_truthy(xav_a64_arena_uw_bracket_p(v, j, n)) ||
      ((j >= int64_t{1}) && al_truthy(xav_a64_arena_uw_bracket_p(v, al_fx_sub(j, int64_t{1}), n))) ||
      ((j >= int64_t{2}) && al_truthy(xav_a64_arena_uw_bracket_p(v, al_fx_sub(j, int64_t{2}), n))) ||
      ((j >= int64_t{3}) && al_truthy(xav_a64_arena_uw_bracket_p(v, al_fx_sub(j, int64_t{3}), n))) ||
      ((j >= int64_t{4}) && al_truthy(xav_a64_arena_uw_bracket_p(v, al_fx_sub(j, int64_t{4}), n)))));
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
                    return al_cat("@", al_str(j), ": load of ", (al_truthy(xav_a64_csp_in_fp_p(lw, nn)) ? "a GC" : "a raw"), " frame slot [x29 - ", al_str(al_fx_sub(int64_t{0}, lw)), "] that no store on some path to it writes");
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
  return ((al_truthy(xav_a64_csp_cut_p(ins)) && (!xav_a64_csp_mv_cut_p(ins))) ||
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
  } else if (al_truthy(xav_a64_csp_in_fp_p(off, nn))) {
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
    const auto area_ok = al_if(al_truthy(val_p), [&]() { return xav_a64_csp_in_fp_p(off, nn); }, [&]() { return (al_fx_add(off, int64_t{8}) <= al_fx_mul(int64_t{-8}, al_fx_add(nn, int64_t{1}))); });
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
        (!(al_truthy(xav_a64_csp_eligible_p(prep, af, al_nth(int64_t{1}, o), al_nth(int64_t{2}, o)))))) {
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
          al_truthy(xav_a64_csp_eligible_p(prep, af, al_nth(int64_t{1}, o), al_nth(int64_t{2}, o)))) {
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
          if (al_is_pair(m) &&
            al_truthy(xav_a64_csp_eligible_p(prep, af, bid, idx)) &&
            (!(al_has(sm, al_head(m))))) {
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
  if (al_truthy(xav_a64_csp_dup_anchor_p(a))) {
    return xav_a64_csp_dup_anchor_err(af, v, ov, nm, ds, a, hm);
  } else {
    return xav_a64_csp_main_anchor_err(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm);
  }
}

/// Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
/// a duplicate range of the value's AIR instruction (or of the immediately following block terminator when `pi` is an
/// `l.*.ovf`/`l.*.c` fused into it), which is no call or identity copy, result position 0, and writes register LOC.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_dup_anchor_err(std::vector<AlVal> af, std::vector<AlVal> v, std::vector<AlVal> ov, std::string nm, std::vector<AlVal> ds, std::vector<AlVal> a, AlMap hm) {
  const auto j = al_nth(int64_t{1}, a);
  const auto ow = al_if(((j >= int64_t{0}) && (j < al_len(v))), [&]() { return al_at(ov, j); }, [&]() { return nullptr; });
  const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds));
  const auto slot = xav_a64_csp_loc_slot(al_nth(int64_t{3}, a));
  if (!(al_is_vec(ow) &&
    al_equal(al_at_c<2>(ow), "dup") &&
    (al_at_c<0>(ow) == al_nth(int64_t{0}, ds)) &&
    ((al_at_c<1>(ow) == al_nth(int64_t{1}, ds)) ||
      (al_is_pair(pi) &&
        al_truthy(al_member(al_nth(int64_t{1}, pi), sexp("l.add.ovf", "l.sub.ovf", "l.mul.ovf", "l.add.c", "l.sub.c"))) &&
        (al_at_c<1>(ow) == al_fx_add(al_nth(int64_t{1}, ds), int64_t{1})) &&
        (al_at_c<1>(ow) == al_len(al_at_c<6>(al_at(al_at_c<10>(af), al_nth(int64_t{0}, ds))))) &&
        xav_a64_csp_fused_into_p(
          hm,
          v,
          al_nth(int64_t{0}, ds),
          al_nth(int64_t{1}, ds),
          al_at_c<1>(ow)
        ))))) {
    return al_cat("duplicate def anchor of ", nm, " lies outside the duplicates of its AIR instruction");
  } else if (al_is_null(pi) ||
    al_truthy(xav_a64_csp_call_op_p(al_nth(int64_t{1}, pi))) ||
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
  } else if (al_truthy(xav_a64_csp_call_op_p(op)) && (al_nth(int64_t{2}, ds) == int64_t{0})) {
    if (al_equal(xav_a64_csp_alist_v(
        path,
        al_map_get_or(bound, xav_a64_csp_pk(al_nth(int64_t{0}, ds), al_nth(int64_t{1}, ds)), nullptr)
      ), al_cons(j, path)) &&
      al_equal(loc, (al_truthy(fp_p) ? "d0" : "x0"))) {
      return std::nullopt;
    } else {
      return al_cat("def of call result ", nm, " is not its machine call writing ", (al_truthy(fp_p) ? "d0" : "x0"));
    }
  } else if (al_truthy(xav_a64_csp_call_op_p(op)) &&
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
    al_equal(xav_a64_csp_uses(pi, nullptr), al_list(src)) &&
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
                      al_equal(al_nth(int64_t{1}, w), xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, al_nth(int64_t{2}, d)))));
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
                      xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, al_nth(int64_t{2}, d))),
                      al_or(
                        xav_a64_csp_dup_anchor_p(a),
                        [&]() -> AlVal {
                          return xav_a64_csp_in_own_p(
                            hm,
                            al_narrow<std::vector<AlVal>>(al_get(dsites, al_nth(int64_t{0}, d))),
                            al_nth(int64_t{1}, a)
                          );
                        }
                      )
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
      if (al_truthy(xav_a64_csp_call_op_p(al_nth(int64_t{1}, pi)))) {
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
        tj,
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
            al_is_null(xav_a64_csp_uses(pi, nullptr)) &&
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

/// Group scalar constant values in `consts` (`nm -> fixnum-word`) by exact machine word `cw -> ((v . root) ...)`
/// so CSE-shared identical `h.const` registers (`nil`, `t`, fixnum) match equivalent constant `l.select` arms.
// local
[[nodiscard]] AlMap xav_a64_csp_const_groups(AlMap consts, AlMap eqv) {
  return al_map_fold([=](AlMap m, std::string nm, auto cw) -> AlMap {
    if (al_truthy(fixnump(cw))) {
      const auto it = al_cons(al_sym("v"), xav_a64_csp_root(eqv, nm, int64_t{16}));
      const auto cur = al_map_get_or(m, cw, nullptr);
      if (al_truthy(al_member(it, cur))) {
        return m;
      } else {
        return al_put(m, cw, al_cons(it, cur));
      }
    } else {
      return m;
    }
  }, AlMap{}, consts);
}

/// Spec list `((v . root) ...)` / `((k . word) ...)` for one `l.select` arm `arg`, or nil for non-scalar constants.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lsel_arm_specs(auto arg, AlMap eqv, AlMap consts, AlMap cgrp) {
  if (al_is_null(arg)) {
    return al_cons(al_cons(al_sym("k"), int64_t{7}), al_map_get_or(cgrp, int64_t{7}, nullptr));
  } else if (al_eq(arg, true)) {
    return al_cons(al_cons(al_sym("k"), int64_t{15}), al_map_get_or(cgrp, int64_t{15}, nullptr));
  } else if (al_is_sym(arg)) {
    const auto v = xav_a64_csp_atom(arg);
    const auto r = xav_a64_csp_root(eqv, v, int64_t{16});
    if (al_has(consts, v)) {
      const auto cw = al_get(consts, v);
      if (al_truthy(fixnump(cw))) {
        return al_cons(al_cons(al_sym("k"), cw), al_map_get_or(cgrp, cw, al_list(al_cons(al_sym("v"), r))));
      } else {
        return {};
      }
    } else {
      return std::vector<AlVal>{al_cons(al_sym("v"), r)};
    }
  } else if (al_is_pair(arg) &&
    al_equal(xav_a64_csp_head(arg), "i") &&
    al_truthy(fixnump(al_nth(int64_t{1}, arg))) &&
    (al_nth(int64_t{1}, arg) >= int64_t{-35184372088832LL}) &&
    (al_nth(int64_t{1}, arg) <= int64_t{35184372088831LL})) {
    const auto cw = al_shl(al_nth(int64_t{1}, arg), int64_t{3});
    return al_cons(al_cons(al_sym("k"), cw), al_map_get_or(cgrp, cw, nullptr));
  } else {
    return {};
  }
}

/// Map `root -> arm-specs` for heap-pointer `val`-typed `l.select` instructions in `af` with trackable arm operands.
// local
[[nodiscard]] AlMap xav_a64_csp_lsel_map(std::vector<AlVal> af, AlMap eqv, AlMap gcs, AlMap consts) {
  const auto cgrp = xav_a64_csp_const_groups(consts, eqv);
  return xav_list_fold(
    [=](AlMap m, auto b) -> AlMap {
      return xav_list_fold(
        [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
          const auto ds = al_nth(int64_t{0}, pi);
          const auto args = al_nth(int64_t{2}, pi);
          if (al_equal(al_nth(int64_t{1}, pi), "l.select") &&
            al_is_pair(ds) &&
            al_is_null(al_tail(ds)) &&
            (xav_list_len(args) == int64_t{3})) {
            const auto rt = xav_a64_csp_root(eqv, al_head(al_head(ds)), int64_t{16});
            if (!(al_truthy(al_member(al_map_get_or(gcs, rt, nullptr), sexp(true, al_sym("tag0")))))) {
              return m2;
            } else {
              const auto s1 = xav_a64_csp_lsel_arm_specs(al_nth(int64_t{1}, args), eqv, consts, cgrp);
              const auto s2 = xav_a64_csp_lsel_arm_specs(al_nth(int64_t{2}, args), eqv, consts, cgrp);
              if (al_list_empty(s1) || al_list_empty(s2)) {
                return m2;
              } else {
                return al_put(m2, rt, al_append(s1, s2));
              }
            }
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

/// Refine `r` (and unmodified inputs of a preceding `orr-r`, skipping pure stores) to tag0, honoring GPR write mask `wr`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_tag0_pair_wr(std::vector<AlVal> st, std::vector<AlVal> v, int64_t ps, int64_t idx, int64_t r, int64_t wr, AlMap gcs) {
  const auto s1 = xav_a64_csp_refine_tag0(st, r, gcs);
  const auto j0 = [&]() -> AlVal {
    if ((idx > al_fx_add(ps, int64_t{1})) &&
      al_truthy(al_member(al_head(al_at(v, al_fx_sub(idx, int64_t{1}))), sexp(al_sym("stur-x"), al_sym("str-x"), al_sym("stp-off"))))) {
      return al_fx_sub(idx, int64_t{2});
    } else {
      return al_fx_sub(idx, int64_t{1});
    }
  }();
  if (j0 >= ps) {
    const auto p2 = al_at(v, j0);
    if (al_eq(al_head(p2), al_sym("orr-r")) &&
      al_equal(xav_i1(p2), r) &&
      al_truthy(fixnump(xav_i2(p2))) &&
      al_truthy(fixnump(xav_i3(p2)))) {
      const auto a = xav_i2(p2);
      const auto b = xav_i3(p2);
      const auto s2 = al_if(((a >= int64_t{0}) && (a < int64_t{31}) && ((wr & xav_bit(a)) == int64_t{0})), [&]() { return xav_a64_csp_refine_tag0(s1, a, gcs); }, [&]() { return s1; });
      if ((b >= int64_t{0}) && (b < int64_t{31}) && ((wr & xav_bit(b)) == int64_t{0})) {
        return xav_a64_csp_refine_tag0(s2, b, gcs);
      } else {
        return s2;
      }
    } else {
      return s1;
    }
  } else {
    return s1;
  }
}

/// Refine unmodified register copies of `src` created before an in-place `(and-bm src src 0 2)` at `idx` (`k` down to `ps`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_inplace_copies(std::vector<AlVal> st, std::vector<AlVal> v, int64_t ps, int64_t k, int64_t src, int64_t wr, AlMap gcs) {
  if (k < ps) {
    return st;
  } else {
    const auto ins = al_at(v, k);
    const auto op = al_head(ins);
    const auto wm = xav_a64_gpr_write_mask(ins);
    if (al_truthy(al_member(op, sexp(al_sym("bl"), al_sym("blr"), al_sym("hvc"), al_sym("smc"), al_sym("svc"))))) {
      return st;
    } else if (al_eq(op, al_sym("mov-rr")) &&
      al_equal(xav_i2(ins), src) &&
      al_truthy(fixnump(xav_i1(ins))) &&
      (xav_i1(ins) >= int64_t{0}) &&
      (xav_i1(ins) < int64_t{31}) &&
      (!(xav_i1(ins) == src))) {
      const auto d = xav_i1(ins);
      const auto s1 = al_if(((wr & xav_bit(d)) == int64_t{0}), [&]() { return xav_a64_csp_refine_tag0(st, d, gcs); }, [&]() { return st; });
      return xav_a64_csp_refine_inplace_copies(
        s1,
        v,
        ps,
        al_fx_sub(k, int64_t{1}),
        src,
        (wr | wm),
        gcs
      );
    } else if (al_eq(op, al_sym("mov-rr")) &&
      al_equal(xav_i1(ins), src) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      (xav_i2(ins) >= int64_t{0}) &&
      (xav_i2(ins) < int64_t{31}) &&
      (!(xav_i2(ins) == src))) {
      const auto s = xav_i2(ins);
      if ((wr & xav_bit(s)) == int64_t{0}) {
        return xav_a64_csp_refine_tag0(st, s, gcs);
      } else {
        return st;
      }
    } else if (al_eq(op, al_sym("mov-rr")) && al_equal(xav_i1(ins), src) && al_equal(xav_i2(ins), src)) {
      return xav_a64_csp_refine_inplace_copies(st, v, ps, al_fx_sub(k, int64_t{1}), src, wr, gcs);
    } else if (!((wm & xav_bit(src)) == int64_t{0})) {
      return st;
    } else {
      return xav_a64_csp_refine_inplace_copies(
        st,
        v,
        ps,
        al_fx_sub(k, int64_t{1}),
        src,
        (wr | wm),
        gcs
      );
    }
  }
}

/// Scan backward in basic block `v[ps, idx]` for `(and-bm r src 0 2)` defining `r` before a zero-branch on `r`,
/// tracking GPRs written after the candidate in `wr` (stopping on calls or any other write to `r`); if found and
/// `src` was not overwritten in `(idx, branch)`, refine `src` (and unmodified `orr-r` inputs or pre-clobber copies) to `tag0`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_refine_and_bm_zero(std::vector<AlVal> st, std::vector<AlVal> v, int64_t ps, int64_t idx, int64_t r, int64_t wr, AlMap gcs) {
  if ((idx < ps) || (r < int64_t{0}) || (r >= int64_t{31})) {
    return st;
  } else {
    const auto ins = al_at(v, idx);
    const auto op = al_head(ins);
    if (al_truthy(al_member(op, sexp(al_sym("bl"), al_sym("blr"), al_sym("hvc"), al_sym("smc"), al_sym("svc"))))) {
      return st;
    } else if (al_eq(op, al_sym("and-bm")) &&
      al_equal(xav_i1(ins), r) &&
      al_truthy(fixnump(xav_i2(ins))) &&
      al_equal(xav_i3(ins), int64_t{0}) &&
      al_equal(xav_i4(ins), int64_t{2})) {
      const auto src = xav_i2(ins);
      if ((src >= int64_t{0}) && (src < int64_t{31}) && ((wr & xav_bit(src)) == int64_t{0})) {
        const auto s1 = xav_a64_csp_refine_tag0_pair_wr(st, v, ps, idx, src, wr, gcs);
        if (src == r) {
          return xav_a64_csp_refine_inplace_copies(s1, v, ps, al_fx_sub(idx, int64_t{1}), src, wr, gcs);
        } else {
          return s1;
        }
      } else {
        return st;
      }
    } else {
      const auto wm = xav_a64_gpr_write_mask(ins);
      if (!((wm & xav_bit(r)) == int64_t{0})) {
        return st;
      } else {
        return xav_a64_csp_refine_and_bm_zero(st, v, ps, al_fx_sub(idx, int64_t{1}), r, (wr | wm), gcs);
      }
    }
  }
}

/// Token abstract interpretation entry point (A-CSP-2..6) for one entry.
// local
[[nodiscard]] std::optional<std::string> xav_a64_csp_tokens(std::vector<AlVal> prep, auto af, std::vector<AlVal> v, AlMap cm, [[maybe_unused]] AlMap sm, auto b, [[maybe_unused]] AlMap bound, AlMap dm, int64_t nn, std::vector<AlVal> fent, [[maybe_unused]] std::vector<AlVal> sp, AlMap al) {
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
  const auto gcs = xav_a64_csp_gc_names(
    eqv,
    af,
    al_at_c<7>(prep),
    al_if((al_len(prep) >= int64_t{9}), [&]() { return al_at_c<8>(prep); }, [&]() { return AlMap{}; })
  );
  const auto consts = al_if(al_is_vec(af), [&]() { return xav_a64_csp_consts(al_narrow<std::vector<AlVal>>(af)); }, [&]() { return AlMap{}; });
  const auto cdm0 = xav_a64_csp_canon_defs(
    al_if(al_has(dm, int64_t{-2}), [&]() { return al_del(dm, int64_t{-2}); }, [&]() { return dm; }),
    eqv
  );
  const auto cdm = al_if(al_is_vec(af), [&]() { return xav_a64_csp_dup_val_defs(af, v, ov, eqv, cdm0, int64_t{0}, n); }, [&]() { return cdm0; });
  const auto smap = al_if(al_is_vec(af), [&]() { return xav_a64_csp_lsel_map(al_narrow<std::vector<AlVal>>(af), eqv, gcs, consts); }, [&]() { return AlMap{}; });
  const auto cx0 = std::vector<AlVal>{
    cdm,
    facts,
    al_if(al_is_vec(af), [&]() { return al_at_c<3>(af); }, [&]() { return nullptr; }),
    nn,
    AlMap{},
    al_if(al_is_vec(af), [&]() { return xav_a64_csp_raw_roots(al_narrow<std::vector<AlVal>>(af), cm, ov, eqv, gcs); }, [&]() { return AlMap{}; }),
    gcs,
    smap,
  };
  const auto li = al_if(al_is_vec(af), [&]() { return xav_a64_csp_live_in(af); }, [&]() { return nullptr; });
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
    consts,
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
    xav_a64_csp_pro_map(v, int64_t{0}, n, nullptr, int64_t{-1}, int64_t{-1}),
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
        al_sym("v-mov"),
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

/// Mark `call`/`call.u`/`call.rt` destination lanes `dsts[i]` whose lane `i < 8` is proven fixnum in `air-fix` / `rt-fix` as `tag0`.
// local
[[nodiscard]] AlMap xav_a64_csp_call_tag0(AlMap eqv, std::vector<AlVal> dsts, int64_t i, int64_t cm, AlMap m) {
  if ((!al_is_pair(dsts)) || (i >= int64_t{8}) || (cm == int64_t{0})) {
    return m;
  } else {
    const auto d = al_head(dsts);
    const auto hit = (al_is_pair(d) &&
      al_is_str(al_head(d)) &&
      al_equal(al_tail(d), "val") &&
      (!((cm & xav_bit(i)) == int64_t{0})));
    return xav_a64_csp_call_tag0(
      eqv,
      al_tail(dsts),
      al_fx_add(i, int64_t{1}),
      cm,
      al_if(al_truthy(hit), [&]() { return al_put(m, xav_a64_csp_root(eqv, al_head(d), int64_t{16}), al_sym("tag0")); }, [&]() { return m; })
    );
  }
}

/// Extract `(i K)` immediate integer from AIR operand `op`, or `-1` when not a non-negative `(i K)`.
// local
[[nodiscard]] int64_t xav_a64_csp_fv_imm(auto op) {
  if (al_is_pair(op) &&
    al_equal(xav_a64_csp_head(op), "i") &&
    al_truthy(fixnump(al_nth(int64_t{1}, op))) &&
    (al_nth(int64_t{1}, op) >= int64_t{0})) {
    return al_nth(int64_t{1}, op);
  } else {
    return int64_t{-1};
  }
}

/// True when `lhs-r` equals `idx-r + delta` (directly when `delta == 0`, or via `l.add` of `(i delta)` in `defs`).
// local
[[nodiscard]] bool xav_a64_csp_fv_idx_match_p(std::string lhs_r, std::string idx_r, int64_t delta, AlMap eqv, AlMap defs) {
  if (delta == int64_t{0}) {
    return al_equal(lhs_r, idx_r);
  } else {
    const auto pi = al_map_get_or(defs, lhs_r, nullptr);
    return (al_is_pair(pi) &&
      al_equal(al_nth(int64_t{1}, pi), "l.add") &&
      (xav_list_len(al_nth(int64_t{2}, pi)) == int64_t{2}) &&
      al_truthy([&]() -> AlVal {
        const auto a0 = al_nth(int64_t{0}, al_nth(int64_t{2}, pi));
        const auto a1 = al_nth(int64_t{1}, al_nth(int64_t{2}, pi));
        return ((al_is_sym(a0) &&
            al_equal(xav_a64_csp_root(eqv, al_str(a0), int64_t{16}), idx_r) &&
            (xav_a64_csp_fv_imm(a1) == delta)) ||
          (al_is_sym(a1) &&
            al_equal(xav_a64_csp_root(eqv, al_str(a1), int64_t{16}), idx_r) &&
            (xav_a64_csp_fv_imm(a0) == delta)));
      }()));
  }
}

/// Extract `(list vec-root lhs-root scale)` if `cond-r` is `(l.ult lhs (l.load i64 v 3) [<< 3])` for `v` in `fv-vars`, else nil.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fv_guard(std::string cond_r, AlMap eqv, AlMap defs, AlMap fv_vars) {
  const auto pi = al_map_get_or(defs, cond_r, nullptr);
  if (!(al_is_pair(pi) &&
    al_equal(al_nth(int64_t{1}, pi), "l.ult") &&
    (xav_list_len(al_nth(int64_t{2}, pi)) == int64_t{2}) &&
    al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, pi))) &&
    al_is_sym(al_nth(int64_t{1}, al_nth(int64_t{2}, pi))))) {
    return {};
  } else {
    const auto lhs_r = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, pi))), int64_t{16});
    const auto rhs_r = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{1}, al_nth(int64_t{2}, pi))), int64_t{16});
    const auto rp = al_map_get_or(defs, rhs_r, nullptr);
    const auto sh3 = (al_is_pair(rp) &&
      al_equal(al_nth(int64_t{1}, rp), "l.shl") &&
      (xav_list_len(al_nth(int64_t{2}, rp)) == int64_t{2}) &&
      al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, rp))) &&
      (xav_a64_csp_fv_imm(al_nth(int64_t{1}, al_nth(int64_t{2}, rp))) == int64_t{3}));
    const auto lp = al_if(al_truthy(sh3), [&]() { return al_map_get_or(defs, xav_a64_csp_root(eqv, al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, rp))), int64_t{16}), nullptr); }, [&]() { return rp; });
    if (al_is_pair(lp) &&
      al_equal(al_nth(int64_t{1}, lp), "l.load") &&
      (xav_list_len(al_nth(int64_t{2}, lp)) == int64_t{3}) &&
      al_equal(al_nth(int64_t{0}, al_nth(int64_t{2}, lp)), sexp(al_sym("type"), al_sym("i64"))) &&
      al_is_sym(al_nth(int64_t{1}, al_nth(int64_t{2}, lp))) &&
      (xav_a64_csp_fv_imm(al_nth(int64_t{2}, al_nth(int64_t{2}, lp))) == int64_t{3})) {
      const auto vr = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{1}, al_nth(int64_t{2}, lp))), int64_t{16});
      if (al_has(fv_vars, vr)) {
        return std::vector<AlVal>{vr, lhs_r, (al_truthy(sh3) ? int64_t{1} : int64_t{8})};
      } else {
        return {};
      }
    } else {
      return {};
    }
  }
}

/// Mark proven elements of immutable all-fixnum `(data NAME vec #(...))` literals (`rt_b_vec_ref`, in-bounds `l.load`,
/// and unique-pred `l.ult`-guarded 8-byte-aligned `l.loadx`) as `tag0` in `m`.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_tag0(std::vector<AlVal> af, AlMap eqv, AlMap fix_vecs, AlMap m) {
  if (al_len(fix_vecs) == int64_t{0}) {
    return m;
  } else {
    const auto fv_vars = xav_list_fold(
      [=](AlMap acc, auto b) -> AlMap {
        return xav_list_fold(
          [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
            const auto ds = al_nth(int64_t{0}, pi);
            const auto args = al_nth(int64_t{2}, pi);
            if (al_equal(al_nth(int64_t{1}, pi), "h.const") &&
              al_is_pair(ds) &&
              al_is_null(al_tail(ds)) &&
              al_is_pair(al_head(ds)) &&
              al_equal(al_tail(al_head(ds)), "val") &&
              (xav_list_len(args) == int64_t{1}) &&
              al_is_pair(al_head(args)) &&
              al_equal(xav_a64_csp_head(al_head(args)), "data") &&
              (xav_list_len(al_head(args)) == int64_t{2})) {
              const auto dn = xav_a64_csp_atom(al_nth(int64_t{1}, al_head(args)));
              if (al_has(fix_vecs, dn)) {
                return al_put(m2, xav_a64_csp_root(eqv, al_head(al_head(ds)), int64_t{16}), al_get(fix_vecs, dn));
              } else {
                return m2;
              }
            } else {
              return m2;
            }
          },
          acc,
          al_at_c<3>(b)
        );
      },
      AlMap{},
      al_at_c<1>(af)
    );
    if (al_len(fv_vars) == int64_t{0}) {
      return m;
    } else {
      const auto defs = xav_list_fold(
        [=](AlMap acc, auto b) -> AlMap {
          return xav_list_fold(
            [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
              const auto ds = al_nth(int64_t{0}, pi);
              if (al_is_pair(ds) &&
                al_is_null(al_tail(ds)) &&
                al_is_pair(al_head(ds)) &&
                al_equal(xav_a64_csp_root(eqv, al_head(al_head(ds)), int64_t{16}), al_head(al_head(ds)))) {
                return al_put(m2, al_head(al_head(ds)), pi);
              } else {
                return m2;
              }
            },
            acc,
            al_at_c<3>(b)
          );
        },
        AlMap{},
        al_at_c<1>(af)
      );
      const auto pcnt = xav_list_fold(
        [=](AlMap acc, auto b) -> AlMap {
          return xav_list_fold(
            [=](AlMap m2, auto e) -> AlMap {
              return al_put(m2, al_head(e), al_fx_add(al_map_get_or(m2, al_head(e), int64_t{0}), int64_t{1}));
            },
            acc,
            al_at(al_at_c<7>(af), al_at_c<0>(b))
          );
        },
        AlMap{},
        al_at_c<1>(af)
      );
      const auto tbr = xav_list_fold(
        [=](AlMap acc, auto b) -> AlMap {
          const auto term = al_at_c<4>(b);
          const auto es = al_at(al_at_c<7>(af), al_at_c<0>(b));
          if (al_is_pair(term) &&
            al_equal(al_nth(int64_t{1}, term), "br") &&
            (xav_list_len(es) == int64_t{2}) &&
            al_is_pair(al_nth(int64_t{2}, term)) &&
            al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, term))) &&
            (!(al_head(al_nth(int64_t{0}, es)) == al_head(al_nth(int64_t{1}, es))))) {
            return al_put(acc, al_head(al_nth(int64_t{0}, es)), xav_a64_csp_root(eqv, al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, term))), int64_t{16}));
          } else {
            return acc;
          }
        },
        AlMap{},
        al_at_c<1>(af)
      );
      return xav_list_fold(
        [=](AlMap acc, auto b) -> AlMap {
          const auto bid = al_at_c<0>(b);
          const auto gd = [&]() -> AlVal {
            if ((bid > int64_t{0}) &&
              (al_map_get_or(pcnt, bid, int64_t{0}) == int64_t{1}) &&
              al_has(tbr, bid)) {
              return xav_a64_csp_fv_guard(al_narrow<std::string>(al_get(tbr, bid)), eqv, defs, fv_vars);
            } else {
              return nullptr;
            }
          }();
          return xav_list_fold(
            [=](AlMap m2, std::vector<AlVal> pi) -> AlMap {
              const auto ds = al_nth(int64_t{0}, pi);
              const auto op = al_nth(int64_t{1}, pi);
              const auto args = al_nth(int64_t{2}, pi);
              if (!(al_is_pair(ds) &&
                al_is_null(al_tail(ds)) &&
                al_is_pair(al_head(ds)) &&
                al_equal(al_tail(al_head(ds)), "val"))) {
                return m2;
              } else {
                const auto dr = xav_a64_csp_root(eqv, al_head(al_head(ds)), int64_t{16});
                if (al_equal(op, "call.rt") &&
                  al_equal(xav_a64_csp_callee(args), "rt_b_vec_ref") &&
                  (xav_list_len(args) == int64_t{3}) &&
                  al_is_sym(al_nth(int64_t{1}, args)) &&
                  al_has(fv_vars, xav_a64_csp_root(eqv, al_str(al_nth(int64_t{1}, args)), int64_t{16}))) {
                  return al_put(m2, dr, al_sym("tag0"));
                } else if (al_equal(op, "l.load") &&
                  (xav_list_len(args) == int64_t{3}) &&
                  al_equal(al_nth(int64_t{0}, args), sexp(al_sym("type"), al_sym("val"))) &&
                  al_is_sym(al_nth(int64_t{1}, args))) {
                  const auto vr = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{1}, args)), int64_t{16});
                  const auto off = xav_a64_csp_fv_imm(al_nth(int64_t{2}, args));
                  if (al_has(fv_vars, vr) &&
                    (off >= int64_t{11}) &&
                    ((al_fx_sub(off, int64_t{11}) & int64_t{7}) == int64_t{0}) &&
                    (al_shr(al_fx_sub(off, int64_t{11}), int64_t{3}) < al_get(fv_vars, vr))) {
                    return al_put(m2, dr, al_sym("tag0"));
                  } else {
                    return m2;
                  }
                } else if (al_equal(op, "l.loadx") &&
                  al_is_pair(gd) &&
                  (xav_list_len(args) == int64_t{5}) &&
                  al_equal(al_nth(int64_t{0}, args), sexp(al_sym("type"), al_sym("val"))) &&
                  al_is_sym(al_nth(int64_t{1}, args)) &&
                  al_is_sym(al_nth(int64_t{2}, args))) {
                  const auto vr = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{1}, args)), int64_t{16});
                  const auto ir = xav_a64_csp_root(eqv, al_str(al_nth(int64_t{2}, args)), int64_t{16});
                  const auto sc = xav_a64_csp_fv_imm(al_nth(int64_t{3}, args));
                  const auto off = xav_a64_csp_fv_imm(al_nth(int64_t{4}, args));
                  const auto dlt = al_if((sc == int64_t{1}), [&]() { return al_fx_sub(off, int64_t{11}); }, [&]() { return al_shr(al_fx_sub(off, int64_t{11}), int64_t{3}); });
                  if (al_equal(vr, al_nth(int64_t{0}, gd)) &&
                    (sc == al_nth(int64_t{2}, gd)) &&
                    (off >= int64_t{11}) &&
                    ((al_fx_sub(off, int64_t{11}) & int64_t{7}) == int64_t{0}) &&
                    ((sc == int64_t{8}) || al_eq(al_map_get_or(m2, ir, nullptr), al_sym("tag0"))) &&
                    xav_a64_csp_fv_idx_match_p(al_nth(int64_t{1}, gd), ir, dlt, eqv, defs)) {
                    return al_put(m2, dr, al_sym("tag0"));
                  } else {
                    return m2;
                  }
                } else {
                  return m2;
                }
              }
            },
            acc,
            al_at_c<3>(b)
          );
        },
        m,
        al_at_c<1>(af)
      );
    }
  }
}

/// GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
/// value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
/// `l.fix.word` of a tag-0 word, a verified-GFP fixnum call result (`air-fix`), a proven fixnum-vector element, or a
/// declared fixnum (xav-a64-csp-fix-names).
// local
[[nodiscard]] AlMap xav_a64_csp_gc_names(AlMap eqv, auto af, AlMap air_fix, AlMap fix_vecs) {
  if (al_is_vec(af)) {
    const auto m0 = xav_a64_csp_tag0_prop(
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
                const auto op = al_nth(int64_t{1}, pi);
                const auto dsts = al_nth(int64_t{0}, pi);
                if (al_is_pair(dsts) &&
                  al_is_pair(al_head(dsts)) &&
                  ((al_equal(op, "l.fix.word") &&
                      al_truthy(xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "tag0"))) ||
                    al_truthy(xav_a64_csp_air_tag0_p(pi)))) {
                  return al_put(m2, xav_a64_csp_root(eqv, al_head(al_head(dsts)), int64_t{16}), al_sym("tag0"));
                } else if (al_is_pair(dsts) && al_truthy(al_member(op, sexp("call", "call.u")))) {
                  const auto cm = al_map_get_or(air_fix, xav_a64_csp_callee(al_nth(int64_t{2}, pi)), int64_t{0});
                  if (cm > int64_t{0}) {
                    return xav_a64_csp_call_tag0(eqv, dsts, int64_t{0}, cm, m2);
                  } else {
                    return m2;
                  }
                } else if (al_is_pair(dsts) &&
                  al_equal(op, "call.rt") &&
                  al_truthy(xav_a64_gc_rt_fix_ret_p(xav_a64_csp_callee(al_nth(int64_t{2}, pi))))) {
                  return xav_a64_csp_call_tag0(eqv, dsts, int64_t{0}, int64_t{1}, m2);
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
    const auto m1 = xav_a64_csp_fv_tag0(al_narrow<std::vector<AlVal>>(af), eqv, fix_vecs, m0);
    if (al_eq(m1, m0)) {
      return m0;
    } else {
      return xav_a64_csp_tag0_prop(af, eqv, m1, int64_t{2});
    }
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
            const auto vs = xav_a64_csp_uses(pi, nullptr);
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
    const auto pi = xav_a64_csp_air_ins(af, al_nth(int64_t{1}, o), al_nth(int64_t{2}, o));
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

/// True when `op` is any AArch64 FP/SIMD store opcode (fixed-offset, pair, or register-indexed).
// local
[[nodiscard]] bool xav_a64_xq_fp_st_p(auto op) {
  return (al_truthy(xav_a64_fp_store_op_p(op)) ||
    al_eq(op, al_sym("str-rd")) ||
    al_eq(op, al_sym("str-rs")) ||
    al_eq(op, al_sym("str-rq")));
}

/// Collect all jump-table target labels across every `(tbl-lbl tgt ...)` entry in `jtbls`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_jtbl_all_lbls(std::vector<AlVal> jtbls) {
  return xav_list_fold(
    [=](std::vector<AlVal> a, auto jt) -> std::vector<AlVal> {
      if (al_is_pair(jt) && al_is_pair(al_tail(jt))) {
        return al_append(a, al_tail(jt));
      } else {
        return a;
      }
    },
    nullptr,
    jtbls
  );
}

/// Decode any AArch64 load instruction into `(values is-ld is-fp r1 r2 base lo hi)` (`lo > hi` for indexed/atomic loads).
// local
[[nodiscard]] std::tuple<bool, bool, int64_t, int64_t, int64_t, int64_t, int64_t> xav_a64_xq_load_info(std::vector<AlVal> ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("ldr-x"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, false, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{8}));
  } else if (al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldrsw-x"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, false, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{4}));
  } else if (al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldrsh-x"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, false, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{2}));
  } else if (al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldrsb-x"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, false, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{1}));
  } else if (al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("ldp-post"))) {
    const auto o = al_fx_mul(int64_t{8}, xav_i4(ins));
    return std::make_tuple(true, false, xav_i1(ins), xav_i2(ins), xav_i3(ins), o, al_fx_add(o, int64_t{16}));
  } else if (al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("ldr-d"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, true, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{8}));
  } else if (al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("ldr-s"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, true, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{4}));
  } else if (al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("ldr-q"))) {
    const auto o = xav_i3(ins);
    return std::make_tuple(true, true, xav_i1(ins), int64_t{-1}, xav_i2(ins), o, al_fx_add(o, int64_t{16}));
  } else if (al_equal(xar_case_k, al_sym("ldp-d-off"))) {
    const auto o = al_fx_mul(int64_t{8}, xav_i4(ins));
    return std::make_tuple(true, true, xav_i1(ins), xav_i2(ins), xav_i3(ins), o, al_fx_add(o, int64_t{16}));
  } else if (al_equal(xar_case_k, al_sym("ldp-q-off"))) {
    const auto o = al_fx_mul(int64_t{16}, xav_i4(ins));
    return std::make_tuple(true, true, xav_i1(ins), xav_i2(ins), xav_i3(ins), o, al_fx_add(o, int64_t{32}));
  } else if (al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx")) || al_equal(xar_case_k, al_sym("ldar-x")) || al_equal(xar_case_k, al_sym("ldar-w")) || al_equal(xar_case_k, al_sym("ldar-h")) || al_equal(xar_case_k, al_sym("ldar-b")) || al_equal(xar_case_k, al_sym("ldaxr-x")) || al_equal(xar_case_k, al_sym("ldaxr-w")) || al_equal(xar_case_k, al_sym("ldaxr-h")) || al_equal(xar_case_k, al_sym("ldaxr-b"))) {
    return std::make_tuple(true, false, xav_i1(ins), int64_t{-1}, xav_i2(ins), int64_t{1}, int64_t{0});
  } else if (al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq"))) {
    return std::make_tuple(true, true, xav_i1(ins), int64_t{-1}, xav_i2(ins), int64_t{1}, int64_t{0});
  } else {
    return std::make_tuple(false, false, int64_t{-1}, int64_t{-1}, int64_t{-1}, int64_t{0}, int64_t{0});
  }
}

/// True when `ins` explicitly zeroes its GPR destination (`sub-r`/`eor-r` with identical sources).
// local
[[nodiscard]] bool xav_a64_xq_zero_g_p(std::vector<AlVal> ins) {
  const auto op = al_head(ins);
  return ((al_eq(op, al_sym("sub-r")) || al_eq(op, al_sym("eor-r"))) &&
    al_equal(xav_i2(ins), xav_i3(ins)));
}

/// True when `ins` explicitly zeroes its FP/SIMD destination (`v-eor` with identical sources).
// local
[[nodiscard]] bool xav_a64_xq_zero_f_p(std::vector<AlVal> ins) {
  return (al_eq(al_head(ins), al_sym("v-eor")) &&
    al_truthy(((xav_list_len(ins) == int64_t{4}) ? al_equal(xav_i2(ins), xav_i3(ins)) : al_equal(xav_i3(ins), xav_i4(ins)))));
}

/// True when `vrm` reads `x29`, `sp`, or any GPR currently tracked in frame-alias map `fa`.
// local
[[nodiscard]] bool xav_a64_xq_fa_reads_p(int64_t vrm, AlMap fa) {
  return ((!((vrm & int64_t{2684354560LL}) == int64_t{0})) ||
    al_truthy(al_map_fold([=](bool a, int64_t k, [[maybe_unused]] auto _v) -> bool {
      return (a || (!((vrm & xav_bit(k)) == int64_t{0})));
    }, nullptr, fa)));
}

/// Set or delete every GPR `r .. 28` in `fa` whose bit appears in `gwm` (`unk` writes `99999900`, else deletes).
// local
[[nodiscard]] AlMap xav_a64_xq_fa_wmask(AlMap fa, int64_t gwm, int64_t r, bool unk) {
  if ((gwm == int64_t{0}) || (r >= int64_t{29})) {
    return fa;
  } else if (!((gwm & xav_bit(r)) == int64_t{0})) {
    return xav_a64_xq_fa_wmask(
      [&]() -> AlVal {
        if (unk) {
          return al_put(fa, r, int64_t{99999900});
        } else if (al_has(fa, r)) {
          return al_del(fa, r);
        } else {
          return fa;
        }
      }(),
      gwm,
      al_fx_add(r, int64_t{1}),
      unk
    );
  } else {
    return xav_a64_xq_fa_wmask(fa, gwm, al_fx_add(r, int64_t{1}), unk);
  }
}

/// Advance frame-alias map `fa` (`gpr -> exact x29 offset`, or `99999900` for unknown frame/sp alias) across `ins`.
// local
[[nodiscard]] AlMap xav_a64_xq_step_fa(std::vector<AlVal> ins, AlMap fa) {
  const auto op = al_head(ins);
  if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
    return al_map_fold([=](AlMap m, int64_t k, auto v) -> AlMap {
      if (k < int64_t{19}) {
        return m;
      } else {
        return al_put(m, k, v);
      }
    }, AlMap{}, fa);
  } else if (al_eq(op, al_sym("mov-rr")) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    (xav_i1(ins) >= int64_t{0}) &&
    (xav_i1(ins) < int64_t{29})) {
    const auto rd = xav_i1(ins);
    const auto rs = xav_i2(ins);
    if (al_equal(rs, int64_t{29})) {
      return al_put(fa, rd, int64_t{0});
    } else if (al_equal(rs, int64_t{31})) {
      return al_put(fa, rd, int64_t{99999900});
    } else if (al_truthy(fixnump(rs)) && al_has(fa, rs)) {
      return al_put(fa, rd, al_get(fa, rs));
    } else if (al_has(fa, rd)) {
      return al_del(fa, rd);
    } else {
      return fa;
    }
  } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12"))) {
        return true;
      } else {
        return nullptr;
      }
    }()) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    (xav_i1(ins) >= int64_t{0}) &&
    (xav_i1(ins) < int64_t{29}) &&
    al_truthy(fixnump(xav_i3(ins)))) {
    const auto rd = xav_i1(ins);
    const auto rs = xav_i2(ins);
    const auto raw = al_if((al_eq(op, al_sym("add-i12")) || al_eq(op, al_sym("sub-i12"))), [&]() { return al_shl(xav_i3(ins), int64_t{12}); }, [&]() { return xav_i3(ins); });
    const auto d = al_if((al_eq(op, al_sym("sub-i")) || al_eq(op, al_sym("sub-i12"))), [&]() { return al_fx_sub(int64_t{0}, raw); }, [&]() { return raw; });
    if (al_equal(rs, int64_t{29})) {
      return al_put(fa, rd, d);
    } else if (al_equal(rs, int64_t{31})) {
      return al_put(fa, rd, int64_t{99999900});
    } else if (al_truthy(fixnump(rs)) && al_has(fa, rs)) {
      const auto ov = al_get(fa, rs);
      return al_put(fa, rd, al_if((ov == int64_t{99999900}), [&]() { return int64_t{99999900}; }, [&]() { return al_fx_add(ov, d); }));
    } else if (al_has(fa, rd)) {
      return al_del(fa, rd);
    } else {
      return fa;
    }
  } else {
    const auto gwm = xav_a64_gpr_write_mask(ins);
    if (gwm == int64_t{0}) {
      return fa;
    } else {
      return xav_a64_xq_fa_wmask(
        fa,
        gwm,
        int64_t{0},
        xav_a64_xq_fa_reads_p(xav_a64_gpr_val_read_mask(ins), fa)
      );
    }
  }
}

/// Monotone height-2 join of two frame-alias maps (`absent < exact-off < 99999900`), returning `(values changed? merged)`.
// local
[[nodiscard]] std::tuple<bool, AlMap> xav_a64_xq_fa_join(AlMap a, AlMap b) {
  const auto st = al_map_fold([=](AlPair acc, int64_t k, int64_t v) -> AlPair {
    const auto m = al_head(acc);
    if (!(al_has(m, k))) {
      return al_cons(al_put(m, k, v), true);
    } else if (al_get(m, k) == v) {
      return acc;
    } else if (al_get(m, k) == int64_t{99999900}) {
      return acc;
    } else {
      return al_cons(al_put(m, k, int64_t{99999900}), true);
    }
  }, al_cons(a, nullptr), b);
  return std::make_tuple(al_truthy(al_tail(st)), al_head(st));
}

/// True when `imap[i..n)` loads or addresses any static quote symbol (`xq_*`).
// local
[[nodiscard]] bool xav_a64_xq_has_p(std::vector<AlVal> imap, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    if ((al_eq(op, al_sym("adr-ldr-x")) ||
        al_eq(op, al_sym("adr-lbl")) ||
        al_eq(op, al_sym("adr-lbl-add"))) &&
      al_is_str(xav_i2(ins)) &&
      al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xq_"))) {
      return true;
    } else {
      return xav_a64_xq_has_p(imap, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Set or clear bit `r` (`0..29`) in static-quote GPR bitmask `g`.
// local
[[nodiscard]] int64_t xav_a64_xq_bset(int64_t g, auto r, bool on) {
  if (!(al_truthy(fixnump(r)) && (r >= int64_t{0}) && (r < int64_t{30}))) {
    return g;
  } else if (on) {
    return (g | xav_bit(r));
  } else {
    return (g & (xav_bit(r) ^ int64_t{-1}));
  }
}

/// True when GPR `r` (`0..29`) is marked as holding an immutable `xq_*` pointer in `g`.
// local
[[nodiscard]] bool xav_a64_xq_bit_p(int64_t g, auto r) {
  return (al_truthy(fixnump(r)) &&
    (r >= int64_t{0}) &&
    (r < int64_t{30}) &&
    (!((g & xav_bit(r)) == int64_t{0})));
}

/// Set or clear bit `r` (`0..31`) in FP static-quote bitmask `f`.
// local
[[nodiscard]] int64_t xav_a64_xq_fset(int64_t f, auto r, bool on) {
  if (!(al_truthy(fixnump(r)) && (r >= int64_t{0}) && (r < int64_t{32}))) {
    return f;
  } else if (on) {
    return (f | xav_bit(r));
  } else {
    return (f & (xav_bit(r) ^ int64_t{-1}));
  }
}

/// True when FP register `r` (`0..31`) is marked as holding an immutable `xq_*` pointer in `f`.
// local
[[nodiscard]] bool xav_a64_xq_fbit_p(int64_t f, auto r) {
  return (al_truthy(fixnump(r)) &&
    (r >= int64_t{0}) &&
    (r < int64_t{32}) &&
    (!((f & xav_bit(r)) == int64_t{0})));
}

/// Map `x29`/`x28`/`sp` base register to disjoint bucket band offset (`-1` for other bases).
// local
[[nodiscard]] int64_t xav_a64_xq_band(int64_t base) {
  if (base == int64_t{29}) {
    return int64_t{0};
  } else if (base == int64_t{28}) {
    return int64_t{10000000};
  } else if (base == int64_t{31}) {
    return int64_t{20000000};
  } else {
    return int64_t{-1};
  }
}

/// Map `x29`/`x28`/`sp` base register to its sticky wildcard taint key.
// local
[[nodiscard]] int64_t xav_a64_xq_sticky(int64_t base) {
  if (base == int64_t{29}) {
    return int64_t{99999901};
  } else if (base == int64_t{28}) {
    return int64_t{99999902};
  } else if (base == int64_t{31}) {
    return int64_t{99999903};
  } else {
    return int64_t{0};
  }
}

/// Mark or fully-clear 8-byte aligned buckets in `s` overlapping `[lo, hi)` under band `adj`.
// local
[[nodiscard]] AlMap xav_a64_xq_bkt_put(AlMap s, int64_t adj, int64_t lo, int64_t hi, int64_t bkt, int64_t end, bool on) {
  if (bkt > end) {
    return s;
  } else {
    const auto k = al_fx_add(adj, bkt);
    const auto s1 = [&]() -> AlVal {
      if (on) {
        return al_put(s, k, true);
      } else if ((lo <= bkt) && (hi >= al_fx_add(bkt, int64_t{8})) && al_has(s, k)) {
        return al_del(s, k);
      } else {
        return s;
      }
    }();
    return xav_a64_xq_bkt_put(s1, adj, lo, hi, al_fx_add(bkt, int64_t{8}), end, on);
  }
}

/// True when any key in `s` falls in the band of `base` (`29`, `28`, or `31`) or its sticky wildcard.
// local
[[nodiscard]] bool xav_a64_xq_band_any_p(AlMap s, int64_t base) {
  const auto st = xav_a64_xq_sticky(base);
  const auto lo = al_fx_sub(xav_a64_xq_band(base), int64_t{1000000});
  const auto hi = al_fx_add(xav_a64_xq_band(base), int64_t{1000000});
  return (al_has(s, st) ||
    al_truthy(al_map_fold([=](bool a, int64_t k, [[maybe_unused]] auto _v) -> bool {
      return (a || ((k >= lo) && (k < hi)));
    }, nullptr, s)));
}

/// True when reading `[lo, hi)` (`lo > hi` for wildcard offset) from `base` (`29`/`28`/`31`) hits any tainted slot in `s`.
// local
[[nodiscard]] bool xav_a64_xq_bkt_hit_p(AlMap s, int64_t base, int64_t lo, int64_t hi) {
  const auto adj = xav_a64_xq_band(base);
  const auto st = xav_a64_xq_sticky(base);
  if ((adj < int64_t{0}) || (al_len(s) == int64_t{0})) {
    return false;
  } else if (al_has(s, st)) {
    return true;
  } else if (lo > hi) {
    return xav_a64_xq_band_any_p(s, base);
  } else {
    return xav_a64_xq_bkt_scan_p(
      s,
      adj,
      (lo & int64_t{-8}),
      (al_fx_sub(hi, int64_t{1}) & int64_t{-8})
    );
  }
}

/// Loop checking buckets `bkt..end` (step 8) in `s` under band `adj`.
// local
[[nodiscard]] bool xav_a64_xq_bkt_scan_p(AlMap s, int64_t adj, int64_t bkt, int64_t end) {
  if (bkt > end) {
    return false;
  } else if (al_has(s, al_fx_add(adj, bkt))) {
    return true;
  } else {
    return xav_a64_xq_bkt_scan_p(s, adj, al_fx_add(bkt, int64_t{8}), end);
  }
}

/// Update spilled `x29`/`x28`/`sp` static-quote slot set `s` across `ins` (preserving partial overwrites, exact `x29` aliases, and `sp` shifts).
// local
[[nodiscard]] AlMap xav_a64_xq_step_stk(std::vector<AlVal> ins, int64_t g, int64_t f, AlMap fa, AlMap s) {
  const auto op = al_head(ins);
  const auto sp_mv = al_or(
    al_eq(op, al_sym("stp-pre")),
    [&]() -> AlVal {
      return al_or(
        al_eq(op, al_sym("ldp-post")),
        [&]() -> AlVal {
          return al_and(
            [&]() -> AlVal {
              const auto xar_case_k = op;
              if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12"))) {
                return true;
              } else {
                return nullptr;
              }
            }(),
            [&]() -> AlVal {
              return al_equal(xav_i1(ins), int64_t{31});
            }
          );
        }
      );
    }
  );
  const auto s0 = al_if((al_truthy(sp_mv) && xav_a64_xq_band_any_p(s, int64_t{31})), [&]() { return al_put(s, int64_t{99999903}, true); }, [&]() { return s; });
  const auto fp_st = xav_a64_xq_fp_st_p(op);
  const auto db = xav_a64_dyn_store_base(ins);
  if (db >= int64_t{0}) {
    const auto vt = (al_truthy(fp_st) ? xav_a64_xq_fbit_p(f, xav_i1(ins)) : (!((g & xav_a64_gpr_val_read_mask(ins)) == int64_t{0})));
    if (!al_truthy(vt)) {
      return s0;
    } else if (db == int64_t{28}) {
      return al_put(s0, int64_t{99999902}, true);
    } else if (db == int64_t{31}) {
      return al_put(s0, int64_t{99999903}, true);
    } else if ((db == int64_t{29}) || al_has(fa, db)) {
      return al_put(al_put(s0, int64_t{99999901}, true), int64_t{99999903}, true);
    } else {
      return s0;
    }
  } else {
    const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
    if (!al_truthy(is_st)) {
      return s0;
    } else {
      const auto adj0 = xav_a64_xq_band(base);
      const auto has_fa = ((adj0 < int64_t{0}) && al_has(fa, base));
      const auto fa_off = al_if(al_truthy(has_fa), [&]() { return al_get(fa, base); }, [&]() { return int64_t{99999900}; });
      const auto adj = al_if((al_truthy(has_fa) && (!(fa_off == int64_t{99999900}))), [&]() { return int64_t{0}; }, [&]() { return adj0; });
      const auto lo1 = al_if((al_truthy(has_fa) && (!(fa_off == int64_t{99999900}))), [&]() { return al_fx_add(lo, fa_off); }, [&]() { return lo; });
      const auto hi1 = al_if((al_truthy(has_fa) && (!(fa_off == int64_t{99999900}))), [&]() { return al_fx_add(hi, fa_off); }, [&]() { return hi; });
      const auto is_pair = (al_eq(op, al_sym("stp-off")) ||
        al_eq(op, al_sym("stp-d-off")) ||
        al_eq(op, al_sym("stp-q-off")) ||
        al_eq(op, al_sym("stp-pre")));
      const auto h1 = [&]() -> AlVal {
        if (al_truthy(fp_st)) {
          return xav_a64_xq_fbit_p(f, xav_i1(ins));
        } else if (al_truthy(is_pair)) {
          return xav_a64_xq_bit_p(g, xav_i1(ins));
        } else {
          return (!((g & xav_a64_gpr_val_read_mask(ins)) == int64_t{0}));
        }
      }();
      const auto h2 = [&]() -> AlVal {
        if (!al_truthy(is_pair)) {
          return nullptr;
        } else if (al_truthy(fp_st)) {
          return xav_a64_xq_fbit_p(f, xav_i2(ins));
        } else {
          return xav_a64_xq_bit_p(g, xav_i2(ins));
        }
      }();
      if (adj >= int64_t{0}) {
        if ((adj == int64_t{0}) && ((lo1 < int64_t{-900000}) || (hi1 >= int64_t{900000}))) {
          if (al_truthy(h1) || al_truthy(h2)) {
            return al_put(s0, int64_t{99999901}, true);
          } else {
            return s0;
          }
        } else if (al_truthy(is_pair)) {
          const auto w = (al_eq(op, al_sym("stp-q-off")) ? int64_t{16} : int64_t{8});
          const auto m = al_fx_add(lo1, w);
          const auto s1 = xav_a64_xq_bkt_put(
            s0,
            adj,
            lo1,
            m,
            (lo1 & int64_t{-8}),
            (al_fx_sub(m, int64_t{1}) & int64_t{-8}),
            al_truthy(h1)
          );
          return xav_a64_xq_bkt_put(
            s1,
            adj,
            m,
            hi1,
            (m & int64_t{-8}),
            (al_fx_sub(hi1, int64_t{1}) & int64_t{-8}),
            al_truthy(h2)
          );
        } else {
          return xav_a64_xq_bkt_put(
            s0,
            adj,
            lo1,
            hi1,
            (lo1 & int64_t{-8}),
            (al_fx_sub(hi1, int64_t{1}) & int64_t{-8}),
            al_truthy(h1)
          );
        }
      } else if ((al_truthy(h1) || al_truthy(h2)) && al_truthy(has_fa)) {
        return al_put(al_put(s0, int64_t{99999901}, true), int64_t{99999903}, true);
      } else {
        return s0;
      }
    }
  }
}

/// Check one instruction `ins` at `idx` for stores through `xq_*` pointers and advance `(values err g' f' fa' s')`.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, int64_t, AlMap, AlMap> xav_a64_xq_step_inst(std::vector<AlVal> ins, int64_t g, int64_t f, AlMap fa, AlMap s, std::string fn_name, int64_t idx) {
  const auto db = xav_a64_dyn_store_base(ins);
  const auto di = xav_a64_dyn_index(ins);
  if ((db >= int64_t{0}) && xav_a64_xq_bit_p(g, db)) {
    return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden store through immutable static quote pointer x", al_str(db)), g, f, fa, s);
  } else if ((db >= int64_t{0}) && (di >= int64_t{0}) && xav_a64_xq_bit_p(g, di)) {
    return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden store through immutable static quote pointer x", al_str(di)), g, f, fa, s);
  } else {
    const auto [is_st, base, _lo, _hi] = xav_a64_store_span(ins);
    if (al_truthy(is_st) && xav_a64_xq_bit_p(g, base)) {
      return std::make_tuple(al_cat(fn_name, "@", al_str(idx), ": forbidden store through immutable static quote pointer x", al_str(base)), g, f, fa, s);
    } else {
      const auto op = al_head(ins);
      const auto s1 = xav_a64_xq_step_stk(ins, g, f, fa, s);
      const auto fa1 = xav_a64_xq_step_fa(ins, fa);
      if (al_eq(op, al_sym("adr-ldr-x")) ||
        al_eq(op, al_sym("adr-lbl")) ||
        al_eq(op, al_sym("adr-lbl-add"))) {
        return std::make_tuple(std::nullopt, xav_a64_xq_bset(
          g,
          xav_i1(ins),
          (al_is_str(xav_i2(ins)) && al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xq_")))
        ), f, fa1, s1);
      } else if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
        return std::make_tuple(std::nullopt, (g & (int64_t{524287} ^ int64_t{-1})), (f & int64_t{65280}), fa1, s1);
      } else {
        const auto [is_ld, is_fp, r1, r2, lb, lo, hi] = xav_a64_xq_load_info(ins);
        if (al_truthy(is_ld)) {
          const auto w = (al_eq(op, al_sym("ldp-q-off")) ? int64_t{16} : int64_t{8});
          const auto has_fa = ((xav_a64_xq_band(lb) < int64_t{0}) && al_has(fa, lb));
          const auto fa_off = al_if(al_truthy(has_fa), [&]() { return al_get(fa, lb); }, [&]() { return int64_t{99999900}; });
          const auto fa_ex = al_and(has_fa, [&]() -> AlVal { return ((!(fa_off == int64_t{99999900})) && (lo <= hi)); });
          const auto eb = al_if(al_truthy(fa_ex), [&]() { return int64_t{29}; }, [&]() { return lb; });
          const auto elo = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(lo, fa_off); }, [&]() { return lo; });
          const auto ehi = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(hi, fa_off); }, [&]() { return hi; });
          const auto fa_unk = al_and(
            (!al_truthy(fa_ex)),
            [&]() -> AlVal {
              return al_and(
                al_or(
                  (lb == int64_t{31}),
                  [&]() -> AlVal {
                    return al_or(has_fa, [&]() -> AlVal { return ((di >= int64_t{0}) && al_has(fa, di)); });
                  }
                ),
                [&]() -> AlVal {
                  return (xav_a64_xq_band_any_p(s, int64_t{29}) || xav_a64_xq_band_any_p(s, int64_t{31}));
                }
              );
            }
          );
          const auto h1 = al_or(
            fa_unk,
            [&]() -> AlVal {
              return al_or(
                ((eb == int64_t{29}) && xav_a64_xq_band_any_p(s, int64_t{31})),
                [&]() -> AlVal {
                  return ((r2 >= int64_t{0}) ? xav_a64_xq_bkt_hit_p(s, eb, elo, al_fx_add(elo, w)) : xav_a64_xq_bkt_hit_p(s, eb, elo, ehi));
                }
              );
            }
          );
          const auto h2 = [&]() -> AlVal {
            if (r2 < int64_t{0}) {
              return nullptr;
            } else {
              return al_or(
                fa_unk,
                [&]() -> AlVal {
                  return al_or(
                    ((eb == int64_t{29}) && xav_a64_xq_band_any_p(s, int64_t{31})),
                    [&]() -> AlVal {
                      return xav_a64_xq_bkt_hit_p(s, eb, al_fx_add(elo, w), ehi);
                    }
                  );
                }
              );
            }
          }();
          if (al_truthy(is_fp)) {
            const auto f1 = xav_a64_xq_fset(f, r1, al_truthy(h1));
            return std::make_tuple(std::nullopt, g, al_if((r2 >= int64_t{0}), [&]() { return xav_a64_xq_fset(f1, r2, al_truthy(h2)); }, [&]() { return f1; }), fa1, s1);
          } else {
            const auto g1 = xav_a64_xq_bset(g, r1, al_truthy(h1));
            return std::make_tuple(std::nullopt, al_if((r2 >= int64_t{0}), [&]() { return xav_a64_xq_bset(g1, r2, al_truthy(h2)); }, [&]() { return g1; }), f, fa1, s1);
          }
        } else {
          const auto vrm = xav_a64_gpr_val_read_mask(ins);
          const auto fsm = xav_a64_fp_src_mask(ins);
          const auto gwm = xav_a64_gpr_write_mask(ins);
          const auto fdm = xav_a64_fp_dest_mask(ins);
          const auto taint = (((!xav_a64_xq_zero_g_p(ins)) && (!((g & vrm) == int64_t{0}))) ||
            ((!xav_a64_xq_zero_f_p(ins)) && (!((f & fsm) == int64_t{0}))));
          const auto g1 = [&]() -> AlVal {
            if (gwm == int64_t{0}) {
              return g;
            } else if (al_truthy(taint)) {
              return (g | (gwm & int64_t{1073741823}));
            } else {
              return (g & (gwm ^ int64_t{-1}));
            }
          }();
          const auto f1 = [&]() -> AlVal {
            if (fdm == int64_t{0}) {
              return f;
            } else if (al_truthy(taint)) {
              return (f | fdm);
            } else {
              return (f & (fdm ^ int64_t{-1}));
            }
          }();
          return std::make_tuple(std::nullopt, g1, f1, fa1, s1);
        }
      }
    }
  }
}

/// Step `xav-a64-xq-step-inst` over block instructions `imap[i..e)`.
// local
[[nodiscard]] std::tuple<std::optional<std::string>, int64_t, int64_t, AlMap, AlMap> xav_a64_xq_step_blk(std::vector<AlVal> imap, int64_t i, int64_t e, int64_t g, int64_t f, AlMap fa, AlMap s, std::string fn_name) {
  if (i >= e) {
    return std::make_tuple(std::nullopt, g, f, fa, s);
  } else {
    const auto [err, g1, f1, fa1, s1] = xav_a64_xq_step_inst(al_at(imap, i), g, f, fa, s, fn_name, i);
    if (!al_is_null(err)) {
      return std::make_tuple(err, g1, f1, fa1, s1);
    } else {
      return xav_a64_xq_step_blk(imap, al_fx_add(i, int64_t{1}), e, g1, f1, fa1, s1, fn_name);
    }
  }
}

/// Join `(vec g f fa s)` into block `bi` of `in-m` and push onto worklist `wl` when widened.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, AlMap> xav_a64_xq_push(int64_t bi, int64_t g, int64_t f, AlMap fa, AlMap s, std::vector<AlVal> wl, AlMap in_m) {
  if (!(al_has(in_m, bi))) {
    return std::make_tuple(al_cons(bi, wl), al_put(in_m, bi, std::vector<AlVal>{g, f, fa, s}));
  } else {
    const auto old = al_get(in_m, bi);
    const auto og = al_at_c<0>(old);
    const auto of = al_at_c<1>(old);
    const auto ofa = al_at_c<2>(old);
    const auto os = al_at_c<3>(old);
    const auto ng = (og | g);
    const auto nf = (of | f);
    const auto ns = al_map_fold([=](AlMap m, int64_t k, auto v) -> AlMap {
      return al_put(m, k, v);
    }, os, s);
    const auto [cfa, nfa] = xav_a64_xq_fa_join(ofa, fa);
    if ((ng == og) && (nf == of) && (!al_truthy(cfa)) && (al_len(ns) == al_len(os))) {
      return std::make_tuple(wl, in_m);
    } else {
      return std::make_tuple(al_cons(bi, wl), al_put(in_m, bi, std::vector<AlVal>{ng, nf, nfa, ns}));
    }
  }
}

/// Push every label in `lbls` onto `wl`/`in-m` for static-quote CFG analysis.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, AlMap> xav_a64_xq_push_lbls(std::vector<AlVal> lbls, int64_t g, int64_t f, AlMap fa, AlMap s, AlMap l2b, std::vector<AlVal> wl, AlMap in_m) {
  if (al_list_empty(lbls)) {
    return std::make_tuple(wl, in_m);
  } else {
    const auto ti = al_map_get_or(l2b, xav_lbl_key(al_head(lbls)), int64_t{-1});
    if (ti >= int64_t{0}) {
      const auto [w1, m1] = xav_a64_xq_push(ti, g, f, fa, s, wl, in_m);
      return xav_a64_xq_push_lbls(al_tail(lbls), g, f, fa, s, l2b, w1, m1);
    } else {
      return xav_a64_xq_push_lbls(al_tail(lbls), g, f, fa, s, l2b, wl, in_m);
    }
  }
}

/// Forward CFG worklist rejecting any store through a pointer derived from an immutable static quote (`xq_*`).
// local
[[nodiscard]] std::optional<std::string> xav_a64_xq_wl(std::vector<AlVal> wl, AlMap in_m, std::vector<AlVal> bmap, std::vector<AlVal> imap, AlMap l2b, std::vector<AlVal> jtbls, std::string fn_name, int64_t steps, int64_t lim) {
  if (al_list_empty(wl)) {
    return std::nullopt;
  } else if (steps > lim) {
    return al_cat(fn_name, ": static-quote store check exceeded worklist budget");
  } else {
    const auto bi = al_head(wl);
    const auto rest = al_tail(wl);
    const auto st = al_get(in_m, bi);
    const auto br = al_at(bmap, bi);
    const auto s = al_head(br);
    const auto e = al_tail(br);
    const auto [err, g1, f1, fa1, s1] = xav_a64_xq_step_blk(
      imap,
      s,
      e,
      al_at_c<0>(st),
      al_at_c<1>(st),
      al_at_c<2>(st),
      al_at_c<3>(st),
      fn_name
    );
    if (!al_is_null(err)) {
      return err;
    } else if (e <= s) {
      return xav_a64_xq_wl(
        rest,
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        fn_name,
        al_fx_add(steps, int64_t{1}),
        lim
      );
    } else {
      const auto last_ins = al_at(imap, al_fx_sub(e, int64_t{1}));
      const auto top = al_head(last_ins);
      if (al_eq(top, al_sym("ret")) || al_eq(top, al_sym("brk"))) {
        return xav_a64_xq_wl(
          rest,
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          fn_name,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else if (al_eq(top, al_sym("b")) || al_eq(top, al_sym("b-far"))) {
        const auto ti = al_map_get_or(l2b, xav_lbl_key(xav_i1(last_ins)), int64_t{-1});
        if (ti >= int64_t{0}) {
          const auto [w1, m1] = xav_a64_xq_push(ti, g1, f1, fa1, s1, rest, in_m);
          return xav_a64_xq_wl(
            w1,
            m1,
            bmap,
            imap,
            l2b,
            jtbls,
            fn_name,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        } else {
          return xav_a64_xq_wl(
            rest,
            in_m,
            bmap,
            imap,
            l2b,
            jtbls,
            fn_name,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        }
      } else if (al_eq(top, al_sym("br"))) {
        const auto lbls = xav_a64_jtbl_all_lbls(jtbls);
        if (al_list_empty(lbls)) {
          return al_cat(fn_name, ": indirect br without jump-table metadata");
        } else {
          const auto [w1, m1] = xav_a64_xq_push_lbls(lbls, g1, f1, fa1, s1, l2b, rest, in_m);
          return xav_a64_xq_wl(
            w1,
            m1,
            bmap,
            imap,
            l2b,
            jtbls,
            fn_name,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        }
      } else if (al_truthy([&]() -> AlVal {
        const auto xar_case_k = top;
        if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
        const auto tgt = al_if((al_eq(top, al_sym("tbz")) || al_eq(top, al_sym("tbnz"))), [&]() { return xav_i3(last_ins); }, [&]() { return xav_i2(last_ins); });
        const auto ti = al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1});
        const auto [w1, m1] = [&]() -> std::tuple<AlVal, AlVal> {
          if (ti >= int64_t{0}) {
            return xav_a64_xq_push(ti, g1, f1, fa1, s1, rest, in_m);
          } else {
            return std::make_tuple(rest, in_m);
          }
        }();
        const auto [w2, m2] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_fx_add(bi, int64_t{1}) < al_len(bmap)) {
            return xav_a64_xq_push(al_fx_add(bi, int64_t{1}), g1, f1, fa1, s1, w1, m1);
          } else {
            return std::make_tuple(w1, m1);
          }
        }();
        return xav_a64_xq_wl(
          w2,
          m2,
          bmap,
          imap,
          l2b,
          jtbls,
          fn_name,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else if (al_fx_add(bi, int64_t{1}) < al_len(bmap)) {
        const auto [w1, m1] = xav_a64_xq_push(al_fx_add(bi, int64_t{1}), g1, f1, fa1, s1, rest, in_m);
        return xav_a64_xq_wl(
          w1,
          m1,
          bmap,
          imap,
          l2b,
          jtbls,
          fn_name,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else {
        return xav_a64_xq_wl(
          rest,
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          fn_name,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      }
    }
  }
}

/// Verify one AArch64 MIR function never stores through an immutable `xq_*` static quote pointer.
// local
[[nodiscard]] std::optional<std::string> xav_a64_xq_store_err(std::vector<AlVal> fent, std::vector<AlVal> imap, auto cfg) {
  const auto n = al_len(imap);
  if (!(xav_a64_xq_has_p(imap, int64_t{0}, n))) {
    return std::nullopt;
  } else {
    const auto ix = [&]() -> AlVal {
      if (al_is_pair(cfg)) {
        return nullptr;
      } else {
        return xav_a64_index_loop(
          al_nth(int64_t{4}, fent),
          int64_t{0},
          int64_t{0},
          int64_t{0},
          nullptr,
          nullptr,
          AlMap{},
          AlMap{}
        );
      }
    }();
    const auto bmap = al_if(al_is_pair(cfg), [&]() { return al_nth(int64_t{1}, cfg); }, [&]() { return al_vec_from_list(al_nth(int64_t{0}, ix)); });
    const auto l2b = al_if(al_is_pair(cfg), [&]() { return al_nth(int64_t{3}, cfg); }, [&]() { return al_nth(int64_t{1}, ix); });
    const auto jtbls = al_if((xav_list_len(fent) >= int64_t{6}), [&]() { return al_nth(int64_t{5}, fent); }, [&]() { return nullptr; });
    const auto nb = al_len(bmap);
    return xav_a64_xq_wl(
      std::vector<AlVal>{int64_t{0}},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{int64_t{0}, int64_t{0}, AlMap{}, AlMap{}}),
      bmap,
      imap,
      l2b,
      jtbls,
      al_str(al_nth(int64_t{0}, fent)),
      int64_t{0},
      al_fx_add(int64_t{256}, al_fx_mul(nb, int64_t{32}))
    );
  }
}

/// Add `"xq_*" -> data-name` mappings from one MIR function's `-v2` `imap`, marking unmapped `"xq_*"` loads in `bad`.
// local
[[nodiscard]] AlPair xav_a64_csp_fv_mir_map_fn(std::vector<AlVal> insts, int64_t idx, std::vector<AlVal> entries, auto af, AlMap cands, AlPair st) {
  if (al_list_empty(insts)) {
    return st;
  } else {
    const auto ins = al_head(insts);
    if (al_is_pair(ins) &&
      (al_eq(al_head(ins), al_sym("adr-ldr-x")) ||
        al_eq(al_head(ins), al_sym("adr-lbl")) ||
        al_eq(al_head(ins), al_sym("adr-lbl-add"))) &&
      al_is_str(xav_i2(ins)) &&
      al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xq_"))) {
      const auto lbl = xav_i2(ins);
      const auto loc = al_if(al_is_vec(af), [&]() { return xav_a64_imap_find(entries, idx); }, [&]() { return nullptr; });
      const auto dn = [&]() -> AlVal {
        if (al_is_pair(loc) &&
          al_truthy(fixnump(al_head(loc))) &&
          al_truthy(fixnump(al_tail(loc))) &&
          (al_head(loc) >= int64_t{0}) &&
          (al_head(loc) < al_at_c<6>(af))) {
          const auto iv = al_at_c<6>(al_at(al_at_c<10>(af), al_head(loc)));
          if ((al_tail(loc) >= int64_t{0}) && (al_tail(loc) < al_len(iv))) {
            const auto pi = al_at(iv, al_tail(loc));
            const auto args = al_nth(int64_t{2}, pi);
            if (al_equal(al_nth(int64_t{1}, pi), "h.const") &&
              (xav_list_len(args) == int64_t{1}) &&
              al_is_pair(al_head(args)) &&
              al_equal(xav_a64_csp_head(al_head(args)), "data") &&
              (xav_list_len(al_head(args)) == int64_t{2})) {
              return xav_a64_csp_atom(al_nth(int64_t{1}, al_head(args)));
            } else {
              return "";
            }
          } else {
            return "";
          }
        } else {
          return "";
        }
      }();
      const auto x2d = al_head(st);
      const auto bad = al_tail(st);
      const auto st1 = al_if(((!(al_equal(dn, ""))) && al_has(cands, dn)), [&]() { return al_cons(al_put(x2d, lbl, al_put(al_map_get_or(x2d, lbl, AlMap{}), dn, true)), bad); }, [&]() { return al_cons(x2d, al_put(bad, lbl, true)); });
      return xav_a64_csp_fv_mir_map_fn(
        al_tail(insts),
        al_fx_add(idx, int64_t{1}),
        entries,
        af,
        cands,
        st1
      );
    } else {
      return xav_a64_csp_fv_mir_map_fn(
        al_tail(insts),
        al_fx_add(idx, int64_t{1}),
        entries,
        af,
        cands,
        st
      );
    }
  }
}

/// Mark all `"xq_*"` labels held in registers `r .. hi-1` of `rm` into `bad`.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_mark_regs(AlMap rm, int64_t r, int64_t hi, AlMap bad) {
  if (r >= hi) {
    return bad;
  } else {
    const auto b1 = [&]() -> AlVal {
      if (al_has(rm, r)) {
        return al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
          return al_put(m, k, true);
        }, bad, al_get(rm, r));
      } else {
        return bad;
      }
    }();
    return xav_a64_csp_fv_mark_regs(rm, al_fx_add(r, int64_t{1}), hi, b1);
  }
}

/// Merge two `lbl -> t` sets.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_set_u(AlMap a, AlMap b) {
  return al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
    return al_put(m, k, true);
  }, a, b);
}

/// Join register/stack `xq_*` maps `a` and `b` (`k -> (lbl -> t)`), returning `(values changed? merged)`.
// local
[[nodiscard]] std::tuple<bool, AlMap> xav_a64_csp_fv_rm_join(AlMap a, AlMap b) {
  const auto st = al_map_fold([=](AlPair acc, int64_t k, AlMap vs) -> AlPair {
    const auto m = al_head(acc);
    const auto ch = al_tail(acc);
    if (!(al_has(m, k))) {
      return al_cons(al_put(m, k, vs), true);
    } else {
      const auto old = al_get(m, k);
      const auto u = xav_a64_csp_fv_set_u(old, vs);
      if (al_len(u) == al_len(old)) {
        return acc;
      } else {
        return al_cons(al_put(m, k, u), true);
      }
    }
  }, al_cons(a, nullptr), b);
  return std::make_tuple(al_truthy(al_tail(st)), al_head(st));
}

/// Known argument register count for common runtime helpers (conservatively 8 for unknown callees).
// local
[[nodiscard]] int64_t xav_a64_csp_fv_call_arity(std::string tgt, AlMap par) {
  if (al_has(par, tgt)) {
    return al_narrow<int64_t>(al_get(par, tgt));
  } else if (al_truthy(al_member(tgt, sexp("rt_w1d_vec_writable", "rt_b_car", "rt_b_cdr", "rt_b_vec_len", "rt_b_str_len")))) {
    return int64_t{1};
  } else if (al_truthy(al_member(tgt, sexp(
    "rt_b_cons",
    "rt_b_vec2",
    "rt_b_eq",
    "rt_b_equal",
    "rt_b_f64_add",
    "rt_b_f64_sub",
    "rt_b_f64_mul",
    "rt_b_f64_div"
  )))) {
    return int64_t{2};
  } else if (al_truthy(al_member(tgt, sexp(
    "rt_fbip_i32_vec_set",
    "rt_fbip_vec_set",
    "rt_fbip_f64_vec_set",
    "rt_fbip_i64_vec_set",
    "rt_fbip_u8_vec_set",
    "rt_b_i32_vec_set",
    "rt_b_vec_set",
    "rt_b_i64_vec_set",
    "rt_b_f64_vec_set"
  )))) {
    return int64_t{3};
  } else {
    return int64_t{8};
  }
}

/// Union all `xq_*` sets held in registers `r .. hi-1` of `m` whose bits appear in `mask`.
// local
[[nodiscard]] AlMap xav_a64_fv_read_mask(AlMap m, int64_t mask, int64_t r, int64_t hi, AlMap acc) {
  if ((mask == int64_t{0}) || (r >= hi) || (al_len(m) == int64_t{0})) {
    return acc;
  } else if ((!((mask & xav_bit(r)) == int64_t{0})) && al_has(m, r)) {
    return xav_a64_fv_read_mask(
      m,
      mask,
      al_fx_add(r, int64_t{1}),
      hi,
      xav_a64_csp_fv_set_u(acc, al_narrow<AlMap>(al_get(m, r)))
    );
  } else {
    return xav_a64_fv_read_mask(m, mask, al_fx_add(r, int64_t{1}), hi, acc);
  }
}

/// Write `vs` (or delete when empty) into every register `r .. hi-1` of `m` whose bit appears in `mask`.
// local
[[nodiscard]] AlMap xav_a64_fv_write_mask(AlMap m, int64_t mask, int64_t r, int64_t hi, AlMap vs) {
  if ((mask == int64_t{0}) || (r >= hi)) {
    return m;
  } else if (!((mask & xav_bit(r)) == int64_t{0})) {
    const auto m1 = [&]() -> AlVal {
      if (al_len(vs) > int64_t{0}) {
        return al_put(m, r, vs);
      } else if (al_has(m, r)) {
        return al_del(m, r);
      } else {
        return m;
      }
    }();
    return xav_a64_fv_write_mask(m1, mask, al_fx_add(r, int64_t{1}), hi, vs);
  } else {
    return xav_a64_fv_write_mask(m, mask, al_fx_add(r, int64_t{1}), hi, vs);
  }
}

/// Update 8-byte aligned `x29` negative spill buckets overlapping `[lo, hi)` in `sm` with label set `vs`.
// local
[[nodiscard]] AlMap xav_a64_fv_sm_put(AlMap sm, int64_t lo, int64_t hi, int64_t bkt, int64_t end, AlMap vs) {
  if (bkt > end) {
    return sm;
  } else {
    const auto full = ((lo <= bkt) && (hi >= al_fx_add(bkt, int64_t{8})));
    const auto sm1 = [&]() -> AlVal {
      if (al_len(vs) > int64_t{0}) {
        if (al_truthy(full)) {
          return al_put(sm, bkt, vs);
        } else {
          return al_put(sm, bkt, xav_a64_csp_fv_set_u(al_narrow<AlMap>(al_map_get_or(sm, bkt, AlMap{})), vs));
        }
      } else if (al_truthy(full) && al_has(sm, bkt)) {
        return al_del(sm, bkt);
      } else {
        return sm;
      }
    }();
    return xav_a64_fv_sm_put(sm1, lo, hi, al_fx_add(bkt, int64_t{8}), end, vs);
  }
}

/// Union all `x29` spill buckets in `sm` overlapping `[lo, hi)` (`lo > hi` unions every slot in `sm`).
// local
[[nodiscard]] AlMap xav_a64_fv_sm_get(AlMap sm, int64_t lo, int64_t hi) {
  if (al_len(sm) == int64_t{0}) {
    return {};
  } else if (lo > hi) {
    return al_map_fold([=](AlMap a, [[maybe_unused]] auto _k, AlMap vs) -> AlMap {
      return xav_a64_csp_fv_set_u(a, vs);
    }, AlMap{}, sm);
  } else {
    return xav_a64_fv_sm_scan(
      sm,
      (lo & int64_t{-8}),
      (al_fx_sub(hi, int64_t{1}) & int64_t{-8}),
      {}
    );
  }
}

/// Loop collecting `sm` buckets `bkt..end` (step 8) into `acc`.
// local
[[nodiscard]] AlMap xav_a64_fv_sm_scan(AlMap sm, int64_t bkt, int64_t end, AlMap acc) {
  if (bkt > end) {
    return acc;
  } else if (al_has(sm, bkt)) {
    return xav_a64_fv_sm_scan(
      sm,
      al_fx_add(bkt, int64_t{8}),
      end,
      xav_a64_csp_fv_set_u(acc, al_narrow<AlMap>(al_get(sm, bkt)))
    );
  } else {
    return xav_a64_fv_sm_scan(sm, al_fx_add(bkt, int64_t{8}), end, acc);
  }
}

/// Update `sm` and `bm` across any store (`is-st`, `db >= 0`, or `adr-str-x`), disqualifying any tainted non-`x29` store.
// local
[[nodiscard]] std::tuple<AlMap, AlMap> xav_a64_csp_fv_mir_store(std::vector<AlVal> ins, AlMap rm, AlMap fm, AlMap sm, AlMap fa, AlMap bm) {
  const auto op = al_head(ins);
  const auto fp_st = xav_a64_xq_fp_st_p(op);
  const auto db = xav_a64_dyn_store_base(ins);
  const auto di = xav_a64_dyn_index(ins);
  const auto b0 = [&]() -> AlVal {
    if ((db >= int64_t{0}) && al_has(rm, db)) {
      return xav_a64_csp_fv_set_u(bm, al_narrow<AlMap>(al_get(rm, db)));
    } else if ((db >= int64_t{0}) && (di >= int64_t{0}) && al_has(rm, di)) {
      return xav_a64_csp_fv_set_u(bm, al_narrow<AlMap>(al_get(rm, di)));
    } else {
      return bm;
    }
  }();
  const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
  const auto b1 = al_if((al_truthy(is_st) && al_has(rm, base)), [&]() { return xav_a64_csp_fv_set_u(b0, al_narrow<AlMap>(al_get(rm, base))); }, [&]() { return b0; });
  const auto is_pair = (al_eq(op, al_sym("stp-off")) ||
    al_eq(op, al_sym("stp-d-off")) ||
    al_eq(op, al_sym("stp-q-off")) ||
    al_eq(op, al_sym("stp-pre")));
  const auto v1 = [&]() -> AlVal {
    if (al_truthy(fp_st) && al_truthy(fixnump(xav_i1(ins))) && al_has(fm, xav_i1(ins))) {
      return al_get(fm, xav_i1(ins));
    } else if (al_truthy(fp_st)) {
      return AlMap{};
    } else if (al_truthy(is_pair)) {
      if (al_truthy(fixnump(xav_i1(ins))) && al_has(rm, xav_i1(ins))) {
        return al_get(rm, xav_i1(ins));
      } else {
        return AlMap{};
      }
    } else {
      return xav_a64_fv_read_mask(rm, xav_a64_gpr_val_read_mask(ins), int64_t{0}, int64_t{30}, {});
    }
  }();
  const auto v2 = [&]() -> AlVal {
    if (!al_truthy(is_pair)) {
      return AlMap{};
    } else if (al_truthy(fp_st) && al_truthy(fixnump(xav_i2(ins))) && al_has(fm, xav_i2(ins))) {
      return al_get(fm, xav_i2(ins));
    } else if ((!al_truthy(fp_st)) && al_truthy(fixnump(xav_i2(ins))) && al_has(rm, xav_i2(ins))) {
      return al_get(rm, xav_i2(ins));
    } else {
      return AlMap{};
    }
  }();
  const auto v_all = al_if((al_len(v2) == int64_t{0}), [&]() { return v1; }, [&]() { return xav_a64_csp_fv_set_u(v1, v2); });
  const auto fa_ex = al_and(
    is_st,
    [&]() -> AlVal {
      return ((!(base == int64_t{29})) && al_has(fa, base) && (!(al_get(fa, base) == int64_t{99999900})));
    }
  );
  const auto elo = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(lo, al_get(fa, base)); }, [&]() { return lo; });
  const auto ehi = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(hi, al_get(fa, base)); }, [&]() { return hi; });
  const auto loc_x29 = al_and(
    is_st,
    [&]() -> AlVal {
      return al_and(
        al_or((base == int64_t{29}), [&]() -> AlVal { return fa_ex; }),
        [&]() -> AlVal {
          return ((elo < int64_t{0}) && (ehi <= int64_t{0}) && (!(al_eq(op, al_sym("stp-pre")))));
        }
      );
    }
  );
  if (al_truthy(loc_x29)) {
    const auto sm1 = [&]() -> AlVal {
      if (al_truthy(is_pair)) {
        const auto w = (al_eq(op, al_sym("stp-q-off")) ? int64_t{16} : int64_t{8});
        const auto m = al_fx_add(elo, w);
        const auto s1 = xav_a64_fv_sm_put(
          sm,
          elo,
          m,
          (elo & int64_t{-8}),
          (al_fx_sub(m, int64_t{1}) & int64_t{-8}),
          v1
        );
        return xav_a64_fv_sm_put(
          s1,
          m,
          ehi,
          (m & int64_t{-8}),
          (al_fx_sub(ehi, int64_t{1}) & int64_t{-8}),
          v2
        );
      } else {
        return xav_a64_fv_sm_put(
          sm,
          elo,
          ehi,
          (elo & int64_t{-8}),
          (al_fx_sub(ehi, int64_t{1}) & int64_t{-8}),
          v1
        );
      }
    }();
    return std::make_tuple(sm1, b1);
  } else if (al_truthy(is_st) || (db >= int64_t{0}) || al_eq(op, al_sym("adr-str-x"))) {
    return std::make_tuple(sm, al_if((al_len(v_all) > int64_t{0}), [&]() { return xav_a64_csp_fv_set_u(b1, v_all); }, [&]() { return b1; }));
  } else {
    return std::make_tuple(sm, b1);
  }
}

/// Step one MIR instruction `ins` for whole-module `xq_*` leak/mutation tracking with fail-closed GPR+FP taint propagation.
// local
[[nodiscard]] std::tuple<AlMap, AlMap, AlMap, AlMap, AlMap> xav_a64_csp_fv_mir_step(std::vector<AlVal> ins, AlMap rm, AlMap fm, AlMap sm, AlMap fa, AlMap bm, AlMap x2d, AlMap par, int64_t nr, AlMap l2b, bool chk_ret) {
  const auto [sm1, bm1] = xav_a64_csp_fv_mir_store(ins, rm, fm, sm, fa, bm);
  const auto op = al_head(ins);
  const auto fa1 = xav_a64_xq_step_fa(ins, fa);
  const auto bm2 = [&]() -> AlVal {
    if (al_eq(op, al_sym("bl"))) {
      const auto tgt = al_if(al_is_str(xav_i1(ins)), [&]() { return xav_i1(ins); }, [&]() { return ""; });
      if (al_equal(tgt, "rt_b_vec_ref")) {
        return xav_a64_csp_fv_mark_regs(
          fm,
          int64_t{0},
          int64_t{8},
          xav_a64_csp_fv_mark_regs(rm, int64_t{1}, int64_t{2}, bm1)
        );
      } else if (al_truthy(xav_a64_trap_lbl_p(tgt))) {
        return bm1;
      } else {
        return xav_a64_csp_fv_mark_regs(
          rm,
          int64_t{19},
          int64_t{29},
          xav_a64_csp_fv_mark_regs(
            fm,
            int64_t{0},
            int64_t{32},
            xav_a64_csp_fv_mark_regs(rm, int64_t{0}, xav_a64_csp_fv_call_arity(tgt, par), bm1)
          )
        );
      }
    } else if (al_eq(op, al_sym("blr"))) {
      return xav_a64_csp_fv_mark_regs(
        rm,
        int64_t{19},
        int64_t{29},
        xav_a64_csp_fv_mark_regs(
          fm,
          int64_t{0},
          int64_t{32},
          xav_a64_csp_fv_mark_regs(rm, int64_t{0}, int64_t{8}, bm1)
        )
      );
    } else if ((al_eq(op, al_sym("b")) || al_eq(op, al_sym("b-far"))) &&
      (!(al_has(l2b, xav_lbl_key(xav_i1(ins)))))) {
      const auto tgt = al_if(al_is_str(xav_i1(ins)), [&]() { return xav_i1(ins); }, [&]() { return ""; });
      if (al_truthy(xav_a64_trap_lbl_p(tgt))) {
        return bm1;
      } else {
        return xav_a64_csp_fv_mark_regs(
          rm,
          int64_t{19},
          int64_t{29},
          xav_a64_csp_fv_mark_regs(
            fm,
            int64_t{0},
            int64_t{32},
            xav_a64_csp_fv_mark_regs(rm, int64_t{0}, xav_a64_csp_fv_call_arity(tgt, par), bm1)
          )
        );
      }
    } else if (chk_ret && al_eq(op, al_sym("ret"))) {
      return xav_a64_csp_fv_mark_regs(
        fm,
        int64_t{0},
        int64_t{8},
        xav_a64_csp_fv_mark_regs(rm, int64_t{0}, nr, bm1)
      );
    } else {
      return bm1;
    }
  }();
  if ((al_eq(op, al_sym("adr-ldr-x")) ||
      al_eq(op, al_sym("adr-lbl")) ||
      al_eq(op, al_sym("adr-lbl-add"))) &&
    al_truthy(fixnump(xav_i1(ins)))) {
    const auto rd = xav_i1(ins);
    const auto lb = xav_i2(ins);
    const auto rm1 = [&]() -> AlVal {
      if (al_is_str(lb) && al_has(x2d, lb)) {
        return al_put(rm, rd, al_put(AlMap{}, lb, true));
      } else if (al_has(rm, rd)) {
        return al_del(rm, rd);
      } else {
        return rm;
      }
    }();
    return std::make_tuple(rm1, fm, sm1, fa1, bm2);
  } else if (al_eq(op, al_sym("bl")) || al_eq(op, al_sym("blr"))) {
    return std::make_tuple(al_map_fold([=](AlMap m, int64_t k, auto v) -> AlMap {
      if (k < int64_t{19}) {
        return m;
      } else {
        return al_put(m, k, v);
      }
    }, AlMap{}, rm), al_map_fold([=](AlMap m, int64_t k, auto v) -> AlMap {
      if ((k >= int64_t{8}) && (k <= int64_t{15})) {
        return al_put(m, k, v);
      } else {
        return m;
      }
    }, AlMap{}, fm), sm1, fa1, bm2);
  } else {
    const auto [is_ld, is_fp, r1, r2, lb, lo, hi] = xav_a64_xq_load_info(ins);
    if (al_truthy(is_ld)) {
      const auto di = xav_a64_dyn_index(ins);
      const auto w = (al_eq(op, al_sym("ldp-q-off")) ? int64_t{16} : int64_t{8});
      const auto has_fa = ((!(lb == int64_t{29})) && al_has(fa, lb));
      const auto fa_off = al_if(al_truthy(has_fa), [&]() { return al_get(fa, lb); }, [&]() { return int64_t{99999900}; });
      const auto fa_ex = al_and(has_fa, [&]() -> AlVal { return ((!(fa_off == int64_t{99999900})) && (lo <= hi)); });
      const auto elo = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(lo, fa_off); }, [&]() { return lo; });
      const auto ehi = al_if(al_truthy(fa_ex), [&]() { return al_fx_add(hi, fa_off); }, [&]() { return hi; });
      const auto fa_unk = al_and(
        (!al_truthy(fa_ex)),
        [&]() -> AlVal {
          return al_or(
            (lb == int64_t{31}),
            [&]() -> AlVal {
              return al_or(has_fa, [&]() -> AlVal { return ((di >= int64_t{0}) && al_has(fa, di)); });
            }
          );
        }
      );
      const auto v1 = [&]() -> AlVal {
        if (al_truthy(fa_unk)) {
          return xav_a64_fv_sm_get(sm, int64_t{1}, int64_t{0});
        } else if ((lb == int64_t{29}) || al_truthy(fa_ex)) {
          if (r2 >= int64_t{0}) {
            return xav_a64_fv_sm_get(sm, elo, al_fx_add(elo, w));
          } else {
            return xav_a64_fv_sm_get(sm, elo, ehi);
          }
        } else {
          return AlMap{};
        }
      }();
      const auto v2 = [&]() -> AlVal {
        if (r2 < int64_t{0}) {
          return AlMap{};
        } else if (al_truthy(fa_unk)) {
          return xav_a64_fv_sm_get(sm, int64_t{1}, int64_t{0});
        } else if ((lb == int64_t{29}) || al_truthy(fa_ex)) {
          return xav_a64_fv_sm_get(sm, al_fx_add(elo, w), ehi);
        } else {
          return AlMap{};
        }
      }();
      if (al_truthy(is_fp)) {
        const auto f1 = [&]() -> AlVal {
          if (al_len(v1) > int64_t{0}) {
            return al_put(fm, r1, v1);
          } else if (al_has(fm, r1)) {
            return al_del(fm, r1);
          } else {
            return fm;
          }
        }();
        const auto f2 = [&]() -> AlVal {
          if (r2 < int64_t{0}) {
            return f1;
          } else if (al_len(v2) > int64_t{0}) {
            return al_put(f1, r2, v2);
          } else if (al_has(f1, r2)) {
            return al_del(f1, r2);
          } else {
            return f1;
          }
        }();
        return std::make_tuple(rm, f2, sm1, fa1, bm2);
      } else {
        const auto m1 = [&]() -> AlVal {
          if (al_len(v1) > int64_t{0}) {
            return al_put(rm, r1, v1);
          } else if (al_has(rm, r1)) {
            return al_del(rm, r1);
          } else {
            return rm;
          }
        }();
        const auto m2 = [&]() -> AlVal {
          if (r2 < int64_t{0}) {
            return m1;
          } else if (al_len(v2) > int64_t{0}) {
            return al_put(m1, r2, v2);
          } else if (al_has(m1, r2)) {
            return al_del(m1, r2);
          } else {
            return m1;
          }
        }();
        return std::make_tuple(m2, fm, sm1, fa1, bm2);
      }
    } else {
      const auto gwm = xav_a64_gpr_write_mask(ins);
      const auto fdm = xav_a64_fp_dest_mask(ins);
      const auto sg = al_if(xav_a64_xq_zero_g_p(ins), [&]() { return AlMap{}; }, [&]() { return xav_a64_fv_read_mask(rm, xav_a64_gpr_val_read_mask(ins), int64_t{0}, int64_t{30}, {}); });
      const auto sv = al_if(xav_a64_xq_zero_f_p(ins), [&]() { return sg; }, [&]() { return xav_a64_fv_read_mask(fm, xav_a64_fp_src_mask(ins), int64_t{0}, int64_t{32}, sg); });
      return std::make_tuple(xav_a64_fv_write_mask(rm, gwm, int64_t{0}, int64_t{30}, sv), xav_a64_fv_write_mask(fm, fdm, int64_t{0}, int64_t{32}, sv), sm1, fa1, bm2);
    }
  }
}

/// Step `xav-a64-csp-fv-mir-step` across block `imap[i..e)`.
// local
[[nodiscard]] std::tuple<AlMap, AlMap, AlMap, AlMap, AlMap> xav_a64_csp_fv_mir_blk(std::vector<AlVal> imap, int64_t i, int64_t e, AlMap rm, AlMap fm, AlMap sm, AlMap fa, AlMap bm, AlMap x2d, AlMap par, int64_t nr, AlMap l2b, bool chk_ret) {
  if (i >= e) {
    return std::make_tuple(rm, fm, sm, fa, bm);
  } else {
    const auto [r1, f1, s1, fa1, b1] = xav_a64_csp_fv_mir_step(al_at(imap, i), rm, fm, sm, fa, bm, x2d, par, nr, l2b, chk_ret);
    return xav_a64_csp_fv_mir_blk(
      imap,
      al_fx_add(i, int64_t{1}),
      e,
      r1,
      f1,
      s1,
      fa1,
      b1,
      x2d,
      par,
      nr,
      l2b,
      chk_ret
    );
  }
}

/// Join `(vec rm fm sm fa)` into block `bi` of `in-m` for whole-module `xq_*` CFG tracking.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, AlMap> xav_a64_csp_fv_mir_push(int64_t bi, AlMap rm, AlMap fm, AlMap sm, AlMap fa, std::vector<AlVal> wl, AlMap in_m) {
  if (!(al_has(in_m, bi))) {
    return std::make_tuple(al_cons(bi, wl), al_put(in_m, bi, std::vector<AlVal>{rm, fm, sm, fa}));
  } else {
    const auto old = al_get(in_m, bi);
    const auto [c1, nr] = xav_a64_csp_fv_rm_join(al_at_c<0>(old), rm);
    const auto [c2, nf] = xav_a64_csp_fv_rm_join(al_at_c<1>(old), fm);
    const auto [c3, ns] = xav_a64_csp_fv_rm_join(al_at_c<2>(old), sm);
    const auto [c4, nfa] = xav_a64_xq_fa_join(al_at_c<3>(old), fa);
    if (al_truthy(c1) || al_truthy(c2) || al_truthy(c3) || al_truthy(c4)) {
      return std::make_tuple(al_cons(bi, wl), al_put(in_m, bi, std::vector<AlVal>{nr, nf, ns, nfa}));
    } else {
      return std::make_tuple(wl, in_m);
    }
  }
}

/// Push jump-table target labels onto `wl`/`in-m` for whole-module `xq_*` CFG tracking.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, AlMap> xav_a64_csp_fv_mir_push_lbls(std::vector<AlVal> lbls, AlMap rm, AlMap fm, AlMap sm, AlMap fa, AlMap l2b, std::vector<AlVal> wl, AlMap in_m) {
  if (al_list_empty(lbls)) {
    return std::make_tuple(wl, in_m);
  } else {
    const auto ti = al_map_get_or(l2b, xav_lbl_key(al_head(lbls)), int64_t{-1});
    if (ti >= int64_t{0}) {
      const auto [w1, m1] = xav_a64_csp_fv_mir_push(ti, rm, fm, sm, fa, wl, in_m);
      return xav_a64_csp_fv_mir_push_lbls(al_tail(lbls), rm, fm, sm, fa, l2b, w1, m1);
    } else {
      return xav_a64_csp_fv_mir_push_lbls(al_tail(lbls), rm, fm, sm, fa, l2b, wl, in_m);
    }
  }
}

/// Forward CFG worklist over one MIR function accumulating `bad` `xq_*` labels on any store/leak.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_mir_wl(std::vector<AlVal> wl, AlMap in_m, std::vector<AlVal> bmap, std::vector<AlVal> imap, AlMap l2b, std::vector<AlVal> jtbls, AlMap x2d, AlMap par, int64_t nr, bool chk_ret, AlMap bm, int64_t steps, int64_t lim) {
  if (al_list_empty(wl)) {
    return bm;
  } else if (steps > lim) {
    return al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
      return al_put(m, k, true);
    }, bm, x2d);
  } else {
    const auto bi = al_head(wl);
    const auto rest = al_tail(wl);
    const auto st = al_get(in_m, bi);
    const auto br = al_at(bmap, bi);
    const auto s = al_head(br);
    const auto e = al_tail(br);
    const auto [r1, f1, s1, fa1, b1] = xav_a64_csp_fv_mir_blk(
      imap,
      s,
      e,
      al_at_c<0>(st),
      al_at_c<1>(st),
      al_at_c<2>(st),
      al_at_c<3>(st),
      bm,
      x2d,
      par,
      nr,
      l2b,
      chk_ret
    );
    if (e <= s) {
      return xav_a64_csp_fv_mir_wl(
        rest,
        in_m,
        bmap,
        imap,
        l2b,
        jtbls,
        x2d,
        par,
        nr,
        chk_ret,
        b1,
        al_fx_add(steps, int64_t{1}),
        lim
      );
    } else {
      const auto last_ins = al_at(imap, al_fx_sub(e, int64_t{1}));
      const auto top = al_head(last_ins);
      if (al_eq(top, al_sym("ret")) || al_eq(top, al_sym("brk"))) {
        return xav_a64_csp_fv_mir_wl(
          rest,
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          x2d,
          par,
          nr,
          chk_ret,
          b1,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else if (al_eq(top, al_sym("b")) || al_eq(top, al_sym("b-far"))) {
        const auto ti = al_map_get_or(l2b, xav_lbl_key(xav_i1(last_ins)), int64_t{-1});
        if (ti >= int64_t{0}) {
          const auto [w1, m1] = xav_a64_csp_fv_mir_push(ti, r1, f1, s1, fa1, rest, in_m);
          return xav_a64_csp_fv_mir_wl(
            w1,
            m1,
            bmap,
            imap,
            l2b,
            jtbls,
            x2d,
            par,
            nr,
            chk_ret,
            b1,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        } else {
          return xav_a64_csp_fv_mir_wl(
            rest,
            in_m,
            bmap,
            imap,
            l2b,
            jtbls,
            x2d,
            par,
            nr,
            chk_ret,
            b1,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        }
      } else if (al_eq(top, al_sym("br"))) {
        const auto lbls = xav_a64_jtbl_all_lbls(jtbls);
        if (al_list_empty(lbls)) {
          return al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
            return al_put(m, k, true);
          }, b1, x2d);
        } else {
          const auto [w1, m1] = xav_a64_csp_fv_mir_push_lbls(lbls, r1, f1, s1, fa1, l2b, rest, in_m);
          return xav_a64_csp_fv_mir_wl(
            w1,
            m1,
            bmap,
            imap,
            l2b,
            jtbls,
            x2d,
            par,
            nr,
            chk_ret,
            b1,
            al_fx_add(steps, int64_t{1}),
            lim
          );
        }
      } else if (al_truthy([&]() -> AlVal {
        const auto xar_case_k = top;
        if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
        const auto tgt = al_if((al_eq(top, al_sym("tbz")) || al_eq(top, al_sym("tbnz"))), [&]() { return xav_i3(last_ins); }, [&]() { return xav_i2(last_ins); });
        const auto ti = al_map_get_or(l2b, xav_lbl_key(tgt), int64_t{-1});
        const auto [w1, m1] = [&]() -> std::tuple<AlVal, AlVal> {
          if (ti >= int64_t{0}) {
            return xav_a64_csp_fv_mir_push(ti, r1, f1, s1, fa1, rest, in_m);
          } else {
            return std::make_tuple(rest, in_m);
          }
        }();
        const auto [w2, m2] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_fx_add(bi, int64_t{1}) < al_len(bmap)) {
            return xav_a64_csp_fv_mir_push(al_fx_add(bi, int64_t{1}), r1, f1, s1, fa1, w1, m1);
          } else {
            return std::make_tuple(w1, m1);
          }
        }();
        return xav_a64_csp_fv_mir_wl(
          w2,
          m2,
          bmap,
          imap,
          l2b,
          jtbls,
          x2d,
          par,
          nr,
          chk_ret,
          b1,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else if (al_fx_add(bi, int64_t{1}) < al_len(bmap)) {
        const auto [w1, m1] = xav_a64_csp_fv_mir_push(al_fx_add(bi, int64_t{1}), r1, f1, s1, fa1, rest, in_m);
        return xav_a64_csp_fv_mir_wl(
          w1,
          m1,
          bmap,
          imap,
          l2b,
          jtbls,
          x2d,
          par,
          nr,
          chk_ret,
          b1,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      } else {
        return xav_a64_csp_fv_mir_wl(
          rest,
          in_m,
          bmap,
          imap,
          l2b,
          jtbls,
          x2d,
          par,
          nr,
          chk_ret,
          b1,
          al_fx_add(steps, int64_t{1}),
          lim
        );
      }
    }
  }
}

/// CFG-aware MIR scan of one function `fe` for candidate `xq_*` stores/leaks, returning updated `bad` label set.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_mir_scan_fn(std::vector<AlVal> fe, AlMap x2d, AlMap par, AlMap retm, bool chk_ret, AlMap bad) {
  const auto insts = al_nth(int64_t{4}, fe);
  const auto imap = al_vec_from_list(insts);
  const auto ix = xav_a64_index_loop(
    insts,
    int64_t{0},
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    AlMap{},
    AlMap{}
  );
  const auto bmap = al_vec_from_list(al_nth(int64_t{0}, ix));
  const auto l2b = al_nth(int64_t{1}, ix);
  const auto jtbls = al_if((xav_list_len(fe) >= int64_t{6}), [&]() { return al_nth(int64_t{5}, fe); }, [&]() { return nullptr; });
  const auto nb = al_len(bmap);
  const auto nr = al_map_get_or(retm, al_str(al_nth(int64_t{0}, fe)), int64_t{8});
  return xav_a64_csp_fv_mir_wl(
    std::vector<AlVal>{int64_t{0}},
    al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{AlMap{}, AlMap{}, AlMap{}, AlMap{}}),
    bmap,
    imap,
    l2b,
    jtbls,
    x2d,
    par,
    nr,
    chk_ret,
    bad,
    int64_t{0},
    al_fx_add(int64_t{256}, al_fx_mul(nb, int64_t{32}))
  );
}

/// Whole-module MIR immutability filter: disqualify any `cands` data vector whose `xq_*` symbol is stored through,
/// loaded unmapped, or leaked into a call/non-frame-store/non-dead-getter return in any MIR function.
// local
[[nodiscard]] AlMap xav_a64_csp_fv_mir_filter(std::vector<AlVal> mir_fns, AlMap fns, AlMap labels, AlMap cands, AlMap dead_getters, std::vector<AlVal> items, bool strict_esc) {
  if ((al_len(cands) == int64_t{0}) || al_list_empty(mir_fns)) {
    return cands;
  } else {
    const auto par_ret = xav_list_fold(
      [=](AlPair pr, auto it) -> AlPair {
        if (al_is_pair(it) &&
          al_equal(xav_a64_csp_head(it), "func") &&
          (xav_list_len(it) >= int64_t{5})) {
          const auto fnm = xav_a64_csp_atom(al_nth(int64_t{1}, it));
          const auto lb = al_map_get_or(labels, fnm, "");
          const auto np = xav_list_len(al_nth(int64_t{2}, it));
          const auto nr = al_if(al_is_pair(al_nth(int64_t{4}, it)), [&]() { return xav_list_len(al_nth(int64_t{4}, it)); }, [&]() { return int64_t{1}; });
          if (al_equal(lb, "")) {
            return pr;
          } else {
            return al_cons(al_put(al_head(pr), lb, al_if((np > int64_t{8}), [&]() { return int64_t{8}; }, [&]() { return np; })), al_put(al_tail(pr), lb, al_if((nr > int64_t{8}), [&]() { return int64_t{8}; }, [&]() { return nr; })));
          }
        } else {
          return pr;
        }
      },
      al_cons(AlMap{}, AlMap{}),
      al_if(al_is_pair(items), [&]() { return items; }, [&]() { return nullptr; })
    );
    const auto m0 = xav_list_fold(
      [=](AlPair st, auto fe) -> AlPair {
        if ((!al_is_pair(fe)) ||
          (xav_list_len(fe) < int64_t{5}) ||
          (!(al_truthy(xav_a64_insts_has_xq_p(al_nth(int64_t{4}, fe)))))) {
          return st;
        } else {
          const auto sec = al_if(((xav_list_len(fe) == int64_t{7}) && al_is_pair(al_nth(int64_t{6}, fe))), [&]() { return xav_a64_csp_find_sec(al_tail(al_tail(al_nth(int64_t{6}, fe))), nullptr); }, [&]() { return nullptr; });
          const auto im = al_if((al_is_pair(sec) && (xav_list_len(sec) >= int64_t{4})), [&]() { return al_nth(int64_t{3}, sec); }, [&]() { return nullptr; });
          const auto fnf = al_if((al_is_pair(im) && al_is_pair(al_tail(im))), [&]() { return al_nth(int64_t{1}, im); }, [&]() { return nullptr; });
          const auto af = al_if((al_is_pair(fnf) && al_equal(xav_a64_csp_head(fnf), "fn") && al_is_pair(al_tail(fnf))), [&]() { return al_map_get_or(fns, xav_a64_csp_atom(al_nth(int64_t{1}, fnf)), nullptr); }, [&]() { return nullptr; });
          return xav_a64_csp_fv_mir_map_fn(
            al_nth(int64_t{4}, fe),
            int64_t{0},
            al_if(al_is_pair(im), [&]() { return al_tail(al_tail(im)); }, [&]() { return nullptr; }),
            af,
            cands,
            st
          );
        }
      },
      al_cons(AlMap{}, AlMap{}),
      mir_fns
    );
    const auto x2d = al_head(m0);
    const auto bad0 = al_tail(m0);
    const auto dead_lbls = al_map_fold([=](AlMap m, std::string k, [[maybe_unused]] auto _v) -> AlMap {
      const auto lb = al_map_get_or(labels, k, "");
      if (al_equal(lb, "")) {
        return m;
      } else {
        return al_put(m, lb, true);
      }
    }, AlMap{}, dead_getters);
    const auto bad1 = xav_list_fold(
      [=](AlMap bm, auto fe) -> AlMap {
        if ((!al_is_pair(fe)) ||
          (xav_list_len(fe) < int64_t{5}) ||
          (!(al_truthy(xav_a64_insts_has_xq_p(al_nth(int64_t{4}, fe))))) ||
          al_has(dead_lbls, al_str(al_nth(int64_t{0}, fe)))) {
          return bm;
        } else {
          return xav_a64_csp_fv_mir_scan_fn(
            al_narrow<std::vector<AlVal>>(fe),
            x2d,
            al_head(par_ret),
            al_tail(par_ret),
            strict_esc,
            bm
          );
        }
      },
      bad0,
      mir_fns
    );
    const auto bad_dn = al_map_fold([=](AlMap m, std::string lb, [[maybe_unused]] auto _v) -> AlMap {
      if (al_has(x2d, lb)) {
        return xav_a64_csp_fv_set_u(m, al_narrow<AlMap>(al_get(x2d, lb)));
      } else {
        return m;
      }
    }, AlMap{}, bad1);
    if (al_len(bad_dn) == int64_t{0}) {
      return cands;
    } else {
      return al_map_fold([=](AlMap m, std::string k, auto v) -> AlMap {
        if (al_has(bad_dn, k)) {
          return m;
        } else {
          return al_put(m, k, v);
        }
      }, AlMap{}, cands);
    }
  }
}

/// Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against static-quote
/// immutability and the cold safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg).
[[nodiscard]] std::tuple<bool, std::string> xav_a64_csp_check(std::vector<AlVal> fent, auto imap, auto cfg, auto lmod) {
  const auto iv = al_if(al_is_vec(imap), [&]() { return imap; }, [&]() { return al_vec_from_list(al_nth(int64_t{4}, fent)); });
  const auto xqe = xav_a64_xq_store_err(fent, iv, cfg);
  if (!al_is_null(xqe)) {
    return std::make_tuple(false, (*xqe));
  } else if (!(xav_list_len(fent) == int64_t{7})) {
    return std::make_tuple(true, "OK");
  } else {
    const auto prep = [&]() -> AlVal {
      if (al_is_vec(lmod) &&
        (al_len(lmod) > int64_t{1}) &&
        al_eq(al_at_c<0>(lmod), al_sym("csp-prep"))) {
        return lmod;
      } else {
        return xav_a64_csp_prep(lmod, nullptr, nullptr);
      }
    }();
    const auto ev = al_nth(int64_t{6}, fent);
    if (al_truthy(al_at_c<4>(prep)) &&
      al_is_pair(ev) &&
      (xav_list_len(ev) >= int64_t{3}) &&
      al_equal(xav_a64_csp_find_sec(al_tail(al_tail(ev)), nullptr), "evidence lacks its (csp-v1 ...) section")) {
      return std::make_tuple(true, "OK");
    } else {
      const auto err = xav_a64_csp_check_ev(prep, fent, ev, iv);
      if (al_is_null(err)) {
        return std::make_tuple(true, "OK");
      } else {
        return std::make_tuple(false, al_cat(al_str(al_nth(int64_t{0}, fent)), ": [A-CSP] ", err));
      }
    }
  }
}

/// Lexicographical `<` on two strings for canonical 2-way Tier-2 phi tokens.
// local
[[nodiscard]] bool xav_t2_phi_lt_loop(std::string a, std::string b, int64_t i, int64_t na, int64_t nb) {
  if (i >= na) {
    return (na < nb);
  } else if (i >= nb) {
    return false;
  } else {
    const auto ca = al_at(a, i);
    const auto cb = al_at(b, i);
    if (ca < cb) {
      return true;
    } else if (ca > cb) {
      return false;
    } else {
      return xav_t2_phi_lt_loop(a, b, al_fx_add(i, int64_t{1}), na, nb);
    }
  }
}

/// True when `tok` is a non-nested Tier-2 base token (`param:*` or `call:*`) eligible for 2-way loop-phi joining.
[[nodiscard]] bool xav_t2_phi_base_p(auto tok) {
  return (al_is_str(tok) &&
    (al_truthy(xav_str_starts_with_p(tok, "param:")) ||
      al_truthy(xav_str_starts_with_p(tok, "call:"))));
}

/// True when canonical 2-way `"(phi A B)"` token `phi` contains exact constituent `base`.
[[nodiscard]] bool xav_t2_phi_has_p(std::string phi, std::string base) {
  const auto pre = al_cat("(phi ", base, " ");
  const auto suf = al_cat(" ", base, ")");
  return (al_truthy(xav_str_starts_with_p(phi, pre)) ||
    ((al_len(phi) >= al_len(suf)) &&
      al_string_eq_at(phi, al_fx_sub(al_len(phi), al_len(suf)), suf)));
}

/// True when `ld1` is `"(load (phi ...) OFF)"` and `ld2` is `"(load BASE OFF)"` with the same `OFF` and `BASE` in `phi`.
// local
[[nodiscard]] bool xav_t2_load_phi_sub_p(std::string ld1, std::string ld2) {
  if (al_truthy(xav_str_starts_with_p(ld1, "(load (phi ")) &&
    al_truthy(xav_str_starts_with_p(ld2, "(load "))) {
    const auto p1 = al_string_find(ld1, ") ", int64_t{11});
    const auto p2 = al_string_find(ld2, " ", int64_t{6});
    return ((p1 > int64_t{11}) &&
      (p2 > int64_t{6}) &&
      al_equal(al_sub(ld1, al_fx_add(p1, int64_t{2}), al_len(ld1)), al_sub(ld2, al_fx_add(p2, int64_t{1}), al_len(ld2))) &&
      al_truthy([&]() -> AlVal {
        const auto phi = al_sub(ld1, int64_t{6}, al_fx_add(p1, int64_t{1}));
        const auto base = al_sub(ld2, int64_t{6}, p2);
        return (xav_t2_phi_base_p(base) && xav_t2_phi_has_p(phi, base));
      }()));
  } else {
    return false;
  }
}

/// Finite-height (height 3) semilattice meet of two Tier-2 tokens: equal, 2-way `"(phi A B)"` of base tokens,
/// monotone `(load BASE OFF) <= (load (phi A B) OFF)` subsumption, or nil.
[[nodiscard]] AlVal xav_t2_phi_meet(auto va, auto vb) {
  if ((!al_is_str(va)) || (!al_is_str(vb))) {
    return nullptr;
  } else if (al_equal(va, vb)) {
    return va;
  } else if (xav_t2_phi_base_p(va) && xav_t2_phi_base_p(vb)) {
    if (xav_t2_phi_lt_loop(
      al_narrow<std::string>(vb),
      al_narrow<std::string>(va),
      int64_t{0},
      al_len(vb),
      al_len(va)
    )) {
      return al_cat("(phi ", vb, " ", va, ")");
    } else {
      return al_cat("(phi ", va, " ", vb, ")");
    }
  } else if (al_truthy(xav_str_starts_with_p(va, "(phi ")) &&
    xav_t2_phi_base_p(vb) &&
    xav_t2_phi_has_p(al_narrow<std::string>(va), al_narrow<std::string>(vb))) {
    return va;
  } else if (al_truthy(xav_str_starts_with_p(vb, "(phi ")) &&
    xav_t2_phi_base_p(va) &&
    xav_t2_phi_has_p(al_narrow<std::string>(vb), al_narrow<std::string>(va))) {
    return vb;
  } else if (xav_t2_load_phi_sub_p(al_narrow<std::string>(va), al_narrow<std::string>(vb))) {
    return va;
  } else if (xav_t2_load_phi_sub_p(al_narrow<std::string>(vb), al_narrow<std::string>(va))) {
    return vb;
  } else {
    return nullptr;
  }
}

/// True when `k` is a Tier-2 register/spill value key (`g:*`, `f:*`, `m:*`, or `tc:*`).
[[nodiscard]] bool xav_t2_val_key_p(auto k) {
  return (al_is_str(k) &&
    (al_truthy(xav_str_starts_with_p(k, "g:")) ||
      al_truthy(xav_str_starts_with_p(k, "f:")) ||
      al_truthy(xav_str_starts_with_p(k, "m:")) ||
      al_truthy(xav_str_starts_with_p(k, "tc:"))));
}

/// True when any value slot in `m` holds token `tok`.
// local
[[nodiscard]] bool xav_t2_tmap_has_tok_p(auto ks, auto m, std::string tok) {
  if (!al_is_pair(ks)) {
    return false;
  } else if (xav_t2_val_key_p(al_head(ks)) && al_equal(al_get(m, al_head(ks)), tok)) {
    return true;
  } else {
    return xav_t2_tmap_has_tok_p(al_tail(ks), m, tok);
  }
}

/// True when neither `m1` nor `m2` already carries `phi` in a heap-dirty state (without `"pc:<phi>"`).
[[nodiscard]] bool xav_t2_phi_can_mint_p(auto m1, auto m2, std::string phi) {
  const auto pk = al_cat("pc:", phi);
  return ((!((!(al_has(m1, pk))) && xav_t2_tmap_has_tok_p(al_map_keys(m1), m1, phi))) &&
    (!((!(al_has(m2, pk))) && xav_t2_tmap_has_tok_p(al_map_keys(m2), m2, phi))));
}

/// Drop any value slot in `tmap` whose token contains `sub` (invalidating prior-iteration copies of a loop call result).
[[nodiscard]] AlVal xav_t2_drop_tok_sub(auto ks, std::string sub, auto tmap) {
  if (!al_is_pair(ks)) {
    return tmap;
  } else {
    const auto k = al_head(ks);
    if (xav_t2_val_key_p(k) &&
      al_is_str(al_get(tmap, k)) &&
      (al_string_find(al_get(tmap, k), sub, int64_t{0}) >= int64_t{0})) {
      return xav_t2_drop_tok_sub(al_tail(ks), sub, al_del(tmap, k));
    } else {
      return xav_t2_drop_tok_sub(al_tail(ks), sub, tmap);
    }
  }
}

/// Remove `"hclean"` and all `"pc:*"` per-phi heap-clean epoch markers from `tmap` on any heap write.
[[nodiscard]] AlVal xav_t2_drop_hclean(auto tmap) {
  return xav_t2_drop_pc_loop(al_map_keys(tmap), al_del(tmap, "hclean"));
}

/// Tail loop dropping every `"pc:*"` key from `tmap`.
// local
[[nodiscard]] AlVal xav_t2_drop_pc_loop(auto ks, auto tmap) {
  if (!al_is_pair(ks)) {
    return tmap;
  } else {
    const auto k = al_head(ks);
    return xav_t2_drop_pc_loop(
      al_tail(ks),
      al_if((al_is_str(k) && al_truthy(xav_str_starts_with_p(k, "pc:"))), [&]() { return al_del(tmap, k); }, [&]() { return tmap; })
    );
  }
}

/// Meet two per-callee single-site sets (`nil < site-id < "!"`), returning updated map `acc`.
[[nodiscard]] AlVal xav_t2_us_meet(auto m1, auto m2) {
  const auto s1 = al_map_fold([=](auto acc, auto k, auto v1) -> AlVal {
    if (al_has(m2, k)) {
      const auto v2 = al_get(m2, k);
      return al_put(acc, k, al_if((al_equal(v1, v2) && (!(al_equal(v1, "!")))), [&]() { return v1; }, [&]() { return "!"; }));
    } else {
      return al_put(acc, k, v1);
    }
  }, AlMap{}, m1);
  return al_map_fold([=](auto acc, auto k, auto v2) -> AlVal {
    if (al_has(s1, k)) {
      return acc;
    } else {
      return al_put(acc, k, v2);
    }
  }, s1, m2);
}

/// True when two `us` maps have identical keys and equal values.
// local
[[nodiscard]] bool xav_t2_us_eq_p(auto ks, auto m1, auto m2) {
  if (!al_is_pair(ks)) {
    return true;
  } else if (al_has(m2, al_head(ks)) && al_equal(al_get(m1, al_head(ks)), al_get(m2, al_head(ks)))) {
    return xav_t2_us_eq_p(al_tail(ks), m1, m2);
  } else {
    return false;
  }
}

/// Step single-site call map `us` across one AIR-L block body `forms` in block `bnm` from statement index `i`.
// local
[[nodiscard]] AlVal xav_t2_air_us_body(auto forms, std::string bnm, int64_t i, auto us) {
  if (!al_is_pair(forms)) {
    return us;
  } else {
    const auto f = al_head(forms);
    const auto is_eq = (al_is_pair(f) && al_equal(xav_air_id(al_head(f)), "=") && (xav_list_len(f) >= int64_t{3}));
    const auto rhs = al_if(al_truthy(is_eq), [&]() { return al_nth(int64_t{2}, f); }, [&]() { return f; });
    const auto op = al_if(al_is_pair(rhs), [&]() { return xav_air_id(al_head(rhs)); }, [&]() { return ""; });
    if ((al_equal(op, "call") || al_equal(op, "call.dir") || al_equal(op, "l.call.dir")) &&
      (xav_list_len(rhs) >= int64_t{2})) {
      const auto c0 = al_nth(int64_t{1}, rhs);
      const auto cn = [&]() -> AlVal {
        if (al_is_pair(c0) &&
          (xav_list_len(c0) >= int64_t{2}) &&
          al_equal(xav_air_id(al_head(c0)), "sym")) {
          return xav_air_id(al_nth(int64_t{1}, c0));
        } else if (!al_is_pair(c0)) {
          return xav_air_id(c0);
        } else {
          return nullptr;
        }
      }();
      const auto sid = al_cat(bnm, ":", al_str(i));
      const auto us1 = [&]() -> AlVal {
        if (al_is_str(cn) && (al_len(cn) > int64_t{0})) {
          const auto pv = al_map_get_or(us, cn, nullptr);
          return al_put(us, cn, [&]() -> AlVal {
            if (al_is_null(pv)) {
              return sid;
            } else if (al_equal(pv, sid)) {
              return sid;
            } else {
              return "!";
            }
          }());
        } else {
          return us;
        }
      }();
      return xav_t2_air_us_body(al_tail(forms), bnm, al_fx_add(i, int64_t{1}), us1);
    } else {
      return xav_t2_air_us_body(al_tail(forms), bnm, al_fx_add(i, int64_t{1}), us);
    }
  }
}

/// Compute per-AIR-block entry single-site call map (`bnm -> (map cname -> site-id | "!")`) via CFG fixpoint.
[[nodiscard]] AlVal xav_t2_air_us_fix(auto entry, auto bmap, auto succs_fn) {
  if (al_is_null(entry)) {
    return AlMap{};
  } else {
    return xav_t2_air_us_wl(
      bmap,
      al_put(AlMap{}, entry, AlMap{}),
      al_list(entry),
      succs_fn,
      al_fx_mul(int64_t{32}, al_fx_add(int64_t{2}, al_len(bmap)))
    );
  }
}

/// Worklist loop for `xav-t2-air-us-fix`.
// local
[[nodiscard]] AlVal xav_t2_air_us_wl(auto bmap, auto in_m, auto wl, auto succs_fn, int64_t steps) {
  if ((!al_is_pair(wl)) || (steps <= int64_t{0})) {
    return in_m;
  } else {
    const auto b = al_head(wl);
    const auto body = al_map_get_or(bmap, b, nullptr);
    if (!al_is_pair(body)) {
      return xav_t2_air_us_wl(bmap, in_m, al_tail(wl), succs_fn, al_fx_sub(steps, int64_t{1}));
    } else {
      const auto out_us = xav_t2_air_us_body(body, b, int64_t{0}, al_map_get_or(in_m, b, AlMap{}));
      const auto succs = succs_fn(al_head(al_reverse(body)));
      const auto [in1, wl1] = xav_t2_air_us_succs(succs, out_us, in_m, al_tail(wl));
      return xav_t2_air_us_wl(bmap, in1, wl1, succs_fn, al_fx_sub(steps, int64_t{1}));
    }
  }
}

/// Propagate `out-us` into CFG successors `succs`, returning `(values in-m wl)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xav_t2_air_us_succs(auto succs, auto out_us, auto in_m, auto wl) {
  if (!al_is_pair(succs)) {
    return std::make_tuple(in_m, wl);
  } else {
    const auto s = al_head(succs);
    if (!(al_has(in_m, s))) {
      return xav_t2_air_us_succs(al_tail(succs), out_us, al_put(in_m, s, out_us), al_cons(s, wl));
    } else {
      const auto old = al_get(in_m, s);
      const auto nv = xav_t2_us_meet(old, out_us);
      if (!((al_len(nv) == al_len(old)) && xav_t2_us_eq_p(al_map_keys(nv), nv, old))) {
        return xav_t2_air_us_succs(al_tail(succs), out_us, al_put(in_m, s, nv), al_cons(s, wl));
      } else {
        return xav_t2_air_us_succs(al_tail(succs), out_us, in_m, wl);
      }
    }
  }
}

/// True when `k` is a per-callee single-site tracker key `"us:<cname>"`.
[[nodiscard]] bool xav_t2_us_key_p(auto k) {
  return (al_is_str(k) && al_truthy(xav_str_starts_with_p(k, "us:")));
}

/// Copy one-sided `"us:*"` keys from `m2` into `acc` during `xav-t2-tmap-meet`.
[[nodiscard]] AlVal xav_t2_tmap_meet_us2(auto ks, auto m1, auto m2, auto acc) {
  if (!al_is_pair(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    return xav_t2_tmap_meet_us2(
      al_tail(ks),
      m1,
      m2,
      al_if((xav_t2_us_key_p(k) && (!(al_has(m1, k)))), [&]() { return al_put(acc, k, al_get(m2, k)); }, [&]() { return acc; })
    );
  }
}

/// Build per-block seed map (`bnm -> (map phi-tok -> t)`) for blocks defining `(phi ...)` block parameters.
// local
[[nodiscard]] AlVal xav_t2_air_pc_seeds(auto bks, auto bparams, auto air_toks, auto acc) {
  if (!al_is_pair(bks)) {
    return acc;
  } else {
    const auto b = al_head(bks);
    const auto s = xav_list_fold(
      [=](auto m, auto pn) -> AlVal {
        const auto tk = al_map_get_or(air_toks, pn, nullptr);
        if (al_is_str(tk) && al_truthy(xav_str_starts_with_p(tk, "(phi "))) {
          return al_put(m, tk, true);
        } else {
          return m;
        }
      },
      AlMap{},
      al_get(bparams, b)
    );
    return xav_t2_air_pc_seeds(
      al_tail(bks),
      bparams,
      air_toks,
      al_if((al_len(s) > int64_t{0}), [&]() { return al_put(acc, b, s); }, [&]() { return acc; })
    );
  }
}

/// Intersect two `phi-tok -> t` sets and union with block seed `sd`.
// local
[[nodiscard]] AlVal xav_t2_pc_meet_seed(auto m1, auto m2, auto sd) {
  const auto inter = al_map_fold([=](auto acc, auto k, [[maybe_unused]] auto _v) -> AlVal {
    if (al_has(m2, k)) {
      return al_put(acc, k, true);
    } else {
      return acc;
    }
  }, AlMap{}, m1);
  return al_map_fold([=](auto acc, auto k, [[maybe_unused]] auto _v) -> AlVal {
    return al_put(acc, k, true);
  }, inter, sd);
}

/// Compute per-AIR-block entry clean phi-token set `bnm -> (map phi-tok -> t)` via fixed-point intersection.
[[nodiscard]] AlVal xav_t2_air_pc_fix(auto entry, auto bmap, auto bparams, auto air_toks, auto writes_fn, auto succs_fn) {
  const auto seeds = xav_t2_air_pc_seeds(al_map_keys(bparams), bparams, air_toks, AlMap{});
  if (al_is_null(entry) || (al_len(seeds) == int64_t{0})) {
    return AlMap{};
  } else {
    return xav_t2_air_pc_wl(
      bmap,
      seeds,
      al_put(AlMap{}, entry, al_map_get_or(seeds, entry, AlMap{})),
      al_list(entry),
      writes_fn,
      succs_fn,
      al_fx_mul(int64_t{32}, al_fx_add(int64_t{2}, al_len(bmap)))
    );
  }
}

/// Worklist loop for `xav-t2-air-pc-fix`.
// local
[[nodiscard]] AlVal xav_t2_air_pc_wl(auto bmap, auto seeds, auto in_m, auto wl, auto writes_fn, auto succs_fn, int64_t steps) {
  if ((!al_is_pair(wl)) || (steps <= int64_t{0})) {
    return in_m;
  } else {
    const auto b = al_head(wl);
    const auto body = al_map_get_or(bmap, b, nullptr);
    if (!al_is_pair(body)) {
      return xav_t2_air_pc_wl(
        bmap,
        seeds,
        in_m,
        al_tail(wl),
        writes_fn,
        succs_fn,
        al_fx_sub(steps, int64_t{1})
      );
    } else {
      const auto out_pc = al_if(al_truthy(writes_fn(body)), [&]() { return AlMap{}; }, [&]() { return al_map_get_or(in_m, b, AlMap{}); });
      const auto succs = succs_fn(al_head(al_reverse(body)));
      const auto [in1, wl1] = xav_t2_air_pc_succs(succs, out_pc, seeds, in_m, al_tail(wl));
      return xav_t2_air_pc_wl(
        bmap,
        seeds,
        in1,
        wl1,
        writes_fn,
        succs_fn,
        al_fx_sub(steps, int64_t{1})
      );
    }
  }
}

/// Propagate `out-pc` into CFG successors `succs`, returning `(values in-m wl)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xav_t2_air_pc_succs(auto succs, auto out_pc, auto seeds, auto in_m, auto wl) {
  if (!al_is_pair(succs)) {
    return std::make_tuple(in_m, wl);
  } else {
    const auto s = al_head(succs);
    const auto sd = al_map_get_or(seeds, s, AlMap{});
    if (!(al_has(in_m, s))) {
      const auto nv = al_map_fold([=](auto acc, auto k, [[maybe_unused]] auto _v) -> AlVal {
        return al_put(acc, k, true);
      }, out_pc, sd);
      return xav_t2_air_pc_succs(al_tail(succs), out_pc, seeds, al_put(in_m, s, nv), al_cons(s, wl));
    } else {
      const auto old = al_get(in_m, s);
      const auto nv = xav_t2_pc_meet_seed(old, out_pc, sd);
      if (al_len(nv) < al_len(old)) {
        return xav_t2_air_pc_succs(al_tail(succs), out_pc, seeds, al_put(in_m, s, nv), al_cons(s, wl));
      } else {
        return xav_t2_air_pc_succs(al_tail(succs), out_pc, seeds, in_m, wl);
      }
    }
  }
}

/// True when block `b`'s non-terminator instructions contain no GC-capable or catch-enter ops, collecting used roots.
// local
[[nodiscard]] std::tuple<bool, AlMap> xav_a64_csp_ptw_blk_scan(std::vector<AlVal> insts, AlMap eqv, std::vector<AlVal> nogc, AlMap used) {
  if (al_list_empty(insts)) {
    return std::make_tuple(true, used);
  } else {
    const auto pi = al_head(insts);
    const auto op = al_nth(int64_t{1}, pi);
    const auto ok = [&]() -> AlVal {
      if (al_truthy(xav_air_clauses_has_attr_p(al_nth(int64_t{3}, pi), "safepoint"))) {
        return nullptr;
      } else if (al_truthy(al_member(op, sexp(
        "call",
        "call.u",
        "call.clo",
        "h.mv.call",
        "call.ext",
        "l.alloc",
        "l.alloc.fill",
        "h.alloc",
        "h.catch.enter",
        "l.catch.enter",
        "h.catch.exit",
        "h.arena.exit"
      )))) {
        return nullptr;
      } else if (al_equal(op, "call.rt")) {
        return (!(al_is_null(al_member(xav_a64_csp_callee(al_nth(int64_t{2}, pi)), nogc))));
      } else if (al_truthy(xav_air_op_always_sp_p(op))) {
        return nullptr;
      } else {
        return true;
      }
    }();
    if (!al_truthy(ok)) {
      return std::make_tuple(false, used);
    } else {
      const auto u1 = xav_list_fold(
        [=](AlMap acc, auto nm) -> AlMap {
          return al_put(acc, xav_a64_csp_root(eqv, al_narrow<std::string>(nm), int64_t{16}), true);
        },
        used,
        xav_a64_csp_uses(pi, nullptr)
      );
      return xav_a64_csp_ptw_blk_scan(al_tail(insts), eqv, nogc, u1);
    }
  }
}

/// True when every AIR predecessor of `target` in `af[7]` lies in `allowed` (and at least one predecessor exists).
// local
[[nodiscard]] bool xav_a64_csp_preds_in_set_p(std::vector<AlVal> af, int64_t target, AlMap allowed) {
  const auto ps = xav_a64_csp_air_preds(al_at_c<7>(af), target, int64_t{0}, al_at_c<6>(af), nullptr);
  return (al_is_pair(ps) &&
    al_truthy(xav_list_fold(
      [=](bool ok, int64_t p) -> bool {
        return (ok && al_has(allowed, p));
      },
      true,
      ps
    )));
}

/// Walk a non-GC PWF/sandbox tailcall wrapper chain from `bid` to its shared fallback entry block, returning `(values fb used vis)`.
// local
[[nodiscard]] std::tuple<int64_t, AlMap, AlMap> xav_a64_csp_ptw_walk(std::vector<AlVal> af, AlMap eqv, std::vector<AlVal> nogc, int64_t bid, int64_t fb, AlMap vis, AlMap used, int64_t fuel) {
  if ((fuel <= int64_t{0}) || (bid < int64_t{0}) || (bid >= al_at_c<6>(af)) || al_has(vis, bid)) {
    return std::make_tuple(int64_t{-1}, used, vis);
  } else {
    const auto b = al_at(al_at_c<10>(af), bid);
    const auto term = al_at_c<4>(b);
    const auto top = al_if(al_is_pair(term), [&]() { return al_nth(int64_t{1}, term); }, [&]() { return ""; });
    const auto es = al_at(al_at_c<7>(af), bid);
    const auto vis1 = al_put(vis, bid, true);
    const auto [ok, u1] = xav_a64_csp_ptw_blk_scan(al_at_c<3>(b), eqv, nogc, used);
    if (!al_truthy(ok)) {
      return std::make_tuple(int64_t{-1}, u1, vis1);
    } else if (al_truthy(al_member(top, sexp("tailcall", "tailcall.u"))) &&
      al_is_null(al_at_c<3>(b)) &&
      (fb >= int64_t{0})) {
      if (xav_a64_csp_preds_in_set_p(af, fb, vis1)) {
        return std::make_tuple(fb, u1, vis1);
      } else {
        return std::make_tuple(int64_t{-1}, u1, vis1);
      }
    } else if (al_equal(top, "br") && (xav_list_len(es) == int64_t{2})) {
      const auto t0 = al_head(al_nth(int64_t{0}, es));
      const auto t1 = al_head(al_nth(int64_t{1}, es));
      if (t0 == t1) {
        return std::make_tuple(int64_t{-1}, u1, vis1);
      } else if (fb >= int64_t{0}) {
        if ((t1 == fb) && xav_a64_csp_preds_in_set_p(af, t0, al_put(AlMap{}, bid, true))) {
          return xav_a64_csp_ptw_walk(af, eqv, nogc, t0, fb, vis1, u1, al_fx_sub(fuel, int64_t{1}));
        } else if ((t0 == fb) && xav_a64_csp_preds_in_set_p(af, t1, al_put(AlMap{}, bid, true))) {
          return xav_a64_csp_ptw_walk(af, eqv, nogc, t1, fb, vis1, u1, al_fx_sub(fuel, int64_t{1}));
        } else {
          return std::make_tuple(int64_t{-1}, u1, vis1);
        }
      } else {
        const auto [r0, u0, v0] = [&]() -> std::tuple<AlVal, AlVal, AlVal> {
          if (xav_a64_csp_preds_in_set_p(af, t0, al_put(AlMap{}, bid, true))) {
            return xav_a64_csp_ptw_walk(af, eqv, nogc, t0, t1, vis1, u1, al_fx_sub(fuel, int64_t{1}));
          } else {
            return std::make_tuple(int64_t{-1}, u1, vis1);
          }
        }();
        if (r0 >= int64_t{0}) {
          return std::make_tuple(r0, u0, v0);
        } else if (xav_a64_csp_preds_in_set_p(af, t1, al_put(AlMap{}, bid, true))) {
          return xav_a64_csp_ptw_walk(af, eqv, nogc, t1, t0, vis1, u1, al_fx_sub(fuel, int64_t{1}));
        } else {
          return std::make_tuple(int64_t{-1}, u1, vis1);
        }
      }
    } else {
      return std::make_tuple(int64_t{-1}, u1, vis1);
    }
  }
}

/// Walk straight-line entry fixnum trap guards from `bid`, skipping any variable whose root appears in `skip`.
[[nodiscard]] AlMap xav_a64_csp_entry_fix_ptw(std::vector<AlVal> af, AlMap eqv, AlMap m) {
  if (al_truthy(al_at_c<9>(af)) || (al_at_c<6>(af) <= int64_t{1})) {
    return m;
  } else {
    const auto [fb, used, _vis] = xav_a64_csp_ptw_walk(
      af,
      eqv,
      xav_a64_csp_rt_nogc_names(),
      int64_t{0},
      int64_t{-1},
      {},
      {},
      int64_t{12}
    );
    if (fb < int64_t{0}) {
      return m;
    } else {
      return xav_a64_csp_entry_fix_filt(af, eqv, fb, int64_t{16}, used, m);
    }
  }
}

/// Filtered straight-line dominator guard walk from `bid`, marking `(X & 7) == 0` trap-guarded vars not in `skip` as `tag0`.
// local
[[nodiscard]] AlMap xav_a64_csp_entry_fix_filt(std::vector<AlVal> af, AlMap eqv, int64_t bid, int64_t fuel, AlMap skip, AlMap m) {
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
      al_is_sym(al_nth(int64_t{0}, al_nth(int64_t{2}, term))) &&
      al_truthy([&]() -> AlVal {
        const auto [ok, _u] = xav_a64_csp_ptw_blk_scan(al_at_c<3>(b), eqv, xav_a64_csp_rt_nogc_names(), {});
        return ok;
      }())) {
      const auto t0 = al_head(al_nth(int64_t{0}, es));
      const auto t1 = al_head(al_nth(int64_t{1}, es));
      const auto cn = al_str(al_nth(int64_t{0}, al_nth(int64_t{2}, term)));
      if (al_truthy(xav_a64_csp_trap_blk_p(af, t1)) &&
        (!(al_truthy(xav_a64_csp_trap_blk_p(af, t0)))) &&
        xav_a64_csp_preds_in_set_p(af, t0, al_put(AlMap{}, bid, true))) {
        const auto v = xav_a64_csp_fix_guard_var(b, cn, "l.eq");
        const auto rt = al_if(al_is_str(v), [&]() { return xav_a64_csp_root(eqv, v, int64_t{16}); }, [&]() { return ""; });
        return xav_a64_csp_entry_fix_filt(
          af,
          eqv,
          t0,
          al_fx_sub(fuel, int64_t{1}),
          skip,
          al_if((al_is_str(v) && (!(al_has(skip, rt)))), [&]() { return al_put(m, rt, al_sym("tag0")); }, [&]() { return m; })
        );
      } else if (al_truthy(xav_a64_csp_trap_blk_p(af, t0)) &&
        (!(al_truthy(xav_a64_csp_trap_blk_p(af, t1)))) &&
        xav_a64_csp_preds_in_set_p(af, t1, al_put(AlMap{}, bid, true))) {
        const auto v = xav_a64_csp_fix_guard_var(b, cn, "l.ne");
        const auto rt = al_if(al_is_str(v), [&]() { return xav_a64_csp_root(eqv, v, int64_t{16}); }, [&]() { return ""; });
        return xav_a64_csp_entry_fix_filt(
          af,
          eqv,
          t1,
          al_fx_sub(fuel, int64_t{1}),
          skip,
          al_if((al_is_str(v) && (!(al_has(skip, rt)))), [&]() { return al_put(m, rt, al_sym("tag0")); }, [&]() { return m; })
        );
      } else {
        return m;
      }
    } else {
      return m;
    }
  }
}

/// True when `ins` names a callee-saved/high GPR in `19..27` or calls a target whose `sv[9]` (`cs`) summary is non-zero.
// local
[[nodiscard]] bool xav_a64_sa_ins_cs_p(std::vector<AlVal> ins, AlMap sums, int64_t clo_cs) {
  const auto op = al_head(ins);
  const auto a1 = xav_i1(ins);
  const auto a2 = xav_i2(ins);
  const auto a3 = xav_i3(ins);
  if ((al_truthy(fixnump(a1)) && (a1 >= int64_t{19}) && (a1 <= int64_t{27})) ||
    (al_truthy(fixnump(a2)) && (a2 >= int64_t{19}) && (a2 <= int64_t{27})) ||
    (al_truthy(fixnump(a3)) && (a3 >= int64_t{19}) && (a3 <= int64_t{27}))) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("br"))) {
      return true;
    } else {
      return nullptr;
    }
  }())) {
    return (!(clo_cs == int64_t{0}));
  } else if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
      return true;
    } else {
      return nullptr;
    }
  }())) {
    const auto tg = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
        return a1;
      } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
        return a3;
      } else {
        return a2;
      }
    }();
    if (!al_is_str(tg)) {
      return false;
    } else if (al_equal(tg, "rt_call_clo") ||
      al_equal(tg, "rt_b_funcall") ||
      al_equal(tg, "rt_b_apply") ||
      al_equal(tg, "rt_tail_guard")) {
      return (!(clo_cs == int64_t{0}));
    } else {
      const auto sv = al_map_get_or(sums, tg, nullptr);
      return (al_is_vec(sv) && (al_len(sv) >= int64_t{10}) && (!(al_at_c<9>(sv) == int64_t{0})));
    }
  } else {
    return false;
  }
}

/// True when any instruction in `imap[i..n)` may read `x19..x27` or invoke a callee with non-zero `sv[9]` (`cs`) summary.
[[nodiscard]] bool xav_a64_sa_may_use_cs_p(std::vector<AlVal> imap, int64_t i, int64_t n, AlMap sums, int64_t clo_cs) {
  if (i >= n) {
    return false;
  } else if (xav_a64_sa_ins_cs_p(al_at(imap, i), sums, clo_cs)) {
    return true;
  } else {
    return xav_a64_sa_may_use_cs_p(imap, al_fx_add(i, int64_t{1}), n, sums, clo_cs);
  }
}

/// Pack 57-bit `sv[9]` callee-saved GPR (`x19..x27`, bits `0..8`) summary from normal `res-cs` and `no-oc` probe `rno-cs`.
[[nodiscard]] int64_t xav_a64_sa_pack_cs(std::vector<AlVal> res_cs, std::vector<AlVal> rno_cs) {
  const auto ret_g = (xav_a64_sa_sum_p10_union(al_at_c<1>(res_cs), al_at_c<2>(res_cs)) & int64_t{511});
  const auto ret_f = ((xav_a64_sa_sum_p10_union(al_at_c<3>(res_cs), al_at_c<4>(res_cs)) | (al_shr(al_at_c<5>(res_cs), int64_t{20}) & int64_t{1023})) & int64_t{511});
  const auto ret_tc = (al_shr(al_at_c<5>(res_cs), int64_t{10}) & int64_t{511});
  const auto cs_ret = (ret_g | (ret_f | ret_tc));
  const auto cs_stin = (al_at_c<5>(res_cs) & int64_t{511});
  const auto oc0 = al_at_c<8>(res_cs);
  const auto oc_s0 = (oc0 & int64_t{511});
  const auto oc_v0 = (al_shr(oc0, int64_t{10}) & int64_t{511});
  const auto oc_all = (oc_s0 | oc_v0);
  const auto oc_wr = al_if((oc_all == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return ((al_at_c<5>(rno_cs) & int64_t{511}) & oc_all); });
  const auto rg_no = al_if((oc_all == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (xav_a64_sa_sum_p10_union(al_at_c<1>(rno_cs), al_at_c<2>(rno_cs)) & int64_t{511}); });
  const auto rf_no = al_if((oc_all == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return ((xav_a64_sa_sum_p10_union(al_at_c<3>(rno_cs), al_at_c<4>(rno_cs)) | (al_shr(al_at_c<5>(rno_cs), int64_t{20}) & int64_t{1023})) & int64_t{511}); });
  const auto rtc_no = al_if((oc_all == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (al_shr(al_at_c<5>(rno_cs), int64_t{10}) & int64_t{511}); });
  const auto oc_ret = al_if((oc_all == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return ((rg_no | (rf_no | rtc_no)) & oc_all); });
  const auto keep = (oc_wr | oc_ret);
  const auto oc_s = (oc_s0 & keep);
  const auto oc_v = (oc_v0 & keep);
  const auto rfp = (((ret_f | (rf_no & oc_all)) == int64_t{0}) ? int64_t{0} : int64_t{18014398509481984LL});
  const auto rtc = (((ret_tc | (rtc_no & oc_all)) == int64_t{0}) ? int64_t{0} : int64_t{36028797018963968LL});
  const auto rsh = (((!(cs_ret == int64_t{0})) && (!((al_shr(oc0, int64_t{40}) & int64_t{511}) == int64_t{0}))) ? int64_t{72057594037927936LL} : int64_t{0});
  return (cs_ret | (al_shl(cs_stin, int64_t{9}) | (al_shl(oc_s, int64_t{18}) | (al_shl(oc_v, int64_t{27}) | (al_shl(oc_wr, int64_t{36}) | (al_shl(oc_ret, int64_t{45}) | (rfp | (rtc | rsh))))))));
}

/// Fold callee `sv[9]` across caller's `x19..x27` (`k = 0..8`), returning `(values bwr bret ns nv out-sh mv-hit)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t, int64_t, bool> xav_a64_sa_call_cs_loop(int64_t k, int64_t cs9, int64_t p3, int64_t p4, int64_t p5, std::optional<XaiIntIntMap> sp_off, bool no_oc, int64_t bwr, int64_t bret, int64_t ns, int64_t nv, int64_t osh, bool mvh) {
  if (k >= int64_t{9}) {
    return std::make_tuple(bwr, bret, ns, nv, osh, mvh);
  } else {
    const auto r = al_fx_add(int64_t{19}, k);
    const auto kb = xav_bit(k);
    const auto pr = xav_a64_p_get(r, int64_t{0}, int64_t{0}, int64_t{0}, p3, p4, p5);
    if (pr == int64_t{0}) {
      return xav_a64_sa_call_cs_loop(
        al_fx_add(k, int64_t{1}),
        cs9,
        p3,
        p4,
        p5,
        sp_off,
        no_oc,
        bwr,
        bret,
        ns,
        nv,
        osh,
        mvh
      );
    } else {
      const auto in_ret = (!((cs9 & kb) == int64_t{0}));
      const auto in_st = (!((al_shr(cs9, int64_t{9}) & kb) == int64_t{0}));
      const auto in_s = (!((al_shr(cs9, int64_t{18}) & kb) == int64_t{0}));
      const auto in_v = (!((al_shr(cs9, int64_t{27}) & kb) == int64_t{0}));
      const auto in_owr = (!((al_shr(cs9, int64_t{36}) & kb) == int64_t{0}));
      const auto in_oret = (!((al_shr(cs9, int64_t{45}) & kb) == int64_t{0}));
      const auto p10 = (pr & int64_t{1023});
      const auto mv_p = (!((pr & int64_t{2048}) == int64_t{0}));
      const auto gen_p = (!((pr & int64_t{1024}) == int64_t{0}));
      const auto ck = al_if(al_is_null(sp_off), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(sp_off, al_fx_add(int64_t{300}, r), int64_t{0}); });
      const auto rsh_in = xav_a64_sa_reg_shifted_p(sp_off, r);
      const auto gen_bad = al_and(
        gen_p,
        [&]() -> AlVal {
          return al_or(
            al_and(in_s, [&]() -> AlVal { return (!al_truthy(xav_a64_sa_str_base_mark_p(ck))); }),
            [&]() -> AlVal {
              return al_and(in_v, [&]() -> AlVal { return (!al_truthy(xav_a64_sa_vec_base_mark_p(ck))); });
            }
          );
        }
      );
      const auto sh_p = al_and(
        (!(p10 == int64_t{0})),
        [&]() -> AlVal {
          return al_or(no_oc, [&]() -> AlVal { return rsh_in; });
        }
      );
      const auto bk = ((al_truthy(gen_bad) ? int64_t{1024} : int64_t{0}) | al_if(al_truthy(sh_p), [&]() { return p10; }, [&]() { return int64_t{0}; }));
      const auto bwr1 = (bwr | (al_if(al_truthy(in_st), [&]() { return (p10 | (al_truthy(mv_p) ? int64_t{512} : int64_t{0})); }, [&]() { return int64_t{0}; }) | al_if(((al_truthy(in_s) || al_truthy(in_v)) && al_truthy(in_owr)), [&]() { return (bk & int64_t{1023}); }, [&]() { return int64_t{0}; })));
      const auto bret1 = (bret | (al_if(al_truthy(in_ret), [&]() { return pr; }, [&]() { return int64_t{0}; }) | al_if(((al_truthy(in_s) || al_truthy(in_v)) && al_truthy(in_oret)), [&]() { return bk; }, [&]() { return int64_t{0}; })));
      const auto ns1 = [&]() -> AlVal {
        if ((!no_oc) &&
          al_truthy(in_s) &&
          (al_truthy(in_owr) || al_truthy(in_oret)) &&
          (!al_truthy(sh_p))) {
          return (ns | p10);
        } else {
          return ns;
        }
      }();
      const auto nv1 = [&]() -> AlVal {
        if ((!no_oc) &&
          al_truthy(in_v) &&
          (al_truthy(in_owr) || al_truthy(in_oret)) &&
          (!al_truthy(sh_p))) {
          return (nv | p10);
        } else {
          return nv;
        }
      }();
      const auto osh1 = [&]() -> AlVal {
        if (al_truthy(in_ret) &&
          (al_truthy(rsh_in) || (!((cs9 & int64_t{72057594037927936LL}) == int64_t{0})))) {
          return (osh | (int64_t{255} | (((cs9 & int64_t{36028797018963968LL}) == int64_t{0}) ? int64_t{0} : int64_t{256})));
        } else {
          return osh;
        }
      }();
      const auto mvh1 = al_or(mvh, [&]() -> AlVal { return al_and(in_st, [&]() -> AlVal { return mv_p; }); });
      return xav_a64_sa_call_cs_loop(
        al_fx_add(k, int64_t{1}),
        cs9,
        p3,
        p4,
        p5,
        sp_off,
        no_oc,
        bwr1,
        bret1,
        ns1,
        nv1,
        osh1,
        al_truthy(mvh1)
      );
    }
  }
}

/// Propagate callee `sv[9]` (`x19..x27` implicit-arg contract) in summary pass, returning `(values np0 np1 nfp0 nfp1 ntc acc osh)`.
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t, std::optional<std::pair<XaiIntIntMap, int64_t>>, std::vector<AlVal>, int64_t> xav_a64_sa_call_cs(std::optional<std::vector<AlVal>> sv, int64_t p3, int64_t p4, int64_t p5, std::optional<XaiIntIntMap> sp_off, int64_t np0, int64_t np1, int64_t nfp0, int64_t nfp1, std::optional<std::pair<XaiIntIntMap, int64_t>> ntc, bool no_oc, std::vector<AlVal> acc) {
  if (al_is_null(sv) ||
    (al_len(sv) < int64_t{10}) ||
    (al_at_c<9>(sv) == int64_t{0}) ||
    ((p3 == int64_t{0}) && (p4 == int64_t{0}) && (p5 == int64_t{0}))) {
    return std::make_tuple(np0, np1, nfp0, nfp1, ntc, acc, int64_t{0});
  } else {
    const auto cs9 = al_at_c<9>(sv);
    const auto [bwr, bret, ns, nv, osh, mvh] = xav_a64_sa_call_cs_loop(
      int64_t{0},
      cs9,
      p3,
      p4,
      p5,
      sp_off,
      no_oc,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      false
    );
    const auto p5w = al_if((bret == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (bret | (al_shl(bret, int64_t{12}) | (al_shl(bret, int64_t{24}) | (al_shl(bret, int64_t{36}) | al_shl(bret, int64_t{48}))))); });
    const auto p3w = al_if((bret == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (bret | (al_shl(bret, int64_t{12}) | al_shl(bret, int64_t{24}))); });
    const auto t0 = al_if((bret == int64_t{0}), [&]() { return np0; }, [&]() { return (np0 | p5w); });
    const auto t1 = al_if((bret == int64_t{0}), [&]() { return np1; }, [&]() { return (np1 | p3w); });
    const auto tfp0 = al_if(((!(bret == int64_t{0})) && (!((cs9 & int64_t{18014398509481984LL}) == int64_t{0}))), [&]() { return (nfp0 | p5w); }, [&]() { return nfp0; });
    const auto tfp1 = al_if(((!(bret == int64_t{0})) && (!((cs9 & int64_t{18014398509481984LL}) == int64_t{0}))), [&]() { return (nfp1 | p3w); }, [&]() { return nfp1; });
    const auto ttc = al_if(((!(bret == int64_t{0})) && (!((cs9 & int64_t{36028797018963968LL}) == int64_t{0}))), [&]() { return xav_a64_sa_tc_or_unk(ntc, bret); }, [&]() { return ntc; });
    const auto acc0 = al_if((bwr == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | bwr)); });
    const auto acc0b = al_if(al_truthy(mvh), [&]() { return al_put(acc0, int64_t{7}, (al_at_c<7>(acc0) | int64_t{4294967296LL})); }, [&]() { return acc0; });
    const auto noc = al_if(no_oc, [&]() { return int64_t{0}; }, [&]() { return (ns | al_shl(nv, int64_t{10})); });
    const auto acc1 = al_if((noc == int64_t{0}), [&]() { return acc0b; }, [&]() { return al_put(acc0b, int64_t{8}, (al_at_c<8>(acc0b) | noc)); });
    return std::make_tuple(t0, t1, tfp0, tfp1, ttc, acc1, osh);
  }
}

/// Loop over `x19..x27` (`k = 0..8`) returning 9-bit mask of tainted registers violating `oc-s`/`oc-v` in `consts`.
// local
[[nodiscard]] int64_t xav_a64_sa_cs_oc_bad_loop(int64_t k, int64_t sa_cs, int64_t oc_s, int64_t oc_v, XaiIntIntMap consts, int64_t bad) {
  if (k >= int64_t{9}) {
    return bad;
  } else {
    const auto kb = xav_bit(k);
    if ((sa_cs & kb) == int64_t{0}) {
      return xav_a64_sa_cs_oc_bad_loop(al_fx_add(k, int64_t{1}), sa_cs, oc_s, oc_v, consts, bad);
    } else {
      const auto ck = al_map_get_or(consts, al_fx_add(int64_t{19}, k), int64_t{0});
      const auto fail = (((!((oc_s & kb) == int64_t{0})) && (!al_truthy(xav_a64_sa_str_base_mark_p(ck)))) ||
        ((!((oc_v & kb) == int64_t{0})) && (!al_truthy(xav_a64_sa_vec_base_mark_p(ck)))));
      return xav_a64_sa_cs_oc_bad_loop(
        al_fx_add(k, int64_t{1}),
        sa_cs,
        oc_s,
        oc_v,
        consts,
        al_if(al_truthy(fail), [&]() { return (bad | kb); }, [&]() { return bad; })
      );
    }
  }
}

/// Return bits `19..27` of `x19..x27` violating direct store-sink (`cs-stin`) or `cs-oc-wr` of `cs9` in main pass `st`.
[[nodiscard]] int64_t xav_a64_sa_cs_bad_store_word(int64_t cs9, std::vector<AlVal> st) {
  if (cs9 == int64_t{0}) {
    return int64_t{0};
  } else {
    const auto sa_raw = al_at_c<25>(st);
    const auto sa_cs = (al_shr(((sa_raw & int64_t{1073741823}) | al_shr(sa_raw, int64_t{30})), int64_t{19}) & int64_t{511});
    if (sa_cs == int64_t{0}) {
      return int64_t{0};
    } else {
      const auto h0 = (sa_cs & (al_shr(cs9, int64_t{9}) & int64_t{511}));
      const auto oc_wr = (al_shr(cs9, int64_t{36}) & int64_t{511});
      const auto h1 = [&]() -> AlVal {
        if (oc_wr == int64_t{0}) {
          return int64_t{0};
        } else {
          return (xav_a64_sa_cs_oc_bad_loop(
            int64_t{0},
            sa_cs,
            (al_shr(cs9, int64_t{18}) & int64_t{511}),
            (al_shr(cs9, int64_t{27}) & int64_t{511}),
            al_at_c<13>(st),
            int64_t{0}
          ) & oc_wr);
        }
      }();
      return al_shl((h0 | h1), int64_t{19});
    }
  }
}

/// Wrapper around `xav-a64-sa-cs-bad-store-word` extracting `sv[9]` from nullable summary `sv`.
[[nodiscard]] int64_t xav_a64_sa_cs_bad_store(std::optional<std::vector<AlVal>> sv, std::vector<AlVal> st) {
  if (al_is_vec(sv) && (al_len(sv) >= int64_t{10})) {
    return xav_a64_sa_cs_bad_store_word(al_at_c<9>(sv), st);
  } else {
    return int64_t{0};
  }
}

/// Override `xav-a64-call-sa-pack` result `pack` when caller's tainted `x19..x27` hits `cs-ret` or violates `cs-oc-ret` in `cs9`.
[[nodiscard]] int64_t xav_a64_sa_cs_pack_word(int64_t cs9, std::vector<AlVal> st, int64_t pack) {
  if (cs9 == int64_t{0}) {
    return pack;
  } else {
    const auto sa_raw = al_at_c<25>(st);
    const auto sa_cs = (al_shr(((sa_raw & int64_t{1073741823}) | al_shr(sa_raw, int64_t{30})), int64_t{19}) & int64_t{511});
    if (sa_cs == int64_t{0}) {
      return pack;
    } else {
      const auto h0 = (sa_cs & (cs9 & int64_t{511}));
      const auto oc_ret = (al_shr(cs9, int64_t{45}) & int64_t{511});
      const auto h1 = [&]() -> AlVal {
        if ((!(h0 == int64_t{0})) || (oc_ret == int64_t{0})) {
          return int64_t{0};
        } else {
          return (xav_a64_sa_cs_oc_bad_loop(
            int64_t{0},
            sa_cs,
            (al_shr(cs9, int64_t{18}) & int64_t{511}),
            (al_shr(cs9, int64_t{27}) & int64_t{511}),
            al_at_c<13>(st),
            int64_t{0}
          ) & oc_ret);
        }
      }();
      if ((h0 | h1) == int64_t{0}) {
        return pack;
      } else {
        const auto fp_b = al_if(((cs9 & int64_t{18014398509481984LL}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_shl(int64_t{4294902015LL}, int64_t{8}); });
        const auto tc_b = (((cs9 & int64_t{36028797018963968LL}) == int64_t{0}) ? int64_t{0} : int64_t{1099511627776LL});
        return ((pack & int64_t{1152914907537080319LL}) | (int64_t{255} | (fp_b | tc_b)));
      }
    }
  }
}

/// Wrapper around `xav-a64-sa-cs-pack-word` extracting `sv[9]` from nullable summary `sv`.
[[nodiscard]] int64_t xav_a64_sa_cs_pack(std::optional<std::vector<AlVal>> sv, std::vector<AlVal> st, int64_t pack) {
  if (al_is_vec(sv) && (al_len(sv) >= int64_t{10})) {
    return xav_a64_sa_cs_pack_word(al_at_c<9>(sv), st, pack);
  } else {
    return pack;
  }
}

