// [Alien pure view (cpp) | 192 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }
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

[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_c_fields(XaiCfgMap c, std::vector<AlVal> fs, std::string id, int64_t off, int64_t k, XctAmap m);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_c_field(XaiCfgMap c, auto f, std::string id);
[[nodiscard]] XctAmap xct_guard_bind_jargs(std::vector<AlVal> bps, std::vector<AlVal> jargs, XctAmap p0, XctAmap acc);
[[nodiscard]] XctAmap xct_guard_rec(XctAmap eg, auto g);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_args_zc_loop(XaiCfgMap c, XaiStrList kinds, int64_t i, XctAmap iset, XctAmap ovr, XctAmap pok, XctAmap c2p, XctAmap fpok, std::vector<AlVal> acc);
[[nodiscard]] XctAmap xct_tarjan_run(int64_t i, int64_t n, std::vector<AlVal> nbrs, std::vector<AlVal> nmv, std::vector<int64_t> self, std::vector<AlVal> cstk, std::vector<int64_t> arr, int64_t tmr, std::vector<AlVal> tstk, XctAmap rec);
[[nodiscard]] XctAmap xct_air_cg_blks(auto bs, XaiCfgMap fns, bool rt_mode, XctAmap seen);
[[nodiscard]] XctAmap xct_air_cg_forms(auto forms, XaiCfgMap fns, bool rt_mode, XctAmap seen);
[[nodiscard]] XctAmap xcb_mir_cg_insts(auto insts, XaiCfgMap mfns, bool a64_p, XctAmap seen);
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_resolve_mir_lbl_loop(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, std::string by_air, bool all_in_fns, int64_t bp, auto bl, bool tied);
[[nodiscard]] XaiCfgMap xct_rec_mark_loop(XaiCfgMap c, std::vector<AlVal> stk, std::string stop);
[[nodiscard]] XctAmap xct_ret_diz_au_loop(XaiCfgMap c, std::vector<AlVal> ps, int64_t j, XaiStrList fks, XctAmap acc);
[[nodiscard]] bool xcb_zc_ffi_disjoint_p(XaiCfgMap c, std::string name, std::vector<AlVal> args);
[[nodiscard]] bool xct_zc_attr_ptr_p(auto v);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_wl_crypto(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_ffi(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_hkdf(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb_into(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where);
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb_word(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where);
[[nodiscard]] bool xct_zc_ffi_ctx_read_p(std::string name);
[[nodiscard]] XaiCfgMap xct_rt_zc_ffi_chk(XaiCfgMap c, std::vector<AlVal> args, int64_t i, int64_t n, std::string name, std::string where);
[[nodiscard]] std::vector<AlVal> xcb_scan_alloca_insts(auto forms, auto acc);
[[nodiscard]] bool xcb_has_tier2_call_insts(auto forms, XctAmap afns);
[[nodiscard]] int64_t xcb_prol_skip_align(auto iv, int64_t i, int64_t lim, int64_t n, bool a64_p);
[[nodiscard]] int64_t xcb_prol_x64_loop(auto iv, int64_t i, int64_t lim, int64_t n, int64_t acc);
[[nodiscard]] int64_t xcb_prol_a64_loop(auto iv, int64_t i, int64_t lim, int64_t n, int64_t acc);
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_build_alloca_loop(std::vector<AlVal> sizes, int64_t cur, int64_t fp_off, XctAmap m);
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_alloca_chk_ids(auto alsz, XaiStrList ids, auto exact_off, auto bnd_hi, int64_t w, auto oerr, bool widen);
[[nodiscard]] XaiStrList xcb_alloca_all_ids(XaiCfgMap c, XaiStrList ids);

/// Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
/// Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_c_struct(XaiCfgMap c, std::vector<AlVal> fs, std::string id) {
  const auto [c2, m] = xct_entry_c_fields(c, fs, id, int64_t{0}, int64_t{0}, AlMap{});
  return std::make_tuple(xct_fld_init(
    al_put(xct_rg_put(c2, id, true, true, nullptr, "obj"), "sspec", true),
    id,
    m
  ), xct_with_po(
    xct_mk(
      nullptr,
      int64_t{0},
      int64_t{0},
      nullptr,
      nullptr,
      al_put(AlMap{}, id, true),
      nullptr
    ),
    int64_t{0}
  ));
}

/// Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_c_fields(XaiCfgMap c, std::vector<AlVal> fs, std::string id, int64_t off, int64_t k, XctAmap m) {
  if (al_list_empty(fs)) {
    return std::make_tuple(c, m);
  } else {
    const auto [c2, v] = xct_entry_c_field(c, al_head(fs), al_cat(id, ".", al_str(k)));
    return xct_entry_c_fields(
      c2,
      al_tail(fs),
      id,
      al_fx_add(off, int64_t{8}),
      al_fx_add(k, int64_t{1}),
      al_put(m, off, v)
    );
  }
}

/// Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
/// `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_c_field(XaiCfgMap c, auto f, std::string id) {
  if (al_is_pair(f)) {
    return xct_entry_c_struct(c, al_nth(int64_t{1}, f), id);
  } else if (al_is_int(f)) {
    return std::make_tuple(c, xct_const(f));
  } else if (al_equal(f, "p")) {
    return std::make_tuple(c, xct_pub());
  } else if (al_equal(f, "x")) {
    return std::make_tuple(c, xct_sec());
  } else if (al_equal(f, "b")) {
    return xct_entry_av(c, "rawbuf-s", id, true);
  } else if (al_equal(f, "B")) {
    return xct_entry_av(c, "rawbuf-p", id, nullptr);
  } else {
    return std::make_tuple(c, xct_top());
  }
}

/// True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`.
[[nodiscard]] bool xct_span_entry_p(auto v) {
  return (al_is_pair(v) && (al_eq(al_head(v), al_sym("span")) || al_eq(al_head(v), al_sym("fspan"))));
}

/// Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
/// returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
[[nodiscard]] AlVal xct_parse_span_cap(std::string s, int64_t i, int64_t acc) {
  const auto k = xct_suffix_kind(al_at(s, i));
  const auto sep = al_at(s, al_fx_add(i, int64_t{1}));
  const auto e = xct_digits_end(s, al_fx_add(i, int64_t{2}));
  const auto nd = al_fx_sub(e, al_fx_add(i, int64_t{2}));
  if ((!al_is_str(k)) ||
    (nd <= int64_t{0}) ||
    (!((e == al_len(s)) || (al_at(s, e) == int64_t{44})))) {
    return al_sym("bad");
  } else if (sep == int64_t{61}) {
    if (nd > int64_t{6}) {
      return al_sym("bad");
    } else {
      const auto cap = xct_digits_val(s, al_fx_add(i, int64_t{2}), e, int64_t{0});
      if (cap == acc) {
        return al_sym("bad");
      } else {
        return al_cons(al_list(al_sym("span"), k, cap), e);
      }
    }
  } else if (sep == int64_t{64}) {
    if (nd > int64_t{10}) {
      return al_sym("bad");
    } else {
      const auto sz = xct_digits_val(s, al_fx_add(i, int64_t{2}), e, int64_t{0});
      if ((sz > int64_t{0}) && (sz <= int64_t{1073741824})) {
        return al_cons(al_list(al_sym("fspan"), k, sz), e);
      } else {
        return al_sym("bad");
      }
    }
  } else {
    return al_sym("bad");
  }
}

/// Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
/// and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
[[nodiscard]] bool xct_span_ovr_ok_p(std::vector<AlVal> idxs, XctAmap ovr) {
  return al_truthy(al_head(xav_list_fold(
    [=](std::pair<bool, XctAmap> st, int64_t k) -> std::pair<bool, XctAmap> {
      if (!al_truthy(al_head(st))) {
        return st;
      } else {
        const auto v = al_get(ovr, k);
        if (al_is_pair(v) && al_eq(al_head(v), al_sym("span"))) {
          const auto cap = al_nth(int64_t{2}, v);
          if ((cap == k) ||
            al_has(al_tail(st), cap) ||
            al_has(ovr, cap) ||
            al_truthy(xav_list_any_p(
              [=](int64_t j) -> bool {
                return (j == cap);
              },
              idxs
            ))) {
            return std::pair<bool, XctAmap>{nullptr, al_tail(st)};
          } else {
            return std::pair<bool, XctAmap>{true, al_put(al_tail(st), cap, true)};
          }
        } else if (al_is_pair(v) && al_eq(al_head(v), al_sym("fspan"))) {
          if (al_truthy(fixnump(al_nth(int64_t{2}, v))) &&
            (al_nth(int64_t{2}, v) > int64_t{0}) &&
            (al_nth(int64_t{2}, v) <= int64_t{1073741824})) {
            return st;
          } else {
            return std::pair<bool, XctAmap>{nullptr, al_tail(st)};
          }
        } else {
          return st;
        }
      }
    },
    al_cons(true, AlMap{}),
    al_map_keys(ovr)
  )));
}

/// Build O(1) lookup set of secret parameter indices from `idxs`.
// local
[[nodiscard]] XctAmap xct_idx_set(std::vector<AlVal> idxs) {
  return xav_list_fold(
    [=](XctAmap m, int64_t j) -> XctAmap {
      return al_put(m, j, true);
    },
    AlMap{},
    idxs
  );
}

/// Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
/// Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
[[nodiscard]] std::optional<std::string> xct_span_bind_err(std::string name, XaiStrList kinds, std::vector<AlVal> idxs, XctAmap ovr) {
  const auto kv = al_if(al_is_pair(kinds), [&]() { return al_vec_from_list(kinds); }, [&]() { return std::vector<AlVal>{}; });
  const auto n = al_len(kv);
  const auto iset = xct_idx_set(idxs);
  return al_head(xav_list_fold(
    [=](std::pair<std::optional<std::string>, XctAmap> st, int64_t i) -> std::pair<std::optional<std::string>, XctAmap> {
      if (!al_is_null(al_head(st))) {
        return st;
      } else {
        const auto oi = al_get(ovr, i);
        if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("fspan"))) {
          const auto sz = al_nth(int64_t{2}, oi);
          const auto ki = al_if(((i >= int64_t{0}) && (i < n)), [&]() { return al_at(kv, i); }, [&]() { return ""; });
          const auto err = [&]() -> AlVal {
            if ((i < int64_t{0}) || (i >= n)) {
              return al_cat(name, ": invalid borrowed-span pointer index ", al_str(i), " out of range (arity ", al_str(n), ")");
            } else if ((!al_truthy(fixnump(sz))) || (sz <= int64_t{0}) || (sz > int64_t{1073741824})) {
              return al_cat(name, ": invalid fixed context capacity ", al_str(sz), " on parameter ", al_str(i));
            } else if (!(al_equal(ki, "fix") || al_equal(ki, "val"))) {
              return al_cat(name, ": invalid borrowed-span pointer parameter ", al_str(i), " (expected boxed fix/val, got ", ki, ")");
            } else {
              return nullptr;
            }
          }();
          if (al_is_null(err)) {
            return st;
          } else {
            return std::pair<std::optional<std::string>, XctAmap>{err, al_tail(st)};
          }
        } else if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("span"))) {
          const auto cap = al_nth(int64_t{2}, oi);
          const auto ki = al_if(((i >= int64_t{0}) && (i < n)), [&]() { return al_at(kv, i); }, [&]() { return ""; });
          const auto kc = al_if(((cap >= int64_t{0}) && (cap < n)), [&]() { return al_at(kv, cap); }, [&]() { return ""; });
          const auto err = [&]() -> AlVal {
            if ((i < int64_t{0}) || (i >= n)) {
              return al_cat(name, ": invalid borrowed-span pointer index ", al_str(i), " out of range (arity ", al_str(n), ")");
            } else if ((cap < int64_t{0}) || (cap >= n)) {
              return al_cat(name, ": invalid borrowed-span capacity index ", al_str(cap), " out of range (arity ", al_str(n), ")");
            } else if (cap == i) {
              return al_cat(name, ": invalid borrowed-span self-capacity on parameter ", al_str(i));
            } else if (al_has(al_tail(st), cap)) {
              return al_cat(name, ": duplicate borrowed-span capacity parameter ", al_str(cap));
            } else if (al_has(ovr, cap) || al_has(iset, cap)) {
              return al_cat(name, ": invalid borrowed-span capacity parameter ", al_str(cap), " is secret or overridden");
            } else if (!(al_equal(ki, "fix") || al_equal(ki, "val"))) {
              return al_cat(name, ": invalid borrowed-span pointer parameter ", al_str(i), " (expected boxed fix/val, got ", ki, ")");
            } else if (!(al_equal(kc, "fix"))) {
              return al_cat(name, ": invalid borrowed-span capacity parameter ", al_str(cap), " (expected boxed fixnum, got ", kc, ")");
            } else {
              return nullptr;
            }
          }();
          if (al_is_null(err)) {
            return std::pair<std::optional<std::string>, XctAmap>{nullptr, al_put(al_tail(st), cap, true)};
          } else {
            return std::pair<std::optional<std::string>, XctAmap>{err, al_tail(st)};
          }
        } else {
          return st;
        }
      }
    },
    al_cons(nullptr, AlMap{}),
    al_map_keys(ovr)
  ));
}

/// Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
/// every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
[[nodiscard]] AlVal xct_and_raw(auto a, auto b, bool keep_ptr) {
  const auto hz = al_or(xct_hz(a), [&]() -> AlVal { return xct_hz(b); });
  const auto nfx = al_or(
    al_and(xct_nn(a), [&]() -> AlVal { return xct_fx(a); }),
    [&]() -> AlVal {
      return al_and(xct_nn(b), [&]() -> AlVal { return xct_fx(b); });
    }
  );
  const auto rs0 = xct_rs_union(xct_mem_rs(a), xct_mem_rs(b));
  const auto rs = al_if((al_is_null(rs0) || keep_ptr), [&]() { return rs0; }, [&]() { return xct_rs_add_unk(rs0); });
  const auto r = xct_mk(
    al_or(xct_s(a), [&]() -> AlVal { return xct_s(b); }),
    (xct_kz(a) | xct_kz(b)),
    (xct_ko(a) & xct_ko(b)),
    hz,
    al_or(
      hz,
      [&]() -> AlVal {
        return al_or(
          nfx,
          [&]() -> AlVal {
            return al_and(xct_fx(a), [&]() -> AlVal { return xct_fx(b); });
          }
        );
      }
    ),
    rs,
    nullptr
  );
  const auto r1 = al_if((al_truthy(xct_nn(a)) || al_truthy(xct_nn(b))), [&]() { return xct_with_nn(r); }, [&]() { return r; });
  const auto ua = al_if((al_truthy(xct_nn(a)) && al_truthy(xct_scalar_p(a)) && al_truthy(xct_scalar_p(b))), [&]() { return xct_uub(a); }, [&]() { return nullptr; });
  const auto ub = al_if((al_truthy(xct_nn(b)) && al_truthy(xct_scalar_p(a)) && al_truthy(xct_scalar_p(b))), [&]() { return xct_uub(b); }, [&]() { return nullptr; });
  const auto u = [&]() -> AlVal {
    if (al_is_int(ua) && al_is_int(ub)) {
      if (ua < ub) {
        return ua;
      } else {
        return ub;
      }
    } else if (al_is_int(ua)) {
      return ua;
    } else if (al_is_int(ub)) {
      return ub;
    } else {
      return nullptr;
    }
  }();
  if (al_is_int(u) && (!al_truthy(xct_known_p(r1)))) {
    return al_put(r1, int64_t{12}, u);
  } else {
    return r1;
  }
}

/// Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set).
[[nodiscard]] AlVal xct_data_unattr(std::vector<AlVal> avs) {
  const auto r = xct_data(avs);
  const auto rs = xct_rs(r);
  if (al_is_null(rs)) {
    return r;
  } else {
    return xct_with_rs(r, xct_rs_add_unk(rs), nullptr);
  }
}

/// Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`.
[[nodiscard]] AlVal xcb_gptr_av(auto lbl) {
  const auto p = xct_ptr_av(al_cat("g:", al_str(lbl)), "obj");
  if (al_is_str(lbl) && al_truthy(xav_str_starts_with_p(lbl, "xstr_"))) {
    return xct_with_po(p, int64_t{0});
  } else {
    return p;
  }
}

/// True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`.
[[nodiscard]] bool xct_hconst_str_p(auto x, auto cls) {
  return ((al_is_pair(x) && al_equal(xav_air_id(al_head(x)), "str")) ||
    (al_is_pair(x) &&
      al_equal(xav_air_id(al_head(x)), "data") &&
      al_is_pair(cls) &&
      al_truthy(xav_list_any_p(
        [=](auto cl) -> bool {
          return (al_is_pair(cl) &&
            al_equal(xav_air_id(al_head(cl)), "facts") &&
            al_truthy(xct_facts_kind_p(al_tail(cl), "string")));
        },
        cls
      ))));
}

/// Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions.
// local
[[nodiscard]] AlVal xct_span_bind_maps(XaiStrList kinds, XctAmap iset, XctAmap ovr) {
  const auto kv = al_if(al_is_pair(kinds), [&]() { return al_vec_from_list(kinds); }, [&]() { return std::vector<AlVal>{}; });
  const auto n = al_len(kv);
  return al_map_fold([=](auto st, int64_t i, auto oi) -> AlVal {
    if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("span"))) {
      const auto cap = al_nth(int64_t{2}, oi);
      const auto ki = al_if(((i >= int64_t{0}) && (i < n)), [&]() { return al_at(kv, i); }, [&]() { return ""; });
      const auto kc = al_if(((cap >= int64_t{0}) && (cap < n)), [&]() { return al_at(kv, cap); }, [&]() { return ""; });
      const auto ok = ((al_equal(ki, "fix") || al_equal(ki, "val")) &&
        al_equal(kc, "fix") &&
        (!(al_has(ovr, cap))) &&
        (!(al_has(iset, cap))));
      if (al_truthy(ok)) {
        return std::vector<AlVal>{
          al_put(al_at_c<0>(st), i, true),
          al_put(al_at_c<1>(st), cap, al_cat("arg", al_str(i))),
          al_at_c<2>(st),
        };
      } else {
        return st;
      }
    } else if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("fspan"))) {
      const auto sz = al_nth(int64_t{2}, oi);
      const auto ki = al_if(((i >= int64_t{0}) && (i < n)), [&]() { return al_at(kv, i); }, [&]() { return ""; });
      if ((al_equal(ki, "fix") || al_equal(ki, "val")) &&
        al_truthy(fixnump(sz)) &&
        (sz > int64_t{0}) &&
        (sz <= int64_t{1073741824})) {
        return std::vector<AlVal>{al_at_c<0>(st), al_at_c<1>(st), al_put(al_at_c<2>(st), i, sz)};
      } else {
        return st;
      }
    } else {
      return st;
    }
  }, std::vector<AlVal>{AlMap{}, AlMap{}, AlMap{}}, ovr);
}

/// Extract concrete AIR parameter fact kind ("fix", or K from `(kind K)`), or "" when absent.
// local
[[nodiscard]] std::string xct_param_fact_kind(auto fs) {
  if (!al_is_pair(fs)) {
    return "";
  } else if (al_truthy(xct_facts_has_p(fs, "fix"))) {
    return "fix";
  } else {
    return xav_list_fold(
      [=](std::string acc, auto f) -> std::string {
        if ((al_len(acc) == int64_t{0}) &&
          al_is_pair(f) &&
          al_equal(xav_air_id(al_head(f)), "kind") &&
          al_is_pair(al_tail(f))) {
          const auto k = xav_air_id(al_nth(int64_t{1}, f));
          if (al_is_str(k)) {
            return k;
          } else {
            return "";
          }
        } else {
          return acc;
        }
      },
      "",
      fs
    );
  }
}

/// Extract integer immediate `K` from AIR operand `(i K)`, or -1 when absent.
// local
[[nodiscard]] int64_t xct_imm_i_val(auto op) {
  if (al_is_pair(op) &&
    al_equal(xav_air_id(al_head(op)), "i") &&
    al_is_pair(al_tail(op)) &&
    al_truthy(fixnump(al_nth(int64_t{1}, op)))) {
    return al_nth(int64_t{1}, op);
  } else {
    return int64_t{-1};
  }
}

/// Extract `(var-name . imm-K)` from binary `(op a (i K))` or `(op (i K) a)` operand list, or nil.
// local
[[nodiscard]] AlVal xct_bin_var_imm(auto args) {
  if (!(al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_null(al_tail(al_tail(args))))) {
    return nullptr;
  } else {
    const auto a = al_nth(int64_t{0}, args);
    const auto b = al_nth(int64_t{1}, args);
    if (al_is_sym(a) && (xct_imm_i_val(b) >= int64_t{0})) {
      return al_cons(al_str(a), xct_imm_i_val(b));
    } else if (al_is_sym(b) && (xct_imm_i_val(a) >= int64_t{0})) {
      return al_cons(al_str(b), xct_imm_i_val(a));
    } else {
      return nullptr;
    }
  }
}

/// Match an entry-dominator tag/header trap condition `cond-nm` against SSA `defs` and param aliases `pals`:
/// returns `(list param-name tag-or--1 hdr-or--1)` or nil.
// local
[[nodiscard]] AlVal xct_match_guard_cond(std::string cond_nm, std::string want_op, XctAmap defs, XctAmap pals) {
  const auto ci = al_get(defs, cond_nm);
  if (!(al_is_pair(ci) && al_equal(al_nth(int64_t{1}, ci), want_op))) {
    return nullptr;
  } else {
    const auto vi = xct_bin_var_imm(al_nth(int64_t{2}, ci));
    if (al_is_null(vi)) {
      return nullptr;
    } else {
      const auto ai = al_get(defs, al_head(vi));
      const auto k = al_tail(vi);
      if (!(al_is_pair(ai) && al_equal(al_nth(int64_t{1}, ai), "l.and"))) {
        return nullptr;
      } else {
        const auto mi = xct_bin_var_imm(al_nth(int64_t{2}, ai));
        if (al_is_null(mi)) {
          return nullptr;
        } else if ((al_tail(mi) == int64_t{7}) && (k >= int64_t{0}) && (k <= int64_t{7})) {
          const auto bi = al_get(defs, al_head(mi));
          if (al_is_pair(bi) &&
            al_equal(al_nth(int64_t{1}, bi), "l.val.bits") &&
            al_is_pair(al_nth(int64_t{2}, bi)) &&
            al_is_sym(al_head(al_nth(int64_t{2}, bi)))) {
            const auto pn = al_get(pals, al_str(al_head(al_nth(int64_t{2}, bi))));
            if (al_is_str(pn)) {
              return al_list(pn, k, int64_t{-1});
            } else {
              return nullptr;
            }
          } else {
            return nullptr;
          }
        } else if ((al_tail(mi) == int64_t{248}) && (k >= int64_t{0}) && (k <= int64_t{255})) {
          const auto li = al_get(defs, al_head(mi));
          if (al_is_pair(li) &&
            al_equal(al_nth(int64_t{1}, li), "l.load") &&
            (xav_list_len(al_nth(int64_t{2}, li)) >= int64_t{3}) &&
            al_is_sym(al_nth(int64_t{1}, al_nth(int64_t{2}, li))) &&
            al_equal(al_nth(int64_t{2}, al_nth(int64_t{2}, li)), sexp(al_sym("i"), int64_t{-5}))) {
            const auto pn = al_get(pals, al_str(al_nth(int64_t{1}, al_nth(int64_t{2}, li))));
            if (al_is_str(pn)) {
              return al_list(pn, int64_t{5}, k);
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
    }
  }
}

/// True when block `bname` in `bmap` terminates unconditionally in `(trap ...)` or `(unreachable)` (noreturn error block).
// local
[[nodiscard]] bool xct_guard_trap_blk_p(XaiCfgMap bmap, std::string bname) {
  const auto b = al_get(bmap, bname);
  return ((!al_is_null(b)) &&
    al_is_pair(al_at_c<3>(b)) &&
    (al_equal(al_nth(int64_t{1}, al_at_c<3>(b)), "trap") ||
      al_equal(al_nth(int64_t{1}, al_at_c<3>(b)), "unreachable")));
}

/// Block target name of a `br`/`jump` arm operand (`blk` or `(blk args...)`).
// local
[[nodiscard]] std::string xct_guard_arm_name(auto x) {
  const auto s = xav_air_id(al_if(al_is_pair(x), [&]() { return al_head(x); }, [&]() { return x; }));
  if (al_is_str(s)) {
    return s;
  } else {
    return "";
  }
}

/// Block argument list carried by a `br`/`jump` arm operand (`(blk args...)` -> `args`, bare `blk` -> `nil`).
// local
[[nodiscard]] std::vector<AlVal> xct_guard_arm_args(auto x) {
  if (al_is_pair(x)) {
    return al_tail(x);
  } else {
    return {};
  }
}

/// Bind parallel target block arguments `jargs` onto block `tnm` parameters in `pals` (clearing overwritten non-aliases).
// local
[[nodiscard]] XctAmap xct_guard_edge_pals(XaiCfgMap bmap, std::string tnm, std::vector<AlVal> jargs, XctAmap pals) {
  const auto tb = al_get(bmap, tnm);
  if ((!al_is_null(tb)) && (xav_list_len(al_at_c<1>(tb)) == xav_list_len(jargs))) {
    return xct_guard_bind_jargs(al_at_c<1>(tb), jargs, pals, pals);
  } else {
    return pals;
  }
}

/// Walk straight-line entry-dominator trap guards in parsed AIR-L function `pf` (O(|blocks|) bounded by `vis`, no arbitrary cap).
// local
[[nodiscard]] XctAmap xct_entry_guards_walk(XaiCfgMap bmap, std::string bnm, XctAmap defs, XctAmap pals, XctAmap vis, XctAmap eg) {
  const auto b = al_if(al_has(vis, bnm), [&]() { return nullptr; }, [&]() { return al_get(bmap, bnm); });
  if (al_is_null(b)) {
    return eg;
  } else {
    const auto vis1 = al_put(vis, bnm, true);
    const auto dp = xav_list_fold(
      [=](auto st, auto ins) -> AlVal {
        const auto ds = al_nth(int64_t{0}, ins);
        const auto op = al_nth(int64_t{1}, ins);
        const auto as = al_nth(int64_t{2}, ins);
        const auto dn = al_if((al_is_pair(ds) && al_is_pair(al_head(ds))), [&]() { return al_head(al_head(ds)); }, [&]() { return nullptr; });
        const auto d1 = al_if(al_is_str(dn), [&]() { return al_put(al_head(st), dn, ins); }, [&]() { return al_head(st); });
        const auto p1 = [&]() -> AlVal {
          if (al_is_str(dn) &&
            al_is_pair(as) &&
            al_is_sym(al_head(as)) &&
            (al_equal(op, "h.refine") ||
              al_equal(op, "l.copy") ||
              al_equal(op, "h.copy") ||
              al_equal(op, "l.mov"))) {
            const auto pn = al_get(al_tail(st), al_str(al_head(as)));
            if (al_is_str(pn)) {
              return al_put(al_tail(st), dn, pn);
            } else {
              return al_tail(st);
            }
          } else {
            return al_tail(st);
          }
        }();
        return al_cons(d1, p1);
      },
      al_cons(defs, pals),
      al_at_c<2>(b)
    );
    const auto d1 = al_head(dp);
    const auto p1 = al_tail(dp);
    const auto tm = al_at_c<3>(b);
    const auto top = al_nth(int64_t{1}, tm);
    const auto tas = al_nth(int64_t{2}, tm);
    if (al_equal(top, "jump") && al_is_pair(tas)) {
      const auto tnm = xct_guard_arm_name(al_head(tas));
      const auto jargs = al_if(al_is_pair(al_head(tas)), [&]() { return al_tail(al_head(tas)); }, [&]() { return al_tail(tas); });
      return xct_entry_guards_walk(
        bmap,
        tnm,
        d1,
        xct_guard_edge_pals(bmap, tnm, jargs, p1),
        vis1,
        eg
      );
    } else if (al_equal(top, "br") &&
      (xav_list_len(tas) >= int64_t{3}) &&
      al_is_sym(al_nth(int64_t{0}, tas))) {
      const auto cn = al_str(al_nth(int64_t{0}, tas));
      const auto t_arm = al_nth(int64_t{1}, tas);
      const auto f_arm = al_nth(int64_t{2}, tas);
      const auto t_nm = xct_guard_arm_name(t_arm);
      const auto f_nm = xct_guard_arm_name(f_arm);
      const auto t_tr = xct_guard_trap_blk_p(bmap, t_nm);
      const auto f_tr = xct_guard_trap_blk_p(bmap, f_nm);
      if (al_truthy(f_tr) && (!al_truthy(t_tr))) {
        const auto g = xct_match_guard_cond(cn, "l.eq", d1, p1);
        return xct_entry_guards_walk(
          bmap,
          t_nm,
          d1,
          xct_guard_edge_pals(bmap, t_nm, xct_guard_arm_args(t_arm), p1),
          vis1,
          xct_guard_rec(eg, g)
        );
      } else if (al_truthy(t_tr) && (!al_truthy(f_tr))) {
        const auto g = xct_match_guard_cond(cn, "l.ne", d1, p1);
        return xct_entry_guards_walk(
          bmap,
          f_nm,
          d1,
          xct_guard_edge_pals(bmap, f_nm, xct_guard_arm_args(f_arm), p1),
          vis1,
          xct_guard_rec(eg, g)
        );
      } else {
        return eg;
      }
    } else {
      return eg;
    }
  }
}

/// Parallel bind of edge arguments `jargs` onto target block parameter aliases in `acc`, reading original aliases from `p0`.
[[nodiscard]] XctAmap xct_guard_bind_jargs(std::vector<AlVal> bps, std::vector<AlVal> jargs, XctAmap p0, XctAmap acc) {
  if (al_list_empty(bps) || al_list_empty(jargs)) {
    return acc;
  } else {
    const auto bp = al_head(bps);
    const auto a = al_head(jargs);
    const auto anm = al_if(al_is_sym(a), [&]() { return al_str(a); }, [&]() { return nullptr; });
    return xct_guard_bind_jargs(
      al_tail(bps),
      al_tail(jargs),
      p0,
      al_if((al_is_str(anm) && al_has(p0, anm)), [&]() { return al_put(acc, bp, al_get(p0, anm)); }, [&]() { return al_del(acc, bp); })
    );
  }
}

/// Record matched guard `(param-name tag hdr)` into `eg` map `param-name -> (tag . hdr)`.
// local
[[nodiscard]] XctAmap xct_guard_rec(XctAmap eg, auto g) {
  if (al_is_null(g)) {
    return eg;
  } else {
    const auto pn = al_nth(int64_t{0}, g);
    const auto tg = al_nth(int64_t{1}, g);
    const auto hd = al_nth(int64_t{2}, g);
    const auto old = al_map_get_or(eg, pn, al_cons(int64_t{-1}, int64_t{-1}));
    return al_put(eg, pn, al_cons(al_if((tg >= int64_t{0}), [&]() { return tg; }, [&]() { return al_head(old); }), al_if((hd >= int64_t{0}), [&]() { return hd; }, [&]() { return al_tail(old); })));
  }
}

/// Extract parameter identifier from either a typed formal `(name ty ...)` or bare symbol `name`.
// local
[[nodiscard]] std::optional<std::string> xct_formal_name(auto fp) {
  const auto nm = al_if(al_is_pair(fp), [&]() { return xav_air_id(al_head(fp)); }, [&]() { return xav_air_id(fp); });
  if (al_is_str(nm)) {
    return nm;
  } else {
    return std::nullopt;
  }
}

/// Pass 1 of entry parameter seeding: map every function formal `fn-p[i] -> fn-p[i]` (handling bare-symbol formals).
// local
[[nodiscard]] XctAmap xct_guard_seed_fps(std::vector<AlVal> fps, XctAmap acc) {
  if (al_list_empty(fps)) {
    return acc;
  } else {
    const auto fnm = xct_formal_name(al_head(fps));
    return xct_guard_seed_fps(
      al_tail(fps),
      al_if(al_is_str(fnm), [&]() { return al_put(acc, fnm, fnm); }, [&]() { return acc; })
    );
  }
}

/// Pass 2 of entry parameter seeding: overlay positional entry-block aliases `blk-p[i] -> fn-p[i]` without swapped-name clobber.
// local
[[nodiscard]] XctAmap xct_guard_seed_eps(std::vector<AlVal> fps, std::vector<AlVal> eps, XctAmap acc) {
  if (al_list_empty(fps) || al_list_empty(eps)) {
    return acc;
  } else {
    const auto fnm = xct_formal_name(al_head(fps));
    const auto ep = al_head(eps);
    const auto enm = al_if(al_is_str(ep), [&]() { return ep; }, [&]() { return xct_formal_name(ep); });
    return xct_guard_seed_eps(
      al_tail(fps),
      al_tail(eps),
      al_if((al_is_str(fnm) && al_is_str(enm)), [&]() { return al_put(acc, enm, fnm); }, [&]() { return acc; })
    );
  }
}

/// Collect straight-line entry-dominator type guards (`param-name -> (tag . hdr)`) of AIR-L function form `f`.
[[nodiscard]] XctAmap xct_entry_guards(auto f) {
  const auto pf = xct_parse_func(f);
  if (al_is_str(pf) || al_is_null(al_at_c<2>(pf))) {
    return AlMap{};
  } else {
    const auto eb = al_head(al_at_c<2>(pf));
    const auto fps = al_nth(int64_t{2}, f);
    const auto pals = xct_guard_seed_eps(fps, al_at_c<1>(eb), xct_guard_seed_fps(fps, AlMap{}));
    return xct_entry_guards_walk(al_at_c<3>(pf), al_at_c<0>(eb), AlMap{}, pals, AlMap{}, AlMap{});
  }
}

/// Human-readable label of an override spec entry `oi`.
// local
[[nodiscard]] std::string xct_spec_label(auto oi) {
  if (al_equal(oi, "str")) {
    return "s (str)";
  } else if (al_equal(oi, "i64vec")) {
    return "v (i64-vec)";
  } else if (al_equal(oi, "i64fix")) {
    return "n (i64-vec fixnum)";
  } else if (al_equal(oi, "fix")) {
    return "x (fixnum)";
  } else if (al_equal(oi, "rawbuf-s")) {
    return "p (rawbuf)";
  } else if (al_equal(oi, "rawbuf-p")) {
    return "P (rawbuf)";
  } else if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("span"))) {
    return al_cat((al_equal(al_nth(int64_t{1}, oi), "rawbuf-s") ? "p=" : "P="), al_str(al_nth(int64_t{2}, oi)));
  } else if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("fspan"))) {
    return al_cat((al_equal(al_nth(int64_t{1}, oi), "rawbuf-s") ? "p@" : "P@"), al_str(al_nth(int64_t{2}, oi)));
  } else if (al_is_pair(oi) && al_eq(al_head(oi), al_sym("c"))) {
    return "c[...] (C struct)";
  } else if (al_is_pair(oi) && al_eq(al_head(oi), true)) {
    return "r[...] (raw struct)";
  } else if (al_is_pair(oi)) {
    return "[...] (boxed struct)";
  } else {
    return al_str(oi);
  }
}

