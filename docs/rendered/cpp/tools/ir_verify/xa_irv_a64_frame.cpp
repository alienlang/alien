// [Alien pure view (cpp) | 167 fns, 0 structs | 0 effectful]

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
[[nodiscard]] bool xav_a64_k48_p(int64_t c);
[[nodiscard]] std::string xav_a64_unwind_deliver_err(auto tgt, std::vector<AlVal> st);
[[nodiscard]] int64_t xav_a64_catch_unwind_len(std::vector<AlVal> imap, int64_t s, int64_t e);
[[nodiscard]] XaiStrIntMap xav_a64_gc_inc_refs(std::vector<AlVal> refs, XaiStrIntMap pc);
[[nodiscard]] AlVal xav_a64_sa_sh_generic(AlSym op, std::vector<AlVal> ins, int64_t sp_rel, int64_t spm, int64_t tcm, auto so_in, auto so_out, std::vector<AlVal> nv);
[[nodiscard]] std::vector<AlVal> xav_a64_sa_oc_record(std::vector<AlVal> acc, int64_t oc_k, int64_t v0);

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

/// Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF).
[[nodiscard]] bool xav_a64_fs_priv_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mrs-sysreg")) || al_equal(xar_case_k, al_sym("msr-sysreg")) || al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc")) || al_equal(xar_case_k, al_sym("wfi")) || al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau"))) {
    return true;
  } else {
    return false;
  }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
[[nodiscard]] bool xav_a64_fs_sysreg_readable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
    case int64_t{16389}:
    case int64_t{16432}:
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

/// True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
[[nodiscard]] bool xav_a64_fs_sysreg_writable_p(int64_t enc) {
  const auto xar_case_k = enc;
  switch (al_int(xar_case_k)) {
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

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access.
// local
[[nodiscard]] bool xav_a64_sysreg_readable_p(int64_t enc) {
  return ((enc == int64_t{16640}) || xav_a64_fs_sysreg_readable_p(enc));
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access.
// local
[[nodiscard]] bool xav_a64_sysreg_writable_p(int64_t enc) {
  return ((enc == int64_t{16640}) || xav_a64_fs_sysreg_writable_p(enc));
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
/// reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
[[nodiscard]] std::string xav_a64_chk_d4a_op(std::vector<AlVal> ins, std::string fn_name, int64_t idx, bool strict_p, bool allow_priv) {
  if (strict_p && (!allow_priv)) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(al_head(ins)));
  } else if (strict_p && allow_priv && (!xav_a64_fs_priv_op_p(al_head(ins)))) {
    return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: ", al_str(al_head(ins)));
  } else {
    const auto op = al_head(ins);
    const auto n = xav_list_len(ins);
    const auto fs_p = al_and(strict_p, [&]() -> AlVal { return allow_priv; });
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("mrs-sysreg"))) {
      if (!((n == int64_t{3}) &&
        al_truthy(xav_a64_gpr30_p(xav_i1(ins))) &&
        al_truthy(xav_a64_fx_p(xav_i2(ins))) &&
        (xav_i2(ins) >= int64_t{0}) &&
        (xav_i2(ins) <= int64_t{65535}))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid mrs-sysreg operands");
      } else if (!(al_truthy((al_truthy(fs_p) ? xav_a64_fs_sysreg_readable_p(xav_i2(ins)) : xav_a64_sysreg_readable_p(xav_i2(ins)))))) {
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
      } else if (!(al_truthy((al_truthy(fs_p) ? xav_a64_fs_sysreg_writable_p(xav_i2(ins)) : xav_a64_sysreg_writable_p(xav_i2(ins)))))) {
        return al_cat(fn_name, "@", al_str(idx), ": disallowed msr-sysreg encoding: ", al_str(xav_i2(ins)));
      } else {
        return "";
      }
    } else if (al_equal(xar_case_k, al_sym("hvc")) || al_equal(xar_case_k, al_sym("smc"))) {
      if (!((n == int64_t{2}) &&
        al_truthy(xav_a64_fx_p(xav_i1(ins))) &&
        (xav_i1(ins) >= int64_t{0}) &&
        (xav_i1(ins) <= int64_t{65535}))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " immediate");
      } else if (al_truthy(fs_p) && (!(xav_i1(ins) == int64_t{0}))) {
        return al_cat(fn_name, "@", al_str(idx), ": disallowed ", al_str(op), " immediate under --allow-priv-isa (only #0 allowed): ", al_str(xav_i1(ins)));
      } else {
        return "";
      }
    } else if (al_equal(xar_case_k, al_sym("wfi"))) {
      if (n == int64_t{1}) {
        return "";
      } else {
        return al_cat(fn_name, "@", al_str(idx), ": unexpected operand on wfi");
      }
    } else if (al_equal(xar_case_k, al_sym("dc-cvac")) || al_equal(xar_case_k, al_sym("dc-civac")) || al_equal(xar_case_k, al_sym("dc-ivac")) || al_equal(xar_case_k, al_sym("ic-ivau"))) {
      if (!((n == int64_t{2}) && al_truthy(xav_a64_gpr30_p(xav_i1(ins))))) {
        return al_cat(fn_name, "@", al_str(idx), ": invalid ", al_str(op), " register operand");
      } else if (xav_i1(ins) == int64_t{28}) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden ", al_str(op), " from x28");
      } else if (al_eq(op, al_sym("dc-ivac")) && (xav_i1(ins) == int64_t{29})) {
        return al_cat(fn_name, "@", al_str(idx), ": forbidden dc-ivac from frame pointer x29");
      } else {
        return "";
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

/// True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0).
[[nodiscard]] bool xav_a64_gc_err_val_bad_p(AlVal tgt, std::vector<AlVal> st) {
  return (al_is_str(tgt) &&
    (al_equal(tgt, "rt_err_val") || al_equal(tgt, "rt_err_i64_val")) &&
    (!((al_at_c<4>(st) & int64_t{1}) == int64_t{0})));
}

/// True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`).
// local
[[nodiscard]] bool xav_a64_forged_val_p(std::vector<AlVal> st) {
  return (al_has(al_at_c<13>(st), int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto v = al_get(al_at_c<13>(st), int64_t{0});
      const auto tg = (v & int64_t{7});
      return (xav_a64_k48_p(v) && (!(tg == int64_t{0})) && (!(v == int64_t{7})));
    }()));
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
  } else if (al_equal(tgt, "rt_err_i64_val") || al_equal(tgt, "rt_err_val")) {
    if (!((pm8 & int64_t{1}) == int64_t{0})) {
      return xav_a64_arg_bad_msg(int64_t{1}, pm_ptr, tgt, fn_name, idx);
    } else if (xav_a64_forged_val_p(st)) {
      return al_cat(fn_name, "@", al_str(idx), ": forged tagged constant in x0 passed to ", tgt);
    } else {
      return "";
    }
  } else if (pm8 == int64_t{0}) {
    return "";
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

/// True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
/// save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
[[nodiscard]] bool xav_a64_cd_stp_pre_p(std::vector<AlVal> ins) {
  return (al_eq(al_head(ins), al_sym("stp-pre")) &&
    al_equal(xav_i3(ins), int64_t{31}) &&
    al_equal(xav_i4(ins), int64_t{-2}) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    al_truthy(fixnump(xav_i2(ins))) &&
    (xav_i1(ins) >= int64_t{0}) &&
    (xav_i1(ins) < int64_t{16}) &&
    (xav_i2(ins) >= int64_t{0}) &&
    (xav_i2(ins) < int64_t{16}));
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
    const auto allow_priv = ((al_len(ctx) > int64_t{11}) && (!al_is_null(al_at_c<11>(ctx))));
    if (strict_p && ((!al_truthy(allow_priv)) || (!xav_a64_fs_priv_op_p(op)))) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden privileged/system instruction under --strict-unpriv: ", al_str(op));
    } else if (al_eq(op, al_sym("dc-ivac")) && xav_a64_frame_addr_reg_p(xav_i1(ins), st)) {
      return al_cat(fn_name, "@", al_str(idx), ": forbidden dc-ivac from frame/stack/TC/unknown pointer x", al_str(xav_i1(ins)));
    } else if ((al_eq(op, al_sym("msr-sysreg")) ||
        al_eq(op, al_sym("tlbi-aside1is")) ||
        al_eq(op, al_sym("tlbi-vae1is")) ||
        al_eq(op, al_sym("dc-cvac")) ||
        al_eq(op, al_sym("dc-civac")) ||
        al_eq(op, al_sym("ic-ivau"))) &&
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
/// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
/// `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
/// `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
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
    const auto cm = (chk_m & al_at_c<33>(st));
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
              al_equal(lbl, "rt_b_vec2") ||
              al_equal(lbl, "rt_b_equal") ||
              al_equal(lbl, "rt_b_str_eq") ||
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

/// True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound.
[[nodiscard]] bool xav_a64_off_ok_p(int64_t x) {
  return ((x >= int64_t{-1000000000}) && (x <= int64_t{1000000000}));
}

/// Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil.
[[nodiscard]] std::optional<int64_t> xav_a64_off_add(int64_t bo, int64_t delta) {
  if (xav_a64_off_ok_p(bo) && xav_a64_off_ok_p(delta)) {
    const auto s = al_fx_add(bo, delta);
    if (xav_a64_off_ok_p(s)) {
      return s;
    } else {
      return std::nullopt;
    }
  } else {
    return std::nullopt;
  }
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

/// Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
/// or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
[[nodiscard]] std::optional<int64_t> xav_a64_movw_k48(auto op, int64_t imm, int64_t hw) {
  if (!((imm >= int64_t{0}) && (imm <= int64_t{65535}) && (hw >= int64_t{0}) && (hw <= int64_t{3}))) {
    return std::nullopt;
  } else {
    const auto lo = xav_a64_movw_lo(op, imm, hw);
    const auto hi = xav_a64_movw_hi(op, imm, hw);
    if (hi == int64_t{0}) {
      return lo;
    } else if (hi == int64_t{65535}) {
      return al_fx_sub(lo, int64_t{281474976710656LL});
    } else {
      return std::nullopt;
    }
  }
}

/// Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
/// when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
[[nodiscard]] std::optional<int64_t> xav_a64_movk_k48(int64_t old, int64_t imm, int64_t hw) {
  if (!(xav_a64_k48_p(old) &&
    (imm >= int64_t{0}) &&
    (imm <= int64_t{65535}) &&
    (hw >= int64_t{0}) &&
    (hw <= int64_t{3}))) {
    return std::nullopt;
  } else {
    const auto lo0 = (old & int64_t{281474976710655LL});
    if (hw <= int64_t{2}) {
      const auto sh = al_fx_mul(hw, int64_t{16});
      const auto lo = ((lo0 & (al_shl(int64_t{65535}, sh) ^ int64_t{281474976710655LL})) | al_shl(imm, sh));
      if (old < int64_t{0}) {
        return al_fx_sub(lo, int64_t{281474976710656LL});
      } else {
        return lo;
      }
    } else if (imm == int64_t{0}) {
      return lo0;
    } else if (imm == int64_t{65535}) {
      return al_fx_sub(lo0, int64_t{281474976710656LL});
    } else {
      return std::nullopt;
    }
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

/// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
/// `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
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

/// True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`).
// local
[[nodiscard]] bool xav_a64_gc_lsel_arm_fix_p(auto a, XaiStrSet acc) {
  return ((al_is_pair(a) &&
      al_equal(xav_air_id(al_head(a)), "i") &&
      al_is_pair(al_tail(a)) &&
      al_equal(al_nth(int64_t{1}, a), int64_t{0})) ||
    al_truthy([&]() -> AlVal {
      const auto sn = xav_air_id(a);
      return (al_is_str(sn) && al_has(acc, sn));
    }()));
}

/// True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums.
[[nodiscard]] bool xav_a64_gc_lsel_fix_p(auto dst, auto rhs, XaiStrSet acc) {
  return (al_is_pair(dst) &&
    al_is_pair(al_tail(dst)) &&
    al_equal(xav_air_id(al_nth(int64_t{1}, dst)), "val") &&
    al_is_pair(rhs) &&
    al_equal(xav_air_id(al_head(rhs)), "l.select") &&
    (xav_list_len(rhs) == int64_t{4}) &&
    xav_a64_gc_lsel_arm_fix_p(al_nth(int64_t{2}, rhs), acc) &&
    xav_a64_gc_lsel_arm_fix_p(al_nth(int64_t{3}, rhs), acc));
}

/// True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause.
// local
[[nodiscard]] bool xav_a64_gc_any_handler_p(auto blks) {
  if (!al_is_pair(blks)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto b = al_head(blks);
    const auto body = [&]() -> AlVal {
      if (al_is_pair(b) &&
        al_equal(xav_air_id(al_head(b)), "block") &&
        (xav_list_len(b) >= int64_t{4})) {
        return al_tail(al_tail(al_tail(b)));
      } else {
        return nullptr;
      }
    }();
    return al_and(
      al_is_pair(body),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(al_head(body)),
          [&]() -> AlVal {
            return al_and(
              al_equal(xav_air_id(al_head(al_head(body))), "attrs"),
              [&]() -> AlVal {
                return xav_a64_gc_attrs_has_p(al_tail(al_head(body)), "handler");
              }
            );
          }
        );
      }
    );
  }())) {
    return true;
  } else {
    return xav_a64_gc_any_handler_p(al_tail(blks));
  }
}

/// Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block).
// local
[[nodiscard]] std::tuple<AlVal, AlMap, XaiStrIntMap> xav_a64_gc_entry_cfg(auto blks, auto entry, AlMap bm, XaiStrIntMap pc) {
  if (!al_is_pair(blks)) {
    return std::make_tuple(entry, bm, pc);
  } else {
    const auto b = al_head(blks);
    if (al_is_pair(b) &&
      al_equal(xav_air_id(al_head(b)), "block") &&
      (xav_list_len(b) >= int64_t{4})) {
      const auto bn = xav_air_id(al_nth(int64_t{1}, b));
      const auto body = al_tail(al_tail(al_tail(b)));
      const auto tm = xav_a64_gc_last_elem(body);
      const auto pc1 = xav_a64_gc_inc_refs(xav_a64_gc_bparam_term_edges(tm), pc);
      return xav_a64_gc_entry_cfg(
        al_tail(blks),
        al_if(al_is_null(entry), [&]() { return bn; }, [&]() { return entry; }),
        al_if(al_is_str(bn), [&]() { return al_put(bm, bn, b); }, [&]() { return bm; }),
        pc1
      );
    } else {
      return xav_a64_gc_entry_cfg(al_tail(blks), entry, bm, pc);
    }
  }
}

/// Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`.
// local
[[nodiscard]] XaiStrIntMap xav_a64_gc_inc_refs(std::vector<AlVal> refs, XaiStrIntMap pc) {
  if (al_list_empty(refs)) {
    return pc;
  } else {
    const auto bn = al_head(al_head(refs));
    return xav_a64_gc_inc_refs(
      al_tail(refs),
      al_if(al_is_str(bn), [&]() { return al_put(pc, bn, al_fx_add(al_map_get_or(pc, bn, int64_t{0}), int64_t{1})); }, [&]() { return pc; })
    );
  }
}

/// True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`.
// local
[[nodiscard]] bool xav_a64_gc_pure_trap_p(AlMap bm, std::string bn) {
  const auto b = al_map_get_or(bm, bn, nullptr);
  if (!(al_is_pair(b) && (xav_list_len(b) >= int64_t{4}))) {
    return false;
  } else {
    const auto body0 = al_tail(al_tail(al_tail(b)));
    const auto body = [&]() -> AlVal {
      if (al_is_pair(body0) &&
        al_is_pair(al_head(body0)) &&
        al_equal(xav_air_id(al_head(al_head(body0))), "attrs")) {
        return al_tail(body0);
      } else {
        return body0;
      }
    }();
    return (al_is_pair(body) &&
      al_is_null(al_tail(body)) &&
      al_is_pair(al_head(body)) &&
      al_equal(xav_air_id(al_head(al_head(body))), "trap"));
  }
}

/// True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops.
// local
[[nodiscard]] bool xav_a64_gc_guard_body_pure_p(auto insts) {
  if ((!al_is_pair(insts)) || al_is_null(al_tail(insts))) {
    return true;
  } else {
    const auto it = al_head(insts);
    const auto rhs = [&]() -> AlVal {
      if (al_is_pair(it) &&
        al_equal(xav_air_id(al_head(it)), "=") &&
        (xav_list_len(it) >= int64_t{3})) {
        return al_nth(int64_t{2}, it);
      } else {
        return it;
      }
    }();
    const auto op = al_if(al_is_pair(rhs), [&]() { return xav_air_id(al_head(rhs)); }, [&]() { return ""; });
    if (al_equal(op, "call") ||
      al_equal(op, "call.u") ||
      al_equal(op, "call.clo") ||
      al_equal(op, "call.rt") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "l.catch.enter")) {
      return false;
    } else {
      return xav_a64_gc_guard_body_pure_p(al_tail(insts));
    }
  }
}

/// Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil.
// local
[[nodiscard]] AlVal xav_a64_gc_plain_bref(auto ref) {
  if (al_is_pair(ref)) {
    if (al_is_null(al_tail(ref))) {
      return xav_air_id(al_head(ref));
    } else {
      return nullptr;
    }
  } else {
    return xav_air_id(ref);
  }
}

/// Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil.
// local
[[nodiscard]] AlVal xav_a64_gc_match_fix_guard(AlMap defs, std::string cond_nm, std::string want_op) {
  const auto p1 = al_map_get_or(defs, cond_nm, nullptr);
  if (!(al_is_pair(p1) &&
    al_equal(xav_air_id(al_head(p1)), want_op) &&
    (xav_list_len(p1) == int64_t{3}))) {
    return nullptr;
  } else {
    const auto a1 = al_nth(int64_t{1}, p1);
    const auto a2 = al_nth(int64_t{2}, p1);
    const auto mnm = [&]() -> AlVal {
      if (al_is_pair(a2) &&
        al_equal(xav_air_id(al_head(a2)), "i") &&
        al_equal(al_nth(int64_t{1}, a2), int64_t{0})) {
        return xav_air_id(a1);
      } else if (al_is_pair(a1) &&
        al_equal(xav_air_id(al_head(a1)), "i") &&
        al_equal(al_nth(int64_t{1}, a1), int64_t{0})) {
        return xav_air_id(a2);
      } else {
        return nullptr;
      }
    }();
    const auto p2 = al_if(al_is_str(mnm), [&]() { return al_map_get_or(defs, mnm, nullptr); }, [&]() { return nullptr; });
    if (!(al_is_pair(p2) &&
      al_equal(xav_air_id(al_head(p2)), "l.and") &&
      (xav_list_len(p2) == int64_t{3}))) {
      return nullptr;
    } else {
      const auto b1 = al_nth(int64_t{1}, p2);
      const auto b2 = al_nth(int64_t{2}, p2);
      const auto bnm = [&]() -> AlVal {
        if (al_is_pair(b2) &&
          al_equal(xav_air_id(al_head(b2)), "i") &&
          al_equal(al_nth(int64_t{1}, b2), int64_t{7})) {
          return xav_air_id(b1);
        } else if (al_is_pair(b1) &&
          al_equal(xav_air_id(al_head(b1)), "i") &&
          al_equal(al_nth(int64_t{1}, b1), int64_t{7})) {
          return xav_air_id(b2);
        } else {
          return nullptr;
        }
      }();
      const auto p3 = al_if(al_is_str(bnm), [&]() { return al_map_get_or(defs, bnm, nullptr); }, [&]() { return nullptr; });
      if (al_is_pair(p3) &&
        al_equal(xav_air_id(al_head(p3)), "l.val.bits") &&
        (xav_list_len(p3) == int64_t{2})) {
        return xav_air_id(al_nth(int64_t{1}, p3));
      } else {
        return nullptr;
      }
    }
  }
}

/// Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`.
// local
[[nodiscard]] AlMap xav_a64_gc_blk_defs(auto insts, AlMap m) {
  if ((!al_is_pair(insts)) || al_is_null(al_tail(insts))) {
    return m;
  } else {
    const auto it = al_head(insts);
    const auto m1 = [&]() -> AlVal {
      if (al_is_pair(it) &&
        al_equal(xav_air_id(al_head(it)), "=") &&
        (xav_list_len(it) >= int64_t{3}) &&
        al_is_pair(al_nth(int64_t{1}, it)) &&
        (!(al_is_pair(al_head(al_nth(int64_t{1}, it)))))) {
        const auto dnm = xav_air_id(al_head(al_nth(int64_t{1}, it)));
        if (al_is_str(dnm)) {
          return al_put(m, dnm, al_nth(int64_t{2}, it));
        } else {
          return m;
        }
      } else {
        return m;
      }
    }();
    return xav_a64_gc_blk_defs(al_tail(insts), m1);
  }
}

/// Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`.
// local
[[nodiscard]] XaiStrSet xav_a64_gc_entry_guards_loop(AlMap bm, XaiStrIntMap pc, auto bn, XaiStrSet vis, int64_t fuel, XaiStrSet acc) {
  if ((fuel <= int64_t{0}) || (!al_is_str(bn)) || al_has(vis, bn) || (!(al_has(bm, bn)))) {
    return acc;
  } else {
    const auto b = al_get(bm, bn);
    const auto body0 = al_tail(al_tail(al_tail(b)));
    const auto body = [&]() -> AlVal {
      if (al_is_pair(body0) &&
        al_is_pair(al_head(body0)) &&
        al_equal(xav_air_id(al_head(al_head(body0))), "attrs")) {
        return al_tail(body0);
      } else {
        return body0;
      }
    }();
    const auto tm = xav_a64_gc_last_elem(body);
    if (!(xav_a64_gc_guard_body_pure_p(body) &&
      al_is_pair(tm) &&
      al_equal(xav_air_id(al_head(tm)), "br") &&
      (xav_list_len(tm) == int64_t{4}))) {
      return acc;
    } else {
      const auto cn = xav_air_id(al_nth(int64_t{1}, tm));
      const auto t0 = xav_a64_gc_plain_bref(al_nth(int64_t{2}, tm));
      const auto t1 = xav_a64_gc_plain_bref(al_nth(int64_t{3}, tm));
      const auto tr0 = (al_is_str(t0) && xav_a64_gc_pure_trap_p(bm, t0));
      const auto tr1 = (al_is_str(t1) && xav_a64_gc_pure_trap_p(bm, t1));
      const auto defs = al_if((al_is_str(cn) && (al_truthy(tr0) || al_truthy(tr1))), [&]() { return xav_a64_gc_blk_defs(body, {}); }, [&]() { return AlMap{}; });
      if (al_truthy(tr1) &&
        (!al_truthy(tr0)) &&
        al_is_str(t0) &&
        (al_map_get_or(pc, t0, int64_t{0}) == int64_t{1})) {
        const auto v = al_if(al_is_str(cn), [&]() { return xav_a64_gc_match_fix_guard(defs, cn, "l.eq"); }, [&]() { return nullptr; });
        return xav_a64_gc_entry_guards_loop(
          bm,
          pc,
          t0,
          al_put(vis, bn, true),
          al_fx_sub(fuel, int64_t{1}),
          al_if(al_is_str(v), [&]() { return al_put(acc, v, true); }, [&]() { return acc; })
        );
      } else if (al_truthy(tr0) &&
        (!al_truthy(tr1)) &&
        al_is_str(t1) &&
        (al_map_get_or(pc, t1, int64_t{0}) == int64_t{1})) {
        const auto v = al_if(al_is_str(cn), [&]() { return xav_a64_gc_match_fix_guard(defs, cn, "l.ne"); }, [&]() { return nullptr; });
        return xav_a64_gc_entry_guards_loop(
          bm,
          pc,
          t1,
          al_put(vis, bn, true),
          al_fx_sub(fuel, int64_t{1}),
          al_if(al_is_str(v), [&]() { return al_put(acc, v, true); }, [&]() { return acc; })
        );
      } else {
        return acc;
      }
    }
  }
}

/// Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists).
[[nodiscard]] XaiStrSet xav_a64_gc_entry_fix_guards(auto blks, XaiStrSet acc) {
  if ((!al_is_pair(blks)) || xav_a64_gc_any_handler_p(blks)) {
    return acc;
  } else {
    const auto [entry, bm, pc] = xav_a64_gc_entry_cfg(blks, nullptr, {}, AlMap{});
    if (al_is_str(entry) && (al_map_get_or(pc, entry, int64_t{0}) == int64_t{0})) {
      return xav_a64_gc_entry_guards_loop(bm, pc, entry, AlMap{}, int64_t{16}, acc);
    } else {
      return acc;
    }
  }
}

/// Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`).
[[nodiscard]] AlVal xav_a64_sa_spoff_ub_store(AlSym op, std::vector<AlVal> ins, auto so_in, auto so_out) {
  if (al_is_null(so_in)) {
    return so_out;
  } else if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
    al_equal(xav_i2(ins), int64_t{29}) &&
    (xav_i3(ins) < int64_t{0}) &&
    (xav_i3(ins) >= int64_t{-1000}) &&
    al_truthy(fixnump(xav_i1(ins))) &&
    al_has(so_in, al_fx_add(int64_t{500}, xav_i1(ins)))) {
    return al_put(al_if(al_is_null(so_out), [&]() { return AlMap{}; }, [&]() { return so_out; }), al_fx_add(int64_t{7000}, xav_i3(ins)), al_get(so_in, al_fx_add(int64_t{500}, xav_i1(ins))));
  } else if (al_eq(op, al_sym("stp-off")) &&
    al_equal(xav_i3(ins), int64_t{29}) &&
    al_truthy(fixnump(xav_i4(ins))) &&
    (xav_i4(ins) < int64_t{0}) &&
    (xav_i4(ins) >= int64_t{-125})) {
    const auto o1 = al_fx_mul(int64_t{8}, xav_i4(ins));
    const auto o2 = al_fx_add(o1, int64_t{8});
    const auto r1 = xav_i1(ins);
    const auto r2 = xav_i2(ins);
    const auto s1 = al_if((al_truthy(fixnump(r1)) && al_has(so_in, al_fx_add(int64_t{500}, r1))), [&]() { return al_put(al_if(al_is_null(so_out), [&]() { return AlMap{}; }, [&]() { return so_out; }), al_fx_add(int64_t{7000}, o1), al_get(so_in, al_fx_add(int64_t{500}, r1))); }, [&]() { return so_out; });
    if (al_truthy(fixnump(r2)) && al_has(so_in, al_fx_add(int64_t{500}, r2))) {
      return al_put(al_if(al_is_null(s1), [&]() { return AlMap{}; }, [&]() { return s1; }), al_fx_add(int64_t{7000}, o2), al_get(so_in, al_fx_add(int64_t{500}, r2)));
    } else {
      return s1;
    }
  } else {
    return so_out;
  }
}

/// Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op).
[[nodiscard]] AlVal xav_a64_sa_step_u8idx(AlSym op, std::vector<AlVal> ins, auto so_in, auto so_out) {
  const auto d = xav_i1(ins);
  if (!(al_truthy(fixnump(d)) && (d >= int64_t{0}) && (d < int64_t{30}))) {
    return so_out;
  } else if (al_eq(op, al_sym("ldr-b")) || al_eq(op, al_sym("ldur-b")) || al_eq(op, al_sym("ldr-rb"))) {
    return al_put(al_if(al_is_null(so_out), [&]() { return AlMap{}; }, [&]() { return so_out; }), al_fx_add(int64_t{550}, d), int64_t{1});
  } else if (al_eq(op, al_sym("mov-rr")) &&
    (!al_is_null(so_in)) &&
    al_truthy(fixnump(xav_i2(ins))) &&
    al_has(so_in, al_fx_add(int64_t{550}, xav_i2(ins)))) {
    return al_put(al_if(al_is_null(so_out), [&]() { return AlMap{}; }, [&]() { return so_out; }), al_fx_add(int64_t{550}, d), int64_t{1});
  } else {
    return so_out;
  }
}

/// Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS).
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
    int64_t{561850441793536LL},
    int64_t{126100789566636031LL},
  };
}

/// Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
[[nodiscard]] std::vector<AlVal> xav_a64_sa_sum_or(std::vector<AlVal> a, std::vector<AlVal> b) {
  const auto ta = al_at_c<7>(a);
  const auto tb = al_at_c<7>(b);
  const auto ha = (al_shr(ta, int64_t{51}) & int64_t{255});
  const auto hb = (al_shr(tb, int64_t{51}) & int64_t{255});
  const auto tlo = (((ta & int64_t{8589934591LL}) | (tb & int64_t{8589934591LL})) | al_shl(al_if((ha > hb), [&]() { return ha; }, [&]() { return hb; }), int64_t{51}));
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
    (al_at_c<8>(a) | al_at_c<8>(b)),
    (al_at_c<9>(a) | al_at_c<9>(b)),
  };
}

/// True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`.
[[nodiscard]] bool xav_a64_sa_alu1_sp_p(AlSym op) {
  const auto xar_case_k = op;
  if (al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i"))) {
    return true;
  } else {
    return false;
  }
}

/// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
[[nodiscard]] std::tuple<AlMap, int64_t, int64_t, XaiIntIntMap, int64_t> xav_a64_sa_fail_closed(std::vector<AlVal> order, AlMap sums) {
  const auto top = xav_a64_sa_top_sum(int64_t{255});
  return std::make_tuple(xav_list_fold(
    [=](AlMap acc, auto nm) -> AlMap {
      return al_put(acc, nm, top);
    },
    sums,
    order
  ), al_at_c<0>(top), int64_t{1023}, al_put(AlMap{}, int64_t{-1}, int64_t{1023}), al_at_c<9>(top));
}

/// Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`.
[[nodiscard]] int64_t xav_a64_sa_ldp_tcm(AlSym op, int64_t r1, int64_t r2, int64_t b, int64_t off, auto sp_off, int64_t tcm0) {
  const auto t1 = xav_a64_tcm_set_nt5(xav_a64_tcm_set_nt5(tcm0, r1, nullptr), r2, nullptr);
  if (al_eq(op, al_sym("ldp-off")) &&
    al_equal(b, int64_t{29}) &&
    (!al_is_null(sp_off)) &&
    al_has(sp_off, int64_t{380})) {
    if (al_get(sp_off, int64_t{380}) == off) {
      return xav_a64_tcm_set_nt5(t1, r1, true);
    } else if (al_get(sp_off, int64_t{380}) == al_fx_add(off, int64_t{8})) {
      return xav_a64_tcm_set_nt5(t1, r2, true);
    } else {
      return t1;
    }
  } else {
    return t1;
  }
}

/// Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
/// matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
[[nodiscard]] int64_t xav_a64_sa_find_x1_spill(std::vector<AlVal> imap, int64_t s, int64_t j) {
  if (j < s) {
    return int64_t{0};
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
      al_equal(xav_i1(ins), int64_t{1}) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      (xav_i3(ins) < int64_t{0})) {
      return xav_i3(ins);
    } else if (al_eq(op, al_sym("lbl")) ||
      al_eq(op, al_sym("bl")) ||
      al_eq(op, al_sym("blr")) ||
      al_eq(op, al_sym("b")) ||
      al_eq(op, al_sym("br")) ||
      al_eq(op, al_sym("ret"))) {
      return int64_t{0};
    } else if (!((xav_a64_gpr_write_mask(ins) & int64_t{2}) == int64_t{0})) {
      return int64_t{0};
    } else {
      return xav_a64_sa_find_x1_spill(imap, s, al_fx_sub(j, int64_t{1}));
    }
  }
}

/// Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
/// probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
[[nodiscard]] int64_t xav_a64_sa_tsink_mask(int64_t tr) {
  const auto lo = al_if((!((tr & int64_t{2199023255552LL}) == int64_t{0})), [&]() { return (al_shr(tr, int64_t{33}) & int64_t{255}); }, [&]() { return (tr & int64_t{255}); });
  const auto hi = al_if((!((tr & int64_t{1125899906842624LL}) == int64_t{0})), [&]() { return al_shl((al_shr(tr, int64_t{42}) & int64_t{255}), int64_t{8}); }, [&]() { return (tr & int64_t{65280}); });
  const auto hn = al_shl((al_shr(tr, int64_t{51}) & int64_t{255}), int64_t{51});
  return (lo | (hi | (hn | (tr & int64_t{8589869056LL}))));
}

/// Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
/// the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
[[nodiscard]] AlVal xav_a64_sa_generic_spoff(AlSym op, std::vector<AlVal> ins, auto sp_off, int64_t tcm, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5) {
  if (al_eq(op, al_sym("stp-off")) &&
    al_equal(xav_i3(ins), int64_t{29}) &&
    al_truthy(fixnump(xav_i4(ins))) &&
    (xav_i4(ins) < int64_t{0})) {
    const auto o1 = al_fx_mul(int64_t{8}, xav_i4(ins));
    const auto o2 = al_fx_add(o1, int64_t{8});
    const auto r1 = xav_i1(ins);
    const auto r2 = xav_i2(ins);
    const auto k2 = al_and(
      fixnump(r2),
      [&]() -> AlVal {
        return al_and(
          xav_a64_tcm_nt5_p(tcm, r2),
          [&]() -> AlVal {
            return (!((xav_a64_p_get(r2, p0, p1, p2, p3, p4, p5) & int64_t{1024}) == int64_t{0}));
          }
        );
      }
    );
    const auto k1 = al_and(
      fixnump(r1),
      [&]() -> AlVal {
        return al_and(
          xav_a64_tcm_nt5_p(tcm, r1),
          [&]() -> AlVal {
            return (!((xav_a64_p_get(r1, p0, p1, p2, p3, p4, p5) & int64_t{1024}) == int64_t{0}));
          }
        );
      }
    );
    if (al_truthy(k2)) {
      return al_put(al_if(al_is_null(sp_off), [&]() { return AlMap{}; }, [&]() { return sp_off; }), int64_t{380}, o2);
    } else if (al_truthy(k1)) {
      return al_put(al_if(al_is_null(sp_off), [&]() { return AlMap{}; }, [&]() { return sp_off; }), int64_t{380}, o1);
    } else if ((!al_is_null(sp_off)) &&
      al_has(sp_off, int64_t{380}) &&
      ((al_get(sp_off, int64_t{380}) == o1) || (al_get(sp_off, int64_t{380}) == o2))) {
      return al_del(sp_off, int64_t{380});
    } else {
      return sp_off;
    }
  } else {
    return sp_off;
  }
}

/// True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`).
[[nodiscard]] bool xav_a64_sa_str_base_mark_p(int64_t c) {
  return ((c == int64_t{-281474976720000LL}) ||
    (c == int64_t{-281474976710668LL}) ||
    (xav_a64_xstr_base_len(c) > int64_t{0}));
}

/// True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base).
[[nodiscard]] bool xav_a64_sa_vec_base_mark_p(int64_t c) {
  return (xav_a64_sa_str_base_mark_p(c) ||
    al_truthy(xav_a64_sclo_mark_p(c)) ||
    (c == int64_t{-281474976710669LL}));
}

/// True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`).
[[nodiscard]] bool xav_a64_sa_reg_shifted_p(auto sp_off, int64_t r) {
  return ((!al_is_null(sp_off)) &&
    (r >= int64_t{0}) &&
    (r < int64_t{30}) &&
    (!((al_map_get_or(sp_off, int64_t{395}, int64_t{0}) & xav_bit(r)) == int64_t{0})));
}

/// Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`).
[[nodiscard]] AlVal xav_a64_sa_sh_set(auto so, int64_t b, bool flag) {
  const auto cur = al_if(al_is_null(so), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(so, int64_t{395}, int64_t{0}); });
  if ((!flag) && (cur == int64_t{0})) {
    return so;
  } else if (flag) {
    const auto nv = (cur | xav_bit(b));
    if (nv == cur) {
      return so;
    } else {
      return al_put(al_if(al_is_null(so), [&]() { return AlMap{}; }, [&]() { return so; }), int64_t{395}, nv);
    }
  } else {
    const auto nv = (cur & (xav_bit(b) ^ int64_t{8589934591LL}));
    if (nv == cur) {
      return so;
    } else if (nv == int64_t{0}) {
      const auto m = al_del(so, int64_t{395});
      if (al_len(m) == int64_t{0}) {
        return nullptr;
      } else {
        return m;
      }
    } else {
      return al_put(so, int64_t{395}, nv);
    }
  }
}

/// Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`.
[[nodiscard]] AlVal xav_a64_sa_sh_alu1(AlSym op, int64_t d, auto sr, int64_t v, auto so_in, auto so_out) {
  if ((d < int64_t{0}) || (d >= int64_t{30})) {
    return so_out;
  } else if (v == int64_t{0}) {
    return xav_a64_sa_sh_set(so_out, d, false);
  } else if (al_eq(op, al_sym("mov-rr"))) {
    return xav_a64_sa_sh_set(
      so_out,
      d,
      (al_truthy(fixnump(sr)) && xav_a64_sa_reg_shifted_p(so_in, al_narrow<int64_t>(sr)))
    );
  } else {
    return xav_a64_sa_sh_set(so_out, d, true);
  }
}

/// Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`.
[[nodiscard]] AlVal xav_a64_sa_sh_alu2(AlSym op, int64_t d, auto s1, auto s2, int64_t v, auto so_in, auto so_out) {
  if ((d < int64_t{0}) || (d >= int64_t{30})) {
    return so_out;
  } else if (v == int64_t{0}) {
    return xav_a64_sa_sh_set(so_out, d, false);
  } else if (al_eq(op, al_sym("csel"))) {
    return xav_a64_sa_sh_set(
      so_out,
      d,
      ((al_truthy(fixnump(s1)) && xav_a64_sa_reg_shifted_p(so_in, al_narrow<int64_t>(s1))) ||
        (al_truthy(fixnump(s2)) && xav_a64_sa_reg_shifted_p(so_in, al_narrow<int64_t>(s2))))
    );
  } else {
    return xav_a64_sa_sh_set(so_out, d, true);
  }
}

/// Track shifted-pointer state in `so-out[395]` across `movk d imm hw`.
[[nodiscard]] AlVal xav_a64_sa_sh_movk(auto d, auto so_out, int64_t p0, int64_t p1, int64_t p2, int64_t p3, int64_t p4, int64_t p5) {
  if (al_truthy(fixnump(d)) &&
    (d >= int64_t{0}) &&
    (d < int64_t{30}) &&
    (!(xav_a64_p_get(d, p0, p1, p2, p3, p4, p5) == int64_t{0}))) {
    return xav_a64_sa_sh_set(so_out, al_narrow<int64_t>(d), true);
  } else {
    return so_out;
  }
}

/// Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`).
// local
[[nodiscard]] AlVal xav_a64_sa_sh_mark_span(auto so, int64_t w, int64_t hi) {
  if ((w >= hi) || (w >= int64_t{0}) || (w < int64_t{-1000})) {
    return so;
  } else {
    return xav_a64_sa_sh_mark_span(
      al_put(so, al_fx_add(int64_t{8000}, w), int64_t{1}),
      al_fx_add(w, int64_t{8}),
      hi
    );
  }
}

/// Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
/// Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
[[nodiscard]] AlVal xav_a64_sa_sh_store(AlSym op, std::vector<AlVal> ins, int64_t sp_rel, int64_t spm, int64_t tcm, auto so_in, auto so_out) {
  const auto sh = al_if(al_is_null(so_in), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(so_in, int64_t{395}, int64_t{0}); });
  const auto fp_st = al_or(
    xav_a64_fp_store_op_p(op),
    [&]() -> AlVal {
      return (al_eq(op, al_sym("str-rd")) || al_eq(op, al_sym("str-rs")) || al_eq(op, al_sym("str-rq")));
    }
  );
  const auto r1 = al_if(al_truthy(fp_st), [&]() { return int64_t{-1}; }, [&]() { return xav_i1(ins); });
  const auto r2 = [&]() -> AlVal {
    if (al_eq(op, al_sym("stp-off")) ||
      al_eq(op, al_sym("stp-pre")) ||
      al_truthy([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("stlxr-x")) || al_equal(xar_case_k, al_sym("stlxr-w")) || al_equal(xar_case_k, al_sym("stlxr-h")) || al_equal(xar_case_k, al_sym("stlxr-b")) || al_equal(xar_case_k, al_sym("casal-x")) || al_equal(xar_case_k, al_sym("casal-w")) || al_equal(xar_case_k, al_sym("casal-h")) || al_equal(xar_case_k, al_sym("casal-b"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
      return xav_i2(ins);
    } else {
      return int64_t{-1};
    }
  }();
  const auto h1 = al_or(
    fp_st,
    [&]() -> AlVal {
      return al_and(
        fixnump(r1),
        [&]() -> AlVal {
          return ((r1 >= int64_t{0}) && (r1 < int64_t{30}) && (!((sh & xav_bit(r1)) == int64_t{0})));
        }
      );
    }
  );
  const auto h2 = al_or(
    fp_st,
    [&]() -> AlVal {
      return al_and(
        fixnump(r2),
        [&]() -> AlVal {
          return ((r2 >= int64_t{0}) && (r2 < int64_t{30}) && (!((sh & xav_bit(r2)) == int64_t{0})));
        }
      );
    }
  );
  if (!(al_truthy(h1) || al_truthy(h2))) {
    return so_out;
  } else {
    const auto db = xav_a64_dyn_store_base(ins);
    if (db >= int64_t{0}) {
      const auto di = xav_a64_dyn_index(ins);
      const auto sp_hit = ((db == int64_t{29}) ||
        (db == int64_t{31}) ||
        ((db >= int64_t{0}) && (db < int64_t{31}) && (!((spm & xav_bit(db)) == int64_t{0}))) ||
        (di == int64_t{29}) ||
        (di == int64_t{31}) ||
        ((di >= int64_t{0}) && (di < int64_t{31}) && (!((spm & xav_bit(di)) == int64_t{0}))));
      const auto tc_hit = ((db == int64_t{28}) ||
        ((db >= int64_t{0}) && (db < int64_t{31}) && (!((tcm & xav_bit(db)) == int64_t{0}))) ||
        (di == int64_t{28}) ||
        ((di >= int64_t{0}) && (di < int64_t{31}) && (!((tcm & xav_bit(di)) == int64_t{0}))));
      const auto s1 = al_if(al_truthy(sp_hit), [&]() { return xav_a64_sa_sh_set(so_out, int64_t{31}, true); }, [&]() { return so_out; });
      if (al_truthy(tc_hit)) {
        return xav_a64_sa_sh_set(s1, int64_t{30}, true);
      } else {
        return s1;
      }
    } else {
      const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
      if (!al_truthy(is_st)) {
        return so_out;
      } else {
        const auto has_x = ((base == int64_t{29}) ||
          ((base == int64_t{31}) && (sp_rel <= int64_t{0})) ||
          ((!al_is_null(so_in)) && al_has(so_in, base)));
        const auto xlo = [&]() -> AlVal {
          if (base == int64_t{29}) {
            return lo;
          } else if (base == int64_t{31}) {
            return al_fx_add(sp_rel, lo);
          } else if (al_truthy(has_x)) {
            return al_fx_add(al_get(so_in, base), lo);
          } else {
            return int64_t{0};
          }
        }();
        const auto xhi = al_fx_add(xlo, al_fx_sub(hi, lo));
        const auto w0 = (xlo & int64_t{-8});
        if (al_truthy(has_x) && (xlo < int64_t{0}) && (w0 >= int64_t{-1000}) && (xhi <= int64_t{0})) {
          const auto s0 = xav_a64_sa_sh_set(so_out, int64_t{32}, true);
          if ((!al_truthy(fp_st)) &&
            (al_eq(op, al_sym("stp-off")) || al_eq(op, al_sym("stp-pre"))) &&
            ((xlo & int64_t{7}) == int64_t{0})) {
            const auto s1 = al_if(al_truthy(h1), [&]() { return al_put(s0, al_fx_add(int64_t{8000}, xlo), int64_t{1}); }, [&]() { return s0; });
            if (al_truthy(h2) && (al_fx_add(xlo, int64_t{8}) < int64_t{0})) {
              return al_put(s1, al_fx_add(int64_t{8008}, xlo), int64_t{1});
            } else {
              return s1;
            }
          } else {
            const auto s1 = xav_a64_sa_sh_mark_span(s0, w0, xhi);
            if ((xlo & int64_t{7}) == int64_t{0}) {
              return s1;
            } else {
              return al_put(s1, al_fx_add(int64_t{8000}, xlo), int64_t{1});
            }
          }
        } else if (al_truthy(has_x) ||
          (base == int64_t{31}) ||
          ((base >= int64_t{0}) && (base < int64_t{31}) && (!((spm & xav_bit(base)) == int64_t{0})))) {
          return xav_a64_sa_sh_set(so_out, int64_t{31}, true);
        } else if ((base == int64_t{28}) ||
          ((base >= int64_t{0}) && (base < int64_t{31}) && (!((tcm & xav_bit(base)) == int64_t{0})))) {
          return xav_a64_sa_sh_set(so_out, int64_t{30}, true);
        } else {
          return so_out;
        }
      }
    }
  }
}

/// Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero.
// local
[[nodiscard]] AlVal xav_a64_sa_sh_gen_loop(int64_t w30, std::vector<AlVal> nv, auto so) {
  if (w30 == int64_t{0}) {
    return so;
  } else {
    const auto r = xav_a64_first_bit(w30, int64_t{0});
    const auto v = xav_a64_p_get(
      r,
      al_at_c<0>(nv),
      al_at_c<1>(nv),
      al_at_c<2>(nv),
      al_at_c<3>(nv),
      al_at_c<4>(nv),
      al_at_c<5>(nv)
    );
    return xav_a64_sa_sh_gen_loop(
      (w30 & al_fx_sub(w30, int64_t{1})),
      nv,
      al_if((v == int64_t{0}), [&]() { return so; }, [&]() { return xav_a64_sa_sh_set(so, r, true); })
    );
  }
}

/// Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xav_a64_sa_blk_gen_post(AlSym op, std::vector<AlVal> ins, std::vector<AlVal> imap, int64_t i, bool is_ro, auto sp_off, int64_t sp_rel, std::vector<AlVal> nv, int64_t st1, int64_t tr1, int64_t pk, int64_t vb0, int64_t x0k, std::vector<AlVal> acc) {
  const auto st_m = ((st1 & int64_t{1023}) | (((st1 & int64_t{2048}) == int64_t{0}) ? int64_t{0} : int64_t{512}));
  const auto tr_m = al_if(((st1 & int64_t{2048}) == int64_t{0}), [&]() { return tr1; }, [&]() { return (tr1 | int64_t{4294967296LL}); });
  const auto acc0a = al_if((pk == int64_t{2}), [&]() { return xav_a64_sa_oc_record(acc, int64_t{1}, vb0); }, [&]() { return acc; });
  const auto acc0 = al_if((st_m == int64_t{0}), [&]() { return acc0a; }, [&]() { return al_put(acc0a, int64_t{5}, (al_at_c<5>(acc0a) | st_m)); });
  const auto acc1 = al_if((tr_m == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{7}, xav_a64_sa_tr_or(al_at_c<7>(acc0), tr_m)); });
  const auto so0 = xav_a64_sa_step_u8idx(
    op,
    ins,
    sp_off,
    al_if(is_ro, [&]() { return xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at_c<15>(nv)); }, [&]() { return al_at_c<15>(nv); })
  );
  const auto so1 = xav_a64_sa_sh_generic(op, ins, sp_rel, al_at_c<9>(nv), al_at_c<10>(nv), sp_off, so0, nv);
  const auto xk1 = (((xav_a64_gpr_write_mask(ins) & int64_t{1}) == int64_t{0}) ? x0k : int64_t{-281474976710657LL});
  return std::make_tuple(so1, acc1, xk1);
}

/// Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.).
[[nodiscard]] AlVal xav_a64_sa_sh_generic(AlSym op, std::vector<AlVal> ins, int64_t sp_rel, int64_t spm, int64_t tcm, auto so_in, auto so_out, std::vector<AlVal> nv) {
  const auto s1 = xav_a64_sa_sh_store(op, ins, sp_rel, spm, tcm, so_in, so_out);
  const auto w30 = (xav_a64_gpr_write_mask(ins) & int64_t{1073741823});
  if (w30 == int64_t{0}) {
    return s1;
  } else {
    return xav_a64_sa_sh_gen_loop(w30, nv, s1);
  }
}

/// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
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

/// Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
/// per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
/// and heap loads always mark `d` shifted.
[[nodiscard]] AlVal xav_a64_sa_sh_load_mem(auto d, auto rb, int64_t off, int64_t v, int64_t sp_rel, int64_t spm, int64_t tcm, auto so_in, auto so_out) {
  if ((!al_truthy(fixnump(d))) || (d < int64_t{0}) || (d >= int64_t{30}) || (v == int64_t{0})) {
    return so_out;
  } else {
    const auto sh = al_if(al_is_null(so_in), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(so_in, int64_t{395}, int64_t{0}); });
    const auto has_x = al_or(
      al_equal(rb, int64_t{29}),
      [&]() -> AlVal {
        return al_or(
          (al_equal(rb, int64_t{31}) && (sp_rel <= int64_t{0})),
          [&]() -> AlVal {
            return al_and(
              (!al_is_null(so_in)),
              [&]() -> AlVal {
                return al_and(fixnump(rb), [&]() -> AlVal { return al_has(so_in, rb); });
              }
            );
          }
        );
      }
    );
    if (al_truthy(has_x)) {
      const auto xlo = [&]() -> AlVal {
        if (al_equal(rb, int64_t{29})) {
          return off;
        } else if (al_equal(rb, int64_t{31})) {
          return al_fx_add(sp_rel, off);
        } else {
          return al_fx_add(al_get(so_in, rb), off);
        }
      }();
      const auto w0 = (xlo & int64_t{-8});
      if ((!((sh & int64_t{2147483648LL}) == int64_t{0})) ||
        ((!al_is_null(so_in)) &&
          (((xlo < int64_t{0}) &&
              (xlo >= int64_t{-1000}) &&
              al_has(so_in, al_fx_add(int64_t{8000}, xlo))) ||
            ((w0 < int64_t{0}) && (w0 >= int64_t{-1000}) && al_has(so_in, al_fx_add(int64_t{8000}, w0))) ||
            ((!((xlo & int64_t{7}) == int64_t{0})) &&
              (al_fx_add(w0, int64_t{8}) < int64_t{0}) &&
              (al_fx_add(w0, int64_t{8}) >= int64_t{-1000}) &&
              al_has(so_in, al_fx_add(int64_t{8008}, w0)))))) {
        return xav_a64_sa_sh_set(so_out, al_narrow<int64_t>(d), true);
      } else {
        return so_out;
      }
    } else if (al_equal(rb, int64_t{31}) ||
      (al_truthy(fixnump(rb)) &&
        (rb >= int64_t{0}) &&
        (rb < int64_t{31}) &&
        (!((spm & xav_bit(rb)) == int64_t{0})))) {
      if (!((sh & int64_t{6442450944LL}) == int64_t{0})) {
        return xav_a64_sa_sh_set(so_out, al_narrow<int64_t>(d), true);
      } else {
        return so_out;
      }
    } else if (al_equal(rb, int64_t{28}) ||
      (al_truthy(fixnump(rb)) &&
        (rb >= int64_t{0}) &&
        (rb < int64_t{31}) &&
        (!((tcm & xav_bit(rb)) == int64_t{0})))) {
      if (!((sh & int64_t{1073741824}) == int64_t{0})) {
        return xav_a64_sa_sh_set(so_out, al_narrow<int64_t>(d), true);
      } else {
        return so_out;
      }
    } else {
      return xav_a64_sa_sh_set(so_out, al_narrow<int64_t>(d), true);
    }
  }
}

/// Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance.
// local
[[nodiscard]] int64_t xav_a64_sa_ret_sh_loop(int64_t r, int64_t ret_m, int64_t sh, int64_t p0, int64_t p1, int64_t acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    const auto rb = xav_bit(r);
    const auto hit = ((!((ret_m & rb) == int64_t{0})) &&
      (!((sh & rb) == int64_t{0})) &&
      (!(xav_a64_p_get(r, p0, p1, int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0}) == int64_t{0})));
    return xav_a64_sa_ret_sh_loop(
      al_fx_add(r, int64_t{1}),
      ret_m,
      sh,
      p0,
      p1,
      al_if(al_truthy(hit), [&]() { return (acc | rb); }, [&]() { return acc; })
    );
  }
}

/// Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction.
[[nodiscard]] int64_t xav_a64_sa_ret_sh_bits(int64_t p0, int64_t p1, auto tc, auto sp_off, int64_t ret_m) {
  const auto sh = al_if(al_is_null(sp_off), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(sp_off, int64_t{395}, int64_t{0}); });
  if (sh == int64_t{0}) {
    return int64_t{0};
  } else {
    const auto g = xav_a64_sa_ret_sh_loop(int64_t{0}, ret_m, sh, p0, p1, int64_t{0});
    const auto tcb = (((!((sh & int64_t{1073741824}) == int64_t{0})) && (!(xav_a64_sa_tc_out(tc) == int64_t{0}))) ? int64_t{256} : int64_t{0});
    return al_shl((g | tcb), int64_t{40});
  }
}

/// OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`).
[[nodiscard]] std::vector<AlVal> xav_a64_sa_acc_sh(std::vector<AlVal> acc, int64_t bits) {
  if (bits == int64_t{0}) {
    return acc;
  } else {
    return al_put(acc, int64_t{8}, (al_at_c<8>(acc) | bits));
  }
}

/// Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input.
// local
[[nodiscard]] int64_t xav_a64_sa_call_ret_sh_loop(int64_t r, int64_t rsh, int64_t sh_in, int64_t g0, int64_t g1, int64_t np0, int64_t np1, int64_t acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    const auto rb = xav_bit(r);
    const auto npr = xav_a64_p_get(r, np0, np1, int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0});
    const auto hit = al_and(
      (!(npr == int64_t{0})),
      [&]() -> AlVal {
        return al_or(
          (!((rsh & rb) == int64_t{0})),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto dep = al_if((r < int64_t{5}), [&]() { return (al_shr(g0, al_fx_mul(r, int64_t{10})) & int64_t{1023}); }, [&]() { return (al_shr(g1, al_fx_mul(al_fx_sub(r, int64_t{5}), int64_t{10})) & int64_t{1023}); });
              return (!((dep & sh_in) == int64_t{0}));
            }();
          }
        );
      }
    );
    return xav_a64_sa_call_ret_sh_loop(
      al_fx_add(r, int64_t{1}),
      rsh,
      sh_in,
      g0,
      g1,
      np0,
      np1,
      al_if(al_truthy(hit), [&]() { return (acc | rb); }, [&]() { return acc; })
    );
  }
}

/// Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call.
[[nodiscard]] int64_t xav_a64_sa_call_ret_sh(auto sv, int64_t rt_pm, auto sp_off, int64_t np0, int64_t np1, auto ntc) {
  if (!al_is_vec(sv)) {
    if ((!(rt_pm == int64_t{0})) && (!((np0 & int64_t{4095}) == int64_t{0}))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else {
    const auto sh0 = al_if(al_is_null(sp_off), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(sp_off, int64_t{395}, int64_t{0}); });
    const auto sh_in = ((sh0 & int64_t{255}) | (((sh0 & int64_t{1073741824}) == int64_t{0}) ? int64_t{0} : int64_t{768}));
    const auto rsh = al_if((al_len(sv) >= int64_t{9}), [&]() { return (al_shr(al_at_c<8>(sv), int64_t{40}) & int64_t{511}); }, [&]() { return int64_t{0}; });
    if ((rsh == int64_t{0}) && (sh_in == int64_t{0})) {
      return int64_t{0};
    } else {
      const auto g = xav_a64_sa_call_ret_sh_loop(
        int64_t{0},
        rsh,
        sh_in,
        al_at_c<1>(sv),
        al_at_c<2>(sv),
        np0,
        np1,
        int64_t{0}
      );
      const auto tco_dep = (al_shr(al_at_c<5>(sv), int64_t{10}) & int64_t{1023});
      const auto tcb = [&]() -> AlVal {
        if ((!(xav_a64_sa_tc_out(ntc) == int64_t{0})) &&
          ((!((rsh & int64_t{256}) == int64_t{0})) || (!((tco_dep & sh_in) == int64_t{0})))) {
          return int64_t{256};
        } else {
          return int64_t{0};
        }
      }();
      return (g | tcb);
    }
  }
}

/// Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30).
[[nodiscard]] AlVal xav_a64_sa_sh_apply_call(auto so, int64_t out_sh) {
  if (out_sh == int64_t{0}) {
    return so;
  } else {
    const auto m = ((out_sh & int64_t{255}) | (((out_sh & int64_t{256}) == int64_t{0}) ? int64_t{0} : int64_t{1073741824}));
    const auto cur = al_if(al_is_null(so), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(so, int64_t{395}, int64_t{0}); });
    const auto nv = (cur | m);
    if (nv == cur) {
      return so;
    } else {
      return al_put(al_if(al_is_null(so), [&]() { return AlMap{}; }, [&]() { return so; }), int64_t{395}, nv);
    }
  }
}

/// Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
/// Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
[[nodiscard]] int64_t xav_a64_sa_str_len_ld_k(AlSym op, int64_t off, auto rb, int64_t v0, XaiStrIntMap xlens, int64_t spm, int64_t tcm, auto sp_off, std::vector<AlVal> imap, int64_t idx) {
  if (!(al_eq(op, al_sym("ldur-x")) &&
    al_truthy(fixnump(rb)) &&
    (rb >= int64_t{0}) &&
    (rb < int64_t{28}) &&
    (((spm | tcm) & xav_bit(rb)) == int64_t{0}) &&
    (al_is_null(sp_off) || (!(al_has(sp_off, rb)))) &&
    (!(xav_a64_sa_reg_shifted_p(sp_off, al_narrow<int64_t>(rb)))))) {
    return int64_t{0};
  } else {
    const auto gen_p = (!((v0 & int64_t{1024}) == int64_t{0}));
    const auto bc = al_if(al_is_null(sp_off), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(sp_off, al_fx_add(int64_t{300}, rb), int64_t{0}); });
    if ((off == int64_t{6}) &&
      (al_len(xlens) > int64_t{0}) &&
      ((!al_truthy(gen_p)) || xav_a64_sa_str_base_mark_p(bc))) {
      return int64_t{1};
    } else if ((off == int64_t{3}) &&
      (idx > int64_t{5}) &&
      al_truthy(xav_a64_sa_vec_len_guard_p(
        imap,
        al_fx_sub(idx, int64_t{1}),
        al_if((al_fx_sub(idx, int64_t{24}) > int64_t{0}), [&]() { return al_fx_sub(idx, int64_t{24}); }, [&]() { return int64_t{0}; }),
        rb,
        nullptr
      )) &&
      ((!al_truthy(gen_p)) || xav_a64_sa_vec_base_mark_p(bc))) {
      return int64_t{2};
    } else {
      return int64_t{0};
    }
  }
}

/// Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`.
[[nodiscard]] std::vector<AlVal> xav_a64_sa_oc_record(std::vector<AlVal> acc, int64_t oc_k, int64_t v0) {
  const auto p = (v0 & int64_t{1023});
  if ((oc_k == int64_t{0}) || (p == int64_t{0})) {
    return acc;
  } else {
    const auto bits = al_if((oc_k == int64_t{1}), [&]() { return p; }, [&]() { return al_shl(p, int64_t{10}); });
    return al_put(acc, int64_t{8}, (al_at_c<8>(acc) | bits));
  }
}

/// Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7).
[[nodiscard]] int64_t xav_a64_sa_sum_p10_union(int64_t w0, int64_t w1) {
  const auto a = ((w0 & int64_t{1023}) | ((al_shr(w0, int64_t{10}) & int64_t{1023}) | ((al_shr(w0, int64_t{20}) & int64_t{1023}) | ((al_shr(w0, int64_t{30}) & int64_t{1023}) | (al_shr(w0, int64_t{40}) & int64_t{1023})))));
  const auto b = ((w1 & int64_t{1023}) | ((al_shr(w1, int64_t{10}) & int64_t{1023}) | (al_shr(w1, int64_t{20}) & int64_t{1023})));
  return (a | b);
}

/// Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return.
[[nodiscard]] std::vector<AlVal> xav_a64_sa_finalize_oc(std::vector<AlVal> res, std::vector<AlVal> rno) {
  const auto oc0 = al_at_c<8>(res);
  const auto oc_s = (oc0 & int64_t{1023});
  const auto oc_v = (al_shr(oc0, int64_t{10}) & int64_t{1023});
  const auto oc_all = (oc_s | oc_v);
  const auto rsh = (oc0 & int64_t{561850441793536LL});
  const auto oc_wr = ((al_at_c<5>(rno) & int64_t{1023}) & oc_all);
  const auto ret_g = xav_a64_sa_sum_p10_union(al_at_c<1>(rno), al_at_c<2>(rno));
  const auto ret_f = (xav_a64_sa_sum_p10_union(al_at_c<3>(rno), al_at_c<4>(rno)) | (al_shr(al_at_c<5>(rno), int64_t{20}) & int64_t{1023}));
  const auto ret_tc = (al_shr(al_at_c<5>(rno), int64_t{10}) & int64_t{1023});
  const auto oc_ret = ((ret_g | (ret_f | ret_tc)) & oc_all);
  const auto keep = (oc_wr | oc_ret);
  const auto rfp = (((ret_f & oc_all) == int64_t{0}) ? int64_t{0} : int64_t{562949953421312LL});
  const auto rtc = (((ret_tc & oc_all) == int64_t{0}) ? int64_t{0} : int64_t{1125899906842624LL});
  const auto oc1 = ((oc_s & keep) | (al_shl((oc_v & keep), int64_t{10}) | (al_shl(oc_wr, int64_t{20}) | (al_shl(oc_ret, int64_t{30}) | (rsh | (rfp | rtc))))));
  if (oc1 == oc0) {
    return res;
  } else {
    return al_put(res, int64_t{8}, oc1);
  }
}

/// Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t> xav_a64_sa_call_oc_loop(int64_t k, int64_t oc_s, int64_t oc_v, int64_t oc_wr, int64_t oc_ret, int64_t p0, int64_t p1, auto sp_off, bool no_oc, int64_t bwr, int64_t bret, int64_t ns, int64_t nv) {
  if (k >= int64_t{8}) {
    return std::make_tuple(bwr, bret, ns, nv);
  } else {
    const auto kb = xav_bit(k);
    const auto in_s = (!((oc_s & kb) == int64_t{0}));
    const auto in_v = (!((oc_v & kb) == int64_t{0}));
    const auto in_wr = (!((oc_wr & kb) == int64_t{0}));
    const auto in_ret = (!((oc_ret & kb) == int64_t{0}));
    if (!((al_truthy(in_s) || al_truthy(in_v)) && (al_truthy(in_wr) || al_truthy(in_ret)))) {
      return xav_a64_sa_call_oc_loop(
        al_fx_add(k, int64_t{1}),
        oc_s,
        oc_v,
        oc_wr,
        oc_ret,
        p0,
        p1,
        sp_off,
        no_oc,
        bwr,
        bret,
        ns,
        nv
      );
    } else {
      const auto pk = xav_a64_p_get(k, p0, p1, int64_t{0}, int64_t{0}, int64_t{0}, int64_t{0});
      const auto p10 = (pk & int64_t{1023});
      const auto gen_p = (!((pk & int64_t{1024}) == int64_t{0}));
      const auto ck = al_if(al_is_null(sp_off), [&]() { return int64_t{0}; }, [&]() { return al_map_get_or(sp_off, al_fx_add(int64_t{300}, k), int64_t{0}); });
      const auto gen_bad = al_and(
        gen_p,
        [&]() -> AlVal {
          return al_or(
            al_and(in_s, [&]() -> AlVal { return (!xav_a64_sa_str_base_mark_p(ck)); }),
            [&]() -> AlVal {
              return al_and(in_v, [&]() -> AlVal { return (!xav_a64_sa_vec_base_mark_p(ck)); });
            }
          );
        }
      );
      const auto sh_p = al_and(
        (!(p10 == int64_t{0})),
        [&]() -> AlVal {
          return al_or(no_oc, [&]() -> AlVal { return xav_a64_sa_reg_shifted_p(sp_off, k); });
        }
      );
      const auto bk = ((al_truthy(gen_bad) ? int64_t{1024} : int64_t{0}) | al_if(al_truthy(sh_p), [&]() { return p10; }, [&]() { return int64_t{0}; }));
      const auto bwr1 = al_if(al_truthy(in_wr), [&]() { return (bwr | (bk & int64_t{1023})); }, [&]() { return bwr; });
      const auto bret1 = al_if(al_truthy(in_ret), [&]() { return (bret | bk); }, [&]() { return bret; });
      const auto ns1 = al_if(((!no_oc) && al_truthy(in_s) && (!al_truthy(sh_p))), [&]() { return (ns | p10); }, [&]() { return ns; });
      const auto nv1 = al_if(((!no_oc) && al_truthy(in_v) && (!al_truthy(sh_p))), [&]() { return (nv | p10); }, [&]() { return nv; });
      return xav_a64_sa_call_oc_loop(
        al_fx_add(k, int64_t{1}),
        oc_s,
        oc_v,
        oc_wr,
        oc_ret,
        p0,
        p1,
        sp_off,
        no_oc,
        bwr1,
        bret1,
        ns1,
        nv1
      );
    }
  }
}

/// Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`.
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t, int64_t, std::optional<std::pair<XaiIntIntMap, int64_t>>, std::vector<AlVal>> xav_a64_sa_call_oc(auto sv, int64_t p0, int64_t p1, int64_t fp0, int64_t fp1, int64_t fph, auto tc, auto sp_off, int64_t np0, int64_t np1, int64_t nfp0, int64_t nfp1, auto ntc, bool no_oc, std::vector<AlVal> acc) {
  if (!(al_is_vec(sv) &&
    (al_len(sv) >= int64_t{9}) &&
    (!((al_at_c<8>(sv) & int64_t{1048575}) == int64_t{0})))) {
    return std::make_tuple(np0, np1, nfp0, nfp1, al_narrow<std::optional<std::pair<XaiIntIntMap, int64_t>>>(ntc), acc);
  } else {
    const auto oc = al_at_c<8>(sv);
    const auto oc_s = (oc & int64_t{1023});
    const auto oc_v = (al_shr(oc, int64_t{10}) & int64_t{1023});
    const auto oc_wr = (al_shr(oc, int64_t{20}) & int64_t{1023});
    const auto oc_ret = (al_shr(oc, int64_t{30}) & int64_t{1023});
    const auto oc_eff = (oc_wr | oc_ret);
    if (oc_eff == int64_t{0}) {
      return std::make_tuple(np0, np1, nfp0, nfp1, al_narrow<std::optional<std::pair<XaiIntIntMap, int64_t>>>(ntc), acc);
    } else {
      const auto [bwr0, bret0, ns0, nv0] = xav_a64_sa_call_oc_loop(
        int64_t{0},
        oc_s,
        oc_v,
        oc_wr,
        oc_ret,
        p0,
        p1,
        sp_off,
        no_oc,
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      );
      const auto fp_in = [&]() -> AlVal {
        if ((!((oc_eff & int64_t{256}) == int64_t{0})) &&
          ((!(fp0 == int64_t{0})) || (!(fp1 == int64_t{0})) || (!(fph == int64_t{0})))) {
          return xav_a64_fp_caller_union(fp0, fp1, fph);
        } else {
          return int64_t{0};
        }
      }();
      const auto tc_in = al_if((!((oc_eff & int64_t{512}) == int64_t{0})), [&]() { return xav_a64_sa_tc_out(tc); }, [&]() { return int64_t{0}; });
      const auto tc_p10 = (tc_in & int64_t{1023});
      const auto tc_sh = al_and(
        (!(tc_p10 == int64_t{0})),
        [&]() -> AlVal {
          return al_or(
            no_oc,
            [&]() -> AlVal {
              return ((!al_is_null(sp_off)) &&
                (!((al_map_get_or(sp_off, int64_t{395}, int64_t{0}) & int64_t{1073741824}) == int64_t{0})));
            }
          );
        }
      );
      const auto tc_bad = ((tc_in & int64_t{1024}) | al_if(al_truthy(tc_sh), [&]() { return tc_p10; }, [&]() { return int64_t{0}; }));
      const auto ns = al_if(((!no_oc) && (!al_truthy(tc_sh)) && (!((oc_s & int64_t{512}) == int64_t{0}))), [&]() { return (ns0 | tc_p10); }, [&]() { return ns0; });
      const auto nv = al_if(((!no_oc) && (!al_truthy(tc_sh)) && (!((oc_v & int64_t{512}) == int64_t{0}))), [&]() { return (nv0 | tc_p10); }, [&]() { return nv0; });
      const auto bwr = (bwr0 | (al_if(((oc_wr & int64_t{256}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (fp_in & int64_t{1023}); }) | al_if(((oc_wr & int64_t{512}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (tc_bad & int64_t{1023}); })));
      const auto bret = (bret0 | (al_if(((oc_ret & int64_t{256}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return fp_in; }) | al_if(((oc_ret & int64_t{512}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return tc_bad; })));
      const auto p5 = al_if((bret == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (bret | (al_shl(bret, int64_t{12}) | (al_shl(bret, int64_t{24}) | (al_shl(bret, int64_t{36}) | al_shl(bret, int64_t{48}))))); });
      const auto p3 = al_if((bret == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (bret | (al_shl(bret, int64_t{12}) | al_shl(bret, int64_t{24}))); });
      const auto t0 = al_if((bret == int64_t{0}), [&]() { return np0; }, [&]() { return (np0 | p5); });
      const auto t1 = al_if((bret == int64_t{0}), [&]() { return np1; }, [&]() { return (np1 | p3); });
      const auto tfp0 = al_if(((!(bret == int64_t{0})) && (!((oc & int64_t{562949953421312LL}) == int64_t{0}))), [&]() { return (nfp0 | p5); }, [&]() { return nfp0; });
      const auto tfp1 = al_if(((!(bret == int64_t{0})) && (!((oc & int64_t{562949953421312LL}) == int64_t{0}))), [&]() { return (nfp1 | p3); }, [&]() { return nfp1; });
      const auto ttc = al_if(((!(bret == int64_t{0})) && (!((oc & int64_t{1125899906842624LL}) == int64_t{0}))), [&]() { return xav_a64_sa_tc_or_unk(ntc, bret); }, [&]() { return ntc; });
      const auto acc0 = al_if((bwr == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, int64_t{5}, (al_at_c<5>(acc) | bwr)); });
      const auto noc = al_if(no_oc, [&]() { return int64_t{0}; }, [&]() { return (ns | al_shl(nv, int64_t{10})); });
      const auto acc1 = al_if((noc == int64_t{0}), [&]() { return acc0; }, [&]() { return al_put(acc0, int64_t{8}, (al_at_c<8>(acc0) | noc)); });
      return std::make_tuple(t0, t1, tfp0, tfp1, ttc, acc1);
    }
  }
}

/// Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass.
// local
[[nodiscard]] int64_t xav_a64_sa_oc_bad_loop(int64_t k, int64_t sa8, int64_t oc_s, int64_t oc_v, XaiIntIntMap consts, int64_t bad) {
  if (k >= int64_t{8}) {
    return bad;
  } else {
    const auto kb = xav_bit(k);
    if ((sa8 & kb) == int64_t{0}) {
      return xav_a64_sa_oc_bad_loop(al_fx_add(k, int64_t{1}), sa8, oc_s, oc_v, consts, bad);
    } else {
      const auto ck = al_map_get_or(consts, k, int64_t{0});
      const auto fail = (((!((oc_s & kb) == int64_t{0})) && (!xav_a64_sa_str_base_mark_p(ck))) ||
        ((!((oc_v & kb) == int64_t{0})) && (!xav_a64_sa_vec_base_mark_p(ck))));
      return xav_a64_sa_oc_bad_loop(
        al_fx_add(k, int64_t{1}),
        sa8,
        oc_s,
        oc_v,
        consts,
        al_if(al_truthy(fail), [&]() { return (bad | kb); }, [&]() { return bad; })
      );
    }
  }
}

/// Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`).
[[nodiscard]] int64_t xav_a64_sa_oc_bad_mask(auto sv, std::vector<AlVal> st, int64_t sa8, int64_t fsa, int64_t tcin) {
  if (!(al_is_vec(sv) &&
    (al_len(sv) >= int64_t{9}) &&
    (!((al_at_c<8>(sv) & int64_t{1048575}) == int64_t{0})))) {
    return int64_t{0};
  } else {
    const auto oc = al_at_c<8>(sv);
    const auto oc_s = (oc & int64_t{1023});
    const auto oc_v = (al_shr(oc, int64_t{10}) & int64_t{1023});
    const auto oc_all = (oc_s | oc_v);
    const auto b0 = xav_a64_sa_oc_bad_loop(int64_t{0}, sa8, oc_s, oc_v, al_at_c<13>(st), int64_t{0});
    const auto b1 = al_if(((!(fsa == int64_t{0})) && (!((oc_all & int64_t{256}) == int64_t{0}))), [&]() { return (b0 | int64_t{256}); }, [&]() { return b0; });
    if ((!(tcin == int64_t{0})) && (!((oc_all & int64_t{512}) == int64_t{0}))) {
      return (b1 | int64_t{512});
    } else {
      return b1;
    }
  }
}

/// Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`.
[[nodiscard]] int64_t xav_a64_sa_oc_hit(auto sv, std::vector<AlVal> st, int64_t sa8, int64_t fsa, int64_t tcin_oc, int64_t hit0) {
  if (!(hit0 == int64_t{0})) {
    return hit0;
  } else {
    const auto oc_w = al_if((al_is_vec(sv) && (al_len(sv) >= int64_t{9})), [&]() { return (al_shr(al_at_c<8>(sv), int64_t{20}) & int64_t{1023}); }, [&]() { return int64_t{0}; });
    if (oc_w == int64_t{0}) {
      return int64_t{0};
    } else {
      return (xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin_oc) & oc_w);
    }
  }
}

/// Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`.
[[nodiscard]] int64_t xav_a64_sa_oc_pack(auto sv, std::vector<AlVal> st, int64_t sa8, int64_t fsa, int64_t tcin, int64_t pack) {
  if (!(al_is_vec(sv) && (al_len(sv) >= int64_t{9}))) {
    return pack;
  } else {
    const auto oc = al_at_c<8>(sv);
    const auto oc_ret = (al_shr(oc, int64_t{30}) & int64_t{1023});
    if (oc_ret == int64_t{0}) {
      return pack;
    } else {
      const auto tcin1 = [&]() -> AlVal {
        if ((!((oc_ret & int64_t{512}) == int64_t{0})) &&
          al_truthy(xav_a64_tcf_has_sa_p(al_at_c<24>(st)))) {
          return int64_t{512};
        } else {
          return tcin;
        }
      }();
      if ((xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin1) & oc_ret) == int64_t{0}) {
        return pack;
      } else {
        const auto fp_b = al_if(((oc & int64_t{562949953421312LL}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_shl(int64_t{4294902015LL}, int64_t{8}); });
        const auto tc_b = (((oc & int64_t{1125899906842624LL}) == int64_t{0}) ? int64_t{0} : int64_t{1099511627776LL});
        return ((pack & int64_t{1152914907537080319LL}) | (int64_t{255} | (fp_b | tc_b)));
      }
    }
  }
}

/// Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store.
[[nodiscard]] int64_t xav_a64_sa_oc_ataken_stin(std::vector<AlVal> nv) {
  if (al_len(nv) >= int64_t{9}) {
    return (al_shr(al_at_c<8>(nv), int64_t{20}) & int64_t{1023});
  } else {
    return int64_t{0};
  }
}

/// Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
/// whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
// local
[[nodiscard]] XaiIntIntMap xav_a64_merge_oc_loop(int64_t m, int64_t saa, int64_t sab, XaiIntIntMap ca, XaiIntIntMap cb, XaiIntIntMap acc) {
  if (m == int64_t{0}) {
    return acc;
  } else {
    const auto r = xav_a64_first_bit(m, int64_t{0});
    const auto m1 = (m & al_fx_sub(m, int64_t{1}));
    if (al_has(acc, r)) {
      return xav_a64_merge_oc_loop(m1, saa, sab, ca, cb, acc);
    } else {
      const auto rb = xav_bit(r);
      const auto ac = ((saa & rb) == int64_t{0});
      const auto bc = ((sab & rb) == int64_t{0});
      const auto va = al_map_get_or(ca, r, int64_t{0});
      const auto vb = al_map_get_or(cb, r, int64_t{0});
      const auto nv = [&]() -> AlVal {
        if ((al_truthy(ac) || xav_a64_sa_str_base_mark_p(va)) &&
          (al_truthy(bc) || xav_a64_sa_str_base_mark_p(vb))) {
          return int64_t{-281474976720000LL};
        } else if ((al_truthy(ac) || xav_a64_sa_vec_base_mark_p(va)) &&
          (al_truthy(bc) || xav_a64_sa_vec_base_mark_p(vb))) {
          return int64_t{-281474976710669LL};
        } else {
          return int64_t{0};
        }
      }();
      return xav_a64_merge_oc_loop(
        m1,
        saa,
        sab,
        ca,
        cb,
        al_if((nv == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, r, nv); })
      );
    }
  }
}

/// Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers.
[[nodiscard]] XaiIntIntMap xav_a64_merge_oc_consts(XaiIntIntMap c, XaiIntIntMap ca, XaiIntIntMap cb, int64_t sa_a, int64_t sa_b) {
  const auto saa = ((sa_a & int64_t{1073741823}) | al_shr(sa_a, int64_t{30}));
  const auto sab = ((sa_b & int64_t{1073741823}) | al_shr(sa_b, int64_t{30}));
  const auto m = (saa | sab);
  if (m == int64_t{0}) {
    return c;
  } else {
    return xav_a64_merge_oc_loop(m, saa, sab, ca, cb, c);
  }
}

/// Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return.
[[nodiscard]] int64_t xav_a64_sa_oc_ataken_gen(std::vector<AlVal> nv) {
  const auto oc = al_if((al_len(nv) >= int64_t{9}), [&]() { return al_at_c<8>(nv); }, [&]() { return int64_t{0}; });
  const auto oc_ret = (al_shr(oc, int64_t{30}) & int64_t{1023});
  if (oc_ret == int64_t{0}) {
    return int64_t{0};
  } else {
    return (int64_t{255} | (al_if(((oc & int64_t{562949953421312LL}) == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return al_shl(int64_t{4294902015LL}, int64_t{8}); }) | (((oc & int64_t{1125899906842624LL}) == int64_t{0}) ? int64_t{0} : int64_t{1099511627776LL})));
  }
}

/// Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xav_a64_bcs_bce_find_lbl(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t didx) {
  if (j < lim) {
    return std::make_tuple(int64_t{-1}, nullptr);
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("lbl"))) {
      return std::make_tuple(j, xav_i1(ins));
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return std::make_tuple(int64_t{-1}, nullptr);
    } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(didx)) == int64_t{0})) {
      return std::make_tuple(int64_t{-1}, nullptr);
    } else {
      return xav_a64_bcs_bce_find_lbl(imap, al_fx_sub(j, int64_t{1}), lim, didx);
    }
  }
}

/// True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
/// (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
// local
[[nodiscard]] bool xav_a64_bcs_frame_esc_p(std::vector<AlVal> imap, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto vrm = xav_a64_gpr_val_read_mask(ins);
    if ((vrm & int64_t{2684354560LL}) == int64_t{0}) {
      return xav_a64_bcs_frame_esc_p(imap, al_fx_add(i, int64_t{1}), n);
    } else {
      const auto safe = al_or(
        (al_eq(op, al_sym("stp-pre")) &&
          al_equal(xav_i1(ins), int64_t{29}) &&
          al_equal(xav_i2(ins), int64_t{30}) &&
          al_equal(xav_i3(ins), int64_t{31}) &&
          (al_fx_add(i, int64_t{1}) < n) &&
          al_equal(al_at(imap, al_fx_add(i, int64_t{1})), sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}))),
        [&]() -> AlVal {
          return al_or(
            al_equal(ins, sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31})),
            [&]() -> AlVal {
              return al_or(
                al_equal(ins, sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29})),
                [&]() -> AlVal {
                  return al_or(
                    al_and(
                      [&]() -> AlVal {
                        const auto xar_case_k = op;
                        if (al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12"))) {
                          return true;
                        } else {
                          return nullptr;
                        }
                      }(),
                      [&]() -> AlVal {
                        return (al_equal(xav_i1(ins), int64_t{31}) && al_equal(xav_i2(ins), int64_t{31}));
                      }
                    ),
                    [&]() -> AlVal {
                      return al_or(
                        [&]() -> AlVal {
                          const auto xar_case_k = op;
                          if (al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("cmp-sp")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-i12")) || al_equal(xar_case_k, al_sym("cmn-i")) || al_equal(xar_case_k, al_sym("cmn-i12")) || al_equal(xar_case_k, al_sym("ccmp-i")) || al_equal(xar_case_k, al_sym("tst-r")) || al_equal(xar_case_k, al_sym("tst-r-lsl")) || al_equal(xar_case_k, al_sym("tst-r-lsr")) || al_equal(xar_case_k, al_sym("tst-r-asr")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("tst-bm0"))) {
                            return true;
                          } else {
                            return nullptr;
                          }
                        }(),
                        [&]() -> AlVal {
                          return al_and(
                            al_eq(op, al_sym("mov-rr")),
                            [&]() -> AlVal {
                              return al_and(
                                al_equal(xav_i2(ins), int64_t{31}),
                                [&]() -> AlVal {
                                  return al_and(
                                    (al_fx_add(i, int64_t{1}) < n),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_eq(al_head(al_at(imap, al_fx_add(i, int64_t{1}))), al_sym("bl")),
                                        [&]() -> AlVal {
                                          return xav_a64_trap_lbl_p(xav_i1(al_at(imap, al_fx_add(i, int64_t{1}))));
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
      if (al_truthy(safe)) {
        return xav_a64_bcs_frame_esc_p(imap, al_fx_add(i, int64_t{1}), n);
      } else {
        return true;
      }
    }
  }
}

/// True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store).
// local
[[nodiscard]] bool xav_a64_bcs_slot_clob_p(std::vector<AlVal> ins, int64_t off) {
  if (!((xav_a64_gpr_write_mask(ins) & int64_t{536870912}) == int64_t{0})) {
    return true;
  } else {
    const auto db = xav_a64_dyn_store_base(ins);
    if (db >= int64_t{0}) {
      return ((db == int64_t{29}) || (db == int64_t{31}));
    } else {
      const auto [is_st, base, lo, hi] = xav_a64_store_span(ins);
      return (al_truthy(is_st) &&
        ((base == int64_t{31}) ||
          ((base == int64_t{29}) && (lo < al_fx_add(off, int64_t{8})) && (hi > off))));
    }
  }
}

/// True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`).
// local
[[nodiscard]] bool xav_a64_bcs_bce_rstr_ok_p(std::vector<AlVal> ins, int64_t rstr, int64_t ssl) {
  const auto op = al_head(ins);
  return ((!(al_eq(op, al_sym("br")))) &&
    (!(al_eq(op, al_sym("blr")))) &&
    al_truthy(((ssl < int64_t{0}) ? (!(xav_a64_bcs_slot_clob_p(ins, ssl))) : ((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)) == int64_t{0}))));
}

/// True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`.
// local
[[nodiscard]] bool xav_a64_bcs_bce_in_ranges_p(int64_t p, std::vector<AlVal> ranges) {
  if (al_list_empty(ranges)) {
    return false;
  } else if ((p >= al_head(al_head(ranges))) && (p < al_tail(al_head(ranges)))) {
    return true;
  } else {
    return xav_a64_bcs_bce_in_ranges_p(p, al_tail(ranges));
  }
}

/// Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry).
// local
[[nodiscard]] bool xav_a64_bcs_bce_lbl_closed_p(std::vector<AlVal> imap, int64_t i, int64_t n, auto lbl, std::vector<AlVal> ranges, XaiStrIntMap l2b, AlPair ind_blks) {
  if ((i == int64_t{0}) &&
    al_truthy(xav_a64_bcs_ind_hit_p(imap, al_str(xav_lbl_key(lbl)), l2b, ind_blks))) {
    return false;
  } else if (i >= n) {
    return true;
  } else {
    const auto ins = al_at(imap, i);
    const auto op = al_head(ins);
    const auto tg = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
        return xav_i1(ins);
      } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far"))) {
        return xav_i2(ins);
      } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
        return xav_i3(ins);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(tg)) && al_equal(tg, lbl) && (!(xav_a64_bcs_bce_in_ranges_p(i, ranges)))) {
      return false;
    } else {
      return xav_a64_bcs_bce_lbl_closed_p(
        imap,
        al_fx_add(i, int64_t{1}),
        n,
        lbl,
        ranges,
        l2b,
        ind_blks
      );
    }
  }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
/// call, branch, or intervening write to `rstr` or `oreg`.
// local
[[nodiscard]] bool xav_a64_bcs_bce_mov_oreg_p(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t rstr, int64_t oreg) {
  if (j < lim) {
    return false;
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (al_equal(ins, al_list(al_sym("mov-rr"), rstr, oreg))) {
      return true;
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return false;
    } else if (!((xav_a64_gpr_write_mask(ins) & (xav_bit(rstr) | xav_bit(oreg))) == int64_t{0})) {
      return false;
    } else {
      return xav_a64_bcs_bce_mov_oreg_p(imap, al_fx_sub(j, int64_t{1}), lim, rstr, oreg);
    }
  }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
/// `[x29 + off]`, returning the save index or `-1`.
// local
[[nodiscard]] int64_t xav_a64_bcs_bce_find_save(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t iv_t, int64_t off, int64_t rstr, int64_t ssl) {
  if (j < lim) {
    return int64_t{-1};
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))) {
      return int64_t{-1};
    } else if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_equal(xav_i3(ins), off)) {
      if (al_equal(xav_i1(ins), iv_t)) {
        return j;
      } else {
        return int64_t{-1};
      }
    } else if (al_eq(op, al_sym("stp-off")) &&
      al_equal(xav_i3(ins), int64_t{29}) &&
      al_truthy(fixnump(xav_i4(ins)))) {
      const auto o0 = al_fx_mul(int64_t{8}, xav_i4(ins));
      if (o0 == off) {
        if (al_equal(xav_i1(ins), iv_t)) {
          return j;
        } else {
          return int64_t{-1};
        }
      } else if (al_fx_add(o0, int64_t{8}) == off) {
        if (al_equal(xav_i2(ins), iv_t)) {
          return j;
        } else {
          return int64_t{-1};
        }
      } else {
        return xav_a64_bcs_bce_find_save(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, off, rstr, ssl);
      }
    } else if (xav_a64_bcs_slot_clob_p(ins, off)) {
      return int64_t{-1};
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return int64_t{-1};
    } else {
      return xav_a64_bcs_bce_find_save(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, off, rstr, ssl);
    }
  }
}

/// Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
/// fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
// local
[[nodiscard]] int64_t xav_a64_bcs_bce_cold_prefix(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t iv_t, int64_t rstr, int64_t ssl, bool fesc) {
  if (j < lim) {
    return int64_t{-1};
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("lbl"))) {
      if ((j >= int64_t{1}) &&
        al_truthy([&]() -> AlVal {
          const auto xar_case_k = al_head(al_at(imap, al_fx_sub(j, int64_t{1})));
          if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
            return true;
          } else {
            return nullptr;
          }
        }())) {
        return j;
      } else {
        return int64_t{-1};
      }
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk")) || al_equal(xar_case_k, al_sym("blr"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return int64_t{-1};
    } else if (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))) {
      return int64_t{-1};
    } else if ((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == int64_t{0}) {
      return xav_a64_bcs_bce_cold_prefix(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, rstr, ssl, fesc);
    } else if ((!fesc) &&
      al_eq(op, al_sym("ldur-x")) &&
      al_equal(xav_i1(ins), iv_t) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      (xav_i3(ins) < int64_t{0})) {
      const auto sv = xav_a64_bcs_bce_find_save(
        imap,
        al_fx_sub(j, int64_t{1}),
        lim,
        iv_t,
        xav_i3(ins),
        rstr,
        ssl
      );
      if (sv < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xav_a64_bcs_bce_cold_prefix(imap, al_fx_sub(sv, int64_t{1}), lim, iv_t, rstr, ssl, fesc);
      }
    } else if ((!fesc) &&
      al_eq(op, al_sym("ldp-off")) &&
      al_equal(xav_i3(ins), int64_t{29}) &&
      al_truthy(fixnump(xav_i4(ins))) &&
      (xav_i4(ins) < int64_t{0}) &&
      (al_equal(xav_i1(ins), iv_t) || al_equal(xav_i2(ins), iv_t)) &&
      (!(al_equal(xav_i1(ins), xav_i2(ins))))) {
      const auto o0 = al_fx_mul(int64_t{8}, xav_i4(ins));
      const auto off = al_if(al_equal(xav_i1(ins), iv_t), [&]() { return o0; }, [&]() { return al_fx_add(o0, int64_t{8}); });
      const auto sv = xav_a64_bcs_bce_find_save(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, off, rstr, ssl);
      if (sv < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xav_a64_bcs_bce_cold_prefix(imap, al_fx_sub(sv, int64_t{1}), lim, iv_t, rstr, ssl, fesc);
      }
    } else {
      return int64_t{-1};
    }
  }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