/// Validate one override entry `oi` on parameter `#i` (`pnm`, AIR type `pty`, fact `fkind`, entry guard `(gtag . ghdr)`).
// local
[[nodiscard]] std::optional<std::string> xct_spec_one_err(std::string name, int64_t i, std::string pnm, std::string pty, std::string fkind, int64_t gtag, int64_t ghdr, auto oi) {
  const auto pfx = al_cat(name, ": incompatible --ct-check spec '", xct_spec_label(oi), "' on parameter #", al_str(i), " (", pnm, "): ");
  const auto raw_ptr_p = (al_equal(pty, "ptr") || al_equal(pty, "i64"));
  const auto val_p = al_equal(pty, "val");
  const auto tvec_fact_p = (al_equal(fkind, "i64-vec") || al_equal(fkind, "i32-vec") || al_equal(fkind, "u8-vec"));
  const auto tvec_hdr_p = ((ghdr == int64_t{136}) || (ghdr == int64_t{184}) || (ghdr == int64_t{248}));
  if (al_equal(oi, "str")) {
    if (!al_truthy(val_p)) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot hold a tagged string");
    } else if ((al_len(fkind) > int64_t{0}) && (!(al_equal(fkind, "string")))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not string");
    } else if ((gtag >= int64_t{0}) && (!(gtag == int64_t{2}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not string (tag 2)");
    } else {
      return std::nullopt;
    }
  } else if (al_equal(oi, "i64vec") || al_equal(oi, "i64fix")) {
    if (!al_truthy(val_p)) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot hold a tagged typed vector");
    } else if ((al_len(fkind) > int64_t{0}) && (!al_truthy(tvec_fact_p))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not i64-vec/i32-vec/u8-vec");
    } else if ((gtag >= int64_t{0}) && (!(gtag == int64_t{5}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not typed vector (tag 5)");
    } else if ((ghdr >= int64_t{0}) && (!al_truthy(tvec_hdr_p))) {
      return al_cat(pfx, "entry guard requires header ", al_str(ghdr), ", not i64-vec/i32-vec/u8-vec");
    } else {
      return std::nullopt;
    }
  } else if (al_equal(oi, "fix")) {
    if (!al_truthy(val_p)) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot use tagged fixnum suffix x (omit suffix for raw scalar)");
    } else if ((al_len(fkind) > int64_t{0}) && (!(al_equal(fkind, "fix")))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not fix");
    } else if ((gtag >= int64_t{0}) && (!(gtag == int64_t{0}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not fixnum (tag 0)");
    } else {
      return std::nullopt;
    }
  } else if (al_equal(oi, "rawbuf-s") ||
    al_equal(oi, "rawbuf-p") ||
    (al_is_pair(oi) &&
      (al_eq(al_head(oi), al_sym("c")) ||
        al_eq(al_head(oi), al_sym("span")) ||
        al_eq(al_head(oi), al_sym("fspan"))))) {
    if ((!al_truthy(val_p)) && (!al_truthy(raw_ptr_p))) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot hold a raw buffer/C-struct pointer");
    } else if (al_truthy(val_p) && (al_len(fkind) > int64_t{0}) && (!(al_equal(fkind, "fix")))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not fix");
    } else if (al_truthy(val_p) && (gtag >= int64_t{0}) && (!(gtag == int64_t{0}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not fixnum (tag 0)");
    } else {
      return std::nullopt;
    }
  } else if (al_is_pair(oi) && al_eq(al_head(oi), true)) {
    if (!al_truthy(val_p)) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot hold a raw Alien struct");
    } else if ((al_len(fkind) > int64_t{0}) &&
      (!(al_equal(fkind, "raw-i64-struct") || al_equal(fkind, "vec")))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not raw-i64-struct/vec");
    } else if ((gtag >= int64_t{0}) && (!(gtag == int64_t{5}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not raw struct (tag 5)");
    } else if ((ghdr >= int64_t{0}) && (!(ghdr == int64_t{152}))) {
      return al_cat(pfx, "entry guard requires header ", al_str(ghdr), ", not raw-i64-struct (152)");
    } else {
      return std::nullopt;
    }
  } else if (al_is_pair(oi)) {
    if (!al_truthy(val_p)) {
      return al_cat(pfx, "unboxed ", pty, " parameter cannot hold a boxed Alien struct");
    } else if ((al_len(fkind) > int64_t{0}) && (!(al_equal(fkind, "vec")))) {
      return al_cat(pfx, "AIR parameter fact is ", fkind, ", not vec (boxed struct)");
    } else if ((gtag >= int64_t{0}) && (!(gtag == int64_t{5}))) {
      return al_cat(pfx, "entry guard requires tag ", al_str(gtag), ", not boxed struct (tag 5)");
    } else if ((ghdr >= int64_t{0}) && (!(ghdr == int64_t{104}))) {
      return al_cat(pfx, "entry guard requires header ", al_str(ghdr), ", not boxed struct (104)");
    } else {
      return std::nullopt;
    }
  } else {
    return std::nullopt;
  }
}

/// Fail-closed validation of all explicit parameter kind overrides `ovr` against AIR-L function form `f`
/// (checking unboxed AIR parameter types, AIR `(fix)`/`(kind K)` facts, and straight-line entry-dominator trap guards).
/// Iterates `ovr` in sorted parameter-index order so diagnostics are independent of HAMT hash layout.
[[nodiscard]] std::optional<std::string> xct_spec_compat_err(std::string name, auto f, XctAmap ovr) {
  if (al_is_null(f) || (al_len(ovr) == int64_t{0})) {
    return std::nullopt;
  } else {
    const auto ps = al_nth(int64_t{2}, f);
    const auto pv = al_if(al_is_pair(ps), [&]() { return al_vec_from_list(ps); }, [&]() { return std::vector<AlVal>{}; });
    const auto n = al_len(pv);
    const auto eg = xct_entry_guards(f);
    return xav_list_fold(
      [=](std::optional<std::string> err, int64_t i) -> std::optional<std::string> {
        if (!al_is_null(err)) {
          return err;
        } else if ((i < int64_t{0}) || (i >= n)) {
          return al_cat(name, ": secret parameter index ", al_str(i), " out of range (arity ", al_str(n), ")");
        } else {
          const auto p = al_at(pv, i);
          const auto pnm0 = xct_formal_name(p);
          const auto pnm = al_if(al_is_str(pnm0), [&]() { return pnm0; }, [&]() { return al_cat("#", al_str(i)); });
          const auto pty = al_if((al_is_pair(p) && al_is_pair(al_tail(p))), [&]() { return xav_air_type_str(al_nth(int64_t{1}, p)); }, [&]() { return "val"; });
          const auto fs = al_if((al_is_pair(p) && al_is_pair(al_tail(p)) && al_is_pair(al_tail(al_tail(p)))), [&]() { return al_nth(int64_t{2}, p); }, [&]() { return nullptr; });
          const auto fkind = xct_param_fact_kind(fs);
          const auto g = al_map_get_or(eg, pnm, al_cons(int64_t{-1}, int64_t{-1}));
          return xct_spec_one_err(name, i, pnm, pty, fkind, al_head(g), al_tail(g), al_get(ovr, i));
        }
      },
      nullptr,
      al_map_keys(ovr)
    );
  }
}

/// Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
/// and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
/// Records `"kspec" t` whenever any explicit kind override is active so trap-only non-returning runs fail closed.
[[nodiscard]] AlVal xct_entry_args_zc(XaiCfgMap c, XaiStrList kinds, int64_t i, std::vector<AlVal> idxs, XctAmap ovr, auto prev_id, std::vector<AlVal> acc) {
  const auto iset = xct_idx_set(idxs);
  const auto bm = al_if(al_is_null(prev_id), [&]() { return xct_span_bind_maps(kinds, iset, ovr); }, [&]() { return prev_id; });
  const auto c0 = al_if((al_len(ovr) > int64_t{0}), [&]() { return al_put(c, "kspec", true); }, [&]() { return c; });
  return xct_entry_args_zc_loop(
    c0,
    kinds,
    i,
    iset,
    ovr,
    al_at_c<0>(bm),
    al_at_c<1>(bm),
    al_at_c<2>(bm),
    acc
  );
}

/// Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings in O(P).
/// Guards tagged `"fix"` override against unboxed `"raw"` parameters (defense in depth: never stamp `kz=7` on raw scalars).
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_args_zc_loop(XaiCfgMap c, XaiStrList kinds, int64_t i, XctAmap iset, XctAmap ovr, XctAmap pok, XctAmap c2p, XctAmap fpok, std::vector<AlVal> acc) {
  if (al_is_null(kinds)) {
    return std::make_tuple(c, al_reverse(acc));
  } else {
    const auto ki = al_head(kinds);
    const auto oi = al_get(ovr, i);
    const auto span_p = (al_is_pair(oi) && al_eq(al_head(oi), al_sym("span")));
    const auto fspan_p = (al_is_pair(oi) && al_eq(al_head(oi), al_sym("fspan")));
    const auto k = [&]() -> AlVal {
      if (al_truthy(span_p) || al_truthy(fspan_p)) {
        return al_nth(int64_t{1}, oi);
      } else if (al_is_null(oi)) {
        return ki;
      } else if (al_equal(oi, "fix") && al_equal(ki, "raw")) {
        return "raw";
      } else {
        return oi;
      }
    }();
    const auto sec = al_has(iset, i);
    const auto [c2, av0] = xct_entry_arg(c, k, i, sec);
    const auto av = [&]() -> AlVal {
      if (al_truthy(span_p) && al_has(pok, i)) {
        return al_put(av0, int64_t{13}, al_cat("p:arg", al_str(i)));
      } else if (al_truthy(fspan_p) && al_has(fpok, i)) {
        return al_put(av0, int64_t{13}, al_cat("ctx:arg", al_str(i), ":", al_str(al_get(fpok, i))));
      } else if (al_has(c2p, i)) {
        return al_put(av0, int64_t{13}, al_cat("c:", al_get(c2p, i)));
      } else {
        return av0;
      }
    }();
    return xct_entry_args_zc_loop(
      c2,
      al_tail(kinds),
      al_fx_add(i, int64_t{1}),
      iset,
      ovr,
      pok,
      c2p,
      fpok,
      al_cons(av, acc)
    );
  }
}

/// Pop one SCC rooted at `u` from Tarjan stack `tstk`, clearing `onstk` (`arr[2*n + x]`) in place, then tail-resuming `xct-tarjan-run`.
// local
// !unique: arr: !i64-vec
[[nodiscard]] XctAmap xct_tarjan_pop(int64_t u, int64_t i, int64_t n, std::vector<AlVal> nbrs, std::vector<AlVal> nmv, std::vector<int64_t> self, std::vector<AlVal> rest, std::vector<int64_t> arr, int64_t tmr, std::vector<AlVal> tstk, XctAmap rec, std::vector<AlVal> comp, int64_t cnt) {
  const auto x = al_head(tstk);
  const auto ts1 = al_tail(tstk);
  const std::vector<int64_t> a1 = al_vec_set(arr, al_fx_add(al_fx_mul(int64_t{2}, n), x), int64_t{0}); // !unique
  const auto c1 = al_cons(x, comp);
  const auto n1 = al_fx_add(cnt, int64_t{1});
  if (x == u) {
    const auto rec1 = [&]() -> AlVal {
      if ((n1 > int64_t{1}) || (al_at(self, u) == int64_t{1})) {
        return xav_list_fold(
          [=](XctAmap m, int64_t id) -> XctAmap {
            return al_put(m, al_at(nmv, id), true);
          },
          rec,
          c1
        );
      } else {
        return rec;
      }
    }();
    return xct_tarjan_run(i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec1);
  } else {
    return xct_tarjan_pop(u, i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec, c1, n1);
  }
}

/// Iterative Tarjan SCC over explicit DFS stack `cstk` using one affine `!i64-vec` (`[0..n)=disc`, `[n..2n)=low`, `[2n..3n)=onstk`), strict O(F + E).
// local
// !unique: arr: !i64-vec
[[nodiscard]] XctAmap xct_tarjan_run(int64_t i, int64_t n, std::vector<AlVal> nbrs, std::vector<AlVal> nmv, std::vector<int64_t> self, std::vector<AlVal> cstk, std::vector<int64_t> arr, int64_t tmr, std::vector<AlVal> tstk, XctAmap rec) {
  if (al_list_empty(cstk)) {
    if (i >= n) {
      return rec;
    } else if (al_at(arr, i) >= int64_t{0}) {
      return xct_tarjan_run(al_fx_add(i, int64_t{1}), n, nbrs, nmv, self, {}, arr, tmr, tstk, rec);
    } else {
      const std::vector<int64_t> a1 = al_vec_set(arr, i, tmr); // !unique
      const std::vector<int64_t> a2 = al_vec_set(a1, al_fx_add(n, i), tmr); // !unique
      const std::vector<int64_t> a3 = al_vec_set(a2, al_fx_add(al_fx_mul(int64_t{2}, n), i), int64_t{1}); // !unique
      return xct_tarjan_run(
        al_fx_add(i, int64_t{1}),
        n,
        nbrs,
        nmv,
        self,
        std::vector<AlVal>{al_cons(i, al_at(nbrs, i))},
        a3,
        al_fx_add(tmr, int64_t{1}),
        al_cons(i, tstk),
        rec
      );
    }
  } else {
    const auto top = al_head(cstk);
    const auto u = al_head(top);
    const auto rem = al_tail(top);
    const auto rest = al_tail(cstk);
    if (al_is_pair(rem)) {
      const auto w = al_head(rem);
      const auto cstk1 = al_cons(al_cons(u, al_tail(rem)), rest);
      const auto dw = al_at(arr, w);
      if (dw < int64_t{0}) {
        const std::vector<int64_t> a1 = al_vec_set(arr, w, tmr); // !unique
        const std::vector<int64_t> a2 = al_vec_set(a1, al_fx_add(n, w), tmr); // !unique
        const std::vector<int64_t> a3 = al_vec_set(a2, al_fx_add(al_fx_mul(int64_t{2}, n), w), int64_t{1}); // !unique
        return xct_tarjan_run(
          i,
          n,
          nbrs,
          nmv,
          self,
          al_cons(al_cons(w, al_at(nbrs, w)), cstk1),
          a3,
          al_fx_add(tmr, int64_t{1}),
          al_cons(w, tstk),
          rec
        );
      } else if (al_at(arr, al_fx_add(al_fx_mul(int64_t{2}, n), w)) == int64_t{1}) {
        const auto lu = al_at(arr, al_fx_add(n, u));
        return xct_tarjan_run(
          i,
          n,
          nbrs,
          nmv,
          self,
          cstk1,
          al_if((dw < lu), [&]() { return al_vec_set(arr, al_fx_add(n, u), dw); }, [&]() { return arr; }),
          tmr,
          tstk,
          rec
        );
      } else {
        return xct_tarjan_run(i, n, nbrs, nmv, self, cstk1, arr, tmr, tstk, rec);
      }
    } else {
      const auto lu = al_at(arr, al_fx_add(n, u));
      const auto du = al_at(arr, u);
      const std::vector<int64_t> a1 = [&]() -> AlVal {
        if (al_is_pair(rest)) {
          const auto p = al_head(al_head(rest));
          const auto lp = al_at(arr, al_fx_add(n, p));
          if (lu < lp) {
            return al_vec_set(arr, al_fx_add(n, p), lu);
          } else {
            return arr;
          }
        } else {
          return arr;
        }
      }(); // !unique
      if (lu == du) {
        return xct_tarjan_pop(u, i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec, {}, int64_t{0});
      } else {
        return xct_tarjan_run(i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec);
      }
    }
  }
}

/// Build dense integer adjacency vector and self-loop flags from call graph `adj` (`fn -> callee-set-map`) in O(F + E).
// local
// !unique: nbrs: (!vec any), self: !i64-vec
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<int64_t>> xct_cg_build_dense(int64_t i, int64_t n, std::vector<AlVal> nmv, XctAmap id_m, XctAmap adj, std::vector<AlVal> nbrs, std::vector<int64_t> self) {
  if (i >= n) {
    return std::make_tuple(nbrs, self);
  } else {
    const auto cs = al_get(adj, al_at(nmv, i));
    const auto st = [&]() -> AlVal {
      if (al_is_map(cs)) {
        return al_map_fold([=](auto acc, std::string c, [[maybe_unused]] auto _v) -> AlVal {
          if (al_has(id_m, c)) {
            const auto ci = al_get(id_m, c);
            if (ci == i) {
              return al_cons(al_head(acc), true);
            } else {
              return al_cons(al_cons(ci, al_head(acc)), al_tail(acc));
            }
          } else {
            return acc;
          }
        }, al_cons(nullptr, nullptr), cs);
      } else {
        return al_cons(nullptr, nullptr);
      }
    }();
    return xct_cg_build_dense(
      al_fx_add(i, int64_t{1}),
      n,
      nmv,
      id_m,
      adj,
      al_vec_set(nbrs, i, al_head(st)),
      al_if(al_truthy(al_tail(st)), [&]() { return al_vec_set(self, i, int64_t{1}); }, [&]() { return self; })
    );
  }
}

/// Return the set of functions in call graph `adj` (`fn -> callee-set-map`) lying on any directed cycle (`u ->+ u`) in O(F + E).
// local
[[nodiscard]] XctAmap xct_cg_rec_fns(XctAmap adj) {
  const auto n = al_len(adj);
  if (n == int64_t{0}) {
    return AlMap{};
  } else {
    const auto st = al_map_fold([=](auto acc, std::string u, [[maybe_unused]] auto _cs) -> AlVal {
      const auto k = al_at_c<0>(acc);
      return std::vector<AlVal>{
        al_fx_add(k, int64_t{1}),
        al_put(al_at_c<1>(acc), u, k),
        al_cons(u, al_at_c<2>(acc)),
      };
    }, std::vector<AlVal>{int64_t{0}, AlMap{}, nullptr}, adj);
    const auto id_m = al_at_c<1>(st);
    const auto nmv = al_vec_from_list(al_reverse(al_at_c<2>(st)));
    const auto [nbrs, self] = xct_cg_build_dense(
      int64_t{0},
      n,
      nmv,
      id_m,
      adj,
      al_vec_make(n, nullptr),
      al_i64_vec_make(n, int64_t{0})
    );
    return xct_tarjan_run(
      int64_t{0},
      n,
      nbrs,
      nmv,
      self,
      {},
      al_i64_vec_make(al_fx_mul(int64_t{3}, n), int64_t{-1}),
      int64_t{0},
      {},
      AlMap{}
    );
  }
}

/// Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` in O(F + E).
[[nodiscard]] XctAmap xct_precompute_rec_fns(XaiCfgMap fns, bool rt_mode) {
  const auto adj = al_map_fold([=](XctAmap acc, std::string fn, auto f) -> XctAmap {
    const auto bs = al_if((al_is_pair(f) && (xav_list_len(f) >= int64_t{4})), [&]() { return al_tail(al_tail(al_tail(f))); }, [&]() { return nullptr; });
    return al_put(acc, fn, xct_air_cg_blks(bs, fns, rt_mode, AlMap{}));
  }, AlMap{}, fns);
  return xct_cg_rec_fns(adj);
}

/// Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`.
// local
[[nodiscard]] XctAmap xct_air_cg_blks(auto bs, XaiCfgMap fns, bool rt_mode, XctAmap seen) {
  if (al_is_null(bs)) {
    return seen;
  } else {
    const auto b = al_head(bs);
    if (al_is_pair(b) &&
      al_equal(xav_air_id(al_head(b)), "block") &&
      (xav_list_len(b) >= int64_t{4})) {
      return xct_air_cg_blks(
        al_tail(bs),
        fns,
        rt_mode,
        xct_air_cg_forms(al_tail(al_tail(al_tail(b))), fns, rt_mode, seen)
      );
    } else {
      return xct_air_cg_blks(al_tail(bs), fns, rt_mode, seen);
    }
  }
}

/// Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`.
// local
[[nodiscard]] XctAmap xct_air_cg_forms(auto forms, XaiCfgMap fns, bool rt_mode, XctAmap seen) {
  if (!al_is_pair(forms)) {
    return seen;
  } else {
    const auto fm = al_head(forms);
    if (al_is_pair(fm) && al_equal(xav_air_id(al_head(fm)), "attrs")) {
      return xct_air_cg_forms(al_tail(forms), fns, rt_mode, seen);
    } else {
      const auto [ok, p, _err] = xav_air_parse_inst(fm);
      const auto op = al_if(al_truthy(ok), [&]() { return al_nth(int64_t{1}, p); }, [&]() { return ""; });
      const auto args = al_if(al_truthy(ok), [&]() { return al_nth(int64_t{2}, p); }, [&]() { return nullptr; });
      const auto call_p = al_and(
        ok,
        [&]() -> AlVal {
          return al_or(
            al_equal(op, "call"),
            [&]() -> AlVal {
              return al_or(
                al_equal(op, "tailcall"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(op, "call.u"),
                    [&]() -> AlVal {
                      return al_or(
                        al_equal(op, "tailcall.u"),
                        [&]() -> AlVal {
                          return al_and(
                            rt_mode,
                            [&]() -> AlVal {
                              return (al_equal(op, "call.rt") || al_equal(op, "tailcall.rt"));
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
      const auto tgt = al_if((al_truthy(call_p) && al_is_pair(args)), [&]() { return xct_sym_name(al_head(args)); }, [&]() { return nullptr; });
      const auto seen2 = al_if((al_is_str(tgt) && al_has(fns, tgt)), [&]() { return al_put(seen, tgt, true); }, [&]() { return seen; });
      return xct_air_cg_forms(al_tail(forms), fns, rt_mode, seen2);
    }
  }
}

/// Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns` in O(F + E).
[[nodiscard]] XctAmap xcb_precompute_rec_fns(XaiCfgMap mfns, bool a64_p) {
  const auto adj = al_map_fold([=](XctAmap acc, std::string lbl, auto ent) -> XctAmap {
    const auto insts = al_if((al_is_pair(ent) && (xav_list_len(ent) >= int64_t{5})), [&]() { return al_nth(int64_t{4}, ent); }, [&]() { return nullptr; });
    return al_put(acc, lbl, xcb_mir_cg_insts(insts, mfns, a64_p, AlMap{}));
  }, AlMap{}, mfns);
  return xct_cg_rec_fns(adj);
}

/// Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`.
// local
[[nodiscard]] XctAmap xcb_mir_cg_insts(auto insts, XaiCfgMap mfns, bool a64_p, XctAmap seen) {
  if (!al_is_pair(insts)) {
    return seen;
  } else {
    const auto ins = al_head(insts);
    const auto op = al_if(al_is_pair(ins), [&]() { return al_head(ins); }, [&]() { return nullptr; });
    const auto al = al_if(al_is_pair(ins), [&]() { return xav_list_len(ins); }, [&]() { return int64_t{0}; });
    const auto tgt = [&]() -> AlVal {
      if (!al_is_pair(ins)) {
        return nullptr;
      } else if (a64_p) {
        if ((al_eq(op, al_sym("bl")) || al_eq(op, al_sym("b"))) && (al >= int64_t{2})) {
          return al_nth(int64_t{1}, ins);
        } else if ((al_eq(op, al_sym("bcond")) || al_eq(op, al_sym("cbz")) || al_eq(op, al_sym("cbnz"))) &&
          (al >= int64_t{3})) {
          return al_nth(int64_t{2}, ins);
        } else if ((al_eq(op, al_sym("tbz")) || al_eq(op, al_sym("tbnz"))) && (al >= int64_t{4})) {
          return al_nth(int64_t{3}, ins);
        } else {
          return nullptr;
        }
      } else if (al_is_int(op) && ((op == int64_t{9}) || (op == int64_t{7})) && (al >= int64_t{2})) {
        return al_nth(int64_t{1}, ins);
      } else if (al_is_int(op) && ((op == int64_t{5}) || (op == int64_t{6})) && (al >= int64_t{3})) {
        return al_nth(int64_t{2}, ins);
      } else {
        return nullptr;
      }
    }();
    const auto seen2 = al_if((al_is_str(tgt) && al_has(mfns, tgt)), [&]() { return al_put(seen, tgt, true); }, [&]() { return seen; });
    return xcb_mir_cg_insts(al_tail(insts), mfns, a64_p, seen2);
  }
}

/// Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent.
[[nodiscard]] std::optional<std::string> xcb_mir_air_tag(auto fe) {
  const auto ev = al_if((al_is_pair(fe) && (xav_list_len(fe) >= int64_t{7})), [&]() { return al_nth(int64_t{6}, fe); }, [&]() { return nullptr; });
  if (al_is_pair(ev) && al_eq(al_head(ev), al_sym("ev"))) {
    return xav_t2_find_air_fn_tag(ev);
  } else {
    return std::nullopt;
  }
}

/// True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`.
// local
[[nodiscard]] bool xcb_digits_p(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto c = al_at(s, i);
    return ((c >= int64_t{48}) && (c <= int64_t{57}));
  }())) {
    return xcb_digits_p(s, al_fx_add(i, int64_t{1}), n);
  } else {
    return false;
  }
}

/// True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`.
[[nodiscard]] bool xcb_gen_mir_lbl_p(std::string lbl) {
  return ((al_len(lbl) > int64_t{4}) &&
    al_truthy(xav_str_starts_with_p(lbl, "xfn_")) &&
    xcb_digits_p(lbl, int64_t{4}, al_len(lbl)));
}

/// True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name).
[[nodiscard]] bool xcb_exact_lbl_ok_p(std::string lbl, bool all_in_fns) {
  return (all_in_fns || (!xcb_gen_mir_lbl_p(lbl)));
}

/// Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
/// `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_mir_air_fn(XaiCfgMap fns, XaiCfgMap mnames, auto by_air, auto fe, std::string lbl) {
  const auto anm = xcb_mir_air_tag(fe);
  if (al_is_str(anm)) {
    if (!(al_has(fns, anm))) {
      return std::make_tuple(nullptr, al_cat(lbl, ": MIR air-fn tag '", anm, "' names absent AIR-L function"));
    } else if ((!al_is_null(by_air)) && (!(al_equal(anm, by_air)))) {
      return std::make_tuple(nullptr, al_cat(lbl, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", by_air, "'"));
    } else {
      return std::make_tuple(al_get(fns, anm), nullptr);
    }
  } else if (!al_is_null(by_air)) {
    return std::make_tuple(al_get(fns, by_air), nullptr);
  } else {
    const auto mair = al_get(mnames, lbl);
    if (al_is_str(mair) && al_has(fns, mair)) {
      return std::make_tuple(al_get(fns, mair), nullptr);
    } else {
      return std::make_tuple(nullptr, nullptr);
    }
  }
}

/// Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none.
[[nodiscard]] int64_t xcb_mir_bind_prio(XaiCfgMap mfns, XaiCfgMap mnames, std::string l, std::string by_air, bool all_in_fns) {
  const auto tag = xcb_mir_air_tag(al_get(mfns, l));
  if (al_is_str(tag)) {
    if (al_equal(tag, by_air)) {
      return int64_t{3};
    } else {
      return int64_t{0};
    }
  } else if (xcb_exact_lbl_ok_p(l, all_in_fns) &&
    al_equal(l, by_air) &&
    al_equal(al_get(mnames, l), by_air)) {
    return int64_t{2};
  } else if (al_equal(al_get(mnames, l), by_air)) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Return the byte index of the last `/` in `fn` in `O(L)` time, or `-1` when `fn` contains no `/`.
// local
[[nodiscard]] int64_t xct_air_last_slash(std::string fn, int64_t pos, int64_t last) {
  const auto k = al_string_find(fn, "/", pos);
  if (k < int64_t{0}) {
    return last;
  } else {
    return xct_air_last_slash(fn, al_fx_add(k, int64_t{1}), k);
  }
}

/// Index the bare leaf name after the last `/` of `fn` into `smap` (`leaf -> list of matching full names`) in `O(L)`.
// local
[[nodiscard]] XctAmap xct_air_idx_one(std::string fn, XctAmap smap) {
  const auto k = xct_air_last_slash(fn, int64_t{0}, int64_t{-1});
  if (k < int64_t{0}) {
    return smap;
  } else {
    const auto leaf = al_sub(fn, al_fx_add(k, int64_t{1}), al_len(fn));
    return al_put(smap, leaf, al_cons(fn, al_map_get_or(smap, leaf, nullptr)));
  }
}

/// Build O(1) bare-leaf lookup index `leaf -> list of matching full names` across AIR-L function list `names` in `O(sum L)`.
[[nodiscard]] XctAmap xct_build_air_idx(std::vector<AlVal> names) {
  return xav_list_fold(
    [=](XctAmap m, std::string fn) -> XctAmap {
      return xct_air_idx_one(fn, m);
    },
    AlMap{},
    names
  );
}

/// Resolve requested AIR-L function `want` in O(1) for exact and bare-leaf names via `fns` + `aidx`, falling back to
/// `xct-resolve-name-ex` only when `want` itself contains `/` (or `aidx` is nil).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_resolve_name_idx(XaiCfgMap fns, std::vector<AlVal> names, auto aidx, std::string want, bool exact_p) {
  if (al_has(fns, want)) {
    return std::make_tuple(want, nullptr);
  } else if (exact_p) {
    return std::make_tuple(nullptr, al_cat("function not found: ", want));
  } else if (al_is_map(aidx) && (al_string_find(want, "/", int64_t{0}) < int64_t{0})) {
    const auto hits = al_map_get_or(aidx, want, nullptr);
    if (al_is_null(hits)) {
      return std::make_tuple(nullptr, al_cat("function not found: ", want));
    } else if (al_is_null(al_tail(hits))) {
      return std::make_tuple(al_head(hits), nullptr);
    } else {
      return std::make_tuple(nullptr, al_cat("ambiguous function name ", want, ": ", al_str(hits)));
    }
  } else {
    return xct_resolve_name_ex(names, want, nullptr);
  }
}

/// Build O(1) MIR label resolution index `by-air -> (vec prio lbl tied)` once per dump in O(F).
[[nodiscard]] XctAmap xcb_build_mir_idx(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, bool all_in_fns) {
  return xav_list_fold(
    [=](XctAmap acc, std::string l) -> XctAmap {
      const auto tag = xcb_mir_air_tag(al_get(mfns, l));
      const auto mn = al_if(al_is_str(tag), [&]() { return tag; }, [&]() { return al_get(mnames, l); });
      const auto p = [&]() -> AlVal {
        if (al_is_str(tag)) {
          return int64_t{3};
        } else if (al_is_str(mn) && xcb_exact_lbl_ok_p(l, all_in_fns) && al_equal(l, mn)) {
          return int64_t{2};
        } else if (al_is_str(mn)) {
          return int64_t{1};
        } else {
          return int64_t{0};
        }
      }();
      if ((p == int64_t{0}) || (!al_is_str(mn))) {
        return acc;
      } else {
        const auto old = al_get(acc, mn);
        if (al_is_null(old) || (p > al_at_c<0>(old))) {
          return al_put(acc, mn, std::vector<AlVal>{p, l, nullptr});
        } else if (p == al_at_c<0>(old)) {
          return al_put(acc, mn, std::vector<AlVal>{p, al_at_c<1>(old), true});
        } else {
          return acc;
        }
      }
    },
    AlMap{},
    labels
  );
}

/// Resolve the unique highest-priority MIR label matching AIR name `by-air` using precomputed `midx` (O(1)) or fallback scan.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_resolve_mir_lbl(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, auto midx, std::string by_air, bool all_in_fns) {
  if (al_is_map(midx)) {
    const auto e = al_get(midx, by_air);
    if (al_is_null(e)) {
      return std::make_tuple(nullptr, nullptr);
    } else if (al_truthy(al_at_c<2>(e))) {
      return std::make_tuple(nullptr, al_cat("ambiguous MIR binding for AIR function ", by_air));
    } else {
      return std::make_tuple(al_at_c<1>(e), nullptr);
    }
  } else {
    return xcb_resolve_mir_lbl_loop(
      mfns,
      mnames,
      labels,
      by_air,
      all_in_fns,
      int64_t{0},
      nullptr,
      false
    );
  }
}

/// Pick the unique MIR label for `want`/`by-air` in O(1) via precomputed `midx` (`nil` falls back to scan).
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_pick_mir_lbl(XaiCfgMap fns, XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, auto midx, auto by_air, std::string want, bool exact_p, bool all_in_fns) {
  if (!al_is_null(by_air)) {
    const auto [rl, re] = xcb_resolve_mir_lbl(
      mfns,
      mnames,
      labels,
      midx,
      al_narrow<std::string>(by_air),
      all_in_fns
    );
    if (!al_is_null(re)) {
      return std::make_tuple(nullptr, re);
    } else if (!al_is_null(rl)) {
      return std::make_tuple(rl, nullptr);
    } else if ((!exact_p) && al_has(mfns, want)) {
      const auto anm = xcb_mir_air_tag(al_get(mfns, want));
      if (al_is_str(anm)) {
        return std::make_tuple(nullptr, al_if((!(al_has(fns, anm))), [&]() { return al_cat(want, ": MIR air-fn tag '", anm, "' names absent AIR-L function"); }, [&]() { return al_cat(want, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", by_air, "'"); }));
      } else {
        return std::make_tuple(nullptr, nullptr);
      }
    } else {
      return std::make_tuple(nullptr, nullptr);
    }
  } else if ((!exact_p) && al_has(mfns, want)) {
    return std::make_tuple(want, nullptr);
  } else {
    return std::make_tuple(nullptr, nullptr);
  }
}

/// Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_resolve_mir_lbl_loop(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, std::string by_air, bool all_in_fns, int64_t bp, auto bl, bool tied) {
  if (al_list_empty(labels)) {
    if (tied) {
      return std::make_tuple(nullptr, al_cat("ambiguous MIR binding for AIR function ", by_air));
    } else {
      return std::make_tuple(bl, nullptr);
    }
  } else {
    const auto l = al_head(labels);
    const auto p = xcb_mir_bind_prio(mfns, mnames, l, by_air, all_in_fns);
    if (p > bp) {
      return xcb_resolve_mir_lbl_loop(mfns, mnames, al_tail(labels), by_air, all_in_fns, p, l, false);
    } else if ((p > int64_t{0}) && (p == bp)) {
      return xcb_resolve_mir_lbl_loop(
        mfns,
        mnames,
        al_tail(labels),
        by_air,
        all_in_fns,
        bp,
        bl,
        true
      );
    } else {
      return xcb_resolve_mir_lbl_loop(
        mfns,
        mnames,
        al_tail(labels),
        by_air,
        all_in_fns,
        bp,
        bl,
        tied
      );
    }
  }
}

/// Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
/// `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
// local
[[nodiscard]] bool xcb_mir_pos_order_loop(std::vector<AlVal> mir, std::vector<AlVal> lnames, XaiCfgMap fns, int64_t prev_id) {
  if (al_list_empty(mir) && al_list_empty(lnames)) {
    return true;
  } else if (al_list_empty(mir) || al_list_empty(lnames)) {
    return false;
  } else {
    const auto e = al_head(mir);
    const auto tag = xcb_mir_air_tag(e);
    const auto lbl = al_if(al_is_pair(e), [&]() { return al_nth(int64_t{0}, e); }, [&]() { return nullptr; });
    if (al_is_str(tag) && (!(al_equal(tag, al_head(lnames))))) {
      return false;
    } else if (al_is_null(tag) &&
      al_is_str(lbl) &&
      al_has(fns, lbl) &&
      (!(al_equal(lbl, al_head(lnames))))) {
      return false;
    } else if (al_is_null(tag) && al_is_str(lbl) && xcb_gen_mir_lbl_p(lbl)) {
      const auto id = xcb_digits(al_sub(lbl, int64_t{4}, al_len(lbl)), int64_t{0}, int64_t{0});
      if (al_is_int(id) && (id > prev_id)) {
        return xcb_mir_pos_order_loop(al_tail(mir), al_tail(lnames), fns, id);
      } else {
        return false;
      }
    } else {
      return xcb_mir_pos_order_loop(al_tail(mir), al_tail(lnames), fns, prev_id);
    }
  }
}

/// True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
/// its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
[[nodiscard]] bool xcb_mir_pos_order_ok_p(std::vector<AlVal> mir, std::vector<AlVal> lnames, XaiCfgMap fns) {
  return xcb_mir_pos_order_loop(mir, lnames, fns, int64_t{-1});
}

/// True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump).
[[nodiscard]] bool xcb_mir_all_untagged_in_fns_p(std::vector<AlVal> mir, XaiCfgMap fns) {
  if (al_list_empty(mir)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto e = al_head(mir);
    const auto lbl = al_if(al_is_pair(e), [&]() { return al_nth(int64_t{0}, e); }, [&]() { return nullptr; });
    return ((!al_is_str(lbl)) || al_is_str(xcb_mir_air_tag(e)) || al_has(fns, lbl));
  }())) {
    return xcb_mir_all_untagged_in_fns_p(al_tail(mir), fns);
  } else {
    return false;
  }
}

/// True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`.
[[nodiscard]] bool xcb_mir_has_untagged_gen_p(std::vector<AlVal> mir) {
  if (al_list_empty(mir)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto e = al_head(mir);
    const auto lbl = al_if(al_is_pair(e), [&]() { return al_nth(int64_t{0}, e); }, [&]() { return nullptr; });
    return (al_is_str(lbl) && al_is_null(xcb_mir_air_tag(e)) && xcb_gen_mir_lbl_p(lbl));
  }())) {
    return true;
  } else {
    return xcb_mir_has_untagged_gen_p(al_tail(mir));
  }
}

/// Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
/// (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
[[nodiscard]] XaiCfgMap xcb_mir_put_name(XaiCfgMap nm, std::string lbl, auto fe, XaiCfgMap fns, std::vector<AlVal> lnames, bool all_in_fns) {
  const auto tag = xcb_mir_air_tag(fe);
  if (al_is_str(tag)) {
    return al_put(nm, lbl, tag);
  } else if (all_in_fns && al_has(fns, lbl) && (al_is_pair(lnames) || (!xcb_gen_mir_lbl_p(lbl)))) {
    return al_put(nm, lbl, lbl);
  } else if (al_is_pair(lnames)) {
    return al_put(nm, lbl, al_head(lnames));
  } else {
    return nm;
  }
}

/// True when function `fn` lies on a static or observed recursive call cycle (direct or mutual).
[[nodiscard]] bool xct_fn_rec_p(XaiCfgMap c, std::string fn) {
  return al_has(al_map_get_or(c, "rec-fns", AlMap{}), fn);
}

/// True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed).
[[nodiscard]] bool xct_alloca_rec_p(XaiCfgMap c, std::string id) {
  const auto ow = al_get(al_map_get_or(c, "alown", AlMap{}), id);
  return (al_is_str(ow) && xct_fn_rec_p(c, ow));
}

/// If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`.
[[nodiscard]] XaiCfgMap xct_rec_mark(XaiCfgMap c, std::string fn) {
  const auto stk = al_get(c, "act-stack");
  if (!(al_truthy(xav_list_any_p(
    [=](std::string s) -> bool {
      return al_equal(s, fn);
    },
    stk
  )))) {
    return c;
  } else {
    return xct_rec_mark_loop(c, stk, fn);
  }
}

/// Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry.
// local
[[nodiscard]] XaiCfgMap xct_rec_mark_loop(XaiCfgMap c, std::vector<AlVal> stk, std::string stop) {
  if (al_list_empty(stk)) {
    return c;
  } else {
    const auto s = al_head(stk);
    const auto rf = al_map_get_or(c, "rec-fns", AlMap{});
    const auto c1 = al_if(al_has(rf, s), [&]() { return c; }, [&]() { return al_put(al_put(c, "rec-fns", al_put(rf, s, true)), "sver", al_fx_add(al_map_get_or(c, "sver", int64_t{0}), int64_t{1})); });
    if (al_equal(s, stop)) {
      return c1;
    } else {
      return xct_rec_mark_loop(c1, al_tail(stk), stop);
    }
  }
}

/// Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
/// `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
/// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
[[nodiscard]] XaiCfgMap xct_eval_alloca(XaiCfgMap c, std::string dst, std::vector<AlVal> args) {
  const auto n = al_if(al_is_pair(args), [&]() { return xct_imm(al_head(args)); }, [&]() { return nullptr; });
  const auto fn = al_get(c, "fn");
  const auto site = al_cat(fn, "@al@", dst);
  if (al_is_null(n) || (n < int64_t{1}) || (n > int64_t{65536})) {
    return xct_viol(c, al_cat(xct_where(c), ": invalid l.alloca size (fail closed)"));
  } else {
    const auto c0 = xct_rg_put(c, site, true, true, nullptr, "obj");
    const auto c1 = al_if(xct_fn_rec_p(c0, fn), [&]() { return xct_fld_kill(c0, site); }, [&]() { return xct_fld_init(c0, site, AlMap{}); });
    const auto c2 = al_put(al_put(c1, "alsz", al_put(al_map_get_or(c1, "alsz", AlMap{}), site, n)), "alown", al_put(al_map_get_or(c1, "alown", AlMap{}), site, fn));
    const auto pfx = al_cat("di:", site, ":");
    const auto f1 = xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        if (al_truthy(xav_str_starts_with_p(k, pfx))) {
          return al_del(acc, k);
        } else {
          return acc;
        }
      },
      al_get(c2, "facts"),
      al_map_keys(al_get(c2, "facts"))
    );
    return xct_def(
      al_put(c2, "facts", f1),
      dst,
      xct_with_po(
        xct_mk(
          nullptr,
          int64_t{0},
          int64_t{0},
          nullptr,
          nullptr,
          al_put(AlMap{}, site, true),
          nullptr
        ),
        int64_t{0}
      )
    );
  }
}

/// True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub.
[[nodiscard]] bool xct_rt_hw_leaf_kind_p(auto kind) {
  return (al_is_str(kind) &&
    (al_equal(kind, "hw-probe") ||
      al_equal(kind, "zc-gcm-hw") ||
      al_equal(kind, "zc-cc-hw") ||
      al_equal(kind, "zc-cc-blk-hw") ||
      al_equal(kind, "zc-cc-xor-hw") ||
      al_equal(kind, "zc-shani")));
}

/// Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_alloca_access_check(XaiCfgMap c, XaiStrList ids, auto base, bool indexed, auto idx, auto sc, auto disp, auto raw_orel, int64_t w) {
  const auto alsz = al_get(c, "alsz");
  if (al_is_null(alsz) ||
    (!(al_truthy(xav_list_any_p(
      [=](std::string id) -> bool {
        return al_has(alsz, id);
      },
      ids
    ))))) {
    return std::make_tuple(nullptr, nullptr);
  } else if ((!al_truthy(fixnump(w))) || (w <= int64_t{0}) || (w > int64_t{65536})) {
    return std::make_tuple("invalid access width on l.alloca region (fail closed)", true);
  } else {
    const auto po = xct_po(base);
    const auto d = al_if(al_is_int(disp), [&]() { return disp; }, [&]() { return nullptr; });
    const auto exact_off = [&]() -> AlVal {
      if ((!indexed) && al_is_int(raw_orel)) {
        return raw_orel;
      } else if (indexed &&
        al_is_int(po) &&
        al_is_int(d) &&
        al_is_int(sc) &&
        (sc >= int64_t{0}) &&
        (sc <= int64_t{1024}) &&
        (!al_is_null(idx)) &&
        al_truthy(xct_known_p(idx))) {
        const auto k = xct_ko(idx);
        const auto p1 = xcb_fx_add(po, d);
        if (al_is_null(p1) || (k < int64_t{-67108864}) || (k > int64_t{67108864})) {
          return nullptr;
        } else {
          return xcb_fx_add(p1, al_fx_mul(k, sc));
        }
      } else {
        return nullptr;
      }
    }();
    const auto bnd_hi = [&]() -> AlVal {
      if (!al_is_null(exact_off)) {
        return nullptr;
      } else if ((!indexed) &&
        al_is_pair(raw_orel) &&
        al_is_int(al_tail(raw_orel)) &&
        (al_head(raw_orel) >= int64_t{0})) {
        return xcb_fx_add(al_tail(raw_orel), w);
      } else if (indexed &&
        al_is_int(xct_po_lb(po)) &&
        al_is_int(xct_po_ub(po)) &&
        al_is_int(d) &&
        al_is_int(sc) &&
        (sc >= int64_t{0}) &&
        (sc <= int64_t{1024}) &&
        (!al_is_null(idx)) &&
        al_truthy(xct_nn(idx)) &&
        al_is_int(xct_max_of(idx)) &&
        (xct_max_of(idx) <= int64_t{67108864})) {
        const auto lo1 = xcb_fx_add(xct_po_lb(po), d);
        const auto hi1 = xcb_fx_add(xct_po_ub(po), d);
        const auto sw = xcb_fx_add(al_fx_mul(xct_max_of(idx), sc), w);
        if ((!al_is_null(lo1)) && (lo1 >= int64_t{0}) && (!al_is_null(hi1)) && (!al_is_null(sw))) {
          return xcb_fx_add(hi1, sw);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    return xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, nullptr, false);
  }
}

/// Exact set equality for `rs`, `ln`, or definite-init maps (`nil`, `'bot`, or `map -> t`) without `map-keys`.
[[nodiscard]] bool xct_set_eq_p(auto a, auto b) {
  if (al_eq(a, b)) {
    return true;
  } else if (al_is_null(a) || al_is_null(b) || al_eq(a, al_sym("bot")) || al_eq(b, al_sym("bot"))) {
    return false;
  } else if (!(al_len(a) == al_len(b))) {
    return false;
  } else {
    return al_truthy(al_map_fold([=](bool ok, auto k, [[maybe_unused]] auto _v) -> bool {
      return (ok && al_has(b, k));
    }, true, a));
  }
}

/// Exact structural equality of two abstract values (direct O(1)/O(|rs|+|ln|) zero-alloc check).
[[nodiscard]] bool xct_same_p(auto a, auto b) {
  if (al_eq(a, b)) {
    return true;
  } else if (al_is_null(a) || al_is_null(b)) {
    return false;
  } else {
    return (al_eq((!al_is_null(xct_s(a))), (!al_is_null(xct_s(b)))) &&
      (xct_kz(a) == xct_kz(b)) &&
      (xct_ko(a) == xct_ko(b)) &&
      al_eq((!al_is_null(xct_hz(a))), (!al_is_null(xct_hz(b)))) &&
      al_eq((!al_is_null(xct_fx(a))), (!al_is_null(xct_fx(b)))) &&
      al_eq((!al_is_null(xct_nn(a))), (!al_is_null(xct_nn(b)))) &&
      al_eq((!al_is_null(xct_sm(a))), (!al_is_null(xct_sm(b)))) &&
      al_equal(xct_so(a), xct_so(b)) &&
      al_equal(xct_po(a), xct_po(b)) &&
      al_equal(xct_lb(a), xct_lb(b)) &&
      al_equal(xct_uub(a), xct_uub(b)) &&
      al_equal(xct_zct(a), xct_zct(b)) &&
      xct_set_eq_p(xct_rs(a), xct_rs(b)) &&
      xct_set_eq_p(xct_ln(a), xct_ln(b)));
  }
}

/// Push `,xct-ser(v)` for each abstract argument `v` in `avs` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xct_ser_list_push(std::vector<AlVal> avs, Strbuf sb) {
  if (al_list_empty(avs)) {
    return strbuf_to_str(sb);
  } else {
    return xct_ser_list_push(
      al_tail(avs),
      strbuf_push_str_bang(strbuf_push_byte_bang(sb, int64_t{44}), xct_ser(al_head(avs)))
    );
  }
}

/// Serialize an argument list into a context key suffix in O(N) via affine `!strbuf`.
[[nodiscard]] std::string xct_ser_list(std::vector<AlVal> avs) {
  if (al_list_empty(avs)) {
    return "";
  } else {
    return xct_ser_list_push(avs, strbuf_new(int64_t{128}));
  }
}

/// Exact structural equality of two Level B register/slot maps (zero serialization, zero `map-keys` sort).
[[nodiscard]] bool xcb_map_eq_p(XctAmap a, XctAmap b) {
  if (al_eq(a, b)) {
    return true;
  } else if (!(al_len(a) == al_len(b))) {
    return false;
  } else {
    return al_truthy(al_map_fold([=](bool ok, auto k, auto va) -> bool {
      return (ok &&
        al_has(b, k) &&
        al_truthy(((al_equal(k, "di") || al_equal(k, "diz")) ? xct_set_eq_p(va, al_get(b, k)) : xct_same_p(va, al_get(b, k)))));
    }, true, a));
  }
}

/// Exact structural equality of two Level B machine states (matching `xcb-ser` semantics with zero allocation).
[[nodiscard]] bool xcb_st_eq_p(auto a, auto b) {
  if (al_eq(a, b)) {
    return true;
  } else if (al_is_null(a) || al_is_null(b)) {
    return false;
  } else {
    const auto fa = al_at_c<1>(a);
    const auto fb = al_at_c<1>(b);
    return (al_equal(al_at_c<0>(fa), al_at_c<0>(fb)) &&
      al_equal(al_at_c<1>(fa), al_at_c<1>(fb)) &&
      xcb_map_eq_p(al_at_c<0>(a), al_at_c<0>(b)) &&
      xcb_map_eq_p(al_at_c<2>(a), al_at_c<2>(b)));
  }
}

/// Exact structural equality of two GPR equality maps (zero serialization, zero `map-keys` sort).
[[nodiscard]] bool xcb_eq_map_eq_p(XctAmap a, XctAmap b) {
  if (al_eq(a, b)) {
    return true;
  } else if (!(al_len(a) == al_len(b))) {
    return false;
  } else {
    return al_truthy(al_map_fold([=](bool ok, auto k, auto va) -> bool {
      return (ok && al_has(b, k) && al_equal(va, al_get(b, k)));
    }, true, a));
  }
}

/// Prepend region IDs of `v` onto `acc` via `map-fold` (no `map-keys` sort, no `append`).
[[nodiscard]] std::vector<AlVal> xct_add_base_ids(auto v, std::vector<AlVal> acc) {
  const auto rs = xct_rs(v);
  if (al_is_null(rs)) {
    return al_cons("unk", acc);
  } else {
    return al_map_fold([=](std::vector<AlVal> a, std::string id, [[maybe_unused]] auto _v) -> std::vector<AlVal> {
      return al_cons(id, a);
    }, acc, rs);
  }
}

/// Pre-index one parsed dump once across all specs in `xcb-run-dump-opts` (O(M + S) instead of O(S * M)).
/// Returns `#(okd lmod mir derr arch okv verr okf fns lnames errf rec-a okl lerr mlbls mfns mnames labels exact-ok rec-b aidx midx n-lnames n-labels)`.
[[nodiscard]] std::vector<AlVal> xcb_prep_dump(auto form, std::string level, bool rt_mode) {
  const auto [okd, lmod, mir, derr, arch] = xcb_split_dump(form);
  const auto [okv, verr, _nfv] = [&]() -> std::tuple<AlVal, AlVal, AlVal> {
    if (al_truthy(okd) && (!al_is_null(lmod))) {
      return xav_air_verify_mod_ex(lmod, nullptr, rt_mode);
    } else {
      return std::make_tuple(true, "OK", int64_t{0});
    }
  }();
  if ((!al_truthy(okd)) || (!al_truthy(okv))) {
    return std::vector<AlVal>{
      okd,
      lmod,
      mir,
      derr,
      arch,
      okv,
      verr,
      nullptr,
      AlMap{},
      nullptr,
      nullptr,
      AlMap{},
      nullptr,
      nullptr,
      AlMap{},
      AlMap{},
      AlMap{},
      nullptr,
      nullptr,
      AlMap{},
      nullptr,
      nullptr,
      int64_t{0},
      int64_t{0},
    };
  } else {
    const auto [okf, fns, lnames, errf] = [&]() -> std::tuple<AlVal, AlVal, AlVal, AlVal> {
      if (al_is_null(lmod)) {
        return std::make_tuple(nullptr, AlMap{}, nullptr, nullptr);
      } else {
        return xct_index_funcs(
          al_if(al_is_pair(lmod), [&]() { return al_tail(lmod); }, [&]() { return nullptr; }),
          AlMap{},
          nullptr
        );
      }
    }();
    const auto rec_a = al_if((al_truthy(okf) && (!(al_equal(level, "b")))), [&]() { return xct_precompute_rec_fns(fns, rt_mode); }, [&]() { return AlMap{}; });
    const auto aidx = al_if(al_truthy(okf), [&]() { return xct_build_air_idx(lnames); }, [&]() { return nullptr; });
    const auto n_ln = al_if(al_truthy(okf), [&]() { return xav_list_len(lnames); }, [&]() { return int64_t{0}; });
    if (al_is_null(mir) || al_equal(level, "a")) {
      return std::vector<AlVal>{
        okd,
        lmod,
        mir,
        derr,
        arch,
        okv,
        verr,
        okf,
        fns,
        lnames,
        errf,
        rec_a,
        true,
        nullptr,
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr,
        nullptr,
        AlMap{},
        aidx,
        nullptr,
        n_ln,
        int64_t{0},
      };
    } else {
      const auto [okl, lerr, mlbls] = xcb_admit_mir_labels_opts(mir, arch, rt_mode);
      if (al_is_null(okl)) {
        return std::vector<AlVal>{
          okd,
          lmod,
          mir,
          derr,
          arch,
          okv,
          verr,
          okf,
          fns,
          lnames,
          errf,
          rec_a,
          nullptr,
          lerr,
          mlbls,
          AlMap{},
          AlMap{},
          nullptr,
          nullptr,
          AlMap{},
          aidx,
          nullptr,
          n_ln,
          int64_t{0},
        };
      } else {
        const auto pos_ln = al_if((al_truthy(okf) && xcb_mir_pos_order_ok_p(mir, lnames, fns)), [&]() { return lnames; }, [&]() { return nullptr; });
        const auto exact_ok = ((!al_is_null(pos_ln)) ? xcb_mir_all_untagged_in_fns_p(mir, fns) : (!xcb_mir_has_untagged_gen_p(mir)));
        const auto [mfns, mnames, labels] = xcb_index_mir(
          mir,
          al_if(al_truthy(okf), [&]() { return fns; }, [&]() { return AlMap{}; }),
          pos_ln,
          exact_ok,
          AlMap{},
          AlMap{},
          nullptr
        );
        return std::vector<AlVal>{
          okd,
          lmod,
          mir,
          derr,
          arch,
          okv,
          verr,
          okf,
          fns,
          lnames,
          errf,
          rec_a,
          true,
          nullptr,
          mlbls,
          mfns,
          mnames,
          labels,
          exact_ok,
          xcb_precompute_rec_fns(mfns, al_equal(arch, "a64")),
          aidx,
          xcb_build_mir_idx(mfns, mnames, labels, al_truthy(exact_ok)),
          n_ln,
          xav_list_len(labels),
        };
      }
    }
  }
}

/// Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
[[nodiscard]] AlVal xct_di_inter(auto a, auto b) {
  if (al_is_null(a)) {
    return b;
  } else if (al_is_null(b)) {
    return a;
  } else if (al_eq(a, b)) {
    return a;
  } else if ((al_len(a) == int64_t{0}) || (al_len(b) == int64_t{0})) {
    return AlMap{};
  } else {
    return al_map_fold([=](XctAmap acc, std::string k, [[maybe_unused]] auto _v) -> XctAmap {
      if (al_has(b, k)) {
        return al_put(acc, k, true);
      } else {
        return acc;
      }
    }, AlMap{}, a);
  }
}

/// Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
[[nodiscard]] XctAmap xct_di_union(auto dst, auto src) {
  const auto d = al_if(al_is_map(dst), [&]() { return dst; }, [&]() { return AlMap{}; });
  if (!al_is_map(src)) {
    return d;
  } else {
    return al_map_fold([=](XctAmap acc, std::string k, [[maybe_unused]] auto _v) -> XctAmap {
      return al_put(acc, k, true);
    }, d, src);
  }
}

/// Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
[[nodiscard]] XctAmap xct_di_only(auto fm) {
  if (!al_is_map(fm)) {
    return AlMap{};
  } else {
    return al_map_fold([=](XctAmap acc, std::string k, [[maybe_unused]] auto _v) -> XctAmap {
      if (al_truthy(xav_str_starts_with_p(k, "di:"))) {
        return al_put(acc, k, true);
      } else {
        return acc;
      }
    }, AlMap{}, fm);
  }
}

/// Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening).
[[nodiscard]] AlVal xct_refine_u_facts(XaiStrList ks, std::string n, std::string vn, auto v) {
  if (al_is_null(ks)) {
    return v;
  } else {
    const auto k = al_head(ks);
    if (al_truthy(xav_str_starts_with_p(k, "u:"))) {
      const auto c2 = al_string_find(k, ":", int64_t{2});
      if ((c2 > int64_t{2}) &&
        (al_equal(al_sub(k, al_fx_add(c2, int64_t{1}), al_len(k)), n) ||
          al_equal(al_sub(k, al_fx_add(c2, int64_t{1}), al_len(k)), vn))) {
        const auto u = xcb_digits(al_sub(k, int64_t{2}, c2), int64_t{0}, int64_t{0});
        const auto old = xct_uub(v);
        const auto nv0 = al_if((al_is_int(u) && (u > int64_t{0}) && ((!al_is_int(old)) || (u < old))), [&]() { return al_put(v, int64_t{12}, u); }, [&]() { return v; });
        const auto nu = xct_uub(nv0);
        const auto nv = [&]() -> AlVal {
          if (al_is_int(nu) && (nu <= int64_t{65536})) {
            return al_put(al_put(xct_with_nn(nv0), int64_t{3}, true), int64_t{4}, true);
          } else if (al_is_int(nu) && (nu <= int64_t{2147483649LL})) {
            return al_put(xct_with_nn(nv0), int64_t{4}, true);
          } else {
            return nv0;
          }
        }();
        return xct_refine_u_facts(al_tail(ks), n, vn, nv);
      } else {
        return xct_refine_u_facts(al_tail(ks), n, vn, v);
      }
    } else {
      return xct_refine_u_facts(al_tail(ks), n, vn, v);
    }
  }
}

/// True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable).
// local
[[nodiscard]] bool xct_entry_untargeted_p(auto pf) {
  const auto bs = al_at_c<2>(pf);
  const auto ename = al_at_c<0>(al_head(bs));
  return al_truthy(xav_list_all_p(
    [=](auto b) -> bool {
      const auto tm = al_at_c<3>(b);
      const auto op = al_nth(int64_t{1}, tm);
      const auto args = al_nth(int64_t{2}, tm);
      if (al_equal(op, "jump")) {
        return (!(al_equal(xav_air_id(al_head(args)), ename)));
      } else if (al_equal(op, "br")) {
        const auto [o1, r1, _e1] = xav_air_parse_blk_ref(al_nth(int64_t{1}, args));
        const auto [o2, r2, _e2] = xav_air_parse_blk_ref(al_nth(int64_t{2}, args));
        return (al_truthy(o1) &&
          al_truthy(o2) &&
          (!(al_equal(al_head(r1), ename))) &&
          (!(al_equal(al_head(r2), ename))));
      } else if (al_equal(op, "switch")) {
        const auto [ok, tgts, _vs, _e] = xav_air_term_info(tm);
        return (al_truthy(ok) &&
          al_truthy(xav_list_all_p(
            [=](auto tg) -> bool {
              return (!(al_equal(al_head(tg), ename)));
            },
            tgts
          )));
      } else {
        return true;
      }
    },
    bs
  ));
}

/// Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A.
[[nodiscard]] XctAmap xct_ret_diz_facts(XaiCfgMap c, XctAmap di) {
  const auto pf = al_get(c, "pf");
  const auto fks = al_if(al_is_null(pf), [&]() { return nullptr; }, [&]() { return al_map_keys(al_get(c, "facts")); });
  if (al_is_null(pf) ||
    (!(al_truthy(xav_list_any_p(
      [=](std::string k) -> bool {
        return al_truthy(xav_str_starts_with_p(k, "u:"));
      },
      fks
    )))) ||
    (!xct_entry_untargeted_p(pf))) {
    return di;
  } else {
    return xct_ret_diz_au_loop(c, al_at_c<1>(al_head(al_at_c<2>(pf))), int64_t{0}, fks, di);
  }
}

/// Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`.
// local
[[nodiscard]] XctAmap xct_ret_diz_au_loop(XaiCfgMap c, std::vector<AlVal> ps, int64_t j, XaiStrList fks, XctAmap acc) {
  if (al_list_empty(ps)) {
    return acc;
  } else {
    const auto pn = al_str(al_head(ps));
    const auto pv = xct_tag0_refine(c, pn, al_get(al_get(c, "vals"), pn));
    if ((!al_is_null(pv)) &&
      (!al_truthy(xct_s(pv))) &&
      al_truthy(xct_scalar_p(pv)) &&
      al_truthy(xct_nn(pv))) {
      const auto u = xct_uub_of(pv);
      const auto a1 = al_if((al_is_int(u) && (u > int64_t{0}) && (u <= int64_t{2147483649LL})), [&]() { return al_put(acc, al_cat("au:", al_str(j), ":", al_str(u)), true); }, [&]() { return acc; });
      const auto a2 = xav_list_fold(
        [=](XctAmap m, std::string fk) -> XctAmap {
          if (al_truthy(xav_str_starts_with_p(fk, "u:"))) {
            const auto c2 = al_string_find(fk, ":", int64_t{2});
            if ((c2 > int64_t{2}) && al_equal(al_sub(fk, al_fx_add(c2, int64_t{1}), al_len(fk)), pn)) {
              return al_put(m, al_cat("au:", al_str(j), ":", al_sub(fk, int64_t{2}, c2)), true);
            } else {
              return m;
            }
          } else {
            return m;
          }
        },
        a1,
        fks
      );
      return xct_ret_diz_au_loop(c, al_tail(ps), al_fx_add(j, int64_t{1}), fks, a2);
    } else {
      return xct_ret_diz_au_loop(c, al_tail(ps), al_fx_add(j, int64_t{1}), fks, acc);
    }
  }
}

/// Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts.
[[nodiscard]] XaiCfgMap xct_resolve_diz_au(XaiCfgMap c, std::string dst, std::vector<AlVal> arg_exprs) {
  const auto dk = al_cat("diz:", dst);
  const auto m = al_if((al_len(dst) > int64_t{0}), [&]() { return al_get(al_get(c, "cdefs"), dk); }, [&]() { return nullptr; });
  if (!al_is_map(m)) {
    return c;
  } else {
    const auto m2 = xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        if (!(al_truthy(xav_str_starts_with_p(k, "au:")))) {
          return al_put(acc, k, true);
        } else {
          const auto c2 = al_string_find(k, ":", int64_t{3});
          const auto j = al_if((c2 > int64_t{3}), [&]() { return xcb_digits(al_sub(k, int64_t{3}, c2), int64_t{0}, int64_t{0}); }, [&]() { return nullptr; });
          const auto us = al_if((c2 > int64_t{3}), [&]() { return al_sub(k, al_fx_add(c2, int64_t{1}), al_len(k)); }, [&]() { return ""; });
          const auto u = al_if((al_len(us) > int64_t{0}), [&]() { return xcb_digits(us, int64_t{0}, int64_t{0}); }, [&]() { return nullptr; });
          const auto ae = al_if((al_is_int(j) && (j >= int64_t{0}) && (j < xav_list_len(arg_exprs))), [&]() { return al_nth(j, arg_exprs); }, [&]() { return nullptr; });
          if (al_is_int(u) &&
            (u > int64_t{0}) &&
            (u <= int64_t{2147483649LL}) &&
            al_is_sym(ae) &&
            (!al_is_null(ae)) &&
            (!(al_eq(ae, true)))) {
            const auto nm = al_str(ae);
            const auto vn = xct_vn(c, ae);
            const auto a1 = al_put(al_put(acc, nm, true), al_cat("u:", us, ":", nm), true);
            if ((!al_is_null(vn)) && (!(al_equal(vn, nm)))) {
              return al_put(al_put(a1, vn, true), al_cat("u:", us, ":", vn), true);
            } else {
              return a1;
            }
          } else {
            return acc;
          }
        }
      },
      AlMap{},
      al_map_keys(m)
    );
    return al_put(c, "cdefs", al_put(al_get(c, "cdefs"), dk, m2));
  }
}

/// Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_apply_call_sum(XaiCfgMap c, auto sum, std::string dst) {
  if (al_is_null(sum)) {
    return std::make_tuple(c, nullptr);
  } else {
    const auto r = al_nth(int64_t{0}, sum);
    const auto rdi = al_nth(int64_t{1}, sum);
    const auto rdz = al_nth(int64_t{2}, sum);
    const auto c1 = al_if(al_is_map(rdi), [&]() { return al_put(c, "facts", xct_di_union(al_get(c, "facts"), rdi)); }, [&]() { return c; });
    const auto c2 = al_if(((al_len(dst) > int64_t{0}) && al_is_map(rdz) && (al_len(rdz) > int64_t{0})), [&]() { return al_put(c1, "cdefs", al_put(al_get(c1, "cdefs"), al_cat("diz:", dst), rdz)); }, [&]() { return c1; });
    return std::make_tuple(c2, r);
  }
}

/// Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
/// `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
[[nodiscard]] AlVal xct_fld_load_di(XaiCfgMap c, XaiStrList ids, auto objrel, int64_t w, auto di_m) {
  const auto alsz = al_get(c, "alsz");
  if (al_truthy(xct_fld_word_p(objrel, w)) &&
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return (al_truthy(xct_fld_live_p(c, id)) &&
          al_has(al_get(al_get(c, "fld"), id), objrel) &&
          (al_is_null(alsz) ||
            (!(al_has(alsz, id))) ||
            ((!(xct_alloca_rec_p(c, id))) &&
              al_truthy([&]() -> AlVal {
                if (al_is_map(di_m)) {
                  return al_has(di_m, al_cat(id, ":", al_str(objrel)));
                } else {
                  const auto fs = al_get(c, "facts");
                  return (al_is_map(fs) && al_has(fs, al_cat("di:", id, ":", al_str(objrel))));
                }
              }()))));
      },
      ids
    ))) {
    return xav_list_fold(
      [=](auto acc, std::string id) -> AlVal {
        return xct_join(acc, al_get(al_get(al_get(c, "fld"), id), objrel));
      },
      nullptr,
      ids
    );
  } else {
    return nullptr;
  }
}

/// Largest ladder boundary `<= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}` for non-negative `n`.
// local
[[nodiscard]] int64_t xct_po_floor_lad(int64_t n) {
  if (n >= int64_t{4096}) {
    return int64_t{4096};
  } else if (n >= int64_t{2048}) {
    return int64_t{2048};
  } else if (n >= int64_t{1024}) {
    return int64_t{1024};
  } else if (n >= int64_t{512}) {
    return int64_t{512};
  } else if (n >= int64_t{256}) {
    return int64_t{256};
  } else if (n >= int64_t{128}) {
    return int64_t{128};
  } else if (n >= int64_t{64}) {
    return int64_t{64};
  } else if (n >= int64_t{32}) {
    return int64_t{32};
  } else if (n >= int64_t{16}) {
    return int64_t{16};
  } else if (n >= int64_t{8}) {
    return int64_t{8};
  } else {
    return int64_t{0};
  }
}

/// Smallest ladder boundary `>= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}`, or `-1` when `n > 4096`.
// local
[[nodiscard]] int64_t xct_po_ceil_lad(int64_t n) {
  if (n <= int64_t{0}) {
    return int64_t{0};
  } else if (n <= int64_t{8}) {
    return int64_t{8};
  } else if (n <= int64_t{16}) {
    return int64_t{16};
  } else if (n <= int64_t{32}) {
    return int64_t{32};
  } else if (n <= int64_t{64}) {
    return int64_t{64};
  } else if (n <= int64_t{128}) {
    return int64_t{128};
  } else if (n <= int64_t{256}) {
    return int64_t{256};
  } else if (n <= int64_t{512}) {
    return int64_t{512};
  } else if (n <= int64_t{1024}) {
    return int64_t{1024};
  } else if (n <= int64_t{2048}) {
    return int64_t{2048};
  } else if (n <= int64_t{4096}) {
    return int64_t{4096};
  } else {
    return int64_t{-1};
  }
}

/// Join two object positions as a commutative, associative, idempotent semilattice over intervals `[lo, hi]`
/// (`lo < 0` widens to `nil`, non-negative finite intervals with `hi <= 4096` merge to `(lo . hi)`, else `(list lo)`).
[[nodiscard]] AlVal xct_po_join(auto a, auto b) {
  if (al_is_null(a) || al_is_null(b)) {
    return nullptr;
  } else if (al_equal(a, b)) {
    return a;
  } else {
    const auto lo = al_if((xct_po_lb(a) < xct_po_lb(b)), [&]() { return xct_po_lb(a); }, [&]() { return xct_po_lb(b); });
    const auto ua = xct_po_ub(a);
    const auto ub = xct_po_ub(b);
    if (lo < int64_t{0}) {
      return nullptr;
    } else if (al_is_int(ua) && al_is_int(ub)) {
      const auto hi = al_if((ua > ub), [&]() { return ua; }, [&]() { return ub; });
      if (hi <= int64_t{4096}) {
        return al_cons(lo, hi);
      } else {
        return al_list(lo);
      }
    } else {
      return al_list(lo);
    }
  }
}

/// Cousot-Cousot widening of object position `old` -> `nw` along `{0, 8, 16, ..., 4096}`: untouched when an endpoint
/// did not expand, snapping strictly-shrinking `lo` down and strictly-growing `hi` up so loops converge in `<= 12` steps.
[[nodiscard]] AlVal xct_po_widen(auto old, auto nw) {
  if (al_is_null(old) || al_is_null(nw) || al_equal(old, nw)) {
    return nw;
  } else {
    const auto lo0 = xct_po_lb(old);
    const auto lo1 = xct_po_lb(nw);
    const auto hi0 = xct_po_ub(old);
    const auto hi1 = xct_po_ub(nw);
    if (lo1 < int64_t{0}) {
      return nullptr;
    } else {
      const auto lo = al_if((lo1 < lo0), [&]() { return xct_po_floor_lad(lo1); }, [&]() { return lo1; });
      if (al_is_int(hi0) && al_is_int(hi1)) {
        if (hi1 > hi0) {
          const auto ch = xct_po_ceil_lad(hi1);
          if (ch >= int64_t{0}) {
            return al_cons(lo, ch);
          } else {
            return al_list(lo);
          }
        } else if ((!al_is_pair(nw)) && (lo == lo1)) {
          return nw;
        } else {
          return al_cons(lo, hi1);
        }
      } else {
        return al_list(lo);
      }
    }
  }
}

/// Widen only the object-position slot of joined abstract value `nv` against prior `old` (no-op when `po` is unchanged).
[[nodiscard]] AlVal xct_av_widen_po(auto old, auto nv) {
  if (al_is_null(old) || al_is_null(nv)) {
    return nv;
  } else {
    const auto p0 = xct_po(old);
    const auto p1 = xct_po(nv);
    if (al_equal(p0, p1)) {
      return nv;
    } else {
      return xct_with_po(nv, xct_po_widen(p0, p1));
    }
  }
}

/// Pointwise widen object positions across Level B register/slot map `nm` against prior `om`.
[[nodiscard]] XctAmap xcb_widen_po_map(XctAmap om, XctAmap nm) {
  return al_map_fold([=](XctAmap acc, auto k, auto nv) -> XctAmap {
    if (al_equal(k, "di") || al_equal(k, "diz") || (!(al_has(om, k)))) {
      return acc;
    } else {
      const auto ov = al_get(om, k);
      if (al_is_null(ov) || al_is_null(nv) || al_equal(xct_po(ov), xct_po(nv))) {
        return acc;
      } else {
        return al_put(acc, k, xct_av_widen_po(ov, nv));
      }
    }
  }, nm, nm);
}

/// Pointwise widen object positions on a Level B machine state `nst` against prior `old` on repeated loop-header merges.
[[nodiscard]] AlVal xcb_widen_po_st(auto old, auto nst) {
  if (al_is_null(old) || al_is_null(nst)) {
    return nst;
  } else {
    return std::vector<AlVal>{
      xcb_widen_po_map(al_at_c<0>(old), al_at_c<0>(nst)),
      al_at_c<1>(nst),
      xcb_widen_po_map(al_at_c<2>(old), al_at_c<2>(nst)),
      al_at_c<3>(nst),
    };
  }
}

/// Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63.
[[nodiscard]] AlVal xct_po_sum(int64_t a, int64_t b) {
  const auto lim = int64_t{288230376151711744LL};
  if ((a < al_fx_sub(int64_t{0}, lim)) ||
    (a > lim) ||
    (b < al_fx_sub(int64_t{0}, lim)) ||
    (b > lim)) {
    return nullptr;
  } else {
    const auto s = al_fx_add(a, b);
    if ((s < al_fx_sub(int64_t{0}, lim)) || (s > lim)) {
      return nullptr;
    } else {
      return s;
    }
  }
}

/// Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals).
[[nodiscard]] AlVal xct_po_add(auto p, int64_t k) {
  if (al_is_null(p)) {
    return nullptr;
  } else {
    const auto s = xct_po_sum(xct_po_lb(p), k);
    const auto u = xct_po_ub(p);
    if (al_is_null(s)) {
      return nullptr;
    } else if (!al_is_pair(p)) {
      return s;
    } else if (al_is_int(u)) {
      const auto su = xct_po_sum(u, k);
      if (al_is_null(su)) {
        return al_list(s);
      } else {
        return al_cons(s, su);
      }
    } else {
      return al_list(s);
    }
  }
}

/// Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
/// bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
/// keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
[[nodiscard]] AlVal xct_po_addsub(auto a, auto b, bool sub_p) {
  const auto pa = xct_po(a);
  const auto pb = xct_po(b);
  if ((!al_is_null(pa)) && al_is_null(pb) && al_truthy(xct_known_p(b))) {
    return xct_po_add(
      pa,
      al_if(sub_p, [&]() { return al_fx_sub(int64_t{0}, xct_ko(b)); }, [&]() { return xct_ko(b); })
    );
  } else if ((!al_is_null(pa)) &&
    al_is_null(pb) &&
    (!sub_p) &&
    al_truthy(xct_nn(b)) &&
    al_is_null(xct_rs(b))) {
    const auto ua = xct_po_ub(pa);
    const auto mb = xct_max_of(b);
    const auto lbb = xct_lb_of(b);
    if (al_is_int(ua) && al_is_int(mb) && (mb <= int64_t{67108864})) {
      const auto lo0 = al_if((al_is_int(lbb) && (lbb >= int64_t{0})), [&]() { return xct_po_sum(xct_po_lb(pa), lbb); }, [&]() { return xct_po_lb(pa); });
      const auto lo = al_if(al_is_null(lo0), [&]() { return xct_po_lb(pa); }, [&]() { return lo0; });
      const auto hi = xct_po_sum(ua, mb);
      if (al_is_null(hi)) {
        return al_list(lo);
      } else {
        return al_cons(lo, hi);
      }
    } else if (al_is_int(pa)) {
      return al_list(pa);
    } else {
      return nullptr;
    }
  } else if ((!sub_p) && (!al_is_null(pb)) && al_is_null(pa) && al_truthy(xct_known_p(a))) {
    return xct_po_add(pb, xct_ko(a));
  } else if ((!sub_p) &&
    (!al_is_null(pb)) &&
    al_is_null(pa) &&
    al_truthy(xct_nn(a)) &&
    al_is_null(xct_rs(a))) {
    const auto ub = xct_po_ub(pb);
    const auto ma = xct_max_of(a);
    const auto lba = xct_lb_of(a);
    if (al_is_int(ub) && al_is_int(ma) && (ma <= int64_t{67108864})) {
      const auto lo0 = al_if((al_is_int(lba) && (lba >= int64_t{0})), [&]() { return xct_po_sum(xct_po_lb(pb), lba); }, [&]() { return xct_po_lb(pb); });
      const auto lo = al_if(al_is_null(lo0), [&]() { return xct_po_lb(pb); }, [&]() { return lo0; });
      const auto hi = xct_po_sum(ub, ma);
      if (al_is_null(hi)) {
        return al_list(lo);
      } else {
        return al_cons(lo, hi);
      }
    } else if (al_is_int(pb)) {
      return al_list(pb);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Push `;k` for each sorted key `k` of `ks` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xct_di_ser_push(std::vector<AlVal> ks, Strbuf sb) {
  if (al_list_empty(ks)) {
    return strbuf_to_str(sb);
  } else {
    return xct_di_ser_push(
      al_tail(ks),
      strbuf_push_str_bang(strbuf_push_byte_bang(sb, int64_t{59}), al_head(ks))
    );
  }
}

/// Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
[[nodiscard]] std::string xct_di_ser(auto m) {
  if (al_is_null(m)) {
    return "_";
  } else if (al_eq(m, al_sym("bot"))) {
    return "!";
  } else if (al_len(m) == int64_t{0}) {
    return "";
  } else {
    return xct_di_ser_push(al_map_keys(m), strbuf_new(al_fx_mul(int64_t{16}, al_len(m))));
  }
}

/// Level B helper: read the definite-init map stored under `"di"` in `st`'s register map.
[[nodiscard]] XctAmap xcb_di(auto st) {
  const auto m = al_get(al_at_c<0>(st), "di");
  if (al_is_map(m)) {
    return m;
  } else {
    return AlMap{};
  }
}

/// Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`).
[[nodiscard]] AlVal xcb_diz(auto st) {
  const auto m = al_get(al_at_c<0>(st), "diz");
  if (al_eq(m, al_sym("bot"))) {
    return nullptr;
  } else if (al_is_map(m)) {
    return m;
  } else {
    return xcb_di(st);
  }
}

/// Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`).
[[nodiscard]] AlVal xcb_set_di(auto st, XctAmap dm) {
  const auto rm = al_put(al_at_c<0>(st), "di", dm);
  const auto oz = al_get(rm, "diz");
  const auto rm2 = [&]() -> AlVal {
    if (al_eq(oz, al_sym("bot"))) {
      return rm;
    } else if (al_is_map(oz)) {
      return al_put(rm, "diz", xct_di_union(oz, dm));
    } else {
      return rm;
    }
  }();
  return std::vector<AlVal>{rm2, al_at_c<1>(st), al_at_c<2>(st), al_at_c<3>(st)};
}

/// Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`).
[[nodiscard]] AlVal xcb_join_diz(auto a, auto b) {
  const auto xa = [&]() -> AlVal {
    if (al_has(a, "diz")) {
      return al_get(a, "diz");
    } else {
      const auto d = al_get(a, "di");
      if (al_is_map(d)) {
        return d;
      } else {
        return AlMap{};
      }
    }
  }();
  const auto xb = [&]() -> AlVal {
    if (al_has(b, "diz")) {
      return al_get(b, "diz");
    } else {
      const auto d = al_get(b, "di");
      if (al_is_map(d)) {
        return d;
      } else {
        return AlMap{};
      }
    }
  }();
  if (al_eq(xa, al_sym("bot")) && al_eq(xb, al_sym("bot"))) {
    return al_sym("bot");
  } else if (al_eq(xa, al_sym("bot"))) {
    return xb;
  } else if (al_eq(xb, al_sym("bot"))) {
    return xa;
  } else if (al_is_map(xa) && al_is_map(xb)) {
    return xct_di_inter(xa, xb);
  } else {
    return AlMap{};
  }
}

/// Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region.
[[nodiscard]] AlVal xcb_mark_di(XaiCfgMap c, auto st, XaiStrList ids, auto objrel, int64_t w) {
  const auto alsz = al_get(c, "alsz");
  if ((!al_is_null(alsz)) &&
    (xav_list_len(ids) == int64_t{1}) &&
    al_truthy(xct_fld_word_p(objrel, w)) &&
    al_has(alsz, al_head(ids)) &&
    (!(xct_alloca_rec_p(c, al_head(ids))))) {
    return xcb_set_di(st, al_put(xcb_di(st), al_cat(al_head(ids), ":", al_str(objrel)), true));
  } else {
    return st;
  }
}

/// Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps).
[[nodiscard]] AlVal xcb_di_drop_pfx(auto m, std::string pfx) {
  if (!al_is_map(m)) {
    return m;
  } else {
    return xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        if (al_truthy(xav_str_starts_with_p(k, pfx))) {
          return al_del(acc, k);
        } else {
          return acc;
        }
      },
      m,
      al_map_keys(m)
    );
  }
}

/// Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`.
[[nodiscard]] XctAmap xcb_regs_drop_di_pfx(XctAmap regs, std::string pfx) {
  const auto r1 = al_if(al_has(regs, "di"), [&]() { return al_put(regs, "di", xcb_di_drop_pfx(xcb_di_drop_pfx(al_get(regs, "di"), pfx), "au:")); }, [&]() { return regs; });
  const auto r2 = al_if(al_has(r1, "diz"), [&]() { return al_put(r1, "diz", xcb_di_drop_pfx(xcb_di_drop_pfx(al_get(r1, "diz"), pfx), "au:")); }, [&]() { return r1; });
  return r2;
}

/// True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`.
// local
[[nodiscard]] bool xcb_vn_refinable_p(auto st, std::string vn, bool need_nn) {
  return al_truthy(xav_list_any_p(
    [=](auto k) -> bool {
      return (al_is_int(k) &&
        al_equal(al_get(al_at_c<3>(st), k), vn) &&
        al_truthy([&]() -> AlVal {
          const auto v = xcb_reg(st, k);
          return al_and(
            (!al_truthy(xct_s(v))),
            [&]() -> AlVal {
              return al_and(
                xct_scalar_p(v),
                [&]() -> AlVal {
                  return al_or((!need_nn), [&]() -> AlVal { return xct_nn(v); });
                }
              );
            }
          );
        }()));
    },
    al_map_keys(al_at_c<3>(st))
  ));
}

/// Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`.
[[nodiscard]] AlVal xcb_record_au_di(auto st, auto st1, auto vn, int64_t u, bool need_nn) {
  if (al_is_str(vn) &&
    al_truthy(xav_str_starts_with_p(vn, "e0r")) &&
    (u > int64_t{0}) &&
    (u <= int64_t{2147483649LL}) &&
    xcb_vn_refinable_p(st, al_narrow<std::string>(vn), need_nn)) {
    const auto r = xcb_digits(al_sub(vn, int64_t{3}, al_len(vn)), int64_t{0}, int64_t{0});
    if (al_is_int(r) && (r >= int64_t{0}) && (r <= int64_t{30})) {
      return xcb_set_di(st1, al_put(xcb_di(st1), al_cat("au:", al_str(r), ":", al_str(u)), true));
    } else {
      return st1;
    }
  } else {
    return st1;
  }
}

/// Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
/// Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
// local
[[nodiscard]] AlVal xcb_leaf_written_gprs(auto insts, bool a64_p, XctAmap w) {
  if (!al_is_pair(insts)) {
    return al_cons(true, w);
  } else {
    const auto ins = al_head(insts);
    const auto op = al_if(al_is_pair(ins), [&]() { return al_head(ins); }, [&]() { return nullptr; });
    if (!al_is_pair(ins)) {
      return al_cons(nullptr, nullptr);
    } else if (a64_p) {
      if (al_truthy([&]() -> AlVal {
        const auto xar_case_k = op;
        if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmp-r")) || al_equal(xar_case_k, al_sym("ccmp-i")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("tst-r")) || al_equal(xar_case_k, al_sym("ret"))) {
          return true;
        } else {
          return nullptr;
        }
      }())) {
        return xcb_leaf_written_gprs(al_tail(insts), true, w);
      } else if (al_truthy([&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("cbz")) || al_equal(xar_case_k, al_sym("cbnz")) || al_equal(xar_case_k, al_sym("b"))) {
            return true;
          } else {
            return nullptr;
          }
        }()) &&
        al_is_int(al_nth((al_eq(op, al_sym("b")) ? int64_t{1} : int64_t{2}), ins))) {
        return xcb_leaf_written_gprs(al_tail(insts), true, w);
      } else if ((al_eq(op, al_sym("tbz")) || al_eq(op, al_sym("tbnz"))) &&
        al_is_int(al_nth(int64_t{3}, ins))) {
        return xcb_leaf_written_gprs(al_tail(insts), true, w);
      } else if (al_truthy([&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("add-r")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("sub-r")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("and-r")) || al_equal(xar_case_k, al_sym("orr-r")) || al_equal(xar_case_k, al_sym("eor-r")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("csel"))) {
            return true;
          } else {
            return nullptr;
          }
        }()) &&
        al_is_int(al_nth(int64_t{1}, ins))) {
        return xcb_leaf_written_gprs(al_tail(insts), true, al_put(w, al_nth(int64_t{1}, ins), true));
      } else {
        return al_cons(nullptr, nullptr);
      }
    } else if (!al_is_int(op)) {
      return al_cons(nullptr, nullptr);
    } else if ((op == int64_t{0}) ||
      (op == int64_t{10}) ||
      (op == int64_t{13}) ||
      (op == int64_t{21}) ||
      (op == int64_t{22}) ||
      (op == int64_t{28})) {
      return xcb_leaf_written_gprs(al_tail(insts), false, w);
    } else if (((op == int64_t{5}) || (op == int64_t{7})) &&
      al_is_int(al_nth(((op == int64_t{7}) ? int64_t{1} : int64_t{2}), ins))) {
      return xcb_leaf_written_gprs(al_tail(insts), false, w);
    } else if ((op == int64_t{76}) && al_is_int(al_nth(int64_t{2}, ins))) {
      return xcb_leaf_written_gprs(al_tail(insts), false, al_put(w, al_nth(int64_t{2}, ins), true));
    } else if (((op == int64_t{1}) ||
        (op == int64_t{4}) ||
        (op == int64_t{11}) ||
        (op == int64_t{12}) ||
        (op == int64_t{14}) ||
        (op == int64_t{23}) ||
        (op == int64_t{24}) ||
        (op == int64_t{25}) ||
        (op == int64_t{26}) ||
        (op == int64_t{27}) ||
        (op == int64_t{31}) ||
        (op == int64_t{32}) ||
        (op == int64_t{33}) ||
        (op == int64_t{34}) ||
        (op == int64_t{35}) ||
        (op == int64_t{36}) ||
        (op == int64_t{148}) ||
        (op == int64_t{163})) &&
      al_is_int(al_nth(int64_t{1}, ins))) {
      return xcb_leaf_written_gprs(al_tail(insts), false, al_put(w, al_nth(int64_t{1}, ins), true));
    } else {
      return al_cons(nullptr, nullptr);
    }
  }
}

/// True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
/// linker-veneer scratch `x16`/`x17`, and any register written by the callee).
// local
[[nodiscard]] bool xcb_auz_gpr_ok_p(int64_t r, int64_t spk, int64_t gmax, bool a64_p, XctAmap wr) {
  return ((r > int64_t{0}) &&
    (r < gmax) &&
    (!(r == spk)) &&
    (!(a64_p && ((r == int64_t{16}) || (r == int64_t{17})))) &&
    (!(al_has(wr, r))));
}

/// Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
/// pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_call_auz_locs(std::vector<AlVal> lks, auto st, XctAmap wr, XctAmap loc, int64_t spk, auto sp, int64_t gmax, bool a64_p, std::string avn, std::string cvn, bool any_p, XctAmap ladd) {
  if (al_list_empty(lks)) {
    return std::make_tuple(any_p, ladd);
  } else {
    const auto lk = al_head(lks);
    if (al_is_int(lk) &&
      xcb_auz_gpr_ok_p(lk, spk, gmax, a64_p, wr) &&
      al_equal(al_get(loc, lk), avn)) {
      const auto v = xcb_reg(st, lk);
      if ((!al_truthy(xct_s(v))) && al_truthy(xct_scalar_p(v))) {
        return xcb_call_auz_locs(
          al_tail(lks),
          st,
          wr,
          loc,
          spk,
          sp,
          gmax,
          a64_p,
          avn,
          cvn,
          true,
          al_put(ladd, lk, cvn)
        );
      } else {
        return xcb_call_auz_locs(
          al_tail(lks),
          st,
          wr,
          loc,
          spk,
          sp,
          gmax,
          a64_p,
          avn,
          cvn,
          any_p,
          ladd
        );
      }
    } else if (al_is_str(lk) && al_truthy(xav_str_starts_with_p(lk, "sv"))) {
      const auto e = al_get(loc, lk);
      if (al_is_pair(e) &&
        al_equal(al_tail(e), avn) &&
        al_is_int(al_head(e)) &&
        al_truthy(xcb_active_slot_p(sp, al_head(e)))) {
        const auto v = xcb_slot(st, sp, al_head(e));
        if ((!al_truthy(xct_s(v))) && al_truthy(xct_scalar_p(v))) {
          return xcb_call_auz_locs(
            al_tail(lks),
            st,
            wr,
            loc,
            spk,
            sp,
            gmax,
            a64_p,
            avn,
            cvn,
            true,
            al_put(ladd, lk, al_cons(al_head(e), cvn))
          );
        } else {
          return xcb_call_auz_locs(
            al_tail(lks),
            st,
            wr,
            loc,
            spk,
            sp,
            gmax,
            a64_p,
            avn,
            cvn,
            any_p,
            ladd
          );
        }
      } else {
        return xcb_call_auz_locs(
          al_tail(lks),
          st,
          wr,
          loc,
          spk,
          sp,
          gmax,
          a64_p,
          avn,
          cvn,
          any_p,
          ladd
        );
      }
    } else {
      return xcb_call_auz_locs(
        al_tail(lks),
        st,
        wr,
        loc,
        spk,
        sp,
        gmax,
        a64_p,
        avn,
        cvn,
        any_p,
        ladd
      );
    }
  }
}

/// Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_call_auz_loop(std::vector<AlVal> dks, auto st, XctAmap wr, XctAmap loc, int64_t spk, auto sp, int64_t gmax, bool a64_p, std::vector<AlVal> lks, int64_t idx, int64_t seq, XctAmap vmap, std::vector<AlVal> auz, XctAmap ladd) {
  if (al_list_empty(dks)) {
    return std::make_tuple(auz, ladd);
  } else {
    const auto k = al_head(dks);
    if (!(al_truthy(xav_str_starts_with_p(k, "au:")))) {
      return xcb_call_auz_loop(
        al_tail(dks),
        st,
        wr,
        loc,
        spk,
        sp,
        gmax,
        a64_p,
        lks,
        idx,
        seq,
        vmap,
        auz,
        ladd
      );
    } else {
      const auto c2 = al_string_find(k, ":", int64_t{3});
      const auto rj = al_if((c2 > int64_t{3}), [&]() { return xcb_digits(al_sub(k, int64_t{3}, c2), int64_t{0}, int64_t{0}); }, [&]() { return nullptr; });
      const auto u = al_if((c2 > int64_t{3}), [&]() { return xcb_digits(al_sub(k, al_fx_add(c2, int64_t{1}), al_len(k)), int64_t{0}, int64_t{0}); }, [&]() { return nullptr; });
      const auto avn = al_if(al_is_int(rj), [&]() { return xcb_vn(st, rj); }, [&]() { return nullptr; });
      if ((!al_is_int(rj)) ||
        (a64_p && ((rj == int64_t{16}) || (rj == int64_t{17}))) ||
        al_is_null(u) ||
        (u <= int64_t{0}) ||
        (u > int64_t{2147483649LL})) {
        return xcb_call_auz_loop(
          al_tail(dks),
          st,
          wr,
          loc,
          spk,
          sp,
          gmax,
          a64_p,
          lks,
          idx,
          seq,
          vmap,
          auz,
          ladd
        );
      } else if (al_is_str(avn)) {
        const auto ex = al_get(vmap, avn);
        if (al_is_str(ex)) {
          return xcb_call_auz_loop(
            al_tail(dks),
            st,
            wr,
            loc,
            spk,
            sp,
            gmax,
            a64_p,
            lks,
            idx,
            seq,
            vmap,
            al_if((al_len(ex) > int64_t{0}), [&]() { return al_cons(al_cons(ex, u), auz); }, [&]() { return auz; }),
            ladd
          );
        } else {
          const auto cvn = al_cat("auv:", al_str(idx), ":", al_str(seq));
          const auto [any_p, ladd2] = xcb_call_auz_locs(lks, st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, false, ladd);
          return xcb_call_auz_loop(
            al_tail(dks),
            st,
            wr,
            loc,
            spk,
            sp,
            gmax,
            a64_p,
            lks,
            idx,
            al_fx_add(seq, int64_t{1}),
            al_put(vmap, avn, al_if(al_truthy(any_p), [&]() { return cvn; }, [&]() { return ""; })),
            al_if(al_truthy(any_p), [&]() { return al_cons(al_cons(cvn, u), auz); }, [&]() { return auz; }),
            ladd2
          );
        }
      } else {
        const auto rv = xcb_reg(st, rj);
        if (xcb_auz_gpr_ok_p(rj, spk, gmax, a64_p, wr) &&
          (!al_truthy(xct_s(rv))) &&
          al_truthy(xct_scalar_p(rv))) {
          const auto ex = al_get(vmap, rj);
          if (al_is_str(ex)) {
            return xcb_call_auz_loop(
              al_tail(dks),
              st,
              wr,
              loc,
              spk,
              sp,
              gmax,
              a64_p,
              lks,
              idx,
              seq,
              vmap,
              al_cons(al_cons(ex, u), auz),
              ladd
            );
          } else {
            const auto cvn = al_cat("auv:", al_str(idx), ":", al_str(seq));
            return xcb_call_auz_loop(
              al_tail(dks),
              st,
              wr,
              loc,
              spk,
              sp,
              gmax,
              a64_p,
              lks,
              idx,
              al_fx_add(seq, int64_t{1}),
              al_put(vmap, rj, cvn),
              al_cons(al_cons(cvn, u), auz),
              al_put(ladd, rj, cvn)
            );
          }
        } else {
          return xcb_call_auz_loop(
            al_tail(dks),
            st,
            wr,
            loc,
            spk,
            sp,
            gmax,
            a64_p,
            lks,
            idx,
            seq,
            vmap,
            auz,
            ladd
          );
        }
      }
    }
  }
}

/// Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_call_auz_bind(XaiCfgMap c, auto st, std::string lbl, int64_t idx, XctAmap ex_diz) {
  const auto dks = al_map_keys(ex_diz);
  const auto has_au = xav_list_any_p(
    [=](std::string k) -> bool {
      return al_truthy(xav_str_starts_with_p(k, "au:"));
    },
    dks
  );
  const auto a64_p = al_equal(al_get(c, "arch"), "a64");
  const auto fe = al_if(al_truthy(has_au), [&]() { return al_get(al_get(c, "mfns"), lbl); }, [&]() { return nullptr; });
  const auto insts = al_if((al_is_pair(fe) && (xav_list_len(fe) >= int64_t{5})), [&]() { return al_nth(int64_t{4}, fe); }, [&]() { return nullptr; });
  const auto lw = [&]() -> AlVal {
    if (al_truthy(has_au) &&
      (!al_is_null(insts)) &&
      (!(al_truthy(al_get(c, "unkwr")))) &&
      (!(al_truthy(al_get(c, "unkst")))) &&
      (!(al_truthy(al_get(c, "unkstk"))))) {
      return xcb_leaf_written_gprs(insts, al_truthy(a64_p), AlMap{});
    } else {
      return al_cons(nullptr, nullptr);
    }
  }();
  if (!al_truthy(al_head(lw))) {
    return std::make_tuple(nullptr, AlMap{});
  } else {
    const auto wr = al_if(al_truthy(a64_p), [&]() { return al_put(al_put(al_tail(lw), int64_t{16}, true), int64_t{17}, true); }, [&]() { return al_tail(lw); });
    const auto loc = al_at_c<3>(st);
    const auto spk = al_map_get_or(c, "spreg", int64_t{4});
    const auto sp = xct_so(xcb_reg(st, spk));
    const auto gmax = (al_truthy(a64_p) ? int64_t{30} : int64_t{16});
    const auto lks = al_map_keys(loc);
    return xcb_call_auz_loop(
      dks,
      st,
      wr,
      loc,
      spk,
      sp,
      gmax,
      al_truthy(a64_p),
      lks,
      idx,
      int64_t{0},
      AlMap{},
      {},
      AlMap{}
    );
  }
}

/// Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs.
[[nodiscard]] XctAmap xcb_call_loc0(XaiCfgMap c, auto st, std::string lbl, bool tail_p, int64_t idx, auto ex_diz, std::string cpfx) {
  if (tail_p || (!al_is_map(ex_diz)) || (al_len(ex_diz) == int64_t{0})) {
    return AlMap{};
  } else {
    const auto rvn = xcb_fresh(idx);
    const auto edz0 = xcb_di_drop_pfx(ex_diz, cpfx);
    const auto edz = xcb_di_drop_pfx(edz0, "au:");
    const auto [auz, ladd] = xcb_call_auz_bind(c, st, lbl, idx, edz0);
    const auto m0 = al_if(((al_len(edz) > int64_t{0}) || al_is_pair(auz)), [&]() { return al_put(ladd, int64_t{0}, rvn); }, [&]() { return AlMap{}; });
    const auto m1 = al_if((al_len(edz) > int64_t{0}), [&]() { return al_put(m0, al_cat("diz:", rvn), edz); }, [&]() { return m0; });
    if (al_is_pair(auz)) {
      return al_put(m1, al_cat("auz:", rvn), auz);
    } else {
      return m1;
    }
  }
}

/// True when register `x30` currently holds the uncorrupted incoming return address on AArch64.
[[nodiscard]] bool xcb_a64_lr_reg_p(auto st) {
  const auto v = al_get(al_at_c<0>(st), "lr-reg");
  return ((!al_is_null(v)) && al_truthy(xct_known_p(v)) && (xct_ko(v) == int64_t{1}));
}

/// Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`.
[[nodiscard]] AlVal xcb_a64_mark_lr_slot(auto st) {
  return std::vector<AlVal>{
    al_put(al_at_c<0>(st), "lr-slot", xct_const(int64_t{1})),
    al_at_c<1>(st),
    al_at_c<2>(st),
    al_at_c<3>(st),
  };
}

/// True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance.
[[nodiscard]] bool xcb_a64_lr_saved_p(XaiCfgMap c, auto st, auto sp) {
  const auto lv = al_get(al_at_c<0>(st), "lr-slot");
  return (al_equal(al_get(c, "arch"), "a64") &&
    al_is_int(sp) &&
    (sp <= int64_t{-16}) &&
    al_has(al_at_c<2>(st), int64_t{-8}) &&
    (!(al_truthy(xct_s(al_get(al_at_c<2>(st), int64_t{-8}))))) &&
    (!al_is_null(lv)) &&
    al_truthy(xct_known_p(lv)) &&
    (xct_ko(lv) == int64_t{1}));
}

/// Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
/// cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
[[nodiscard]] AlVal xcb_restore_a64_lr(XaiCfgMap c, auto st, auto st2, auto sp, bool disjoint_p) {
  if (disjoint_p && xcb_a64_lr_saved_p(c, st, sp)) {
    return xcb_a64_mark_lr_slot(xcb_set_slot(st2, sp, int64_t{-8}, xct_pub()));
  } else {
    return st2;
  }
}

/// True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
/// at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
[[nodiscard]] bool xct_zc_rawbuf_ptr_p(XaiCfgMap c, auto v) {
  const auto rs = xct_rs(v);
  const auto alsz = al_get(c, "alsz");
  return ((!al_is_null(v)) &&
    (!al_truthy(xct_s(v))) &&
    al_is_null(xct_so(v)) &&
    (!al_is_null(rs)) &&
    al_equal(xct_po(v), int64_t{0}) &&
    al_truthy(al_map_fold([=](bool ok, std::string id, [[maybe_unused]] auto _v) -> bool {
      return (ok &&
        (!(al_equal(id, "unk"))) &&
        (!(al_equal(id, "tcb"))) &&
        (al_is_null(alsz) || (!(al_has(alsz, id)))) &&
        al_equal(al_at_c<3>(xct_rg_get(c, id)), "rawbuf"));
    }, true, rs)));
}

/// True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
/// `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
// local
[[nodiscard]] bool xcb_zc_ffi_span_ok_p(XaiCfgMap c, auto pv, auto cv) {
  const auto pz = al_if(al_is_null(pv), [&]() { return nullptr; }, [&]() { return xct_zct(pv); });
  const auto cz = al_if(al_is_null(cv), [&]() { return nullptr; }, [&]() { return xct_zct(cv); });
  const auto rs = al_if(al_is_null(pv), [&]() { return nullptr; }, [&]() { return xct_rs(pv); });
  return (xct_zc_rawbuf_ptr_p(c, pv) &&
    (!al_is_null(cv)) &&
    (!al_truthy(xct_s(cv))) &&
    al_is_null(xct_so(cv)) &&
    al_is_null(xct_rs(cv)) &&
    al_truthy(xct_fixnum_p(cv)) &&
    al_is_str(pz) &&
    al_is_str(cz) &&
    al_truthy(xav_str_starts_with_p(pz, "p:")) &&
    al_truthy(xav_str_starts_with_p(cz, "c:")) &&
    al_truthy([&]() -> AlVal {
      const auto id = al_sub(pz, int64_t{2}, al_len(pz));
      return (al_equal(al_sub(cz, int64_t{2}, al_len(cz)), id) &&
        (al_len(rs) == int64_t{1}) &&
        al_has(rs, id));
    }()));
}

/// Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed).
// local
[[nodiscard]] int64_t xcb_zc_ffi_ctx_need(std::string name) {
  if (al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_wipe")) {
    return int64_t{256};
  } else if (al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_wipe")) {
    return int64_t{320};
  } else if (al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_wipe") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_wipe")) {
    return int64_t{2048};
  } else {
    return int64_t{0};
  }
}

/// True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
/// `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
// local
[[nodiscard]] bool xcb_zc_ffi_ctx_ok_p(XaiCfgMap c, auto pv, int64_t need) {
  const auto pz = al_if(al_is_null(pv), [&]() { return nullptr; }, [&]() { return xct_zct(pv); });
  const auto rs = al_if(al_is_null(pv), [&]() { return nullptr; }, [&]() { return xct_rs(pv); });
  return ((need > int64_t{0}) &&
    xct_zc_rawbuf_ptr_p(c, pv) &&
    al_is_str(pz) &&
    al_truthy(xav_str_starts_with_p(pz, "ctx:arg")) &&
    al_truthy([&]() -> AlVal {
      const auto k = al_string_find(pz, ":", int64_t{4});
      return al_and(
        (k > int64_t{7}),
        [&]() -> AlVal {
          return al_and(
            (al_fx_add(k, int64_t{1}) < al_len(pz)),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto id = al_sub(pz, int64_t{4}, k);
                const auto e = xct_digits_end(pz, al_fx_add(k, int64_t{1}));
                const auto nd = al_fx_sub(e, al_fx_add(k, int64_t{1}));
                return ((e == al_len(pz)) &&
                  (nd > int64_t{0}) &&
                  (nd <= int64_t{10}) &&
                  (xct_digits_val(pz, al_fx_add(k, int64_t{1}), e, int64_t{0}) >= need) &&
                  (al_len(rs) == int64_t{1}) &&
                  al_has(rs, id));
              }();
            }
          );
        }
      );
    }()));
}

/// Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`).
// local
[[nodiscard]] std::vector<int64_t> xcb_zc_ffi_out_idxs(std::string name) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return std::vector<int64_t>{int64_t{2}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_init")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_wipe"))) {
    return std::vector<int64_t>{int64_t{0}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))) {
    return std::vector<int64_t>{int64_t{3}};
  } else if (al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_chacha20_hp_mask") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")) {
    return std::vector<int64_t>{int64_t{4}};
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return std::vector<int64_t>{int64_t{5}};
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return std::vector<int64_t>{int64_t{6}};
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return std::vector<int64_t>{int64_t{7}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_seal"))) {
    return std::vector<int64_t>{int64_t{7}, int64_t{9}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_open")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_open_noclobb"))) {
    return std::vector<int64_t>{int64_t{9}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_seal"))) {
    return std::vector<int64_t>{int64_t{8}, int64_t{10}};
  } else if (al_truthy(xav_str_ends_with_p(name, "_open")) ||
    al_truthy(xav_str_ends_with_p(name, "_open_noclobb"))) {
    return std::vector<int64_t>{int64_t{10}};
  } else {
    return {};
  }
}

/// True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
/// (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
[[nodiscard]] bool xcb_zc_ffi_out_has_tc_p(std::string name, std::vector<AlVal> args) {
  const auto n = xav_list_len(args);
  return al_truthy(xav_list_any_p(
    [=](int64_t idx) -> bool {
      return ((idx < n) && al_truthy(xca_tc_p(xct_arg(args, idx))));
    },
    xcb_zc_ffi_out_idxs(name)
  ));
}

/// Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
/// transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
[[nodiscard]] AlVal xcb_rt_write_av(std::string name, std::vector<AlVal> args) {
  const auto kind = xct_rt_kind(name);
  if (al_equal(kind, "vset")) {
    return xct_arg(args, int64_t{2});
  } else if (al_equal(kind, "sbpush")) {
    return xct_arg(args, int64_t{1});
  } else if (al_truthy(xav_str_starts_with_p(name, "rt_fbip_")) &&
    (al_equal(kind, "vntt") ||
      al_equal(kind, "vpqmul") ||
      al_equal(kind, "vecc") ||
      al_equal(kind, "sbstr") ||
      al_equal(kind, "sbpush-str") ||
      al_equal(kind, "sbpush-slice") ||
      al_equal(kind, "argon2-fill") ||
      al_equal(kind, "sslot-seal-into") ||
      al_equal(kind, "sslot-open-into") ||
      al_equal(kind, "sslot-ecb-into") ||
      al_equal(kind, "sslot-quic-seal") ||
      al_equal(kind, "sslot-quic-open"))) {
    return xct_sec();
  } else {
    return nullptr;
  }
}

/// Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
/// span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_rt_zc_ffi_unk_write(XaiCfgMap c, auto st, std::string name, std::vector<AlVal> args, std::string where) {
  const auto d = xct_mk(true, int64_t{0}, int64_t{0}, nullptr, nullptr, xct_unk_rs(), nullptr);
  const auto has_tc = xcb_zc_ffi_out_has_tc_p(name, args);
  const auto disj = ((!al_truthy(has_tc)) && xcb_zc_ffi_disjoint_p(c, name, args));
  if (al_truthy(disj)) {
    return std::make_tuple(xcb_sticky(c, "unkptr", true), xcb_drop_sv(st));
  } else if (al_truthy(has_tc)) {
    return xcb_unk_store(xcb_tc_store_check(c, nullptr, int64_t{8}, d, where), st, d);
  } else {
    return xcb_unk_store(c, st, d);
  }
}

/// True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
/// entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
[[nodiscard]] bool xcb_zc_ffi_disjoint_p(XaiCfgMap c, std::string name, std::vector<AlVal> args) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{2}), xct_arg(args, int64_t{3}));
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_init")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_wipe"))) {
    return xcb_zc_ffi_ctx_ok_p(c, xct_arg(args, int64_t{0}), xcb_zc_ffi_ctx_need(name));
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{3}), xct_arg(args, int64_t{4}));
  } else if (al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_chacha20_hp_mask") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{4}), xct_arg(args, int64_t{5}));
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{5}), xct_arg(args, int64_t{6}));
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{6}), xct_arg(args, int64_t{7}));
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{7}), xct_arg(args, int64_t{8}));
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_seal"))) {
    return (xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{7}), xct_arg(args, int64_t{8})) &&
      xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{9}), xct_arg(args, int64_t{10})));
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_open")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_open_noclobb"))) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{9}), xct_arg(args, int64_t{10}));
  } else if (al_truthy(xav_str_ends_with_p(name, "_seal"))) {
    return (xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{8}), xct_arg(args, int64_t{9})) &&
      xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{10}), xct_arg(args, int64_t{11})));
  } else if (al_truthy(xav_str_ends_with_p(name, "_open")) ||
    al_truthy(xav_str_ends_with_p(name, "_open_noclobb"))) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{10}), xct_arg(args, int64_t{11}));
  } else {
    return false;
  }
}

/// True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
[[nodiscard]] bool xcb_mnames_has_val_p(XctAmap m, std::string want) {
  return (al_is_map(m) &&
    al_truthy(xav_list_any_p(
      [=](std::string k) -> bool {
        return al_equal(al_get(m, k), want);
      },
      al_map_keys(m)
    )));
}

/// Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`).
// local
[[nodiscard]] AlVal xcb_tighten_uub(auto v, int64_t u) {
  if ((!al_is_null(v)) && (!al_truthy(xct_s(v))) && al_truthy(xct_scalar_p(v))) {
    const auto old = xct_uub(v);
    const auto nu = al_if((al_is_int(old) && (old < u)), [&]() { return old; }, [&]() { return u; });
    const auto v1 = al_put(xct_with_nn(v), int64_t{12}, nu);
    if (nu <= int64_t{2147483649LL}) {
      return al_put(v1, int64_t{4}, true);
    } else {
      return v1;
    }
  } else {
    return v;
  }
}

/// Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`.
[[nodiscard]] AlVal xcb_apply_diz(auto st, auto sp, auto vn) {
  if (al_is_null(vn)) {
    return st;
  } else {
    const auto diz = al_get(al_at_c<3>(st), al_cat("diz:", al_str(vn)));
    const auto st1 = al_if((al_is_map(diz) && (al_len(diz) > int64_t{0})), [&]() { return xcb_set_di(st, xct_di_union(xcb_di(st), diz)); }, [&]() { return st; });
    const auto auz = al_get(al_at_c<3>(st1), al_cat("auz:", al_str(vn)));
    if (!al_is_pair(auz)) {
      return st1;
    } else {
      return xav_list_fold(
        [=](auto acc, auto e) -> AlVal {
          const auto cvn = al_head(e);
          const auto u = al_tail(e);
          if (al_is_str(cvn) && al_is_int(u)) {
            return xcb_vn_map(
              acc,
              sp,
              cvn,
              [=](auto v) -> AlVal {
                return xcb_tighten_uub(v, u);
              }
            );
          } else {
            return acc;
          }
        },
        st1,
        auz
      );
    }
  }
}

/// Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
/// or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
// local
[[nodiscard]] int64_t xct_vtype_bytes(auto tform) {
  if (al_is_pair(tform) &&
    al_equal(xav_air_id(al_head(tform)), "type") &&
    al_is_pair(al_tail(tform))) {
    const auto vt = al_head(al_tail(tform));
    const auto vk = al_if(al_is_pair(vt), [&]() { return xav_air_id(al_head(vt)); }, [&]() { return ""; });
    if (al_is_pair(vt) &&
      (al_equal(vk, "v") || al_equal(vk, "vec")) &&
      (xav_list_len(vt) == int64_t{3}) &&
      al_truthy(fixnump(al_nth(int64_t{2}, vt))) &&
      (al_nth(int64_t{2}, vt) > int64_t{0}) &&
      (al_nth(int64_t{2}, vt) <= int64_t{64})) {
      const auto el = xav_air_id(al_nth(int64_t{1}, vt));
      const auto eb = [&]() -> AlVal {
        if (al_equal(el, "i8") || al_equal(el, "u8")) {
          return int64_t{1};
        } else if (al_equal(el, "i16") || al_equal(el, "u16")) {
          return int64_t{2};
        } else if (al_equal(el, "i32") || al_equal(el, "u32") || al_equal(el, "f32")) {
          return int64_t{4};
        } else if (al_equal(el, "i64") ||
          al_equal(el, "u64") ||
          al_equal(el, "f64") ||
          al_equal(el, "val") ||
          al_equal(el, "ptr")) {
          return int64_t{8};
        } else {
          return int64_t{0};
        }
      }();
      const auto w = al_if((eb > int64_t{0}), [&]() { return al_fx_mul(eb, al_nth(int64_t{2}, vt)); }, [&]() { return int64_t{0}; });
      if ((w == int64_t{8}) || (w == int64_t{16}) || (w == int64_t{32}) || (w == int64_t{64})) {
        return w;
      } else {
        return int64_t{0};
      }
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width.
[[nodiscard]] XaiCfgMap xct_eval_vload(XaiCfgMap c, std::vector<AlVal> dsts, std::vector<AlVal> args) {
  if (xav_list_len(args) < int64_t{3}) {
    return xct_viol(c, al_cat(xct_where(c), ": malformed v.load arity (fail closed)"));
  } else {
    const auto base = xct_opnd(c, al_nth(int64_t{1}, args));
    const auto off = xct_opnd(c, al_nth(int64_t{2}, args));
    const auto w = xct_vtype_bytes(al_nth(int64_t{0}, args));
    if (!(al_truthy(xct_all_p(al_list(base, off))))) {
      return c;
    } else if (w <= int64_t{0}) {
      return xct_viol(c, al_cat(xct_where(c), ": unrecognized vector type in v.load (fail closed)"));
    } else {
      const auto c1 = xct_addr_check(c, "v.load", base, xct_const(int64_t{0}), off);
      const auto ids0 = xct_base_ids(base);
      const auto disp = xct_disp_of(al_nth(int64_t{2}, args));
      const auto dyn_d = al_is_null(disp);
      const auto raw = xct_objrel(base, disp, nullptr, nullptr);
      const auto orel = xct_orel_w(raw, w);
      const auto [oerr, alw] = xct_alloca_access_check(
        c1,
        ids0,
        base,
        al_truthy(dyn_d),
        al_if(al_truthy(dyn_d), [&]() { return off; }, [&]() { return nullptr; }),
        int64_t{1},
        al_if(al_truthy(dyn_d), [&]() { return int64_t{0}; }, [&]() { return disp; }),
        raw,
        w
      );
      const auto c1b = al_if(al_is_null(oerr), [&]() { return c1; }, [&]() { return xct_viol(c1, al_cat(xct_where(c1), ": ", oerr)); });
      const auto rids = al_if(al_truthy(alw), [&]() { return al_cons("unk", xcb_alloca_all_ids(c1b, ids0)); }, [&]() { return ids0; });
      const auto [s, _fx] = xct_rg_read_loop(
        c1b,
        rids,
        al_if(al_truthy(alw), [&]() { return nullptr; }, [&]() { return orel; }),
        nullptr,
        true
      );
      return xct_def_dsts(
        c1b,
        dsts,
        xct_mk(s, int64_t{0}, int64_t{0}, nullptr, nullptr, nullptr, nullptr)
      );
    }
  }
}

/// Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint.
[[nodiscard]] XaiCfgMap xct_eval_vstore(XaiCfgMap c, std::vector<AlVal> args) {
  if (xav_list_len(args) < int64_t{4}) {
    return xct_viol(c, al_cat(xct_where(c), ": malformed v.store arity (fail closed)"));
  } else {
    const auto base = xct_opnd(c, al_nth(int64_t{1}, args));
    const auto off = xct_opnd(c, al_nth(int64_t{2}, args));
    const auto val = xct_opnd(c, al_nth(int64_t{3}, args));
    const auto w = xct_vtype_bytes(al_nth(int64_t{0}, args));
    if (!(al_truthy(xct_all_p(al_list(base, off, val))))) {
      return c;
    } else if (w <= int64_t{0}) {
      return xct_viol(c, al_cat(xct_where(c), ": unrecognized vector type in v.store (fail closed)"));
    } else {
      const auto c1 = xct_addr_check(c, "v.store", base, xct_const(int64_t{0}), off);
      const auto ids0 = xct_base_ids(base);
      const auto disp = xct_disp_of(al_nth(int64_t{2}, args));
      const auto dyn_d = al_is_null(disp);
      const auto raw = xct_objrel(base, disp, nullptr, nullptr);
      const auto orel = xct_orel_w(raw, w);
      const auto [oerr, alw] = xct_alloca_access_check(
        c1,
        ids0,
        base,
        al_truthy(dyn_d),
        al_if(al_truthy(dyn_d), [&]() { return off; }, [&]() { return nullptr; }),
        int64_t{1},
        al_if(al_truthy(dyn_d), [&]() { return int64_t{0}; }, [&]() { return disp; }),
        raw,
        w
      );
      const auto c1b = al_if(al_is_null(oerr), [&]() { return c1; }, [&]() { return xct_viol(c1, al_cat(xct_where(c1), ": ", oerr)); });
      const auto wids = al_if(al_truthy(alw), [&]() { return al_cons("unk", xcb_alloca_all_ids(c1b, ids0)); }, [&]() { return ids0; });
      return xct_rg_write_loop(
        c1b,
        wids,
        al_if(al_truthy(alw), [&]() { return nullptr; }, [&]() { return orel; }),
        xct_store_taint(c1b, val),
        nullptr
      );
    }
  }
}

/// Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
/// rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xct_rt_ext_probe_apply(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  if (!(al_truthy(al_get(c, "rt-mode")))) {
    return std::make_tuple(xct_viol(
      c,
      al_cat(where, ": external C call ", name, " forbidden outside --ct-rt (fail closed)")
    ), xct_top(), nullptr);
  } else if (al_equal(name, "getenv")) {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto c1 = xct_need_pub(c, a0, "name pointer passed to getenv", where);
    const auto c2 = [&]() -> AlVal {
      if (!al_is_null(xct_so(a0))) {
        return xct_viol(c1, al_cat(where, ": stack pointer passed to getenv (fail closed)"));
      } else if (!xct_zc_attr_ptr_p(a0)) {
        return xct_viol(c1, al_cat(where, ": unattributed pointer passed to getenv (fail closed)"));
      } else if (al_truthy(xct_reach_secret_p(c1, a0))) {
        return xct_viol(c1, al_cat(where, ": secret string content passed to getenv (fail closed)"));
      } else {
        return c1;
      }
    }();
    return std::make_tuple(c2, xct_ptr_av("const", "obj"), true);
  } else if (al_equal(name, "getauxval")) {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto c1 = xct_need_pub(c, a0, "type passed to getauxval", where);
    const auto c2 = al_if(al_truthy(xct_reach_secret_p(c1, a0)), [&]() { return xct_viol(c1, al_cat(where, ": secret input passed to getauxval (fail closed)")); }, [&]() { return c1; });
    return std::make_tuple(c2, xct_pub(), true);
  } else {
    return std::make_tuple(xct_viol(c, al_cat(where, ": unaudited external C call ", name, " (fail closed)")), xct_top(), nullptr);
  }
}

/// Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode.
[[nodiscard]] XaiCfgMap xct_eval_ext_raw(XaiCfgMap c, std::vector<AlVal> dsts, std::vector<AlVal> args) {
  const auto name = xct_sym_name(al_head(args));
  const auto avs = xct_opnds(c, al_tail(al_tail(args)));
  const auto where = xct_where(c);
  if (!al_truthy(xct_all_p(avs))) {
    return c;
  } else if (al_is_null(name)) {
    return xct_viol(c, al_cat(where, ": indirect call.ext.raw (fail closed)"));
  } else {
    const auto [c2, r, _h] = xct_rt_ext_probe_apply(c, name, avs, where);
    return xct_def_dsts(c2, dsts, r);
  }
}

/// True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
// local
[[nodiscard]] bool xct_zc_attr_ptr_p(auto v) {
  const auto rs = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return xct_rs(v); });
  return ((!al_is_null(v)) &&
    al_is_null(xct_so(v)) &&
    (!al_is_null(rs)) &&
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return ((!(al_equal(id, "unk"))) && (!(al_equal(id, "tcb"))));
      },
      al_map_keys(rs)
    )));
}

/// True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
/// non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
// local
[[nodiscard]] bool xct_zc_proven_ptr_p(auto v) {
  const auto po = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return xct_po(v); });
  const auto lo = xct_po_lb(po);
  const auto hi = xct_po_ub(po);
  return (xct_zc_attr_ptr_p(v) && al_is_int(lo) && (lo >= int64_t{0}) && al_is_int(hi));
}

/// Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved.
// local
[[nodiscard]] AlVal xct_zc_len_ub(auto v, int64_t lim) {
  if (al_is_null(v)) {
    return nullptr;
  } else if (al_truthy(xct_known_p(v)) && (xct_ko(v) >= int64_t{0}) && (xct_ko(v) <= lim)) {
    return xct_ko(v);
  } else if (al_truthy(xct_nn(v)) &&
    al_truthy(xct_scalar_p(v)) &&
    al_is_int(xct_max_of(v)) &&
    (xct_max_of(v) >= int64_t{0}) &&
    (xct_max_of(v) <= lim)) {
    return xct_max_of(v);
  } else {
    return nullptr;
  }
}

/// True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
/// whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
// local
[[nodiscard]] bool xct_zc_span_bound_p(auto pv, auto nbytes) {
  return (xct_zc_proven_ptr_p(pv) &&
    al_truthy(fixnump(nbytes)) &&
    (nbytes >= int64_t{0}) &&
    (!(al_is_null(xcb_fx_add(xct_po_ub(xct_po(pv)), nbytes)))));
}

/// Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xct_zc_ctx_word(XaiCfgMap c, XaiStrList ids, int64_t off, std::string name, std::string where) {
  const auto fv = xct_fld_load(c, ids, off, int64_t{8});
  if (al_is_null(fv)) {
    return std::make_tuple(xct_viol(
      c,
      al_cat(where, ": unverified or missing ctx[", al_str(off), "] word passed to ", name, " (fail closed)")
    ), xct_top(), nullptr);
  } else if (al_truthy(xct_s(fv))) {
    return std::make_tuple(xct_viol(
      c,
      al_cat(where, ": secret ctx[", al_str(off), "] metadata word passed to ", name, " (fail closed)")
    ), fv, nullptr);
  } else {
    return std::make_tuple(c, fv, true);
  }
}

/// Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xct_zc_ctx_check(XaiCfgMap c, XaiStrList ids, std::vector<AlVal> offs, std::string name, std::string where, XctAmap wm, bool ok) {
  if (al_list_empty(offs)) {
    return std::make_tuple(c, wm, ok);
  } else {
    const auto [c1, v, wok] = xct_zc_ctx_word(c, ids, al_head(offs), name, where);
    return xct_zc_ctx_check(
      c1,
      ids,
      al_tail(offs),
      name,
      where,
      al_put(wm, al_head(offs), v),
      (ok && al_truthy(wok))
    );
  }
}

/// True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
/// single `--ct-leaf`-audited MAC verdict branch.
// local
[[nodiscard]] bool xct_zc_hw_open_owner_p(std::string fn) {
  return (al_equal(fn, "rt_zc_aes_gcm_open_k") ||
    al_equal(fn, "rt_zc_aes128_gcm_open_ctx") ||
    al_equal(fn, "rt_zc_aes256_gcm_open_ctx") ||
    al_equal(fn, "rt_zc_aes_gcm_open_noclobb_k") ||
    al_equal(fn, "rt_zc_aes128_gcm_open_noclobb_ctx") ||
    al_equal(fn, "rt_zc_aes256_gcm_open_noclobb_ctx") ||
    al_equal(fn, "rt_zc_aes_gcm_ctx_open_k") ||
    al_equal(fn, "rt_zc_aes128_gcm_ctx_open_ctx") ||
    al_equal(fn, "rt_zc_aes256_gcm_ctx_open_ctx") ||
    al_equal(fn, "rt_zc_aes_gcm_ctx_open_noclobb_k") ||
    al_equal(fn, "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") ||
    al_equal(fn, "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") ||
    al_equal(fn, "rt_zc_cc_aead_hw") ||
    al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx") ||
    al_equal(fn, "rt_zc_chacha20_poly1305_open_noclobb_ctx"));
}

/// Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil.
[[nodiscard]] std::optional<std::string> xct_zc_buf_alloca_err(XaiCfgMap c, auto pv, auto nbytes, std::string role, std::string name) {
  const auto alsz = al_get(c, "alsz");
  if (al_is_null(alsz) || al_is_null(xct_rs(pv))) {
    return std::nullopt;
  } else {
    const auto po = xct_po(pv);
    const auto lo = xct_po_lb(po);
    const auto hi = xct_po_ub(po);
    return xav_list_fold(
      [=](auto acc, std::string id) -> AlVal {
        if (!al_is_null(acc)) {
          return acc;
        } else {
          const auto sz = al_get(alsz, id);
          if (!al_is_int(sz)) {
            return nullptr;
          } else {
            const auto hi_end = al_if((al_is_int(hi) && al_truthy(fixnump(nbytes)) && (nbytes >= int64_t{0})), [&]() { return xcb_fx_add(hi, nbytes); }, [&]() { return nullptr; });
            if ((!al_is_int(lo)) || (lo < int64_t{0}) || al_is_null(hi_end) || (hi_end > sz)) {
              return al_cat(role, " buffer into l.alloca region ", id, " (size ", al_str(sz), ") not proven in-bounds in ", name, " (fail closed)");
            } else {
              return nullptr;
            }
          }
        }
      },
      nullptr,
      al_map_keys(xct_rs(pv))
    );
  }
}

/// Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`.
// local
[[nodiscard]] AlVal xct_zc_ecb_modes(auto cmv) {
  if (al_truthy(xct_s(cmv)) ||
    (!al_truthy(xct_hz(cmv))) ||
    (!((xct_kz(cmv) & int64_t{65528}) == int64_t{65528}))) {
    return nullptr;
  } else {
    const auto kz = xct_kz(cmv);
    const auto ko = xct_ko(cmv);
    const auto poss = xav_list_fold(
      [=](std::vector<AlVal> acc, int64_t m) -> std::vector<AlVal> {
        if (((m & kz) == int64_t{0}) && ((m & ko) == ko)) {
          return al_cons(m, acc);
        } else {
          return acc;
        }
      },
      nullptr,
      sexp(
        int64_t{7},
        int64_t{6},
        int64_t{5},
        int64_t{4},
        int64_t{3},
        int64_t{2},
        int64_t{1},
        int64_t{0}
      )
    );
    if ((!al_is_null(poss)) &&
      al_truthy(xav_list_all_p(
        [=](int64_t m) -> bool {
          return ((m == int64_t{0}) || (m == int64_t{2}) || (m == int64_t{3}) || (m == int64_t{6}));
        },
        poss
      ))) {
      return poss;
    } else {
      return nullptr;
    }
  }
}

/// True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
/// or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
// local
[[nodiscard]] bool xct_zc_src_span_proven_p(XaiCfgMap c, auto pv, int64_t need) {
  return (xct_zc_span_bound_p(pv, need) &&
    (xcb_zc_ffi_ctx_ok_p(c, pv, need) ||
      al_truthy([&]() -> AlVal {
        const auto alsz = al_get(c, "alsz");
        const auto hi = xct_po_ub(xct_po(pv));
        return al_and(
          (!al_is_null(alsz)),
          [&]() -> AlVal {
            return al_and(
              al_is_int(hi),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto hend = xcb_fx_add(hi, need);
                  return al_and(
                    (!al_is_null(hend)),
                    [&]() -> AlVal {
                      return xav_list_all_p(
                        [=](std::string id) -> bool {
                          const auto sz = al_get(alsz, id);
                          return (al_is_int(sz) && (hend <= sz));
                        },
                        al_map_keys(xct_rs(pv))
                      );
                    }
                  );
                }();
              }
            );
          }
        );
      }())));
}

/// Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
/// fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
// local
[[nodiscard]] XaiStrList xct_zc_widen_other_allocas(XaiCfgMap c, XaiStrList ids, XaiStrList excl) {
  const auto alsz = al_get(c, "alsz");
  if (al_is_null(alsz)) {
    return ids;
  } else {
    return xav_list_fold(
      [=](XaiStrList acc, std::string id) -> XaiStrList {
        if (!(al_is_null(al_member(id, excl)))) {
          return acc;
        } else {
          return al_cons(id, acc);
        }
      },
      ids,
      al_map_keys(alsz)
    );
  }
}

/// Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
/// Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_ecb_hw(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  const auto ctx = xct_arg(args, int64_t{0});
  const auto c1 = xct_need_pub(c, ctx, al_cat("ctx pointer passed to ", name), where);
  const auto ctx_ok = (al_equal(xct_po(ctx), int64_t{0}) && xct_zc_attr_ptr_p(ctx));
  const auto ctx_ae = al_if(al_truthy(ctx_ok), [&]() { return xct_zc_buf_alloca_err(c1, ctx, int64_t{40}, "ctx", name); }, [&]() { return nullptr; });
  const auto c2 = [&]() -> AlVal {
    if (!al_truthy(ctx_ok)) {
      return xct_viol(
        c1,
        al_cat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")
      );
    } else if (!al_is_null(ctx_ae)) {
      return xct_viol(c1, al_cat(where, ": ", ctx_ae));
    } else {
      return c1;
    }
  }();
  if ((!al_truthy(ctx_ok)) || (!al_is_null(ctx_ae))) {
    return std::make_tuple(c2, xct_sec());
  } else {
    const auto [c3, wm, ok] = xct_zc_ctx_check(
      c2,
      xct_base_ids(ctx),
      sexp(int64_t{0}, int64_t{8}, int64_t{16}, int64_t{24}, int64_t{32}),
      name,
      where,
      AlMap{},
      true
    );
    if (!al_truthy(ok)) {
      return std::make_tuple(c3, xct_sec());
    } else {
      const auto kp = al_get(wm, int64_t{0});
      const auto ip = al_get(wm, int64_t{8});
      const auto op = al_get(wm, int64_t{16});
      const auto cep = al_get(wm, int64_t{24});
      const auto cmv = al_get(wm, int64_t{32});
      const auto ms = xct_zc_ecb_modes(cmv);
      const auto klen = (al_equal(name, "rt_aead_aes256_ecb_hw") ? int64_t{32} : int64_t{16});
      const auto csz = (al_equal(name, "rt_aead_aes256_ecb_hw") ? int64_t{304} : int64_t{240});
      if (al_is_null(ms)) {
        return std::make_tuple(xct_viol(
          c3,
          al_cat(where, ": unsupported or non-constant cache_mode passed to ", name, " (fail closed)")
        ), xct_sec());
      } else {
        const auto has0 = (!(al_is_null(al_member(int64_t{0}, ms))));
        const auto has2 = (!(al_is_null(al_member(int64_t{2}, ms))));
        const auto has3 = (!(al_is_null(al_member(int64_t{3}, ms))));
        const auto has6 = (!(al_is_null(al_member(int64_t{6}, ms))));
        const auto has_enc = al_or(has0, [&]() -> AlVal { return al_or(has2, [&]() -> AlVal { return has6; }); });
        const auto has_c = al_or(has2, [&]() -> AlVal { return al_or(has3, [&]() -> AlVal { return has6; }); });
        const auto has_k = al_or(has0, [&]() -> AlVal { return has3; });
        const auto out_n = ((al_truthy(has0) || al_truthy(has2)) ? int64_t{16} : int64_t{5});
        const auto o_ok = ((!al_truthy(has_enc)) || xct_zc_span_bound_p(op, out_n));
        const auto i_ok = ((!al_truthy(has_enc)) || xct_zc_span_bound_p(ip, int64_t{16}));
        const auto c_ok = ((!al_truthy(has_c)) || xct_zc_span_bound_p(cep, csz));
        const auto k_ok = ((!al_truthy(has_k)) || xct_zc_span_bound_p(kp, klen));
        const auto o_ae = al_if(al_truthy(has_enc), [&]() { return xct_zc_buf_alloca_err(c3, op, out_n, "out", name); }, [&]() { return nullptr; });
        const auto i_ae = al_if(al_truthy(has_enc), [&]() { return xct_zc_buf_alloca_err(c3, ip, int64_t{16}, "in", name); }, [&]() { return nullptr; });
        const auto c_ae = al_if(al_truthy(has_c), [&]() { return xct_zc_buf_alloca_err(c3, cep, csz, "cache", name); }, [&]() { return nullptr; });
        const auto k_ae = al_if(al_truthy(has_k), [&]() { return xct_zc_buf_alloca_err(c3, kp, klen, "key", name); }, [&]() { return nullptr; });
        const auto c4a = [&]() -> AlVal {
          if (al_truthy(o_ok)) {
            return c3;
          } else {
            return xct_viol(
              c3,
              al_cat(where, ": unattributed out pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4b = [&]() -> AlVal {
          if (al_truthy(c_ok)) {
            return c4a;
          } else {
            return xct_viol(
              c4a,
              al_cat(where, ": unattributed cache_ptr in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4c = [&]() -> AlVal {
          if (al_truthy(k_ok)) {
            return c4b;
          } else {
            return xct_viol(
              c4b,
              al_cat(where, ": unattributed key pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4d = [&]() -> AlVal {
          if (al_truthy(i_ok)) {
            return c4c;
          } else {
            return xct_viol(
              c4c,
              al_cat(where, ": unattributed in pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4e = al_if(al_is_null(o_ae), [&]() { return c4d; }, [&]() { return xct_viol(c4d, al_cat(where, ": ", o_ae)); });
        const auto c4f = al_if(al_is_null(i_ae), [&]() { return c4e; }, [&]() { return xct_viol(c4e, al_cat(where, ": ", i_ae)); });
        const auto c4g = al_if(al_is_null(c_ae), [&]() { return c4f; }, [&]() { return xct_viol(c4f, al_cat(where, ": ", c_ae)); });
        const auto c4 = al_if(al_is_null(k_ae), [&]() { return c4g; }, [&]() { return xct_viol(c4g, al_cat(where, ": ", k_ae)); });
        const auto k_span = al_and(
          k_ok,
          [&]() -> AlVal {
            return (al_is_null(k_ae) && xct_zc_src_span_proven_p(c4, kp, klen));
          }
        );
        const auto k_ids = al_if((al_truthy(k_ok) && al_is_null(k_ae)), [&]() { return xct_base_ids(kp); }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp))); });
        const auto ctx_ids = xct_base_ids(ctx);
        const auto c_wids = [&]() -> AlVal {
          if (!al_truthy(c_ok)) {
            return al_cons("unk", xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids));
          } else if (!al_is_null(c_ae)) {
            return xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids);
          } else {
            return xct_base_ids(cep);
          }
        }();
        const auto [ks0, _kfx] = [&]() -> std::tuple<AlVal, AlVal> {
          if (al_truthy(has3)) {
            return xct_rg_read_loop(c4, k_ids, nullptr, nullptr, true);
          } else {
            return std::make_tuple(nullptr, nullptr);
          }
        }();
        const auto c5 = [&]() -> AlVal {
          if (al_truthy(has3)) {
            return xct_rg_write_loop(
              c4,
              c_wids,
              nullptr,
              al_or((!al_truthy(k_span)), [&]() -> AlVal { return ks0; }),
              nullptr
            );
          } else {
            return c4;
          }
        }();
        if (!al_truthy(has_enc)) {
          return std::make_tuple(c5, xct_const(int64_t{0}));
        } else {
          const auto src_ok = al_and(
            i_ok,
            [&]() -> AlVal {
              return al_and(
                al_is_null(i_ae),
                [&]() -> AlVal {
                  return al_and(
                    al_or(
                      (!(al_truthy(has2) || al_truthy(has6))),
                      [&]() -> AlVal {
                        return al_and(c_ok, [&]() -> AlVal { return al_is_null(c_ae); });
                      }
                    ),
                    [&]() -> AlVal {
                      return al_or(
                        (!al_truthy(has0)),
                        [&]() -> AlVal {
                          return al_and(k_ok, [&]() -> AlVal { return al_is_null(k_ae); });
                        }
                      );
                    }
                  );
                }
              );
            }
          );
          const auto src_span = al_and(
            src_ok,
            [&]() -> AlVal {
              return al_and(
                xct_zc_src_span_proven_p(c5, ip, int64_t{16}),
                [&]() -> AlVal {
                  return al_and(
                    ((!(al_truthy(has2) || al_truthy(has6))) || xct_zc_src_span_proven_p(c5, cep, csz)),
                    [&]() -> AlVal {
                      return ((!al_truthy(has0)) || xct_zc_src_span_proven_p(c5, kp, klen));
                    }
                  );
                }
              );
            }
          );
          const auto in_ids0 = al_append(xct_base_ids(ip), al_append(al_if((al_truthy(has2) || al_truthy(has6)), [&]() { return xct_base_ids(cep); }, [&]() { return nullptr; }), al_if(al_truthy(has0), [&]() { return xct_base_ids(kp); }, [&]() { return nullptr; })));
          const auto in_ids = al_if(al_truthy(src_ok), [&]() { return in_ids0; }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c5, in_ids0)); });
          const auto o_wids = [&]() -> AlVal {
            if (!al_truthy(o_ok)) {
              return al_cons("unk", xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids));
            } else if (!al_is_null(o_ae)) {
              return xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids);
            } else {
              return xct_base_ids(op);
            }
          }();
          const auto [cs0, _cfx] = xct_rg_read_loop(c5, in_ids, nullptr, nullptr, true);
          return std::make_tuple(xct_rg_write_loop(
            c5,
            o_wids,
            nullptr,
            al_or((!al_truthy(src_span)), [&]() -> AlVal { return cs0; }),
            nullptr
          ), xct_const(int64_t{0}));
        }
      }
    }
  }
}

/// Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
/// ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
/// Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_aead_hw(XaiCfgMap c, bool gcm_p, std::string name, std::vector<AlVal> args, std::string where) {
  const auto ctx = xct_arg(args, int64_t{0});
  const auto c1 = xct_need_pub(c, ctx, al_cat("ctx pointer passed to ", name), where);
  const auto ctx_ok = (al_equal(xct_po(ctx), int64_t{0}) && xct_zc_attr_ptr_p(ctx));
  const auto ctx_sz = (gcm_p ? int64_t{112} : int64_t{88});
  const auto ctx_ae = al_if(al_truthy(ctx_ok), [&]() { return xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name); }, [&]() { return nullptr; });
  const auto c2 = [&]() -> AlVal {
    if (!al_truthy(ctx_ok)) {
      return xct_viol(
        c1,
        al_cat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")
      );
    } else if (!al_is_null(ctx_ae)) {
      return xct_viol(c1, al_cat(where, ": ", ctx_ae));
    } else {
      return c1;
    }
  }();
  const auto offs = [&]() -> AlVal {
    if (gcm_p) {
      return sexp(
        int64_t{0},
        int64_t{8},
        int64_t{16},
        int64_t{24},
        int64_t{32},
        int64_t{40},
        int64_t{48},
        int64_t{56},
        int64_t{64},
        int64_t{72},
        int64_t{80},
        int64_t{88},
        int64_t{96},
        int64_t{104}
      );
    } else {
      return sexp(
        int64_t{0},
        int64_t{8},
        int64_t{16},
        int64_t{24},
        int64_t{32},
        int64_t{40},
        int64_t{48},
        int64_t{56},
        int64_t{64},
        int64_t{72},
        int64_t{80}
      );
    }
  }();
  if ((!al_truthy(ctx_ok)) || (!al_is_null(ctx_ae))) {
    return std::make_tuple(c2, xct_sec());
  } else {
    const auto [c3, wm, ok] = xct_zc_ctx_check(c2, xct_base_ids(ctx), offs, name, where, AlMap{}, true);
    if (!al_truthy(ok)) {
      return std::make_tuple(c3, xct_sec());
    } else {
      const auto kp = al_get(wm, int64_t{0});
      const auto np = al_get(wm, int64_t{8});
      const auto ap = al_get(wm, int64_t{16});
      const auto alen = al_get(wm, int64_t{24});
      const auto inp = al_get(wm, int64_t{32});
      const auto ilen = al_get(wm, int64_t{40});
      const auto outp = al_get(wm, int64_t{48});
      const auto tagp = al_get(wm, int64_t{56});
      const auto isdec = al_get(wm, int64_t{64});
      const auto cep = al_if(gcm_p, [&]() { return al_get(wm, int64_t{88}); }, [&]() { return nullptr; });
      const auto cmv = al_if(gcm_p, [&]() { return al_get(wm, int64_t{96}); }, [&]() { return nullptr; });
      const auto cm = al_if((gcm_p && al_truthy(xct_known_p(cmv))), [&]() { return xct_ko(cmv); }, [&]() { return int64_t{0}; });
      const auto fast_leaf = (al_equal(name, "rt_aead_aes128_gcm_fast_hw") ||
        al_equal(name, "rt_aead_aes256_gcm_fast_hw"));
      const auto klen = ((al_equal(name, "rt_aead_aes128_gcm_hw") || al_equal(name, "rt_aead_aes128_gcm_fast_hw")) ? int64_t{16} : int64_t{32});
      const auto dec_known = al_and(
        xct_known_p(isdec),
        [&]() -> AlVal {
          return al_or(
            (xct_ko(isdec) == int64_t{0}),
            [&]() -> AlVal {
              return al_or(
                (xct_ko(isdec) == int64_t{1}),
                [&]() -> AlVal {
                  return al_and(gcm_p, [&]() -> AlVal { return (xct_ko(isdec) == int64_t{2}); });
                }
              );
            }
          );
        }
      );
      const auto aux_ok = [&]() -> AlVal {
        if (gcm_p) {
          return al_and(
            xct_known_p(al_get(wm, int64_t{104})),
            [&]() -> AlVal {
              return al_and(
                (xct_ko(al_get(wm, int64_t{104})) == int64_t{0}),
                [&]() -> AlVal {
                  return al_and(
                    xct_known_p(cmv),
                    [&]() -> AlVal {
                      return [&]() -> AlVal {
                        if (al_truthy(fast_leaf)) {
                          return al_and(
                            (cm == int64_t{2}),
                            [&]() -> AlVal {
                              return al_and(
                                xct_zc_attr_ptr_p(cep),
                                [&]() -> AlVal {
                                  return al_and(
                                    xct_known_p(al_get(wm, int64_t{80})),
                                    [&]() -> AlVal {
                                      return (xct_ko(al_get(wm, int64_t{80})) == int64_t{12});
                                    }
                                  );
                                }
                              );
                            }
                          );
                        } else if (cm == int64_t{0}) {
                          return al_and(xct_known_p(cep), [&]() -> AlVal { return (xct_ko(cep) == int64_t{0}); });
                        } else if ((cm == int64_t{2}) || (cm == int64_t{3})) {
                          return xct_zc_attr_ptr_p(cep);
                        } else {
                          return nullptr;
                        }
                      }();
                    }
                  );
                }
              );
            }
          );
        } else {
          return al_and(
            xct_known_p(al_get(wm, int64_t{72})),
            [&]() -> AlVal {
              return (xct_ko(al_get(wm, int64_t{72})) == int64_t{0});
            }
          );
        }
      }();
      if (gcm_p && al_truthy(aux_ok) && (cm == int64_t{3})) {
        const auto c_ok = xct_zc_span_bound_p(cep, int64_t{1600});
        const auto k_ok = xct_zc_span_bound_p(kp, klen);
        const auto c_ae = xct_zc_buf_alloca_err(c3, cep, int64_t{1600}, "cache", name);
        const auto k_ae = xct_zc_buf_alloca_err(c3, kp, klen, "key", name);
        const auto c4a = [&]() -> AlVal {
          if (al_truthy(c_ok)) {
            return c3;
          } else {
            return xct_viol(
              c3,
              al_cat(where, ": unattributed cache pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4b = [&]() -> AlVal {
          if (al_truthy(k_ok)) {
            return c4a;
          } else {
            return xct_viol(
              c4a,
              al_cat(where, ": unattributed key pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto ck_ae = al_or(c_ae, [&]() -> AlVal { return k_ae; });
        const auto c4 = al_if(al_is_null(ck_ae), [&]() { return c4b; }, [&]() { return xct_viol(c4b, al_cat(where, ": ", ck_ae)); });
        const auto k_ids = al_if((al_truthy(k_ok) && al_is_null(k_ae)), [&]() { return xct_base_ids(kp); }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp))); });
        const auto c_ids = [&]() -> AlVal {
          if (!al_truthy(c_ok)) {
            return al_cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(cep)));
          } else if (!al_is_null(c_ae)) {
            return xcb_alloca_all_ids(c4, xct_base_ids(cep));
          } else {
            return xct_base_ids(cep);
          }
        }();
        const auto [cs, _cfx] = xct_rg_read_loop(c4, k_ids, nullptr, nullptr, true);
        return std::make_tuple(xct_rg_write_loop(c4, c_ids, nullptr, cs, nullptr), xct_const(int64_t{1}));
      } else {
        const auto c4a = [&]() -> AlVal {
          if (al_truthy(dec_known)) {
            return c3;
          } else {
            return xct_viol(
              c3,
              al_cat(where, ": non-constant or out-of-range isdec in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c4 = [&]() -> AlVal {
          if (al_truthy(aux_ok)) {
            return c4a;
          } else {
            return xct_viol(
              c4a,
              al_cat(where, ": non-zero auxiliary ctx slot outside exact ZC fast path in ", name, " (fail closed)")
            );
          }
        }();
        const auto use_cache = al_and(gcm_p, [&]() -> AlVal { return (cm == int64_t{2}); });
        const auto nlen = al_if(gcm_p, [&]() { return xct_zc_len_ub(al_get(wm, int64_t{80}), int64_t{1073741824}); }, [&]() { return int64_t{12}; });
        const auto an = xct_zc_len_ub(alen, int64_t{1073741824});
        const auto in_n = xct_zc_len_ub(ilen, int64_t{1073741824});
        const auto zero_a = al_and(xct_known_p(alen), [&]() -> AlVal { return (xct_ko(alen) == int64_t{0}); });
        const auto zero_in = al_and(xct_known_p(ilen), [&]() -> AlVal { return (xct_ko(ilen) == int64_t{0}); });
        const auto dst_ok = (xct_zc_span_bound_p(outp, in_n) && xct_zc_span_bound_p(tagp, int64_t{16}));
        const auto src_ok = al_and(
          (al_truthy(use_cache) ? xct_zc_span_bound_p(cep, int64_t{1600}) : xct_zc_span_bound_p(kp, klen)),
          [&]() -> AlVal {
            return al_and(
              xct_zc_span_bound_p(np, nlen),
              [&]() -> AlVal {
                return al_and(
                  al_or(zero_a, [&]() -> AlVal { return xct_zc_span_bound_p(ap, an); }),
                  [&]() -> AlVal {
                    return al_or(zero_in, [&]() -> AlVal { return xct_zc_span_bound_p(inp, in_n); });
                  }
                );
              }
            );
          }
        );
        const auto dst_ae = al_or(
          xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
          [&]() -> AlVal {
            return xct_zc_buf_alloca_err(c4, tagp, int64_t{16}, "tag", name);
          }
        );
        const auto src_ae = al_or(
          al_if(al_truthy(use_cache), [&]() { return xct_zc_buf_alloca_err(c4, cep, int64_t{1600}, "cache", name); }, [&]() { return xct_zc_buf_alloca_err(c4, kp, klen, "key", name); }),
          [&]() -> AlVal {
            return al_or(
              xct_zc_buf_alloca_err(c4, np, nlen, "nonce", name),
              [&]() -> AlVal {
                return al_or(
                  al_if(al_truthy(zero_a), [&]() { return nullptr; }, [&]() { return xct_zc_buf_alloca_err(c4, ap, an, "aad", name); }),
                  [&]() -> AlVal {
                    return al_if(al_truthy(zero_in), [&]() { return nullptr; }, [&]() { return xct_zc_buf_alloca_err(c4, inp, in_n, "in", name); });
                  }
                );
              }
            );
          }
        );
        const auto buf_ae = al_or(dst_ae, [&]() -> AlVal { return src_ae; });
        const auto c5a = [&]() -> AlVal {
          if (al_truthy(dst_ok)) {
            return c4;
          } else {
            return xct_viol(
              c4,
              al_cat(where, ": unattributed out/tag pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c5b = [&]() -> AlVal {
          if (al_truthy(src_ok)) {
            return c5a;
          } else {
            return xct_viol(
              c5a,
              al_cat(where, ": unattributed source pointer in ctx passed to ", name, " (fail closed)")
            );
          }
        }();
        const auto c5 = al_if(al_is_null(buf_ae), [&]() { return c5b; }, [&]() { return xct_viol(c5b, al_cat(where, ": ", buf_ae)); });
        const auto k_ids = al_if(al_truthy(use_cache), [&]() { return xct_base_ids(cep); }, [&]() { return xct_base_ids(kp); });
        const auto in_ids0 = al_append(k_ids, al_append(xct_base_ids(np), al_append(al_if(al_truthy(zero_a), [&]() { return nullptr; }, [&]() { return xct_base_ids(ap); }), al_append(al_if(al_truthy(zero_in), [&]() { return nullptr; }, [&]() { return xct_base_ids(inp); }), xct_base_ids(tagp)))));
        const auto in_ids = al_if((al_truthy(src_ok) && al_is_null(src_ae)), [&]() { return in_ids0; }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c5, in_ids0)); });
        const auto out_ids = [&]() -> AlVal {
          if (!al_truthy(dst_ok)) {
            return al_cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(outp)));
          } else if (!al_is_null(dst_ae)) {
            return xcb_alloca_all_ids(c5, xct_base_ids(outp));
          } else {
            return xct_base_ids(outp);
          }
        }();
        const auto tag_ids = [&]() -> AlVal {
          if (!al_truthy(dst_ok)) {
            return al_cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(tagp)));
          } else if (!al_is_null(dst_ae)) {
            return xcb_alloca_all_ids(c5, xct_base_ids(tagp));
          } else {
            return xct_base_ids(tagp);
          }
        }();
        const auto [cs, _cfx] = xct_rg_read_loop(c5, in_ids, nullptr, nullptr, true);
        const auto c6 = xct_rg_write_loop(c5, out_ids, nullptr, cs, nullptr);
        const auto open_only = al_and(
          dec_known,
          [&]() -> AlVal {
            return ((xct_ko(isdec) == int64_t{1}) || (xct_ko(isdec) == int64_t{2}));
          }
        );
        const auto c7 = al_if(al_truthy(open_only), [&]() { return c6; }, [&]() { return xct_rg_write_loop(c6, tag_ids, nullptr, cs, nullptr); });
        const auto fn = al_get(c, "fn");
        const auto pub_open = al_and(
          open_only,
          [&]() -> AlVal {
            return al_or(
              xct_declass_p(c, fn),
              [&]() -> AlVal {
                return al_and(al_get(c, "rt-mode"), [&]() -> AlVal { return xct_zc_hw_open_owner_p(fn); });
              }
            );
          }
        );
        const auto ret = [&]() -> AlVal {
          if (al_truthy(dec_known) && (xct_ko(isdec) == int64_t{0})) {
            return xct_const(int64_t{1});
          } else if (al_truthy(pub_open)) {
            return xct_mk(nullptr, int64_t{65534}, int64_t{0}, true, true, nullptr, nullptr);
          } else {
            return xct_mk(true, int64_t{65534}, int64_t{0}, true, true, nullptr, nullptr);
          }
        }();
        return std::make_tuple(c7, ret);
      }
    }
  }
}

/// Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
/// requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
/// Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_shani(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  const auto st = xct_arg(args, int64_t{0});
  const auto blk = xct_arg(args, int64_t{1});
  const auto nblks = xct_arg(args, int64_t{2});
  const auto c1 = xct_need_pub(
    xct_need_pub(
      xct_need_pub(c, st, al_cat("state pointer passed to ", name), where),
      blk,
      al_cat("block pointer passed to ", name),
      where
    ),
    nblks,
    al_cat("block count passed to ", name),
    where
  );
  const auto st_ok = xct_zc_span_bound_p(st, int64_t{32});
  const auto zero_b = al_and(xct_known_p(nblks), [&]() -> AlVal { return (xct_ko(nblks) == int64_t{0}); });
  const auto nb_ub = xct_zc_len_ub(nblks, int64_t{16777216});
  const auto blk_n = al_if(al_is_null(nb_ub), [&]() { return nullptr; }, [&]() { return al_fx_mul(nb_ub, int64_t{64}); });
  const auto blk_ok = al_or(zero_b, [&]() -> AlVal { return xct_zc_span_bound_p(blk, blk_n); });
  const auto st_ae = al_if(al_truthy(st_ok), [&]() { return xct_zc_buf_alloca_err(c1, st, int64_t{32}, "state", name); }, [&]() { return nullptr; });
  const auto blk_ae = al_if(al_truthy(zero_b), [&]() { return nullptr; }, [&]() { return xct_zc_buf_alloca_err(c1, blk, blk_n, "block", name); });
  const auto c2a = [&]() -> AlVal {
    if (al_truthy(st_ok)) {
      return c1;
    } else {
      return xct_viol(
        c1,
        al_cat(where, ": unattributed state pointer passed to ", name, " (fail closed)")
      );
    }
  }();
  const auto c2b = [&]() -> AlVal {
    if (al_truthy(blk_ok)) {
      return c2a;
    } else {
      return xct_viol(
        c2a,
        al_cat(where, ": unattributed block pointer passed to ", name, " (fail closed)")
      );
    }
  }();
  const auto c2 = [&]() -> AlVal {
    if (!al_is_null(st_ae)) {
      return xct_viol(c2b, al_cat(where, ": ", st_ae));
    } else if (!al_is_null(blk_ae)) {
      return xct_viol(c2b, al_cat(where, ": ", blk_ae));
    } else {
      return c2b;
    }
  }();
  const auto rids0 = al_if(al_truthy(zero_b), [&]() { return xct_base_ids(st); }, [&]() { return al_append(xct_base_ids(st), xct_base_ids(blk)); });
  const auto rids = al_if((al_truthy(st_ok) && al_truthy(blk_ok) && al_is_null(st_ae) && al_is_null(blk_ae)), [&]() { return rids0; }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c2, rids0)); });
  const auto wids = al_if((al_truthy(st_ok) && al_is_null(st_ae)), [&]() { return xct_base_ids(st); }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c2, xct_base_ids(st))); });
  const auto [cs, _cfx] = xct_rg_read_loop(c2, rids, nullptr, nullptr, true);
  return std::make_tuple(xct_rg_write_loop(c2, wids, nullptr, cs, nullptr), xct_sec());
}

/// True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`).
// local
[[nodiscard]] bool xct_zc_rawbuf_hdr_pub_p(XaiCfgMap c, auto v) {
  return (xct_zc_rawbuf_ptr_p(c, v) &&
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return al_is_null(al_at_c<0>(xct_rg_get(c, id)));
      },
      al_map_keys(xct_rs(v))
    )));
}

/// True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
/// and secret key material [32..) into validated `0P@<sz>` arg #0.
// local
[[nodiscard]] bool xct_zc_ffi_ctx_init_p(std::string name) {
  return (al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init"));
}

/// Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
/// Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
/// (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
/// or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
/// output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
// local
[[nodiscard]] std::optional<std::string> xct_zc_ffi_keep_ctx_id(XaiCfgMap c, std::string name, std::vector<AlVal> args, bool disj) {
  if ((!al_is_pair(args)) ||
    (!((disj && xct_zc_ffi_ctx_init_p(name)) || xct_zc_ffi_ctx_read_p(name)))) {
    return std::nullopt;
  } else {
    const auto a0 = xct_arg(args, int64_t{0});
    if (!(xct_zc_rawbuf_hdr_pub_p(c, a0))) {
      return std::nullopt;
    } else {
      const auto ks = al_map_keys(xct_rs(a0));
      if (!(al_is_pair(ks) && al_list_empty(al_tail(ks)))) {
        return std::nullopt;
      } else {
        const auto cid = al_head(ks);
        if (xct_zc_ffi_ctx_init_p(name)) {
          return cid;
        } else {
          const auto n = xav_list_len(args);
          if (al_truthy(xav_list_any_p(
            [=](int64_t idx) -> bool {
              return ((idx < n) &&
                al_truthy([&]() -> AlVal {
                  const auto ors = xct_rs(xct_arg(args, idx));
                  return ((!al_is_null(ors)) && al_has(ors, cid));
                }()));
            },
            xcb_zc_ffi_out_idxs(name)
          ))) {
            return std::nullopt;
          } else {
            return cid;
          }
        }
      }
    }
  }
}

/// Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
/// invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
/// and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
// local
[[nodiscard]] XaiCfgMap xct_zc_ffi_taint_mem(XaiCfgMap c, bool disj, std::optional<std::string> keep_ctx) {
  const auto c1 = xav_list_fold(
    [=](XaiCfgMap acc, std::string id) -> XaiCfgMap {
      return xct_fld_kill(acc, id);
    },
    c,
    al_map_keys(al_get(c, "fld"))
  );
  const auto c2 = xav_list_fold(
    [=](XaiCfgMap acc, std::string id) -> XaiCfgMap {
      const auto r = xct_rg_get(acc, id);
      const auto raw_p = al_equal(al_at_c<3>(r), "rawbuf");
      if (disj && al_equal(id, "tcb")) {
        return acc;
      } else if (al_is_str(keep_ctx) &&
        al_equal(id, keep_ctx) &&
        al_truthy(raw_p) &&
        al_is_null(al_at_c<0>(r))) {
        return xct_rg_put(xct_mark_dhdr(acc, id), id, nullptr, true, nullptr, "rawbuf");
      } else {
        return xct_rg_put(
          xct_mark_dhdr(acc, id),
          id,
          true,
          true,
          nullptr,
          (al_truthy(raw_p) ? "rawbuf" : "obj")
        );
      }
    },
    c1,
    al_map_keys(al_get(c1, "store"))
  );
  const auto c2a = al_if(al_truthy(al_get(c2, "unkdhdr")), [&]() { return c2; }, [&]() { return al_put(al_put(c2, "unkdhdr", true), "sver", al_fx_add(al_map_get_or(c2, "sver", int64_t{0}), int64_t{1})); });
  const auto c2b = al_if(al_truthy(al_get(c2a, "unkglb")), [&]() { return c2a; }, [&]() { return al_put(al_put(c2a, "unkglb", true), "sver", al_fx_add(al_map_get_or(c2a, "sver", int64_t{0}), int64_t{1})); });
  if (disj) {
    return c2b;
  } else {
    const auto c3 = xct_rg_put(c2b, "tcb", true, true, nullptr, "obj");
    if (al_truthy(al_get(c3, "unkst"))) {
      return c3;
    } else {
      return al_put(al_put(c3, "unkst", true), "sver", al_fx_add(al_map_get_or(c3, "sver", int64_t{0}), int64_t{1}));
    }
  }
}

/// True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
/// and every target region has proven `"str"` layout).
// local
[[nodiscard]] bool xct_cc_str_base_p(XaiCfgMap c, auto v) {
  const auto alsz = al_get(c, "alsz");
  return (xct_zc_attr_ptr_p(v) &&
    al_equal(xct_po(v), int64_t{2}) &&
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return ((al_is_null(alsz) || (!(al_has(alsz, id)))) &&
          al_equal(al_at_c<3>(xct_rg_get(c, id)), "str"));
      },
      al_map_keys(xct_rs(v))
    )));
}

/// Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
/// `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
/// over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xct_cc_str_arg(XaiCfgMap c, auto v, std::string role, std::string name, std::string where) {
  const auto c1 = xct_need_pub(c, v, al_cat(role, " pointer passed to ", name), where);
  const auto alsz = al_get(c1, "alsz");
  const auto attr_ok = al_and(
    xct_zc_attr_ptr_p(v),
    [&]() -> AlVal {
      return al_or(
        al_is_null(alsz),
        [&]() -> AlVal {
          return xav_list_all_p(
            [=](std::string id) -> bool {
              return (!(al_has(alsz, id)));
            },
            al_map_keys(xct_rs(v))
          );
        }
      );
    }
  );
  const auto pub_prov_ok = al_and(
    attr_ok,
    [&]() -> AlVal {
      return al_or(
        al_equal(xct_zct(v), "val0"),
        [&]() -> AlVal {
          return al_and(
            al_equal(xct_po(v), int64_t{2}),
            [&]() -> AlVal {
              return xav_list_all_p(
                [=](std::string id) -> bool {
                  return (al_equal(al_at_c<3>(xct_rg_get(c1, id)), "str") ||
                    al_truthy(xav_str_starts_with_p(id, "g:xstr_")));
                },
                al_map_keys(xct_rs(v))
              );
            }
          );
        }
      );
    }
  );
  if (!al_truthy(attr_ok)) {
    return std::make_tuple(xct_viol(
      c1,
      al_cat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
    ), true);
  } else if (xct_cc_str_base_p(c1, v)) {
    const auto ids = xct_base_ids(v);
    const auto [ms, _mfx] = xct_rg_read_meta(c1, ids);
    const auto [cs, _cfx] = xct_rg_read_loop(c1, ids, int64_t{16}, nullptr, true);
    return std::make_tuple(al_if(al_truthy(ms), [&]() { return xct_viol(c1, al_cat(where, ": secret string length passed to ", name)); }, [&]() { return c1; }), cs);
  } else if (!al_truthy(pub_prov_ok)) {
    return std::make_tuple(xct_viol(
      c1,
      al_cat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
    ), true);
  } else {
    const auto [any_s, _afx] = xct_rg_read_loop(c1, xct_base_ids(v), nullptr, nullptr, true);
    if (al_truthy(any_s)) {
      return std::make_tuple(xct_viol(
        c1,
        al_cat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
      ), true);
    } else {
      return std::make_tuple(c1, nullptr);
    }
  }
}

/// CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
/// requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_cc_stream(XaiCfgMap c, bool xor_p, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  const auto a0 = xct_arg(args, int64_t{0});
  const auto a1 = xct_arg(args, int64_t{1});
  const auto a2 = xct_arg(args, int64_t{2});
  const auto a3 = al_if(xor_p, [&]() { return xct_arg(args, int64_t{3}); }, [&]() { return nullptr; });
  const auto c1 = xct_need_pub(c, a1, al_cat("counter passed to ", name), where);
  const auto ln = al_if(xor_p, [&]() { return xct_ln(a3); }, [&]() { return al_put(AlMap{}, int64_t{64}, true); });
  const auto [c2, s0] = xct_cc_str_arg(c1, a0, "key", name, where);
  const auto [c3, s2] = xct_cc_str_arg(c2, a2, "nonce", name, where);
  const auto [c4, s3] = [&]() -> std::tuple<AlVal, AlVal> {
    if (xor_p) {
      return xct_cc_str_arg(c3, a3, "data", name, where);
    } else {
      return std::make_tuple(c3, nullptr);
    }
  }();
  return std::make_tuple(xct_rg_put(
    c4,
    site,
    nullptr,
    al_or(s0, [&]() -> AlVal { return al_or(s2, [&]() -> AlVal { return s3; }); }),
    nullptr,
    "str"
  ), xct_with_ln(xct_ptr_av(site, "str"), ln));
}

/// Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
/// `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_cc_hw(XaiCfgMap c, bool xor_p, std::string name, std::vector<AlVal> args, std::string where) {
  const auto ctx = xct_arg(args, int64_t{0});
  const auto c1 = xct_need_pub(c, ctx, al_cat("ctx pointer passed to ", name), where);
  const auto ctx_ok = (al_equal(xct_po(ctx), int64_t{0}) && xct_zc_attr_ptr_p(ctx));
  const auto ctx_sz = (xor_p ? int64_t{56} : int64_t{40});
  const auto ctx_ae = al_if(al_truthy(ctx_ok), [&]() { return xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name); }, [&]() { return nullptr; });
  const auto c2 = [&]() -> AlVal {
    if (!al_truthy(ctx_ok)) {
      return xct_viol(
        c1,
        al_cat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")
      );
    } else if (!al_is_null(ctx_ae)) {
      return xct_viol(c1, al_cat(where, ": ", ctx_ae));
    } else {
      return c1;
    }
  }();
  const auto pub_offs = [&]() -> AlVal {
    if (xor_p) {
      return sexp(
        int64_t{0},
        int64_t{8},
        int64_t{16},
        int64_t{24},
        int64_t{32},
        int64_t{40},
        int64_t{48}
      );
    } else {
      return sexp(int64_t{0}, int64_t{8}, int64_t{24}, int64_t{32});
    }
  }();
  if ((!al_truthy(ctx_ok)) || (!al_is_null(ctx_ae))) {
    return std::make_tuple(c2, xct_sec());
  } else {
    const auto [c3, wm, ok] = xct_zc_ctx_check(c2, xct_base_ids(ctx), pub_offs, name, where, AlMap{}, true);
    const auto ctrv = al_if(xor_p, [&]() { return al_get(wm, int64_t{16}); }, [&]() { return xct_fld_load(c3, xct_base_ids(ctx), int64_t{16}, int64_t{8}); });
    const auto ctr_miss = al_is_null(ctrv);
    const auto c3b = [&]() -> AlVal {
      if (al_truthy(ctr_miss)) {
        return xct_viol(
          c3,
          al_cat(where, ": unverified or missing ctx[16] word passed to ", name, " (fail closed)")
        );
      } else {
        return c3;
      }
    }();
    if ((!al_truthy(ok)) || al_truthy(ctr_miss)) {
      return std::make_tuple(c3b, xct_sec());
    } else {
      const auto kp = al_get(wm, int64_t{0});
      const auto np = al_get(wm, int64_t{8});
      const auto outp = al_get(wm, (xor_p ? int64_t{40} : int64_t{24}));
      const auto ilen = al_if(xor_p, [&]() { return al_get(wm, int64_t{32}); }, [&]() { return xct_const(int64_t{64}); });
      const auto inp = al_if(xor_p, [&]() { return al_get(wm, int64_t{24}); }, [&]() { return nullptr; });
      const auto zero_in = al_and(
        xor_p,
        [&]() -> AlVal {
          return al_and(xct_known_p(ilen), [&]() -> AlVal { return (xct_ko(ilen) == int64_t{0}); });
        }
      );
      const auto in_n = xct_zc_len_ub(ilen, int64_t{1073741824});
      const auto dst_ok = xct_zc_span_bound_p(outp, in_n);
      const auto src_ok = al_and(
        xct_zc_span_bound_p(kp, int64_t{32}),
        [&]() -> AlVal {
          return al_and(
            xct_zc_span_bound_p(np, int64_t{12}),
            [&]() -> AlVal {
              return al_or(
                (!xor_p),
                [&]() -> AlVal {
                  return al_or(zero_in, [&]() -> AlVal { return xct_zc_span_bound_p(inp, in_n); });
                }
              );
            }
          );
        }
      );
      const auto dst_ae = xct_zc_buf_alloca_err(c3b, outp, in_n, "out", name);
      const auto src_ae = al_or(
        xct_zc_buf_alloca_err(c3b, kp, int64_t{32}, "key", name),
        [&]() -> AlVal {
          return al_or(
            xct_zc_buf_alloca_err(c3b, np, int64_t{12}, "nonce", name),
            [&]() -> AlVal {
              return al_if((xor_p && (!al_truthy(zero_in))), [&]() { return xct_zc_buf_alloca_err(c3b, inp, in_n, "in", name); }, [&]() { return nullptr; });
            }
          );
        }
      );
      const auto buf_ae = al_or(dst_ae, [&]() -> AlVal { return src_ae; });
      const auto c4a = [&]() -> AlVal {
        if (al_truthy(dst_ok)) {
          return c3b;
        } else {
          return xct_viol(
            c3b,
            al_cat(where, ": unattributed out pointer in ctx passed to ", name, " (fail closed)")
          );
        }
      }();
      const auto c4b = [&]() -> AlVal {
        if (al_truthy(src_ok)) {
          return c4a;
        } else {
          return xct_viol(
            c4a,
            al_cat(where, ": unattributed source pointer in ctx passed to ", name, " (fail closed)")
          );
        }
      }();
      const auto c4 = al_if(al_is_null(buf_ae), [&]() { return c4b; }, [&]() { return xct_viol(c4b, al_cat(where, ": ", buf_ae)); });
      const auto in_ids0 = al_append(xct_base_ids(kp), al_if((xor_p && (!al_truthy(zero_in))), [&]() { return al_append(xct_base_ids(np), xct_base_ids(inp)); }, [&]() { return xct_base_ids(np); }));
      const auto in_ids = al_if((al_truthy(src_ok) && al_is_null(src_ae)), [&]() { return in_ids0; }, [&]() { return al_cons("unk", xcb_alloca_all_ids(c4, in_ids0)); });
      const auto out_ids = [&]() -> AlVal {
        if (!al_truthy(dst_ok)) {
          return al_cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(outp)));
        } else if (!al_is_null(dst_ae)) {
          return xcb_alloca_all_ids(c4, xct_base_ids(outp));
        } else {
          return xct_base_ids(outp);
        }
      }();
      const auto [cs, _cfx] = xct_rg_read_loop(c4, in_ids, nullptr, nullptr, true);
      const auto ts = al_or(cs, [&]() -> AlVal { return xct_s(ctrv); });
      return std::make_tuple(xct_rg_write_loop(c4, out_ids, nullptr, ts, nullptr), xct_const(int64_t{1}));
    }
  }
}

/// Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12).
// local
[[nodiscard]] int64_t xct_zc_ffi_arity(std::string name) {
  if (al_truthy(xav_str_ends_with_p(name, "_wipe"))) {
    return int64_t{1};
  } else if (al_truthy(xav_str_ends_with_p(name, "_init"))) {
    return int64_t{3};
  } else if (al_equal(name, "rt_ffi_zc_sha256")) {
    return int64_t{4};
  } else if (al_equal(name, "rt_ffi_zc_chacha20_hp_mask")) {
    return int64_t{6};
  } else if (al_equal(name, "rt_ffi_zc_chacha20_block")) {
    return int64_t{7};
  } else if (al_equal(name, "rt_ffi_zc_chacha20_xor")) {
    return int64_t{9};
  } else if (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))) {
    return int64_t{5};
  } else if (al_equal(name, "rt_ffi_zc_hmac_sha256") ||
    al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") ||
    al_equal(name, "rt_ffi_zc_aes128_ecb_block") ||
    al_equal(name, "rt_ffi_zc_aes256_ecb_block") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") ||
    al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")) {
    return int64_t{6};
  } else if (al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label")) {
    return int64_t{8};
  } else if (al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_seal") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open") ||
    al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_seal") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open") ||
    al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open_noclobb")) {
    return int64_t{11};
  } else {
    return int64_t{12};
  }
}

/// True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`.
[[nodiscard]] bool xct_rt_zc_kind_p(std::string kind) {
  return (al_equal(kind, "hw-probe") ||
    al_equal(kind, "zc-ecb-hw") ||
    al_equal(kind, "zc-gcm-hw") ||
    al_equal(kind, "zc-cc-hw") ||
    al_equal(kind, "zc-cc-blk-hw") ||
    al_equal(kind, "zc-cc-xor-hw") ||
    al_equal(kind, "zc-shani") ||
    al_equal(kind, "zc-ffi") ||
    al_equal(kind, "hkdf") ||
    al_equal(kind, "wl-crypto") ||
    al_equal(kind, "sslot-ecb") ||
    al_equal(kind, "sslot-ecb-word") ||
    al_equal(kind, "sslot-ecb-into"));
}

/// Dispatch ZC/HW/HKDF/SecretSlot-ECB/wireless-crypto runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xct_rt_apply_zc(XaiCfgMap c, std::string kind, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  if (al_equal(kind, "hw-probe")) {
    if (!(al_truthy(al_get(c, "rt-mode")))) {
      return std::make_tuple(xct_viol(
        c,
        al_cat(where, ": privileged HW probe ", name, " forbidden outside --ct-rt (fail closed)")
      ), xct_top(), nullptr);
    } else {
      return std::make_tuple(xct_need_pub(c, xct_arg(args, int64_t{0}), al_cat("argument passed to ", name), where), xct_pub(), true);
    }
  } else if (al_equal(kind, "zc-ecb-hw")) {
    if (!(al_truthy(al_get(c, "rt-mode")))) {
      return std::make_tuple(xct_viol(
        c,
        al_cat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
      ), xct_sec(), nullptr);
    } else {
      const auto [c2, r] = xct_rt_zc_ecb_hw(c, name, args, where);
      return std::make_tuple(c2, r, true);
    }
  } else if (al_equal(kind, "zc-gcm-hw") || al_equal(kind, "zc-cc-hw")) {
    if (!(al_truthy(al_get(c, "rt-mode")))) {
      return std::make_tuple(xct_viol(
        c,
        al_cat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
      ), xct_sec(), nullptr);
    } else {
      const auto [c2, r] = xct_rt_zc_aead_hw(c, al_equal(kind, "zc-gcm-hw"), name, args, where);
      return std::make_tuple(c2, r, true);
    }
  } else if (al_equal(kind, "zc-cc-blk-hw") || al_equal(kind, "zc-cc-xor-hw")) {
    if (!(al_truthy(al_get(c, "rt-mode")))) {
      return std::make_tuple(xct_viol(
        c,
        al_cat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
      ), xct_sec(), nullptr);
    } else {
      const auto [c2, r] = xct_rt_zc_cc_hw(c, al_equal(kind, "zc-cc-xor-hw"), name, args, where);
      return std::make_tuple(c2, r, true);
    }
  } else if (al_equal(kind, "zc-shani")) {
    if (!(al_truthy(al_get(c, "rt-mode")))) {
      return std::make_tuple(xct_viol(
        c,
        al_cat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
      ), xct_sec(), nullptr);
    } else {
      const auto [c2, r] = xct_rt_zc_shani(c, name, args, where);
      return std::make_tuple(c2, r, true);
    }
  } else if (al_equal(kind, "zc-ffi")) {
    const auto [c2, r] = xct_rt_zc_ffi(c, name, args, where);
    return std::make_tuple(c2, r, true);
  } else if (al_equal(kind, "hkdf")) {
    const auto [c2, r] = xct_rt_hkdf(c, name, args, site, where);
    return std::make_tuple(c2, r, true);
  } else if (al_equal(kind, "wl-crypto")) {
    const auto [c2, r] = xct_rt_wl_crypto(c, name, args, site, where);
    return std::make_tuple(c2, r, true);
  } else if (al_equal(kind, "sslot-ecb")) {
    const auto [c2, r] = xct_rt_sslot_ecb(c, name, args, site, where);
    return std::make_tuple(c2, r, true);
  } else if (al_equal(kind, "sslot-ecb-word")) {
    const auto [c2, r] = xct_rt_sslot_ecb_word(c, name, args, where);
    return std::make_tuple(c2, r, true);
  } else {
    const auto [c2, r] = xct_rt_sslot_ecb_into(c, name, args, site, where);
    return std::make_tuple(c2, r, true);
  }
}

/// Validate exact AIR-L operand count before Level A dispatches native HKDF, wireless crypto, SecretSlot-ECB, or `rt_ffi_zc_*`.
[[nodiscard]] std::optional<std::string> xct_rt_air_arity_err(std::string name, int64_t got) {
  const auto want = [&]() -> AlVal {
    if (al_equal(name, "rt_b_bytes_hmac_sha384_init")) {
      return int64_t{1};
    } else if (al_equal(name, "rt_b_bytes_hmac_sha384_mac")) {
      return int64_t{2};
    } else if (al_equal(name, "rt_b_bytes_aes128_ccm_star_seal") ||
      al_equal(name, "rt_b_bytes_aes128_ccm_star_open")) {
      return int64_t{5};
    } else if (al_equal(name, "rt_b_bytes_hkdf_sha256_expand")) {
      return int64_t{3};
    } else if (al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label")) {
      return int64_t{4};
    } else if (al_equal(name, "rt_b_secret_slot_aes128_ecb") ||
      al_equal(name, "rt_b_secret_slot_aes256_ecb")) {
      return int64_t{2};
    } else if (al_equal(name, "rt_b_secret_slot_aes128_ecb_into") ||
      al_equal(name, "rt_fbip_secret_slot_aes128_ecb_into") ||
      al_equal(name, "rt_b_secret_slot_aes256_ecb_into") ||
      al_equal(name, "rt_fbip_secret_slot_aes256_ecb_into")) {
      return int64_t{4};
    } else if (al_equal(name, "rt_b_secret_slot_aes128_hp_mask5")) {
      return int64_t{3};
    } else if (al_truthy(xav_rt_ffi_zc_public_p(name))) {
      return xct_zc_ffi_arity(name);
    } else {
      return int64_t{-1};
    }
  }();
  if ((want >= int64_t{0}) && (!(got == want))) {
    return al_cat("arity mismatch for ", name, " (expected ", al_str(want), ", got ", al_str(got), ", fail closed)");
  } else {
    return std::nullopt;
  }
}

/// CT summary for pure native `bytes-hmac-sha384-{init,mac}` (1/2 args) & `bytes-aes128-ccm-star-{seal,open}` (5 args).
/// Requires all string pointers, string lengths, and tag-len public; joins content taints into the fresh output string.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_wl_crypto(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  if (al_equal(name, "rt_b_bytes_hmac_sha384_init")) {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto c1 = xct_need_pub(c, a0, al_cat("key pointer passed to ", name), where);
    const auto [ms, _mfx] = xct_rg_read_meta(c1, xct_base_ids(a0));
    const auto [cs, _cfx] = xct_rg_read_loop(c1, xct_base_ids(a0), int64_t{16}, nullptr, true);
    return std::make_tuple(xct_rg_put(
      al_if(al_truthy(ms), [&]() { return xct_viol(c1, al_cat(where, ": secret key length passed to ", name)); }, [&]() { return c1; }),
      site,
      nullptr,
      cs,
      nullptr,
      "str"
    ), xct_with_ln(xct_ptr_av(site, "str"), al_put(AlMap{}, int64_t{128}, true)));
  } else if (al_equal(name, "rt_b_bytes_hmac_sha384_mac")) {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto c1 = xct_need_pub(
      xct_need_pub(c, a0, al_cat("midstate pointer passed to ", name), where),
      a1,
      al_cat("message pointer passed to ", name),
      where
    );
    const auto [ms0, _mf0] = xct_rg_read_meta(c1, xct_base_ids(a0));
    const auto [ms1, _mf1] = xct_rg_read_meta(c1, xct_base_ids(a1));
    const auto [cs0, _cf0] = xct_rg_read_loop(c1, xct_base_ids(a0), int64_t{16}, nullptr, true);
    const auto [cs1, _cf1] = xct_rg_read_loop(c1, xct_base_ids(a1), int64_t{16}, nullptr, true);
    const auto c2 = al_if(al_truthy(ms0), [&]() { return xct_viol(c1, al_cat(where, ": secret midstate length passed to ", name)); }, [&]() { return c1; });
    const auto c3 = al_if(al_truthy(ms1), [&]() { return xct_viol(c2, al_cat(where, ": secret message length passed to ", name)); }, [&]() { return c2; });
    return std::make_tuple(xct_rg_put(
      c3,
      site,
      nullptr,
      al_or(cs0, [&]() -> AlVal { return cs1; }),
      nullptr,
      "str"
    ), xct_with_ln(xct_ptr_av(site, "str"), al_put(AlMap{}, int64_t{48}, true)));
  } else {
    const auto opn = al_equal(name, "rt_b_bytes_aes128_ccm_star_open");
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto a2 = xct_arg(args, int64_t{2});
    const auto a3 = xct_arg(args, int64_t{3});
    const auto a4 = xct_arg(args, int64_t{4});
    const auto c1 = xct_need_pub(
      xct_need_pub(
        xct_need_pub(
          xct_need_pub(
            xct_need_pub(c, a0, al_cat("key pointer passed to ", name), where),
            a1,
            al_cat("nonce pointer passed to ", name),
            where
          ),
          a2,
          al_cat("aad pointer passed to ", name),
          where
        ),
        a3,
        al_cat((al_truthy(opn) ? "ciphertext" : "plaintext"), " pointer passed to ", name),
        where
      ),
      a4,
      al_cat("tag-len passed to ", name),
      where
    );
    const auto i0 = xct_base_ids(a0);
    const auto i1 = xct_base_ids(a1);
    const auto i2 = xct_base_ids(a2);
    const auto i3 = xct_base_ids(a3);
    const auto tknown = al_and(
      xct_known_p(a4),
      [&]() -> AlVal {
        return (((xct_ko(a4) & int64_t{7}) == int64_t{0}) &&
          (al_shr(xct_ko(a4), int64_t{3}) >= int64_t{0}) &&
          (al_shr(xct_ko(a4), int64_t{3}) <= int64_t{16}));
      }
    );
    const auto tv = al_if(al_truthy(tknown), [&]() { return al_shr(xct_ko(a4), int64_t{3}); }, [&]() { return int64_t{0}; });
    const auto ln = [&]() -> AlVal {
      if ((!al_truthy(opn)) && al_truthy(tknown) && (!al_is_null(xct_ln(a3)))) {
        return al_map_fold([=](auto m, int64_t n, [[maybe_unused]] auto _v) -> AlVal {
          return al_put(m, al_fx_add(n, tv), true);
        }, AlMap{}, xct_ln(a3));
      } else {
        return nullptr;
      }
    }();
    const auto [ms0, _mf0] = xct_rg_read_meta(c1, i0);
    const auto [ms1, _mf1] = xct_rg_read_meta(c1, i1);
    const auto [ms2, _mf2] = xct_rg_read_meta(c1, i2);
    const auto [ms3, _mf3] = xct_rg_read_meta(c1, i3);
    const auto [cs0, _cf0] = xct_rg_read_loop(c1, i0, int64_t{16}, nullptr, true);
    const auto [cs1, _cf1] = xct_rg_read_loop(c1, i1, int64_t{16}, nullptr, true);
    const auto [cs2, _cf2] = xct_rg_read_loop(c1, i2, int64_t{16}, nullptr, true);
    const auto [cs3, _cf3] = xct_rg_read_loop(c1, i3, int64_t{16}, nullptr, true);
    const auto ms = al_or(
      ms0,
      [&]() -> AlVal {
        return al_or(ms1, [&]() -> AlVal { return al_or(ms2, [&]() -> AlVal { return ms3; }); });
      }
    );
    const auto cs = al_or(
      cs0,
      [&]() -> AlVal {
        return al_or(cs1, [&]() -> AlVal { return al_or(cs2, [&]() -> AlVal { return cs3; }); });
      }
    );
    const auto c2 = xct_rg_put(
      al_if(al_truthy(ms), [&]() { return xct_viol(c1, al_cat(where, ": secret string length passed to ", name)); }, [&]() { return c1; }),
      site,
      nullptr,
      cs,
      nullptr,
      "str"
    );
    const auto ret = [&]() -> AlVal {
      if (!al_truthy(opn)) {
        return xct_with_ln(xct_ptr_av(site, "str"), ln);
      } else if (al_truthy(tknown) && (tv == int64_t{0})) {
        return xct_with_ln(xct_ptr_av(site, "str"), xct_ln(a3));
      } else {
        return xct_join(xct_ptr_av(site, "str"), al_put(xct_const(int64_t{7}), int64_t{0}, cs));
      }
    }();
    return std::make_tuple(c2, ret);
  }
}

/// Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
/// public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_ffi(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  const auto n = xct_zc_ffi_arity(name);
  const auto enough_p = (xav_list_len(args) >= n);
  const auto c1 = al_if((!al_truthy(enough_p)), [&]() { return xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")); }, [&]() { return xct_rt_zc_ffi_chk(c, args, int64_t{0}, n, name, where); });
  const auto has_tc = xcb_zc_ffi_out_has_tc_p(name, args);
  const auto disj = al_and(
    enough_p,
    [&]() -> AlVal {
      return ((!al_truthy(has_tc)) && xcb_zc_ffi_disjoint_p(c1, name, args));
    }
  );
  const auto keep_ctx = al_if(al_truthy(enough_p), [&]() { return xct_zc_ffi_keep_ctx_id(c1, name, args, al_truthy(disj)); }, [&]() { return nullptr; });
  const auto c2 = xct_zc_ffi_taint_mem(c1, al_truthy(disj), keep_ctx);
  const auto open_p = al_or(
    xav_str_ends_with_p(name, "_open"),
    [&]() -> AlVal {
      return xav_str_ends_with_p(name, "_open_noclobb");
    }
  );
  const auto sec_ret = al_and(open_p, [&]() -> AlVal { return (!(al_truthy(xct_declass_p(c, al_get(c, "fn"))))); });
  return std::make_tuple(c2, xct_fixnum_av(sec_ret));
}

/// CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_hkdf(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  const auto lbl_p = al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label");
  const auto want = (al_truthy(lbl_p) ? int64_t{4} : int64_t{3});
  if (xav_list_len(args) < want) {
    return std::make_tuple(xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")), xct_top());
  } else {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto a2 = xct_arg(args, int64_t{2});
    const auto a3 = al_if(al_truthy(lbl_p), [&]() { return xct_arg(args, int64_t{3}); }, [&]() { return nullptr; });
    const auto c1 = xct_need_pub(
      xct_need_pub(
        xct_need_pub(c, a0, al_cat("secret pointer passed to ", name), where),
        a1,
        al_cat("info/label pointer passed to ", name),
        where
      ),
      a2,
      al_cat((al_truthy(lbl_p) ? "context pointer" : "output length"), " passed to ", name),
      where
    );
    const auto c2 = al_if(al_truthy(lbl_p), [&]() { return xct_need_pub(c1, a3, al_cat("output length passed to ", name), where); }, [&]() { return c1; });
    const auto ids0 = al_append(xct_base_ids(a0), xct_base_ids(a1));
    const auto ids = al_if(al_truthy(lbl_p), [&]() { return al_append(ids0, xct_base_ids(a2)); }, [&]() { return ids0; });
    const auto ol = al_if(al_truthy(lbl_p), [&]() { return a3; }, [&]() { return a2; });
    const auto ln = [&]() -> AlVal {
      if (al_truthy(xct_known_p(ol)) &&
        ((xct_ko(ol) & int64_t{7}) == int64_t{0}) &&
        (al_shr(xct_ko(ol), int64_t{3}) >= int64_t{0}) &&
        (al_shr(xct_ko(ol), int64_t{3}) <= int64_t{8160})) {
        return al_put(AlMap{}, al_shr(xct_ko(ol), int64_t{3}), true);
      } else {
        return nullptr;
      }
    }();
    const auto [ms, _mfx] = xct_rg_read_meta(c2, ids);
    const auto [cs, _cfx] = xct_rg_read_loop(c2, ids, int64_t{16}, nullptr, true);
    return std::make_tuple(xct_rg_put(
      al_if(al_truthy(ms), [&]() { return xct_viol(c2, al_cat(where, ": secret string length passed to ", name)); }, [&]() { return c2; }),
      site,
      nullptr,
      cs,
      nullptr,
      "str"
    ), xct_with_ln(xct_ptr_av(site, "str"), ln));
  }
}

/// CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  if (xav_list_len(args) < int64_t{2}) {
    return std::make_tuple(xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")), xct_top());
  } else {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto c1 = xct_need_pub(
      xct_need_pub(c, a0, al_cat("handle passed to ", name), where),
      a1,
      al_cat("block pointer passed to ", name),
      where
    );
    const auto [ms, _mfx] = xct_rg_read_meta(c1, xct_base_ids(a1));
    const auto c2 = al_if(al_truthy(ms), [&]() { return xct_viol(c1, al_cat(where, ": secret block length passed to ", name)); }, [&]() { return c1; });
    return std::make_tuple(xct_rg_put(c2, site, nullptr, true, nullptr, "str"), xct_with_ln(xct_ptr_av(site, "str"), al_put(AlMap{}, int64_t{16}, true)));
  }
}

/// CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
/// Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb_into(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string site, std::string where) {
  if (xav_list_len(args) < int64_t{4}) {
    return std::make_tuple(xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")), xct_top());
  } else {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto a2 = xct_arg(args, int64_t{2});
    const auto a3 = xct_arg(args, int64_t{3});
    const auto c1 = xct_need_pub(
      xct_need_pub(
        xct_need_pub(
          xct_need_pub(c, a0, al_cat("dst pointer passed to ", name), where),
          a1,
          al_cat("handle passed to ", name),
          where
        ),
        a2,
        al_cat("src pointer passed to ", name),
        where
      ),
      a3,
      al_cat("out-len passed to ", name),
      where
    );
    const auto dids = xct_base_ids(a0);
    const auto ids = al_append(dids, xct_base_ids(a2));
    const auto fb = xav_str_starts_with_p(name, "rt_fbip_");
    const auto c2 = al_if(al_truthy(xct_rg_meta_sec_p(c1, ids, nullptr)), [&]() { return xct_viol(c1, al_cat(where, ": secret length passed to ", name)); }, [&]() { return c1; });
    const auto c3 = al_if(al_truthy(fb), [&]() { return xct_rg_write_loop(c2, dids, int64_t{16}, true, nullptr); }, [&]() { return c2; });
    const auto c4 = xct_rg_put(c3, site, nullptr, true, nullptr, "i64vec");
    const auto rs = al_if(al_truthy(fb), [&]() { return xct_rs_union(al_put(AlMap{}, site, true), xct_mem_rs(a0)); }, [&]() { return al_put(AlMap{}, site, true); });
    return std::make_tuple(c4, xct_with_ln(xct_with_rs(xct_ptr_av(site, "i64vec"), rs, nullptr), xct_ln(a0)));
  }
}

/// CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
/// Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_sslot_ecb_word(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  if (!(al_equal(name, "rt_b_secret_slot_aes128_hp_mask5"))) {
    return std::make_tuple(xct_viol(
      c,
      al_cat(where, ": ", name, " is not constant-time (secret-dependent boxing, fail closed)")
    ), xct_top());
  } else if (xav_list_len(args) < int64_t{3}) {
    return std::make_tuple(xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")), xct_top());
  } else {
    const auto a0 = xct_arg(args, int64_t{0});
    const auto a1 = xct_arg(args, int64_t{1});
    const auto a2 = xct_arg(args, int64_t{2});
    const auto c1 = xct_need_pub(
      xct_need_pub(
        xct_need_pub(c, a0, al_cat("handle passed to ", name), where),
        a1,
        al_cat("src pointer passed to ", name),
        where
      ),
      a2,
      al_cat("offset passed to ", name),
      where
    );
    const auto c2 = al_if(al_truthy(xct_rg_meta_sec_p(c1, xct_base_ids(a1), nullptr)), [&]() { return xct_viol(c1, al_cat(where, ": secret length passed to ", name)); }, [&]() { return c1; });
    return std::make_tuple(c2, xct_fixnum_av(true));
  }
}

/// True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`).
// local
[[nodiscard]] bool xct_zc_ffi_ctx_read_p(std::string name) {
  return (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_seal")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_open")) ||
    al_truthy(xav_str_ends_with_p(name, "_ctx_open_noclobb")));
}

/// True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
// local
[[nodiscard]] bool xct_zc_ffi_ptr_pos_p(int64_t n, int64_t i) {
  if ((n == int64_t{7}) || (n == int64_t{9})) {
    return ((i == int64_t{0}) || ((i >= int64_t{3}) && ((i & int64_t{1}) == int64_t{1})));
  } else if ((n & int64_t{1}) == int64_t{1}) {
    return ((i == int64_t{0}) || ((i & int64_t{1}) == int64_t{1}));
  } else {
    return ((i & int64_t{1}) == int64_t{0});
  }
}

/// Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
/// no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
// local
[[nodiscard]] XaiCfgMap xct_rt_zc_ffi_chk(XaiCfgMap c, std::vector<AlVal> args, int64_t i, int64_t n, std::string name, std::string where) {
  if (i >= n) {
    return c;
  } else {
    const auto v = xct_arg(args, i);
    const auto c1 = xct_need_pub(c, v, al_cat("argument #", al_str(i), " passed to ", name), where);
    const auto ctx_rd = ((i == int64_t{0}) && xct_zc_ffi_ctx_read_p(name));
    const auto c2 = [&]() -> AlVal {
      if (!al_is_null(xct_so(v))) {
        return xct_viol(
          c1,
          al_cat(where, ": raw stack pointer argument #", al_str(i), " passed to ", name, " (fail closed)")
        );
      } else if (al_truthy(xca_tc_p(v))) {
        return xct_viol(
          c1,
          al_cat(where, ": TCB pointer argument #", al_str(i), " passed to ", name, " (fail closed)")
        );
      } else if (al_truthy(ctx_rd) &&
        al_truthy(xct_reach_secret_p(c1, v)) &&
        (!(xct_zc_rawbuf_hdr_pub_p(c1, v)))) {
        return xct_viol(
          c1,
          al_cat(where, ": secret context header argument #0 passed to ", name, " (fail closed)")
        );
      } else if (al_truthy(xct_reach_secret_p(c1, v)) &&
        (!(xct_zc_ffi_ptr_pos_p(n, i) && xct_zc_rawbuf_ptr_p(c1, v)))) {
        return xct_viol(
          c1,
          al_cat(where, ": argument #", al_str(i), " reaching secret heap data passed to ", name, " (fail closed)")
        );
      } else {
        return c1;
      }
    }();
    return xct_rt_zc_ffi_chk(c2, args, al_fx_add(i, int64_t{1}), n, name, where);
  }
}

/// Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8).
[[nodiscard]] int64_t xcb_rt_extra_arg_n(std::string name, std::string arch) {
  const auto kind = xct_rt_kind(name);
  const auto nreg = xcb_nreg(arch);
  if (al_equal(kind, "sslot-quic-seal")) {
    if (nreg < int64_t{8}) {
      return al_fx_sub(int64_t{8}, nreg);
    } else {
      return int64_t{0};
    }
  } else if (al_equal(kind, "argon2-fill") ||
    al_equal(kind, "sslot-seal-into") ||
    al_equal(kind, "sslot-open-into") ||
    al_equal(kind, "sslot-quic-open")) {
    if (nreg < int64_t{7}) {
      return al_fx_sub(int64_t{7}, nreg);
    } else {
      return int64_t{0};
    }
  } else if (al_equal(kind, "zc-ffi")) {
    const auto na = xct_zc_ffi_arity(name);
    if (na > nreg) {
      return al_fx_sub(na, nreg);
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// Accumulate `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`) in reverse, then append onto `base`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_rt_load_extra_rev(XaiCfgMap c, auto st, int64_t i, int64_t k, std::string where, std::vector<AlVal> rev) {
  if (i >= k) {
    return std::make_tuple(c, al_reverse(rev));
  } else {
    const auto [c1, v] = xcb_tc_path_load(c, st, al_fx_add(int64_t{512}, al_fx_mul(int64_t{8}, i)), where);
    return xcb_rt_load_extra_rev(c1, st, al_fx_add(i, int64_t{1}), k, where, al_cons(v, rev));
  }
}

/// Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc` in O(k): `(values c args)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_rt_load_extra(XaiCfgMap c, auto st, int64_t i, int64_t k, std::string where, std::vector<AlVal> acc) {
  const auto [c1, ex] = xcb_rt_load_extra_rev(c, st, i, k, where, {});
  return std::make_tuple(c1, xav_append_fast(acc, ex));
}

/// Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order.
// local
[[nodiscard]] std::vector<AlVal> xcb_scan_alloca_blks(auto bs, auto acc) {
  if (al_is_null(bs)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(bs);
    if (al_is_pair(b) &&
      al_equal(xav_air_id(al_head(b)), "block") &&
      (xav_list_len(b) >= int64_t{4})) {
      return xcb_scan_alloca_blks(
        al_tail(bs),
        xcb_scan_alloca_insts(al_tail(al_tail(al_tail(b))), acc)
      );
    } else {
      return xcb_scan_alloca_blks(al_tail(bs), acc);
    }
  }
}

/// Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`.
// local
[[nodiscard]] std::vector<AlVal> xcb_scan_alloca_insts(auto forms, auto acc) {
  if (!al_is_pair(forms)) {
    return al_narrow<std::vector<AlVal>>(acc);
  } else {
    const auto [ok, p, _err] = xav_air_parse_inst(al_head(forms));
    if (al_truthy(ok) &&
      al_equal(al_nth(int64_t{1}, p), "l.alloca") &&
      al_is_pair(al_nth(int64_t{2}, p))) {
      const auto n = xct_imm(al_head(al_nth(int64_t{2}, p)));
      if ((!al_is_null(n)) && (n > int64_t{0})) {
        return xcb_scan_alloca_insts(
          al_tail(forms),
          al_cons(al_cons(n, (al_fx_add(n, int64_t{15}) & int64_t{-16})), acc)
        );
      } else {
        return xcb_scan_alloca_insts(al_tail(forms), acc);
      }
    } else {
      return xcb_scan_alloca_insts(al_tail(forms), acc);
    }
  }
}

/// True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
/// `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
// local
[[nodiscard]] bool xcb_has_tier2_call_blks(auto bs, XctAmap afns) {
  if (al_is_null(bs)) {
    return false;
  } else if (al_is_pair(al_head(bs)) &&
    al_equal(xav_air_id(al_head(al_head(bs))), "block") &&
    (xav_list_len(al_head(bs)) >= int64_t{4}) &&
    al_truthy([&]() -> AlVal {
      const auto b0 = al_tail(al_tail(al_tail(al_head(bs))));
      const auto body = [&]() -> AlVal {
        if (al_is_pair(b0) &&
          al_is_pair(al_head(b0)) &&
          al_equal(xav_air_id(al_head(al_head(b0))), "attrs")) {
          return al_tail(b0);
        } else {
          return b0;
        }
      }();
      return xcb_has_tier2_call_insts(body, afns);
    }())) {
    return true;
  } else {
    return xcb_has_tier2_call_blks(al_tail(bs), afns);
  }
}

/// Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout.
// local
[[nodiscard]] bool xcb_has_tier2_call_insts(auto forms, XctAmap afns) {
  if (!al_is_pair(forms)) {
    return false;
  } else {
    const auto [ok, p, _err] = xav_air_parse_inst(al_head(forms));
    const auto op = al_if(al_truthy(ok), [&]() { return al_nth(int64_t{1}, p); }, [&]() { return ""; });
    const auto is_c = al_and(
      ok,
      [&]() -> AlVal {
        return (al_equal(op, "call") ||
          al_equal(op, "call.u") ||
          al_equal(op, "tailcall") ||
          al_equal(op, "tailcall.u"));
      }
    );
    const auto t2 = al_and(
      is_c,
      [&]() -> AlVal {
        return al_or(
          xav_list_any_p(
            [=](auto cl) -> bool {
              return (al_is_pair(cl) &&
                ((al_equal(xav_air_id(al_head(cl)), "attr") &&
                    (xav_list_len(cl) >= int64_t{3}) &&
                    al_equal(xav_air_id(al_nth(int64_t{1}, cl)), "abi") &&
                    al_truthy(xav_t2_conv_has_p(al_nth(int64_t{2}, cl), "raw-f64-v2"))) ||
                  (al_equal(xav_air_id(al_head(cl)), "attrs") &&
                    al_truthy(xav_t2_conv_has_p(al_tail(cl), "raw-f64-v2")))));
            },
            al_nth(int64_t{3}, p)
          ),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto nm = al_if(al_is_pair(al_nth(int64_t{2}, p)), [&]() { return xct_sym_name(al_head(al_nth(int64_t{2}, p))); }, [&]() { return nullptr; });
              const auto cf = al_if(al_is_null(nm), [&]() { return nullptr; }, [&]() { return al_get(afns, nm); });
              return al_and(
                al_is_pair(cf),
                [&]() -> AlVal {
                  return xav_list_any_p(
                    [=](auto it) -> bool {
                      return (al_is_pair(it) &&
                        al_equal(xav_air_id(al_head(it)), "attrs") &&
                        al_truthy(xav_t2_conv_has_p(al_tail(it), "raw-f64-v2")));
                    },
                    cf
                  );
                }
              );
            }();
          }
        );
      }
    );
    if (al_truthy(t2)) {
      return true;
    } else {
      return xcb_has_tier2_call_insts(al_tail(forms), afns);
    }
  }
}

/// Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
/// alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
// local
[[nodiscard]] int64_t xcb_prol_start(auto iv, bool a64_p) {
  const auto n = al_len(iv);
  const auto i0 = al_if((n > int64_t{0}), [&]() { return al_at_c<0>(iv); }, [&]() { return nullptr; });
  const auto has_al = al_and(
    al_is_pair(i0),
    [&]() -> AlVal {
      return al_and(
        (n > int64_t{1}),
        [&]() -> AlVal {
          return (a64_p ? al_eq(al_head(i0), al_sym("align32")) : (al_is_int(al_head(i0)) && ((al_head(i0) == int64_t{191}) || (al_head(i0) == int64_t{267}))));
        }
      );
    }
  );
  const auto eidx = (al_truthy(has_al) ? int64_t{1} : int64_t{0});
  const auto eins = al_if((eidx < n), [&]() { return al_at(iv, eidx); }, [&]() { return nullptr; });
  const auto eok = al_and(
    al_is_pair(eins),
    [&]() -> AlVal {
      return al_and(
        (xav_list_len(eins) == int64_t{2}),
        [&]() -> AlVal {
          return (a64_p ? al_eq(al_head(eins), al_sym("lbl")) : (al_is_int(al_head(eins)) && (al_head(eins) == int64_t{0})));
        }
      );
    }
  );
  if (!al_truthy(eok)) {
    return int64_t{-1};
  } else {
    return xcb_prol_skip_align(
      iv,
      al_fx_add(eidx, int64_t{1}),
      al_fx_add(eidx, int64_t{6}),
      n,
      a64_p
    );
  }
}

/// Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`).
// local
[[nodiscard]] int64_t xcb_prol_skip_align(auto iv, int64_t i, int64_t lim, int64_t n, bool a64_p) {
  if ((i >= n) || (i >= lim)) {
    return i;
  } else {
    const auto ins = al_at(iv, i);
    if (al_is_pair(ins) &&
      al_truthy([&]() -> AlVal {
        if (a64_p) {
          return (al_eq(al_head(ins), al_sym("align32")) ||
            al_eq(al_head(ins), al_sym("align16")) ||
            al_eq(al_head(ins), al_sym("align")));
        } else {
          return (al_is_int(al_head(ins)) &&
            ((al_head(ins) == int64_t{51}) ||
              (al_head(ins) == int64_t{191}) ||
              (al_head(ins) == int64_t{267})));
        }
      }())) {
      return xcb_prol_skip_align(iv, al_fx_add(i, int64_t{1}), lim, n, a64_p);
    } else {
      return i;
    }
  }
}

/// Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
/// reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
// local
[[nodiscard]] int64_t xcb_prol_frame_sz(auto iv, bool a64_p) {
  const auto n = al_len(iv);
  const auto p = xcb_prol_start(iv, a64_p);
  if ((p < int64_t{0}) || (al_fx_sub(n, p) < int64_t{2})) {
    return int64_t{-1};
  } else if (a64_p) {
    const auto s1 = al_at(iv, p);
    const auto s2 = al_at(iv, al_fx_add(p, int64_t{1}));
    if (al_is_pair(s1) &&
      (xav_list_len(s1) == int64_t{5}) &&
      al_eq(al_head(s1), al_sym("stp-pre")) &&
      al_equal(al_nth(int64_t{1}, s1), int64_t{29}) &&
      al_equal(al_nth(int64_t{2}, s1), int64_t{30}) &&
      al_equal(al_nth(int64_t{3}, s1), int64_t{31}) &&
      al_equal(al_nth(int64_t{4}, s1), int64_t{-2}) &&
      al_is_pair(s2) &&
      (xav_list_len(s2) == int64_t{3}) &&
      al_eq(al_head(s2), al_sym("mov-rr")) &&
      al_equal(al_nth(int64_t{1}, s2), int64_t{29}) &&
      al_equal(al_nth(int64_t{2}, s2), int64_t{31})) {
      return xcb_prol_a64_loop(iv, al_fx_add(p, int64_t{2}), al_fx_add(p, int64_t{8}), n, int64_t{0});
    } else {
      return int64_t{-1};
    }
  } else {
    const auto s1 = al_at(iv, p);
    const auto s2 = al_at(iv, al_fx_add(p, int64_t{1}));
    if (al_is_pair(s1) &&
      (xav_list_len(s1) == int64_t{2}) &&
      al_equal(al_nth(int64_t{0}, s1), int64_t{18}) &&
      al_equal(al_nth(int64_t{1}, s1), int64_t{5}) &&
      al_is_pair(s2) &&
      (xav_list_len(s2) == int64_t{3}) &&
      al_equal(al_nth(int64_t{0}, s2), int64_t{1}) &&
      al_equal(al_nth(int64_t{1}, s2), int64_t{5}) &&
      al_equal(al_nth(int64_t{2}, s2), int64_t{4})) {
      return xcb_prol_x64_loop(iv, al_fx_add(p, int64_t{2}), al_fx_add(p, int64_t{8}), n, int64_t{0});
    } else {
      return int64_t{-1};
    }
  }
}

/// Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`.
// local
[[nodiscard]] int64_t xcb_prol_x64_loop(auto iv, int64_t i, int64_t lim, int64_t n, int64_t acc) {
  if ((i >= n) || (i > lim)) {
    return acc;
  } else {
    const auto ins = al_at(iv, i);
    if (al_is_pair(ins) &&
      al_equal(al_nth(int64_t{0}, ins), int64_t{20}) &&
      (xav_list_len(ins) == int64_t{2})) {
      return xcb_prol_x64_loop(iv, al_fx_add(i, int64_t{1}), lim, n, al_fx_add(acc, int64_t{8}));
    } else if (al_is_pair(ins) &&
      al_equal(al_nth(int64_t{0}, ins), int64_t{12}) &&
      (xav_list_len(ins) == int64_t{3}) &&
      al_equal(al_nth(int64_t{1}, ins), int64_t{4}) &&
      al_is_int(al_nth(int64_t{2}, ins)) &&
      (al_nth(int64_t{2}, ins) >= int64_t{0})) {
      return xcb_prol_x64_loop(
        iv,
        al_fx_add(i, int64_t{1}),
        lim,
        n,
        al_fx_add(acc, al_nth(int64_t{2}, ins))
      );
    } else {
      return acc;
    }
  }
}

/// Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`.
// local
[[nodiscard]] int64_t xcb_prol_a64_loop(auto iv, int64_t i, int64_t lim, int64_t n, int64_t acc) {
  if ((i >= n) || (i > lim)) {
    return acc;
  } else {
    const auto ins = al_at(iv, i);
    if (al_is_pair(ins) &&
      al_eq(al_head(ins), al_sym("sub-i")) &&
      (xav_list_len(ins) == int64_t{4}) &&
      al_equal(al_nth(int64_t{1}, ins), int64_t{31}) &&
      al_equal(al_nth(int64_t{2}, ins), int64_t{31}) &&
      al_is_int(al_nth(int64_t{3}, ins)) &&
      (al_nth(int64_t{3}, ins) >= int64_t{0})) {
      return xcb_prol_a64_loop(
        iv,
        al_fx_add(i, int64_t{1}),
        lim,
        n,
        al_fx_add(acc, al_nth(int64_t{3}, ins))
      );
    } else if (al_is_pair(ins) &&
      al_eq(al_head(ins), al_sym("sub-i12")) &&
      (xav_list_len(ins) == int64_t{4}) &&
      al_equal(al_nth(int64_t{1}, ins), int64_t{31}) &&
      al_equal(al_nth(int64_t{2}, ins), int64_t{31}) &&
      al_is_int(al_nth(int64_t{3}, ins)) &&
      (al_nth(int64_t{3}, ins) >= int64_t{0})) {
      return xcb_prol_a64_loop(
        iv,
        al_fx_add(i, int64_t{1}),
        lim,
        n,
        al_fx_add(acc, al_fx_mul(al_nth(int64_t{3}, ins), int64_t{4096}))
      );
    } else {
      return acc;
    }
  }
}

/// Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
/// verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
/// exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xcb_build_alloca_map(XaiCfgMap c, std::string lbl, int64_t tot, auto iv) {
  if (!(al_truthy(al_get(c, "rt-mode")))) {
    return std::make_tuple(nullptr, nullptr, nullptr);
  } else {
    const auto fname = al_get(al_get(c, "mnames"), lbl);
    const auto afns = al_get(c, "afns");
    const auto afn = al_if(al_is_str(fname), [&]() { return al_get(afns, fname); }, [&]() { return nullptr; });
    const auto sizes = al_if((al_is_pair(afn) && (xav_list_len(afn) >= int64_t{4})), [&]() { return xcb_scan_alloca_blks(al_tail(al_tail(al_tail(afn))), nullptr); }, [&]() { return nullptr; });
    if (al_list_empty(sizes)) {
      return std::make_tuple(nullptr, nullptr, nullptr);
    } else {
      const auto a64_p = al_equal(al_get(c, "arch"), "a64");
      const auto prol = xcb_prol_frame_sz(iv, al_truthy(a64_p));
      if ((tot <= int64_t{0}) || (!(prol == tot))) {
        return std::make_tuple(nullptr, nullptr, al_cat("[B] ", fname, ": MIR prologue reservation (", al_str(prol), ") mismatches frame metadata (", al_str(tot), ") for l.alloca partition (fail closed)"));
      } else if (xcb_has_tier2_call_blks(al_tail(al_tail(al_tail(afn))), afns)) {
        return std::make_tuple(nullptr, nullptr, al_cat("[B] ", fname, ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)"));
      } else {
        const auto fp_off = (al_truthy(a64_p) ? int64_t{-16} : int64_t{-8});
        const auto base = al_fx_sub(fp_off, tot);
        const auto [am, atop] = xcb_build_alloca_loop(sizes, base, fp_off, AlMap{});
        if (al_is_null(am)) {
          return std::make_tuple(nullptr, nullptr, al_cat("[B] ", fname, ": l.alloca total size exceeds MIR frame below fp (fail closed)"));
        } else {
          return std::make_tuple(am, atop, nullptr);
        }
      }
    }
  }
}

/// Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_build_alloca_loop(std::vector<AlVal> sizes, int64_t cur, int64_t fp_off, XctAmap m) {
  if (al_list_empty(sizes)) {
    if (cur <= fp_off) {
      return std::make_tuple(m, cur);
    } else {
      return std::make_tuple(nullptr, nullptr);
    }
  } else {
    const auto p = al_head(sizes);
    const auto req = al_head(p);
    const auto stride = al_tail(p);
    return xcb_build_alloca_loop(
      al_tail(sizes),
      al_fx_add(cur, stride),
      fp_off,
      al_put(m, cur, req)
    );
  }
}

/// Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
/// buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
/// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_try_alloca_mat(XaiCfgMap c, auto base, int64_t disp) {
  const auto almap = al_get(c, "almap");
  const auto so = xct_so(base);
  if (al_is_null(almap) || al_is_null(so)) {
    return std::make_tuple(c, nullptr);
  } else {
    const auto eff = xcb_fx_add(so, disp);
    const auto sz = al_if(al_is_null(eff), [&]() { return nullptr; }, [&]() { return al_get(almap, eff); });
    if (al_is_null(sz)) {
      return std::make_tuple(c, nullptr);
    } else {
      const auto fn = al_get(c, "fn");
      const auto id = al_cat("al:", fn, "@", al_str(eff));
      const auto c0 = xct_rg_put(c, id, true, true, nullptr, "obj");
      const auto c1 = al_if(xct_fn_rec_p(c0, fn), [&]() { return xct_fld_kill(c0, id); }, [&]() { return xct_fld_init(c0, id, AlMap{}); });
      const auto c2 = al_put(al_put(c1, "alsz", al_put(al_map_get_or(c1, "alsz", AlMap{}), id, sz)), "alown", al_put(al_map_get_or(c1, "alown", AlMap{}), id, fn));
      return std::make_tuple(c2, xct_with_po(
        xct_mk(
          nullptr,
          int64_t{0},
          int64_t{0},
          nullptr,
          nullptr,
          al_put(AlMap{}, id, true),
          nullptr
        ),
        int64_t{0}
      ));
    }
  }
}

/// Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
/// Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
/// flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
/// conservatively widen across all `al:...` regions and active stack slots.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_alloca_access_check(XaiCfgMap c, XaiStrList ids, auto ab, int64_t ix, auto ixv, int64_t sc, int64_t disp, auto raw_orel, int64_t w) {
  const auto alsz = al_get(c, "alsz");
  if (al_is_null(alsz) ||
    (!(al_truthy(xav_list_any_p(
      [=](std::string id) -> bool {
        return al_has(alsz, id);
      },
      ids
    ))))) {
    return std::make_tuple(nullptr, nullptr);
  } else if ((!al_truthy(fixnump(w))) || (w <= int64_t{0}) || (w > int64_t{65536})) {
    return std::make_tuple("invalid access width on l.alloca region (fail closed)", true);
  } else {
    const auto po = xct_po(ab);
    const auto exact_off = [&]() -> AlVal {
      if ((ix < int64_t{0}) && al_is_int(raw_orel)) {
        return raw_orel;
      } else if ((ix >= int64_t{0}) &&
        al_is_int(po) &&
        (sc >= int64_t{0}) &&
        (sc <= int64_t{1024}) &&
        (!al_is_null(ixv)) &&
        al_truthy(xct_known_p(ixv))) {
        const auto k = xct_ko(ixv);
        const auto p1 = xcb_fx_add(po, disp);
        if (al_is_null(p1) || (k < int64_t{-67108864}) || (k > int64_t{67108864})) {
          return nullptr;
        } else {
          return xcb_fx_add(p1, al_fx_mul(k, sc));
        }
      } else {
        return nullptr;
      }
    }();
    const auto bnd_hi = [&]() -> AlVal {
      if (!al_is_null(exact_off)) {
        return nullptr;
      } else if ((ix < int64_t{0}) &&
        al_is_pair(raw_orel) &&
        al_is_int(al_tail(raw_orel)) &&
        (al_head(raw_orel) >= int64_t{0})) {
        return xcb_fx_add(al_tail(raw_orel), w);
      } else if ((ix >= int64_t{0}) &&
        al_is_int(xct_po_lb(po)) &&
        al_is_int(xct_po_ub(po)) &&
        (sc >= int64_t{0}) &&
        (sc <= int64_t{1024}) &&
        (!al_is_null(ixv)) &&
        al_truthy(xct_nn(ixv)) &&
        al_is_int(xct_max_of(ixv)) &&
        (xct_max_of(ixv) <= int64_t{67108864})) {
        const auto lo1 = xcb_fx_add(xct_po_lb(po), disp);
        const auto hi1 = xcb_fx_add(xct_po_ub(po), disp);
        const auto sw = xcb_fx_add(al_fx_mul(xct_max_of(ixv), sc), w);
        if ((!al_is_null(lo1)) && (lo1 >= int64_t{0}) && (!al_is_null(hi1)) && (!al_is_null(sw))) {
          return xcb_fx_add(hi1, sw);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    return xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, nullptr, false);
  }
}

/// Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_alloca_chk_ids(auto alsz, XaiStrList ids, auto exact_off, auto bnd_hi, int64_t w, auto oerr, bool widen) {
  if (al_is_null(ids)) {
    return std::make_tuple(oerr, widen);
  } else {
    const auto id = al_head(ids);
    const auto sz = al_get(alsz, id);
    if (!al_is_int(sz)) {
      return xcb_alloca_chk_ids(alsz, al_tail(ids), exact_off, bnd_hi, w, oerr, widen);
    } else if (al_is_int(exact_off)) {
      const auto eend = xcb_fx_add(exact_off, w);
      if ((exact_off < int64_t{0}) || al_is_null(eend) || (eend > sz)) {
        return std::make_tuple(al_cat("out-of-bounds access [", al_str(exact_off), "..", al_str(al_if(al_is_null(eend), [&]() { return exact_off; }, [&]() { return eend; })), ") on l.alloca region ", id, " (size ", al_str(sz), ") (fail closed)"), true);
      } else {
        return xcb_alloca_chk_ids(alsz, al_tail(ids), exact_off, bnd_hi, w, oerr, widen);
      }
    } else if (al_is_int(bnd_hi) && (bnd_hi <= sz)) {
      return xcb_alloca_chk_ids(alsz, al_tail(ids), exact_off, bnd_hi, w, oerr, widen);
    } else {
      return xcb_alloca_chk_ids(alsz, al_tail(ids), exact_off, bnd_hi, w, oerr, true);
    }
  }
}

/// Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening).
[[nodiscard]] XaiStrList xcb_alloca_all_ids(XaiCfgMap c, XaiStrList ids) {
  const auto alsz = al_get(c, "alsz");
  if (al_is_null(alsz)) {
    return ids;
  } else {
    return al_append(al_map_keys(alsz), ids);
  }
}

/// True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load).
[[nodiscard]] bool xcb_any_stack_sec_p(auto st) {
  return al_truthy(xav_list_any_p(
    [=](int64_t a) -> bool {
      return al_truthy(xct_s(al_get(al_at_c<2>(st), a)));
    },
    al_map_keys(al_at_c<2>(st))
  ));
}

/// Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers.
[[nodiscard]] std::optional<std::string> xcb_alloca_spill_err(XaiCfgMap c, int64_t off, int64_t w) {
  const auto altop = al_get(c, "altop");
  if (al_is_int(altop) && (off < altop)) {
    return al_cat("direct stack spill [", al_str(off), "..", al_str(al_fx_add(off, w)), ") overlaps l.alloca area below ", al_str(altop), " (fail closed)");
  } else {
    return std::nullopt;
  }
}

/// Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`).
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xcb_step_zc_ops(XaiCfgMap c, auto st, auto ins, int64_t idx) {
  const auto op = al_nth(int64_t{0}, ins);
  const auto al = xav_list_len(ins);
  if ((op == int64_t{54}) || (op == int64_t{55})) {
    if (!(al == int64_t{1})) {
      return std::make_tuple(xct_viol(c, al_cat(xcb_where(c, idx), ": malformed rep movs arity (fail closed)")), st, int64_t{3}, nullptr);
    } else {
      const auto dv = xcb_reg(st, int64_t{7});
      const auto sv = xcb_reg(st, int64_t{6});
      const auto cv = xcb_reg(st, int64_t{1});
      const auto step = ((op == int64_t{55}) ? int64_t{8} : int64_t{1});
      const auto nbytes = [&]() -> AlVal {
        if (al_truthy(xct_known_p(cv)) &&
          (xct_ko(cv) >= int64_t{0}) &&
          (xct_ko(cv) <= int64_t{67108864})) {
          return al_fx_mul(xct_ko(cv), step);
        } else if (al_truthy(xct_nn(cv)) &&
          al_is_int(xct_max_of(cv)) &&
          (xct_max_of(cv) <= int64_t{67108864})) {
          return al_fx_mul(xct_max_of(cv), step);
        } else {
          return nullptr;
        }
      }();
      const auto where = xcb_where(c, idx);
      const auto c1 = xct_need_pub(
        xct_need_pub(
          xct_need_pub(c, dv, "destination pointer in rep movs", where),
          sv,
          "source pointer in rep movs",
          where
        ),
        cv,
        "count in rep movs",
        where
      );
      const auto tc_hit = al_or(xca_tc_p(dv), [&]() -> AlVal { return xca_tc_p(sv); });
      const auto d_ae = xct_zc_buf_alloca_err(c1, dv, nbytes, "destination", "rep movs");
      const auto s_ae = xct_zc_buf_alloca_err(c1, sv, nbytes, "source", "rep movs");
      const auto c2 = [&]() -> AlVal {
        if (al_truthy(tc_hit)) {
          return xct_viol(c1, al_cat(where, ": rep movs through TCB pointer (fail closed)"));
        } else if (!al_is_null(xct_so(dv))) {
          return xct_viol(c1, al_cat(where, ": rep movs into unpartitioned stack frame (fail closed)"));
        } else if (!al_is_null(xct_so(sv))) {
          return xct_viol(c1, al_cat(where, ": rep movs from unpartitioned stack frame (fail closed)"));
        } else if (!al_is_null(d_ae)) {
          return xct_viol(c1, al_cat(where, ": ", d_ae));
        } else if (!al_is_null(s_ae)) {
          return xct_viol(c1, al_cat(where, ": ", s_ae));
        } else {
          return c1;
        }
      }();
      const auto [rs0, _rfx] = xct_rg_read_loop(
        c2,
        al_if(al_is_null(s_ae), [&]() { return xct_base_ids(sv); }, [&]() { return xcb_alloca_all_ids(c2, xct_base_ids(sv)); }),
        nullptr,
        nullptr,
        true
      );
      const auto rs = al_or(rs0, [&]() -> AlVal { return ((!al_is_null(s_ae)) && xcb_any_stack_sec_p(st)); });
      const auto dids0 = xct_base_ids(dv);
      const auto unk_d = al_or(
        tc_hit,
        [&]() -> AlVal {
          return al_or(
            (!al_is_null(d_ae)),
            [&]() -> AlVal {
              return xav_list_any_p(
                [=](std::string id) -> bool {
                  return al_equal(id, "unk");
                },
                dids0
              );
            }
          );
        }
      );
      const auto dids = [&]() -> AlVal {
        if (!al_is_null(d_ae)) {
          return al_cons("unk", xcb_alloca_all_ids(c2, dids0));
        } else if (al_truthy(tc_hit)) {
          return al_cons("unk", dids0);
        } else {
          return dids0;
        }
      }();
      const auto c3 = xct_rg_write_loop(c2, dids, nullptr, rs, nullptr);
      const auto ndv = xct_mk(xct_s(dv), int64_t{0}, int64_t{0}, nullptr, nullptr, xct_mem_rs(dv), nullptr);
      const auto nsv = xct_mk(xct_s(sv), int64_t{0}, int64_t{0}, nullptr, nullptr, xct_mem_rs(sv), nullptr);
      const auto st1 = xcb_set(
        xcb_set(xcb_set(st, int64_t{1}, xct_const(int64_t{0})), int64_t{7}, ndv),
        int64_t{6},
        nsv
      );
      if (al_truthy(unk_d)) {
        const auto [c4, st4] = xcb_unk_store(
          c3,
          st1,
          xct_mk(rs, int64_t{0}, int64_t{0}, nullptr, nullptr, xct_unk_rs(), nullptr)
        );
        return std::make_tuple(c4, st4, int64_t{0}, nullptr);
      } else {
        return std::make_tuple(c3, st1, int64_t{0}, nullptr);
      }
    }
  } else if (op == int64_t{73}) {
    if (!((al == int64_t{4}) &&
      al_truthy(xav_reg_ok_p(al_nth(int64_t{1}, ins))) &&
      al_truthy(xav_i32_ok_p(al_nth(int64_t{2}, ins))) &&
      al_truthy(xav_reg_ok_p(al_nth(int64_t{3}, ins))))) {
      return std::make_tuple(xct_viol(c, al_cat(xcb_where(c, idx), ": invalid operand in lock xchg (fail closed)")), st, int64_t{3}, nullptr);
    } else {
      const auto b = al_nth(int64_t{1}, ins);
      const auto disp = al_nth(int64_t{2}, ins);
      const auto r = al_nth(int64_t{3}, ins);
      const auto [c1, old] = xcb_load(c, st, b, int64_t{-1}, disp, int64_t{8}, nullptr, idx);
      const auto [c2, st2] = xcb_store(c1, st, b, int64_t{-1}, disp, int64_t{8}, xcb_reg(st, r), idx);
      return std::make_tuple(c2, xcb_set_vn(st2, r, old, xcb_fresh(idx)), int64_t{0}, nullptr);
    }
  } else {
    return std::make_tuple(xct_viol(
      c,
      al_cat(xcb_where(c, idx), ": unmodeled MIR opcode ", al_str(op), " (fail closed)")
    ), st, int64_t{3}, nullptr);
  }
}

/// Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_rt_ext_call(XaiCfgMap c, auto st, std::string name, int64_t idx, bool a64_p) {
  const auto where = xcb_where(c, idx);
  const auto args = al_if(a64_p, [&]() { return xca_arg_avs(st); }, [&]() { return xcb_arg_avs(st); });
  const auto [c2, r, handled] = xct_rt_ext_probe_apply(c, name, args, where);
  if (!al_truthy(handled)) {
    return std::make_tuple(c2, nullptr);
  } else if (a64_p) {
    return std::make_tuple(c2, xcb_drop_sv(
      xcb_kill_below_sp(
        xcb_drop_tc_words(
          xcb_set_flags(
            xcb_set(xcb_set(xca_clobber(st, int64_t{0}), int64_t{0}, r), int64_t{30}, xct_pub()),
            true,
            nullptr
          )
        ),
        xca_sp(st)
      )
    ));
  } else {
    const auto st2 = xcb_clobber(
      xcb_clobber(xcb_drop_tc_words(st), int64_t{4039}, int64_t{0}, int64_t{0}),
      int64_t{65535},
      int64_t{16},
      int64_t{0}
    );
    return std::make_tuple(c2, xcb_drop_sv(
      xcb_kill_below_sp(
        xcb_set_flags(xcb_set(st2, int64_t{0}, r), true, nullptr),
        xcb_sp(st2)
      )
    ));
  }
}