/// with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
// local
[[nodiscard]] int64_t xav_a64_bcs_bce_slot_step(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t iv_t, int64_t off, int64_t rstr, int64_t ssl) {
  if (j < lim) {
    return int64_t{-1};
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))) {
      return int64_t{-1};
    } else if ((al_eq(op, al_sym("stur-x")) || al_eq(op, al_sym("str-x"))) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_equal(xav_i3(ins), off)) {
      if (al_equal(xav_i1(ins), iv_t) &&
        (j >= int64_t{1}) &&
        al_equal(al_at(imap, al_fx_sub(j, int64_t{1})), al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8}))) {
        return al_fx_sub(j, int64_t{1});
      } else {
        return int64_t{-1};
      }
    } else if (xav_a64_bcs_slot_clob_p(ins, off)) {
      return int64_t{-1};
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return int64_t{-1};
    } else {
      return xav_a64_bcs_bce_slot_step(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, off, rstr, ssl);
    }
  }
}

/// Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
/// (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
// local
[[nodiscard]] bool xav_a64_bcs_bce_guard_scan(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t k, int64_t rstr, int64_t oreg, int64_t ssl) {
  if (j < lim) {
    return false;
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))) {
      return false;
    } else if (al_eq(op, al_sym("bcond")) && al_equal(xav_i1(ins), "le") && (j >= int64_t{2})) {
      const auto c1 = al_at(imap, al_fx_sub(j, int64_t{1}));
      const auto c2 = al_at(imap, al_fx_sub(j, int64_t{2}));
      return (al_eq(al_head(c1), al_sym("cmp-i")) &&
        al_truthy(fixnump(xav_i2(c1))) &&
        (xav_i2(c1) >= k) &&
        (xav_i2(c1) < int64_t{4096}) &&
        al_eq(al_head(c2), al_sym("ldur-x")) &&
        al_equal(xav_i1(c2), xav_i1(c1)) &&
        al_equal(xav_i3(c2), int64_t{6}) &&
        ((ssl < int64_t{0}) || (!(al_equal(xav_i1(c2), rstr)))) &&
        al_truthy([&]() -> AlVal {
          if (ssl < int64_t{0}) {
            return ((j >= int64_t{3}) &&
              al_equal(al_at(imap, al_fx_sub(j, int64_t{3})), al_list(al_sym("ldur-x"), xav_i2(c2), int64_t{29}, ssl)));
          } else {
            return al_or(
              al_equal(xav_i2(c2), rstr),
              [&]() -> AlVal {
                return ((oreg >= int64_t{0}) &&
                  al_equal(xav_i2(c2), oreg) &&
                  xav_a64_bcs_bce_mov_oreg_p(
                    imap,
                    al_fx_sub(j, int64_t{3}),
                    al_if((al_fx_sub(j, int64_t{12}) > int64_t{0}), [&]() { return al_fx_sub(j, int64_t{12}); }, [&]() { return int64_t{0}; }),
                    rstr,
                    oreg
                  ));
              }
            );
          }
        }()));
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return false;
    } else {
      return xav_a64_bcs_bce_guard_scan(imap, al_fx_sub(j, int64_t{1}), lim, k, rstr, oreg, ssl);
    }
  }
}

/// True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`.
// local
[[nodiscard]] bool xav_a64_bcs_bce_pre_p(std::vector<AlVal> imap, int64_t jb, int64_t didx, int64_t k, int64_t rstr, int64_t oreg, int64_t ssl) {
  const auto n = al_len(imap);
  const auto has_z0 = al_and(
    (jb >= int64_t{1}),
    [&]() -> AlVal {
      return al_or(
        al_equal(al_at(imap, al_fx_sub(jb, int64_t{1})), al_list(al_sym("movz"), didx, int64_t{0}, int64_t{0})),
        [&]() -> AlVal {
          return al_and(
            (jb >= int64_t{2}),
            [&]() -> AlVal {
              return al_and(
                al_equal(al_at(imap, al_fx_sub(jb, int64_t{2})), al_list(al_sym("movz"), didx, int64_t{0}, int64_t{0})),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto m1 = al_at(imap, al_fx_sub(jb, int64_t{1}));
                    return (((xav_a64_gpr_write_mask(m1) & xav_bit(didx)) == int64_t{0}) &&
                      xav_a64_bcs_bce_rstr_ok_p(m1, rstr, ssl) &&
                      (!(al_truthy([&]() -> AlVal {
                        const auto xar_case_k = al_head(m1);
                        if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
                          return true;
                        } else {
                          return nullptr;
                        }
                      }()))));
                  }();
                }
              );
            }
          );
        }
      );
    }
  );
  if ((!al_truthy(has_z0)) || (jb >= n)) {
    return false;
  } else {
    return xav_a64_bcs_bce_guard_scan(
      imap,
      al_fx_sub(jb, int64_t{1}),
      al_if((al_fx_sub(jb, int64_t{8}) > int64_t{0}), [&]() { return al_fx_sub(jb, int64_t{8}); }, [&]() { return int64_t{0}; }),
      k,
      rstr,
      oreg,
      ssl
    );
  }
}

/// Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
/// for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
// local
[[nodiscard]] int64_t xav_a64_bcs_bce_cs_step(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t iv_t, int64_t rstr, int64_t ssl) {
  if (j < lim) {
    return int64_t{-1};
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (al_equal(ins, al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8}))) {
      return j;
    } else if (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))) {
      return int64_t{-1};
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return int64_t{-1};
    } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == int64_t{0})) {
      return int64_t{-1};
    } else {
      return xav_a64_bcs_bce_cs_step(imap, al_fx_sub(j, int64_t{1}), lim, iv_t, rstr, ssl);
    }
  }
}

/// Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
/// returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_bcs_bce_back_span(std::vector<AlVal> imap, int64_t k, int64_t didx, int64_t iv_t, int64_t rstr, int64_t ssl, bool fesc) {
  const auto sp = [&]() -> AlVal {
    if ((k >= int64_t{2}) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{1})), al_list(al_sym("sbfm"), didx, iv_t, int64_t{3}, int64_t{63}))) {
      return al_fx_sub(k, int64_t{2});
    } else if ((k >= int64_t{3}) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{1})), al_list(al_sym("mov-rr"), didx, iv_t)) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{2})), al_list(al_sym("sbfm"), iv_t, iv_t, int64_t{3}, int64_t{63}))) {
      return al_fx_sub(k, int64_t{3});
    } else if ((k >= int64_t{4}) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{1})), al_list(al_sym("mov-rr"), didx, iv_t)) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{3})), al_list(al_sym("sbfm"), iv_t, iv_t, int64_t{3}, int64_t{63})) &&
      al_truthy([&]() -> AlVal {
        const auto m2 = al_at(imap, al_fx_sub(k, int64_t{2}));
        return (((xav_a64_gpr_write_mask(m2) & xav_bit(iv_t)) == int64_t{0}) &&
          xav_a64_bcs_bce_rstr_ok_p(m2, rstr, ssl) &&
          (!(al_truthy([&]() -> AlVal {
            const auto xar_case_k = al_head(m2);
            if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
              return true;
            } else {
              return nullptr;
            }
          }()))));
      }())) {
      return al_fx_sub(k, int64_t{4});
    } else {
      return int64_t{-1};
    }
  }();
  if (sp < int64_t{0}) {
    return std::make_tuple(int64_t{-1}, int64_t{-1});
  } else {
    const auto p = al_at(imap, sp);
    const auto st_pos = [&]() -> AlVal {
      if (al_equal(p, al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8}))) {
        return sp;
      } else if ((iv_t >= int64_t{19}) &&
        (iv_t <= int64_t{25}) &&
        al_eq(al_head(p), al_sym("bl")) &&
        xav_a64_bcs_bce_rstr_ok_p(p, rstr, ssl)) {
        return xav_a64_bcs_bce_cs_step(
          imap,
          al_fx_sub(sp, int64_t{1}),
          al_if((al_fx_sub(sp, int64_t{24}) > int64_t{0}), [&]() { return al_fx_sub(sp, int64_t{24}); }, [&]() { return int64_t{0}; }),
          iv_t,
          rstr,
          ssl
        );
      } else if ((!fesc) &&
        al_eq(al_head(p), al_sym("ldur-x")) &&
        al_equal(xav_i1(p), iv_t) &&
        al_equal(xav_i2(p), int64_t{29}) &&
        al_truthy(fixnump(xav_i3(p))) &&
        (xav_i3(p) < int64_t{0})) {
        return xav_a64_bcs_bce_slot_step(
          imap,
          al_fx_sub(sp, int64_t{1}),
          al_if((al_fx_sub(sp, int64_t{24}) > int64_t{0}), [&]() { return al_fx_sub(sp, int64_t{24}); }, [&]() { return int64_t{0}; }),
          iv_t,
          xav_i3(p),
          rstr,
          ssl
        );
      } else {
        return int64_t{-1};
      }
    }();
    if (st_pos < int64_t{0}) {
      return std::make_tuple(int64_t{-1}, int64_t{-1});
    } else {
      const auto cs = xav_a64_bcs_bce_cold_prefix(
        imap,
        al_fx_sub(st_pos, int64_t{1}),
        al_if((al_fx_sub(st_pos, int64_t{120}) > int64_t{0}), [&]() { return al_fx_sub(st_pos, int64_t{120}); }, [&]() { return int64_t{0}; }),
        iv_t,
        rstr,
        ssl,
        fesc
      );
      if (cs < int64_t{0}) {
        return std::make_tuple(int64_t{-1}, int64_t{-1});
      } else {
        return std::make_tuple(cs, st_pos);
      }
    }
  }
}

/// Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
/// `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
/// any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
// local
[[nodiscard]] bool xav_a64_bcs_bce_body_ok_p(std::vector<AlVal> imap, int64_t p, int64_t end, int64_t lb_pos, int64_t bj, int64_t jb, auto lhdr, int64_t didx, int64_t iv_t, int64_t rstr, int64_t ssl, XaiStrIntMap l2b, AlPair ind_blks) {
  if (p >= end) {
    return true;
  } else {
    const auto ins = al_at(imap, p);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("br")) || al_eq(op, al_sym("blr"))) {
      return false;
    } else if (al_eq(op, al_sym("lbl")) &&
      (!(xav_a64_bcs_bce_lbl_closed_p(
        imap,
        int64_t{0},
        al_len(imap),
        xav_i1(ins),
        std::vector<AlVal>{al_cons(lb_pos, bj)},
        l2b,
        ind_blks
      )))) {
      return false;
    } else if ((!((ssl < int64_t{0}) && (p == al_fx_sub(jb, int64_t{1})))) &&
      (!(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl)))) {
      return false;
    } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == int64_t{0})) {
      if ((al_fx_add(p, int64_t{2}) < end) &&
        al_equal(ins, al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8})) &&
        al_equal(al_at(imap, al_fx_add(p, int64_t{1})), al_list(al_sym("sbfm"), didx, iv_t, int64_t{3}, int64_t{63})) &&
        al_equal(al_at(imap, al_fx_add(p, int64_t{2})), al_list(al_sym("b"), lhdr))) {
        return xav_a64_bcs_bce_body_ok_p(
          imap,
          al_fx_add(p, int64_t{3}),
          end,
          lb_pos,
          bj,
          jb,
          lhdr,
          didx,
          iv_t,
          rstr,
          ssl,
          l2b,
          ind_blks
        );
      } else {
        return false;
      }
    } else {
      return xav_a64_bcs_bce_body_ok_p(
        imap,
        al_fx_add(p, int64_t{1}),
        end,
        lb_pos,
        bj,
        jb,
        lhdr,
        didx,
        iv_t,
        rstr,
        ssl,
        l2b,
        ind_blks
      );
    }
  }
}

/// Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
/// backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
// local
[[nodiscard]] bool xav_a64_bcs_bce_edges_ok_p(std::vector<AlVal> imap, int64_t k, int64_t n, auto lhdr, int64_t lh_pos, int64_t lb_pos, int64_t bj, int64_t didx, int64_t lim_k, int64_t rstr, int64_t oreg, int64_t ssl, int64_t iv_t, bool has_pre, std::vector<AlVal> cspans, XaiStrIntMap l2b, AlPair ind_blks, bool fesc) {
  if (k >= n) {
    return (has_pre &&
      al_truthy([&]() -> AlVal {
        const auto allowed = al_cons(al_cons(al_fx_add(lb_pos, int64_t{2}), al_fx_sub(bj, int64_t{4})), cspans);
        return xav_list_fold(
          [=](bool ok, auto sp) -> bool {
            return (ok &&
              xav_a64_bcs_bce_lbl_closed_p(
                imap,
                int64_t{0},
                n,
                xav_i1(al_at(imap, al_head(sp))),
                allowed,
                l2b,
                ind_blks
              ));
          },
          true,
          cspans
        );
      }()));
  } else {
    const auto ins = al_at(imap, k);
    const auto op = al_head(ins);
    const auto tg = [&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far"))) {
        return xav_i1(ins);
      } else if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far"))) {
        return xav_i2(ins);
      } else if (al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
        return xav_i3(ins);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(tg) || (!(al_equal(tg, lhdr)))) {
      return xav_a64_bcs_bce_edges_ok_p(
        imap,
        al_fx_add(k, int64_t{1}),
        n,
        lhdr,
        lh_pos,
        lb_pos,
        bj,
        didx,
        lim_k,
        rstr,
        oreg,
        ssl,
        iv_t,
        has_pre,
        cspans,
        l2b,
        ind_blks,
        fesc
      );
    } else if (al_eq(op, al_sym("b")) &&
      (k < lh_pos) &&
      xav_a64_bcs_bce_pre_p(imap, k, didx, lim_k, rstr, oreg, ssl)) {
      return xav_a64_bcs_bce_edges_ok_p(
        imap,
        al_fx_add(k, int64_t{1}),
        n,
        lhdr,
        lh_pos,
        lb_pos,
        bj,
        didx,
        lim_k,
        rstr,
        oreg,
        ssl,
        iv_t,
        true,
        cspans,
        l2b,
        ind_blks,
        fesc
      );
    } else if (al_eq(op, al_sym("b")) &&
      (k >= al_fx_add(lb_pos, int64_t{2})) &&
      (k < al_fx_sub(bj, int64_t{4})) &&
      (k >= int64_t{2}) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{1})), al_list(al_sym("sbfm"), didx, iv_t, int64_t{3}, int64_t{63})) &&
      al_equal(al_at(imap, al_fx_sub(k, int64_t{2})), al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8}))) {
      return xav_a64_bcs_bce_edges_ok_p(
        imap,
        al_fx_add(k, int64_t{1}),
        n,
        lhdr,
        lh_pos,
        lb_pos,
        bj,
        didx,
        lim_k,
        rstr,
        oreg,
        ssl,
        iv_t,
        has_pre,
        cspans,
        l2b,
        ind_blks,
        fesc
      );
    } else if (al_eq(op, al_sym("b"))) {
      const auto [cs, stp] = xav_a64_bcs_bce_back_span(imap, k, didx, iv_t, rstr, ssl, fesc);
      if (cs < int64_t{0}) {
        return false;
      } else {
        return xav_a64_bcs_bce_edges_ok_p(
          imap,
          al_fx_add(k, int64_t{1}),
          n,
          lhdr,
          lh_pos,
          lb_pos,
          bj,
          didx,
          lim_k,
          rstr,
          oreg,
          ssl,
          iv_t,
          has_pre,
          al_cons(al_cons(cs, stp), cspans),
          l2b,
          ind_blks,
          fesc
        );
      }
    } else {
      return false;
    }
  }
}

/// True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
/// entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
/// `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
// local
[[nodiscard]] bool xav_a64_bcs_bce_loop_p(std::vector<AlVal> imap, int64_t idx, int64_t jb, int64_t didx, int64_t rstr, int64_t oreg, int64_t ssl, XaiStrIntMap l2b, AlPair ind_blks) {
  const auto [lb_pos, lbody] = xav_a64_bcs_bce_find_lbl(
    imap,
    al_fx_sub(idx, int64_t{1}),
    al_if((al_fx_sub(idx, int64_t{6}) > int64_t{0}), [&]() { return al_fx_sub(idx, int64_t{6}); }, [&]() { return int64_t{0}; }),
    didx
  );
  const auto fesc = xav_a64_bcs_frame_esc_p(imap, int64_t{0}, al_len(imap));
  if (((ssl < int64_t{0}) && al_truthy(fesc)) ||
    (lb_pos < int64_t{2}) ||
    (jb <= lb_pos) ||
    (jb >= idx) ||
    (al_fx_add(lb_pos, int64_t{1}) >= al_len(imap)) ||
    (rstr == int64_t{18}) ||
    (rstr == didx) ||
    (!(al_truthy([&]() -> AlVal {
      const auto xar_case_k = al_head(al_at(imap, al_fx_sub(lb_pos, int64_t{1})));
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())))) {
    return false;
  } else {
    const auto u = al_at(imap, al_fx_add(lb_pos, int64_t{1}));
    const auto iv_t = [&]() -> AlVal {
      if (al_eq(al_head(u), al_sym("ubfm")) &&
        al_equal(xav_i2(u), didx) &&
        al_equal(xav_i3(u), int64_t{61}) &&
        al_equal(xav_i4(u), int64_t{60}) &&
        al_truthy(fixnump(xav_i1(u))) &&
        (xav_i1(u) >= int64_t{0}) &&
        (xav_i1(u) < int64_t{28}) &&
        (!(al_equal(xav_i1(u), int64_t{18}))) &&
        (!(al_equal(xav_i1(u), didx))) &&
        (!(al_equal(xav_i1(u), rstr)))) {
        return xav_i1(u);
      } else {
        return int64_t{-1};
      }
    }();
    const auto bj = [&]() -> AlVal {
      if (iv_t >= int64_t{0}) {
        return xav_a64_bcs_sole_br(
          imap,
          int64_t{0},
          al_len(imap),
          al_str(xav_lbl_key(lbody)),
          int64_t{-1},
          l2b,
          ind_blks
        );
      } else {
        return int64_t{-1};
      }
    }();
    if ((bj < int64_t{4}) ||
      (bj <= idx) ||
      (al_fx_sub(bj, int64_t{4}) < al_fx_add(lb_pos, int64_t{2}))) {
      return false;
    } else {
      const auto bi = al_at(imap, bj);
      const auto ci = al_at(imap, al_fx_sub(bj, int64_t{1}));
      const auto li = al_at(imap, al_fx_sub(bj, int64_t{2}));
      const auto fi = al_at(imap, al_fx_sub(bj, int64_t{3}));
      return (al_eq(al_head(bi), al_sym("bcond")) &&
        al_equal(xav_i1(bi), "le") &&
        al_eq(al_head(ci), al_sym("cmp-i")) &&
        al_equal(xav_i1(ci), didx) &&
        al_truthy(fixnump(xav_i2(ci))) &&
        (xav_i2(ci) >= int64_t{0}) &&
        (xav_i2(ci) < int64_t{4096}) &&
        al_eq(al_head(li), al_sym("lbl")) &&
        (!(al_truthy(xav_a64_bcs_ind_hit_p(imap, al_str(xav_lbl_key(xav_i1(li))), l2b, ind_blks)))) &&
        al_equal(fi, al_list(al_sym("sbfm"), didx, iv_t, int64_t{3}, int64_t{63})) &&
        al_equal(al_at(imap, al_fx_sub(bj, int64_t{4})), al_list(al_sym("add-i"), iv_t, iv_t, int64_t{8})) &&
        xav_a64_bcs_bce_body_ok_p(
          imap,
          al_fx_add(lb_pos, int64_t{2}),
          al_fx_sub(bj, int64_t{4}),
          lb_pos,
          bj,
          jb,
          xav_i1(li),
          didx,
          iv_t,
          rstr,
          ssl,
          l2b,
          ind_blks
        ) &&
        xav_a64_bcs_bce_edges_ok_p(
          imap,
          int64_t{0},
          al_len(imap),
          xav_i1(li),
          al_fx_sub(bj, int64_t{2}),
          lb_pos,
          bj,
          didx,
          xav_i2(ci),
          rstr,
          oreg,
          ssl,
          iv_t,
          false,
          {},
          l2b,
          ind_blks,
          al_truthy(fesc)
        ));
    }
  }
}

/// True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`).
// local
[[nodiscard]] bool xav_a64_bcs_no_back_p(std::vector<AlVal> imap, int64_t k, int64_t n, int64_t ecut, int64_t m, XaiStrIntMap lmap) {
  if (k >= n) {
    return true;
  } else {
    const auto ins = al_at(imap, k);
    const auto op = al_head(ins);
    const auto tg = xav_a64_bcs_br_tgt(ins);
    const auto ak = [&]() -> AlVal {
      if (al_truthy([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
        return xav_lbl_key(xav_i2(ins));
      } else {
        return nullptr;
      }
    }();
    const auto ti = al_if(al_is_str(tg), [&]() { return al_map_get_or(lmap, tg, int64_t{-1}); }, [&]() { return int64_t{-1}; });
    const auto ai = al_if(al_is_str(ak), [&]() { return al_map_get_or(lmap, ak, int64_t{-1}); }, [&]() { return int64_t{-1}; });
    if (((ti > ecut) && (ti <= al_fx_add(m, int64_t{1}))) ||
      ((ai > ecut) && (ai <= al_fx_add(m, int64_t{1})))) {
      return false;
    } else {
      return xav_a64_bcs_no_back_p(imap, al_fx_add(k, int64_t{1}), n, ecut, m, lmap);
    }
  }
}

/// True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
/// with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
// local
[[nodiscard]] bool xav_a64_bcs_fwd_dag_p(std::vector<AlVal> imap, int64_t k, int64_t m, XaiStrIntMap lmap, std::optional<XaiIntIntMap> reach, XaiStrIntMap l2b, AlPair ind_blks) {
  if (k >= m) {
    return true;
  } else {
    const auto ins = al_at(imap, k);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("br"))) {
      return false;
    } else if (al_eq(op, al_sym("lbl"))) {
      const auto lk = xav_lbl_key(xav_i1(ins));
      if (al_is_str(lk) && (!(al_truthy(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks))))) {
        return xav_a64_bcs_fwd_dag_p(imap, al_fx_add(k, int64_t{1}), m, lmap, reach, l2b, ind_blks);
      } else {
        return false;
      }
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbz-far")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("cbnz-far")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbz-far")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("tbnz-far"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      const auto tg = xav_a64_bcs_br_tgt(ins);
      if (al_is_str(tg) && al_truthy(xav_a64_trap_lbl_p(tg))) {
        return xav_a64_bcs_fwd_dag_p(imap, al_fx_add(k, int64_t{1}), m, lmap, reach, l2b, ind_blks);
      } else if (al_is_null(reach) || al_is_null(tg)) {
        return false;
      } else {
        const auto ts = al_map_get_or(lmap, tg, int64_t{-1});
        if ((ts >= int64_t{0}) &&
          ((!(al_has(reach, ts))) ||
            ((ts > al_fx_add(k, int64_t{1})) && (ts <= al_fx_add(m, int64_t{1}))))) {
          return xav_a64_bcs_fwd_dag_p(imap, al_fx_add(k, int64_t{1}), m, lmap, reach, l2b, ind_blks);
        } else {
          return false;
        }
      }
    } else {
      return xav_a64_bcs_fwd_dag_p(imap, al_fx_add(k, int64_t{1}), m, lmap, reach, l2b, ind_blks);
    }
  }
}

/// Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
/// for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_bcs_find_ssl(std::vector<AlVal> imap, int64_t j, int64_t lim, int64_t jb, int64_t rstr) {
  if (j < lim) {
    return std::make_tuple(jb, int64_t{0});
  } else {
    const auto ins = al_at(imap, j);
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("ldur-x")) &&
      al_equal(xav_i1(ins), rstr) &&
      al_equal(xav_i2(ins), int64_t{29}) &&
      al_truthy(fixnump(xav_i3(ins))) &&
      (xav_i3(ins) < int64_t{0})) {
      return std::make_tuple(j, xav_i3(ins));
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("b-far")) || al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("br")) || al_equal(xar_case_k, al_sym("brk"))) {
        return true;
      } else {
        return nullptr;
      }
    }())) {
      return std::make_tuple(jb, int64_t{0});
    } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)) == int64_t{0})) {
      return std::make_tuple(jb, int64_t{0});
    } else {
      return xav_a64_bcs_find_ssl(imap, al_fx_sub(j, int64_t{1}), lim, jb, rstr);
    }
  }
}

/// Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
/// `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> xav_a64_bcs_post_dom(std::vector<AlVal> imap, int64_t k, int64_t lim, int64_t ecut, int64_t n, int64_t jb, int64_t bstart, XaiStrIntMap lmap, std::optional<XaiIntIntMap> reach, XaiStrIntMap l2b, AlPair ind_blks) {
  if (al_is_null(reach) || (k > lim)) {
    return std::make_tuple(int64_t{-1}, int64_t{-1});
  } else {
    const auto ins = al_at(imap, k);
    if (al_eq(al_head(ins), al_sym("lbl")) &&
      al_truthy([&]() -> AlVal {
        const auto lk = xav_lbl_key(xav_i1(ins));
        return (al_is_str(lk) && (!(al_truthy(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks)))));
      }()) &&
      xav_a64_bcs_fwd_dag_p(imap, ecut, k, lmap, reach, l2b, ind_blks) &&
      xav_a64_bcs_no_back_p(imap, k, n, ecut, k, lmap)) {
      const auto e2 = xav_a64_bcs_entry_cut(imap, al_fx_add(k, int64_t{1}), n, lmap, reach);
      if ((e2 > al_fx_add(k, int64_t{1})) && (e2 <= jb) && (e2 <= bstart)) {
        return std::make_tuple(k, e2);
      } else {
        return std::make_tuple(int64_t{-1}, int64_t{-1});
      }
    } else {
      return xav_a64_bcs_post_dom(
        imap,
        al_fx_add(k, int64_t{1}),
        lim,
        ecut,
        n,
        jb,
        bstart,
        lmap,
        reach,
        l2b,
        ind_blks
      );
    }
  }
}

