// [Alien pure view (cpp) | 119 fns, 3 structs | 0 effectful]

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
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }

namespace acr_quic_crypto {

// export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

// namespace tls = acr_tls  (import acr_tls)
// namespace tc = acr_tls_crypto  (import acr_tls_crypto)
// namespace asn1 = acr_tls_asn1  (import acr_tls_asn1)
// namespace tpq = acr_tls_pqc  (import acr_tls_pqc)
// namespace w = acr_quic_wire  (import acr_quic_wire)
// namespace res = result  (import result)
// namespace kem = crypto_mlkem  (import crypto_mlkem)
// namespace aesct = crypto_aes_ct  (import crypto_aes_ct)
// namespace pqc = x509_pqc  (import x509_pqc)

/// Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed).
struct QSlotKeys {
  int64_t cipher;
  int64_t sec_slot;
  int64_t key_slot;
  std::string iv;
  int64_t hp_slot;
};

[[nodiscard]] inline QSlotKeys make_qslotkeys(int64_t cipher, int64_t sec_slot, int64_t key_slot, std::string iv, int64_t hp_slot) {
  return QSlotKeys{std::move(cipher), std::move(sec_slot), std::move(key_slot), std::move(iv), std::move(hp_slot)};
}

/// Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys.
struct UnmaskedShort {
  int64_t pn;
  std::string hdr;
  int64_t ct_off;
  int64_t b0;
};

[[nodiscard]] inline UnmaskedShort make_unmaskedshort(int64_t pn, std::string hdr, int64_t ct_off, int64_t b0) {
  return UnmaskedShort{std::move(pn), std::move(hdr), std::move(ct_off), std::move(b0)};
}

/// Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
/// peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
struct TlsChParsed {
  std::string session_id;
  int64_t cipher;
  std::string peer_pub;
  std::string alpn;
  std::string tp;
  int64_t err;
};

[[nodiscard]] inline TlsChParsed make_tlschparsed(std::string session_id, int64_t cipher, std::string peer_pub, std::string alpn, std::string tp, int64_t err) {
  return TlsChParsed{std::move(session_id), std::move(cipher), std::move(peer_pub), std::move(alpn), std::move(tp), std::move(err)};
}

struct QSlotKeys;
struct UnmaskedShort;
struct TlsChParsed;
[[nodiscard]] std::string find_alpn(std::string s, int64_t p, int64_t end, std::string want);
[[nodiscard]] std::optional<std::string> cert_leaf(std::string body);
[[nodiscard]] std::string tls_build_cv(std::string sig);
[[nodiscard]] std::string tls_build_cv_scheme(int64_t scheme, std::string sig);
[[nodiscard]] int64_t sig_ed25519();
[[nodiscard]] int64_t sig_mldsa_for_key(std::string pk);
[[nodiscard]] bool ch_sig_scan(std::string s, int64_t p, int64_t end, int64_t scheme);

/// RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
[[nodiscard]] int64_t cipher_aes_128_gcm() {
  return int64_t{4865};
}

/// RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets).
[[nodiscard]] int64_t cipher_aes_256_gcm() {
  return int64_t{4866};
}

/// RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
[[nodiscard]] int64_t cipher_chacha20_poly1305() {
  return int64_t{4867};
}

/// TLS 1.3 NamedGroup x25519 (0x001d).
[[nodiscard]] int64_t group_x25519() {
  return int64_t{29};
}

/// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519.
[[nodiscard]] int64_t group_x25519_mlkem768() {
  return int64_t{4588};
}

/// Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares.
[[nodiscard]] int64_t kex_pq_flag() {
  return int64_t{65536};
}

/// Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768.
[[nodiscard]] int64_t kex_pq_only_flag() {
  return int64_t{262144};
}

/// Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares).
[[nodiscard]] int64_t kex_classic_flag() {
  return int64_t{131072};
}

/// Cipher suite part of a combined cipher/key-exchange preference (0 = any).
// local
[[nodiscard]] int64_t pref_cipher(int64_t pref) {
  return (pref & int64_t{65535});
}

/// True when the preference is restricted to X25519.
// local
[[nodiscard]] bool pref_classic(int64_t pref) {
  return ((pref & int64_t{131072}) == int64_t{131072});
}

/// True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit).
// local
[[nodiscard]] bool pref_pq_only(int64_t pref) {
  return ((!pref_classic(pref)) && ((pref & int64_t{262144}) == int64_t{262144}));
}

/// True when a client with this preference offers an X25519MLKEM768 key share.
// local
[[nodiscard]] bool pref_offer_pq(int64_t pref) {
  return ((!pref_classic(pref)) &&
    (pref_pq_only(pref) || ((pref & int64_t{65536}) == int64_t{65536})));
}

/// Encode low 16 bits of v big-endian.
// local
[[nodiscard]] std::string u16be(int64_t v) {
  return al_cat(w::b1(al_shr(v, int64_t{8})), w::b1(v));
}

/// Encode low 24 bits of v big-endian.
// local
[[nodiscard]] std::string u24be(int64_t v) {
  return al_cat(w::b1(al_shr(v, int64_t{16})), w::b1(al_shr(v, int64_t{8})), w::b1(v));
}

/// Read big-endian 16-bit integer at offset i.
// local
[[nodiscard]] int64_t rd16(std::string s, int64_t i) {
  return (al_shl(al_at(s, i), int64_t{8}) | al_at(s, al_fx_add(i, int64_t{1})));
}

/// Length-prefixed 16-bit TLS vector.
// local
[[nodiscard]] std::string vec16(std::string s) {
  return al_cat(u16be(al_len(s)), s);
}

/// Length-prefixed 24-bit TLS vector.
// local
[[nodiscard]] std::string vec24(std::string s) {
  return al_cat(u24be(al_len(s)), s);
}

/// Length-prefixed TLS extension (2-byte type, 2-byte length, body).
// local
[[nodiscard]] std::string tls_ext(int64_t etype, std::string body) {
  return al_cat(u16be(etype), vec16(body));
}

/// AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
/// fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
[[nodiscard]] std::string aes128_ecb_block(std::string key, std::string block) {
  if ((!(al_len(key) == int64_t{16})) || (!(al_len(block) == int64_t{16}))) {
    throw std::runtime_error(al_str("acr_quic_crypto: AES-128-ECB requires 16-byte key and block"));
  } else {
    return bytes_aes128_ecb_block(key, block);
  }
}

/// AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
/// branches); other key or block lengths are fatal.
[[nodiscard]] std::string aes256_ecb_block(std::string key, std::string block) {
  if ((!(al_len(key) == int64_t{32})) || (!(al_len(block) == int64_t{16}))) {
    throw std::runtime_error(al_str("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block"));
  } else {
    return aesct::aes256_ct_block(key, block);
  }
}

/// RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
[[nodiscard]] std::string aes128_hp_mask(std::string hp, std::string sample) {
  return al_sub(aes128_ecb_block(hp, sample), int64_t{0}, int64_t{5});
}

/// RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes).
[[nodiscard]] std::string aes256_hp_mask(std::string hp, std::string sample) {
  return al_sub(aes256_ecb_block(hp, sample), int64_t{0}, int64_t{5});
}

/// Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
/// anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
// local
[[nodiscard]] int64_t cipher_for_key(std::string key) {
  if (al_len(key) == int64_t{16}) {
    return cipher_aes_128_gcm();
  } else {
    return cipher_chacha20_poly1305();
  }
}

/// Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20.
[[nodiscard]] int64_t quic_key_len(int64_t cipher) {
  if (cipher == cipher_aes_128_gcm()) {
    return int64_t{16};
  } else {
    return int64_t{32};
  }
}

/// Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
/// ChaCha20 block; an unknown suite is fatal.
[[nodiscard]] std::string quic_hp_mask_for(int64_t cipher, std::string hp, std::string sample) {
  if (cipher == cipher_aes_128_gcm()) {
    return aes128_hp_mask(hp, sample);
  } else if (cipher == cipher_aes_256_gcm()) {
    return aes256_hp_mask(hp, sample);
  } else if (cipher == cipher_chacha20_poly1305()) {
    return w::hp_mask(hp, sample);
  } else {
    throw std::runtime_error(al_str("acr_quic_crypto: unsupported header protection suite"));
  }
}

/// AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
/// nonce lengths and unknown suites are fatal.
[[nodiscard]] std::string quic_aead_seal(int64_t cipher, std::string key, std::string nonce, std::string aad, std::string pt) {
  if (cipher == cipher_aes_128_gcm()) {
    return tls::aes128_gcm_encrypt(key, nonce, aad, pt);
  } else if (cipher == cipher_chacha20_poly1305()) {
    return tls::aead_encrypt(key, nonce, aad, pt);
  } else if ((cipher == cipher_aes_256_gcm()) &&
    (al_len(key) == int64_t{32}) &&
    (al_len(nonce) == int64_t{12})) {
    return bytes_aes256_gcm_seal(key, nonce, aad, pt);
  } else {
    throw std::runtime_error(al_str("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length"));
  }
}

/// AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
/// unknown suite (the full tag is checked before any plaintext is released).
[[nodiscard]] std::optional<std::string> quic_aead_open(int64_t cipher, std::string key, std::string nonce, std::string aad, std::string ct) {
  if (cipher == cipher_aes_128_gcm()) {
    return tls::aes128_gcm_decrypt(key, nonce, aad, ct);
  } else if (cipher == cipher_chacha20_poly1305()) {
    return tls::aead_decrypt(key, nonce, aad, ct);
  } else if ((cipher == cipher_aes_256_gcm()) &&
    (al_len(key) == int64_t{32}) &&
    (al_len(nonce) == int64_t{12}) &&
    (al_len(ct) >= int64_t{16})) {
    return bytes_aes256_gcm_open(key, nonce, aad, ct);
  } else {
    return std::nullopt;
  }
}

/// Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
[[nodiscard]] std::string quic_hp_mask(std::string hp, std::string sample) {
  return quic_hp_mask_for(cipher_for_key(hp), hp, sample);
}

/// Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
[[nodiscard]] std::string quic_aead_encrypt(std::string key, std::string nonce, std::string aad, std::string pt) {
  return quic_aead_seal(cipher_for_key(key), key, nonce, aad, pt);
}

/// Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
[[nodiscard]] std::optional<std::string> quic_aead_decrypt(std::string key, std::string nonce, std::string aad, std::string ct) {
  return quic_aead_open(cipher_for_key(key), key, nonce, aad, ct);
}

/// HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
/// TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
[[nodiscard]] std::string quic_hkdf_label(std::string secret, std::string label, int64_t n) {
  return tc::hkdf_expand_label_h(
    ((al_len(secret) == int64_t{48}) ? int64_t{48} : int64_t{32}),
    secret,
    label,
    "",
    n
  );
}

/// True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384).
[[nodiscard]] bool quic_secret_len_ok(std::string secret) {
  return ((al_len(secret) == int64_t{32}) || (al_len(secret) == int64_t{48}));
}

/// TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256).
[[nodiscard]] std::string quic_transcript_hash(int64_t cipher, std::string msgs) {
  return tc::tls_th(cipher, msgs);
}

/// RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12.
// local
[[nodiscard]] std::string quic_slot_hkdf_info(int64_t out_len, std::string label) {
  const auto full = al_cat("tls13 ", label);
  return al_cat(al_bytes_byte((al_shr(out_len, int64_t{8}) & int64_t{255})), al_bytes_byte((out_len & int64_t{255})), al_bytes_byte(al_len(full)), full, al_bytes_byte(int64_t{0}));
}

/// SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite.
// local
[[nodiscard]] int64_t quic_slot_alg(int64_t cipher) {
  if (cipher == cipher_aes_128_gcm()) {
    return int64_t{1};
  } else if (cipher == cipher_aes_256_gcm()) {
    return int64_t{2};
  } else {
    return int64_t{3};
  }
}

/// Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots.
[[nodiscard]] QSlotKeys quic_slot_keys_from_secret(int64_t cipher, std::string secret) {
  const auto halg = ((al_len(secret) == int64_t{48}) ? int64_t{2} : int64_t{1});
  const auto kl = quic_key_len(cipher);
  const auto ss = secret_slot_from_bytes(secret);
  const auto ks = secret_slot_hkdf_expand(halg, ss, quic_slot_hkdf_info(kl, "quic key"), kl);
  const auto iv = secret_slot_hkdf_iv12(halg, ss, quic_slot_hkdf_info(int64_t{12}, "quic iv"));
  const auto hs = secret_slot_hkdf_expand(halg, ss, quic_slot_hkdf_info(kl, "quic hp"), kl);
  return make_qslotkeys(cipher, ss, ks, iv, hs);
}

/// RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot.
[[nodiscard]] QSlotKeys quic_slot_ku_next_bang(QSlotKeys sk) {
  const auto cipher = sk.cipher;
  const auto old_ss = sk.sec_slot;
  const auto old_ks = sk.key_slot;
  const auto hl = ((cipher == cipher_aes_256_gcm()) ? int64_t{48} : int64_t{32});
  const auto halg = ((hl == int64_t{48}) ? int64_t{2} : int64_t{1});
  const auto kl = quic_key_len(cipher);
  const auto nss = secret_slot_hkdf_expand(halg, old_ss, quic_slot_hkdf_info(hl, "quic ku"), hl);
  const auto nks = secret_slot_hkdf_expand(halg, nss, quic_slot_hkdf_info(kl, "quic key"), kl);
  const auto niv = secret_slot_hkdf_iv12(halg, nss, quic_slot_hkdf_info(int64_t{12}, "quic iv"));
  [[maybe_unused]] const auto _w1 = al_if((old_ks > int64_t{0}), [&]() { return secret_slot_wipe_bang(old_ks); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _w2 = al_if((old_ss > int64_t{0}), [&]() { return secret_slot_wipe_bang(old_ss); }, [&]() { return nullptr; });
  return make_qslotkeys(cipher, nss, nks, niv, sk.hp_slot);
}

/// Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy).
[[nodiscard]] std::string quic_slot_aead_seal(QSlotKeys sk, std::string nonce, std::string aad, std::string pt) {
  return secret_slot_aead_seal(quic_slot_alg(sk.cipher), sk.key_slot, nonce, aad, pt);
}

/// Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure.
[[nodiscard]] std::optional<std::string> quic_slot_aead_open(QSlotKeys sk, std::string nonce, std::string aad, std::string ct) {
  return secret_slot_aead_open(quic_slot_alg(sk.cipher), sk.key_slot, nonce, aad, ct);
}

/// Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
[[nodiscard]] std::string quic_slot_aes128_hp(QSlotKeys sk, std::string sample) {
  return al_sub(secret_slot_aes128_ecb(sk.hp_slot, sample), int64_t{0}, int64_t{5});
}

/// Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
[[nodiscard]] std::string quic_slot_aes256_hp(QSlotKeys sk, std::string sample) {
  return al_sub(secret_slot_aes256_ecb(sk.hp_slot, sample), int64_t{0}, int64_t{5});
}

/// Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot.
[[nodiscard]] int64_t quic_slot_aes128_hp_mask5(QSlotKeys sk, std::string pkt, int64_t off) {
  return secret_slot_aes128_hp_mask5(sk.hp_slot, pkt, off);
}

/// Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`.
// !unique: dst: !u8-vec, -> !u8-vec
[[nodiscard]] std::vector<uint8_t> quic_slot_aes128_hp_into(QSlotKeys sk, std::vector<uint8_t> dst, std::vector<uint8_t> sample) {
  return secret_slot_aes128_ecb_into(dst, sk.hp_slot, sample, int64_t{5});
}

/// Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`.
// !unique: dst: !u8-vec, -> !u8-vec
[[nodiscard]] std::vector<uint8_t> quic_slot_aes256_hp_into(QSlotKeys sk, std::vector<uint8_t> dst, std::vector<uint8_t> sample) {
  return secret_slot_aes256_ecb_into(dst, sk.hp_slot, sample, int64_t{5});
}

/// Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys.
[[nodiscard]] bool quic_slot_keys_wipe_bang(QSlotKeys sk) {
  [[maybe_unused]] const auto _1 = al_if((sk.key_slot > int64_t{0}), [&]() { return secret_slot_wipe_bang(sk.key_slot); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _2 = al_if((sk.sec_slot > int64_t{0}), [&]() { return secret_slot_wipe_bang(sk.sec_slot); }, [&]() { return nullptr; });
  [[maybe_unused]] const auto _3 = al_if((sk.hp_slot > int64_t{0}), [&]() { return secret_slot_wipe_bang(sk.hp_slot); }, [&]() { return nullptr; });
  return true;
}

/// Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
/// keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
[[nodiscard]] int64_t quic_suite_for_key(int64_t cipher, std::string key) {
  if (al_len(key) == int64_t{16}) {
    return cipher_aes_128_gcm();
  } else if (cipher == cipher_aes_256_gcm()) {
    return cipher_aes_256_gcm();
  } else {
    return cipher_chacha20_poly1305();
  }
}

/// RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
/// (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
[[nodiscard]] std::vector<std::string> quic_packet_keys(int64_t cipher, std::string secret) {
  const auto n = quic_key_len(cipher);
  return std::vector<std::string>{
    quic_hkdf_label(secret, "quic key", n),
    quic_hkdf_label(secret, "quic iv", int64_t{12}),
    quic_hkdf_label(secret, "quic hp", n),
  };
}

/// RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
/// 48-byte SHA-384); the header protection key is never updated.
[[nodiscard]] std::string quic_ku_secret(std::string secret) {
  return quic_hkdf_label(
    secret,
    "quic ku",
    ((al_len(secret) == int64_t{48}) ? int64_t{48} : int64_t{32})
  );
}

/// Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret.
[[nodiscard]] std::string quic_next_app_secret(std::string secret) {
  return quic_ku_secret(secret);
}

/// RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20).
[[nodiscard]] int64_t quic_aead_conf_limit(int64_t cipher) {
  if (cipher == cipher_chacha20_poly1305()) {
    return int64_t{9007199254740991LL};
  } else {
    return int64_t{8388608};
  }
}

/// RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20).
[[nodiscard]] int64_t quic_aead_integ_limit(int64_t cipher) {
  if (cipher == cipher_chacha20_poly1305()) {
    return int64_t{68719476736LL};
  } else {
    return int64_t{4503599627370496LL};
  }
}

/// Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates).
[[nodiscard]] std::optional<UnmaskedShort> unmask_short_cipher(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, std::string hp, int64_t largest) {
  const auto klen = quic_key_len(cipher);
  if ((!((cipher == cipher_aes_128_gcm()) ||
      (cipher == cipher_aes_256_gcm()) ||
      (cipher == cipher_chacha20_poly1305()))) ||
    (!(al_len(hp) == klen)) ||
    (pnoff < int64_t{1}) ||
    (end > al_len(pkt)) ||
    (end < int64_t{20}) ||
    (pnoff > al_fx_sub(end, int64_t{20})) ||
    (!((al_at_c<0>(pkt) & int64_t{128}) == int64_t{0}))) {
    return std::nullopt;
  } else {
    const auto mask = quic_hp_mask_for(
      cipher,
      hp,
      al_sub(pkt, al_fx_add(pnoff, int64_t{4}), al_fx_add(pnoff, int64_t{20}))
    );
    const auto b0 = (al_at_c<0>(pkt) ^ (al_at_c<0>(mask) & int64_t{31}));
    const auto pnlen = al_fx_add((b0 & int64_t{3}), int64_t{1});
    const auto pnraw = w::xor_bytes(
      al_sub(pkt, pnoff, al_fx_add(pnoff, pnlen)),
      al_sub(mask, int64_t{1}, al_fx_add(int64_t{1}, pnlen))
    );
    const auto pn = w::pn_decode(
      largest,
      w::be_int(pnraw, int64_t{0}, al_len(pnraw), int64_t{0}),
      al_fx_mul(int64_t{8}, pnlen)
    );
    const auto hdr = al_cat(w::b1(b0), al_sub(pkt, int64_t{1}, pnoff), pnraw);
    return make_unmaskedshort(pn, hdr, al_fx_add(pnoff, pnlen), b0);
  }
}

/// Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv).
[[nodiscard]] std::optional<std::string> open_short_unmasked(int64_t cipher, std::string pkt, UnmaskedShort u, int64_t end, std::string key, std::string iv) {
  const auto klen = quic_key_len(cipher);
  if ((!(al_len(key) == klen)) || (!(al_len(iv) == int64_t{12}))) {
    return std::nullopt;
  } else {
    return quic_aead_open(cipher, key, w::pn_nonce(iv, u.pn), u.hdr, al_sub(pkt, u.ct_off, end));
  }
}

/// Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes.
// local
[[nodiscard]] std::optional<std::string> hp_mask_slot_or_bytes(int64_t cipher, int64_t hp_slot, std::string hp, std::string sample) {
  if ((cipher == cipher_aes_128_gcm()) &&
    (hp_slot > int64_t{0}) &&
    al_truthy(secret_slot_live_p(hp_slot))) {
    return al_sub(secret_slot_aes128_ecb(hp_slot, sample), int64_t{0}, int64_t{5});
  } else if ((cipher == cipher_aes_256_gcm()) &&
    (hp_slot > int64_t{0}) &&
    al_truthy(secret_slot_live_p(hp_slot))) {
    return al_sub(secret_slot_aes256_ecb(hp_slot, sample), int64_t{0}, int64_t{5});
  } else if (al_len(hp) == quic_key_len(cipher)) {
    return quic_hp_mask_for(cipher, hp, sample);
  } else {
    return std::nullopt;
  }
}

/// Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes.
[[nodiscard]] std::optional<UnmaskedShort> unmask_short_slot_cipher(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, int64_t hp_slot, std::string hp, int64_t largest) {
  if ((!((cipher == cipher_aes_128_gcm()) ||
      (cipher == cipher_aes_256_gcm()) ||
      (cipher == cipher_chacha20_poly1305()))) ||
    (pnoff < int64_t{1}) ||
    (end > al_len(pkt)) ||
    (end < int64_t{20}) ||
    (pnoff > al_fx_sub(end, int64_t{20})) ||
    (!((al_at_c<0>(pkt) & int64_t{128}) == int64_t{0}))) {
    return std::nullopt;
  } else if ((cipher == cipher_aes_128_gcm()) &&
    (hp_slot > int64_t{0}) &&
    al_truthy(secret_slot_live_p(hp_slot))) {
    const auto m5 = secret_slot_aes128_hp_mask5(hp_slot, pkt, al_fx_add(pnoff, int64_t{4}));
    const auto b0 = (al_at_c<0>(pkt) ^ (m5 & int64_t{31}));
    const auto pnlen = al_fx_add((b0 & int64_t{3}), int64_t{1});
    const auto p0 = (al_at(pkt, pnoff) ^ (al_shr(m5, int64_t{8}) & int64_t{255}));
    const auto p1 = al_if((pnlen >= int64_t{2}), [&]() { return (al_at(pkt, al_fx_add(pnoff, int64_t{1})) ^ (al_shr(m5, int64_t{16}) & int64_t{255})); }, [&]() { return int64_t{0}; });
    const auto p2 = al_if((pnlen >= int64_t{3}), [&]() { return (al_at(pkt, al_fx_add(pnoff, int64_t{2})) ^ (al_shr(m5, int64_t{24}) & int64_t{255})); }, [&]() { return int64_t{0}; });
    const auto p3 = al_if((pnlen >= int64_t{4}), [&]() { return (al_at(pkt, al_fx_add(pnoff, int64_t{3})) ^ (al_shr(m5, int64_t{32}) & int64_t{255})); }, [&]() { return int64_t{0}; });
    const auto pnraw = [&]() -> AlVal {
      if (pnlen == int64_t{1}) {
        return w::b1(p0);
      } else if (pnlen == int64_t{2}) {
        return al_cat(w::b1(p0), w::b1(p1));
      } else if (pnlen == int64_t{3}) {
        return al_cat(w::b1(p0), w::b1(p1), w::b1(p2));
      } else {
        return al_cat(w::b1(p0), w::b1(p1), w::b1(p2), w::b1(p3));
      }
    }();
    const auto pn_be = [&]() -> AlVal {
      if (pnlen == int64_t{1}) {
        return p0;
      } else if (pnlen == int64_t{2}) {
        return (al_shl(p0, int64_t{8}) | p1);
      } else if (pnlen == int64_t{3}) {
        return (al_shl(p0, int64_t{16}) | (al_shl(p1, int64_t{8}) | p2));
      } else {
        return (al_shl(p0, int64_t{24}) | (al_shl(p1, int64_t{16}) | (al_shl(p2, int64_t{8}) | p3)));
      }
    }();
    const auto pn = w::pn_decode(largest, pn_be, al_fx_mul(int64_t{8}, pnlen));
    const auto hdr = al_cat(w::b1(b0), al_sub(pkt, int64_t{1}, pnoff), pnraw);
    return make_unmaskedshort(pn, hdr, al_fx_add(pnoff, pnlen), b0);
  } else {
    const auto mask = hp_mask_slot_or_bytes(
      cipher,
      hp_slot,
      hp,
      al_sub(pkt, al_fx_add(pnoff, int64_t{4}), al_fx_add(pnoff, int64_t{20}))
    );
    if (al_is_null(mask)) {
      return std::nullopt;
    } else {
      const auto b0 = (al_at_c<0>(pkt) ^ (al_at_c<0>(mask) & int64_t{31}));
      const auto pnlen = al_fx_add((b0 & int64_t{3}), int64_t{1});
      const auto pnraw = w::xor_bytes(
        al_sub(pkt, pnoff, al_fx_add(pnoff, pnlen)),
        al_sub(mask, int64_t{1}, al_fx_add(int64_t{1}, pnlen))
      );
      const auto pn = w::pn_decode(
        largest,
        w::be_int(pnraw, int64_t{0}, al_len(pnraw), int64_t{0}),
        al_fx_mul(int64_t{8}, pnlen)
      );
      const auto hdr = al_cat(w::b1(b0), al_sub(pkt, int64_t{1}, pnoff), pnraw);
      return make_unmaskedshort(pn, hdr, al_fx_add(pnoff, pnlen), b0);
    }
  }
}

/// Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot.
[[nodiscard]] std::optional<std::string> open_short_slot_unmasked(int64_t cipher, std::string pkt, UnmaskedShort u, int64_t end, int64_t key_slot, std::string iv) {
  if ((key_slot <= int64_t{0}) ||
    (!al_truthy(secret_slot_live_p(key_slot))) ||
    (!(al_len(iv) == int64_t{12}))) {
    return std::nullopt;
  } else {
    return secret_slot_aead_open(
      quic_slot_alg(cipher),
      key_slot,
      w::pn_nonce(iv, u.pn),
      u.hdr,
      al_sub(pkt, u.ct_off, end)
    );
  }
}

/// Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
/// from hp-slot when > 0), with zero GC-heap AEAD key copy.
[[nodiscard]] std::string protect_short_slot_cipher(int64_t cipher, int64_t phase, std::string dcid, int64_t pn, int64_t largest_acked, std::string payload, int64_t key_slot, std::string iv, int64_t hp_slot, std::string hp) {
  const auto pnlen = w::pn_encode_len(pn, largest_acked);
  const auto hdr = al_cat(w::b1((int64_t{64} | (al_shl((phase & int64_t{1}), int64_t{2}) | al_fx_sub(pnlen, int64_t{1})))), dcid, w::pn_bytes(pn, pnlen));
  const auto pnoff = al_fx_add(int64_t{1}, al_len(dcid));
  const auto pl = w::pad_min(payload, al_fx_sub(int64_t{4}, pnlen));
  const auto ct = secret_slot_aead_seal(quic_slot_alg(cipher), key_slot, w::pn_nonce(iv, pn), hdr, pl);
  const auto soff = al_fx_sub(int64_t{4}, pnlen);
  const auto mask = hp_mask_slot_or_bytes(
    cipher,
    hp_slot,
    hp,
    al_sub(ct, soff, al_fx_add(soff, int64_t{16}))
  );
  if (al_is_null(mask)) {
    return "";
  } else {
    const auto b0 = (al_at_c<0>(hdr) ^ (al_at_c<0>(mask) & int64_t{31}));
    const auto pnm = w::xor_bytes(
      al_sub(hdr, pnoff, al_fx_add(pnoff, pnlen)),
      al_sub(mask, int64_t{1}, al_fx_add(int64_t{1}, pnlen))
    );
    return al_cat(w::b1(b0), al_sub(hdr, int64_t{1}, pnoff), pnm, ct);
  }
}

/// Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite.
// local
[[nodiscard]] std::string protect_raw(int64_t cipher, std::string hdr, int64_t pnoff, int64_t pnlen, int64_t pn, std::string payload, std::string key, std::string iv, std::string hp, bool long_) {
  const auto ct = quic_aead_seal(cipher, key, w::pn_nonce(iv, pn), hdr, payload);
  const auto soff = al_fx_sub(int64_t{4}, pnlen);
  const auto mask = quic_hp_mask_for(cipher, hp, al_sub(ct, soff, al_fx_add(soff, int64_t{16})));
  const auto b0 = (al_at_c<0>(hdr) ^ (al_at_c<0>(mask) & (long_ ? int64_t{15} : int64_t{31})));
  const auto pnm = w::xor_bytes(
    al_sub(hdr, pnoff, al_fx_add(pnoff, pnlen)),
    al_sub(mask, int64_t{1}, al_fx_add(int64_t{1}, pnlen))
  );
  return al_cat(w::b1(b0), al_sub(hdr, int64_t{1}, pnoff), pnm, ct);
}

/// Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
/// Key Phase bit (0 or 1).
[[nodiscard]] std::string protect_short_cipher(int64_t cipher, int64_t phase, std::string dcid, int64_t pn, int64_t largest_acked, std::string payload, std::string key, std::string iv, std::string hp) {
  const auto pnlen = w::pn_encode_len(pn, largest_acked);
  const auto hdr = al_cat(w::b1((int64_t{64} | (al_shl((phase & int64_t{1}), int64_t{2}) | al_fx_sub(pnlen, int64_t{1})))), dcid, w::pn_bytes(pn, pnlen));
  return protect_raw(
    cipher,
    hdr,
    al_fx_add(int64_t{1}, al_len(dcid)),
    pnlen,
    pn,
    w::pad_min(payload, al_fx_sub(int64_t{4}, pnlen)),
    key,
    iv,
    hp,
    false
  );
}

/// Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length).
[[nodiscard]] std::string protect_short_raw(std::string dcid, int64_t pn, int64_t largest_acked, std::string payload, std::string key, std::string iv, std::string hp) {
  return protect_short_cipher(
    cipher_for_key(key),
    int64_t{0},
    dcid,
    pn,
    largest_acked,
    payload,
    key,
    iv,
    hp
  );
}

/// Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite.
[[nodiscard]] std::string protect_long_cipher(int64_t cipher, int64_t ptype, std::string dcid, std::string scid, std::string token, int64_t pn, int64_t largest_acked, std::string payload, std::string key, std::string iv, std::string hp) {
  const auto pnlen = w::pn_encode_len(pn, largest_acked);
  const auto pl = w::pad_min(payload, al_fx_sub(int64_t{4}, pnlen));
  const auto h0 = al_cat(w::b1((int64_t{192} | (al_shl(ptype, int64_t{4}) | al_fx_sub(pnlen, int64_t{1})))), w::be32(int64_t{1}), w::b1(al_len(dcid)), dcid, w::b1(al_len(scid)), scid, al_if((ptype == int64_t{0}), [&]() { return al_cat(w::vlq(al_len(token)), token); }, [&]() { return ""; }));
  const auto lenv = w::vlq(al_fx_add(pnlen, al_fx_add(al_len(pl), int64_t{16})));
  const auto hdr = al_cat(h0, lenv, w::pn_bytes(pn, pnlen));
  return protect_raw(
    cipher,
    hdr,
    al_fx_add(al_len(h0), al_len(lenv)),
    pnlen,
    pn,
    pl,
    key,
    iv,
    hp,
    true
  );
}

/// Build a protected long header packet (suite inferred from the key length).
[[nodiscard]] std::string protect_long_raw(int64_t ptype, std::string dcid, std::string scid, std::string token, int64_t pn, int64_t largest_acked, std::string payload, std::string key, std::string iv, std::string hp) {
  return protect_long_cipher(
    cipher_for_key(key),
    ptype,
    dcid,
    scid,
    token,
    pn,
    largest_acked,
    payload,
    key,
    iv,
    hp
  );
}

/// True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
/// matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
// local
[[nodiscard]] bool unprotect_args_ok(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp) {
  const auto klen = quic_key_len(cipher);
  return (((cipher == cipher_aes_128_gcm()) ||
      (cipher == cipher_aes_256_gcm()) ||
      (cipher == cipher_chacha20_poly1305())) &&
    (al_len(key) == klen) &&
    (al_len(hp) == klen) &&
    (al_len(iv) == int64_t{12}) &&
    (pnoff >= int64_t{1}) &&
    (end <= al_len(pkt)) &&
    (end >= int64_t{20}) &&
    (pnoff <= al_fx_sub(end, int64_t{20})) &&
    al_eq(long_, (!((al_at_c<0>(pkt) & int64_t{128}) == int64_t{0}))));
}

/// Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
/// nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>> unprotect_core(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp, int64_t largest, bool kp_ok) {
  if (!(unprotect_args_ok(cipher, pkt, pnoff, end, long_, key, iv, hp))) {
    return std::nullopt;
  } else {
    const auto mask = quic_hp_mask_for(
      cipher,
      hp,
      al_sub(pkt, al_fx_add(pnoff, int64_t{4}), al_fx_add(pnoff, int64_t{20}))
    );
    const auto b0 = (al_at_c<0>(pkt) ^ (al_at_c<0>(mask) & (long_ ? int64_t{15} : int64_t{31})));
    const auto pnlen = al_fx_add((b0 & int64_t{3}), int64_t{1});
    const auto pnraw = w::xor_bytes(
      al_sub(pkt, pnoff, al_fx_add(pnoff, pnlen)),
      al_sub(mask, int64_t{1}, al_fx_add(int64_t{1}, pnlen))
    );
    const auto pn = w::pn_decode(
      largest,
      w::be_int(pnraw, int64_t{0}, al_len(pnraw), int64_t{0}),
      al_fx_mul(int64_t{8}, pnlen)
    );
    if ((!long_) && (!kp_ok) && ((b0 & int64_t{4}) == int64_t{4})) {
      return std::nullopt;
    } else {
      const auto hdr = al_cat(w::b1(b0), al_sub(pkt, int64_t{1}, pnoff), pnraw);
      const auto pt = quic_aead_open(
        cipher,
        key,
        w::pn_nonce(iv, pn),
        hdr,
        al_sub(pkt, al_fx_add(pnoff, pnlen), end)
      );
      if (al_is_null(pt)) {
        return std::nullopt;
      } else {
        return al_cons(pn, al_cons(pt, b0));
      }
    }
  }
}

/// True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
/// strict additionally rejects a short header Key Phase of 1.
// local
[[nodiscard]] bool reserved_ok(int64_t b0, bool long_, bool strict) {
  if (long_) {
    return ((b0 & int64_t{12}) == int64_t{0});
  } else {
    return ((b0 & (strict ? int64_t{28} : int64_t{24})) == int64_t{0});
  }
}

/// Remove header protection and authenticate pkt without rejecting reserved header bits (for
/// RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
[[nodiscard]] std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>> unprotect_raw_any(std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp, int64_t largest) {
  if ((!(al_len(key) == int64_t{16})) && (!(al_len(key) == int64_t{32}))) {
    return std::nullopt;
  } else {
    return unprotect_core(cipher_for_key(key), pkt, pnoff, end, long_, key, iv, hp, largest, false);
  }
}

/// unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
/// spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
[[nodiscard]] std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>> unprotect_raw_any_for(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp, int64_t largest) {
  if ((!(al_len(key) == int64_t{16})) && (!(al_len(key) == int64_t{32}))) {
    return std::nullopt;
  } else {
    return unprotect_core(
      quic_suite_for_key(cipher, key),
      pkt,
      pnoff,
      end,
      long_,
      key,
      iv,
      hp,
      largest,
      false
    );
  }
}

/// Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
[[nodiscard]] std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>> unprotect_raw(std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp, int64_t largest) {
  const auto r = unprotect_raw_any(pkt, pnoff, end, long_, key, iv, hp, largest);
  if (al_is_null(r) || (!(reserved_ok(al_tail(al_tail(r)), long_, true)))) {
    return std::nullopt;
  } else {
    return al_narrow<std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>>>(r);
  }
}

/// Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
/// Section 6) and rejects non-zero reserved bits; nil on any failure.
[[nodiscard]] std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>> unprotect_cipher(int64_t cipher, std::string pkt, int64_t pnoff, int64_t end, bool long_, std::string key, std::string iv, std::string hp, int64_t largest) {
  const auto r = unprotect_core(cipher, pkt, pnoff, end, long_, key, iv, hp, largest, true);
  if (al_is_null(r) || (!(reserved_ok(al_tail(al_tail(r)), long_, false)))) {
    return std::nullopt;
  } else {
    return al_narrow<std::optional<std::pair<int64_t, std::pair<std::string, int64_t>>>>(r);
  }
}

/// Encode a DER length field (short form < 128, 1-byte or 2-byte long form).
// local
[[nodiscard]] std::string der_len(int64_t n) {
  if (n < int64_t{128}) {
    return al_bytes_byte(n);
  } else if (n < int64_t{256}) {
    return al_cat(al_bytes_byte(int64_t{129}), al_bytes_byte(n));
  } else {
    return al_cat(al_bytes_byte(int64_t{130}), u16be(n));
  }
}

/// Wrap DER content bytes with tag and DER length.
// local
[[nodiscard]] std::string der_wrap(int64_t tag, std::string body) {
  return al_cat(al_bytes_byte(tag), der_len(al_len(body)), body);
}

/// Wrap DER SEQUENCE (tag 0x30).
// local
[[nodiscard]] std::string der_seq(std::string body) {
  return der_wrap(int64_t{48}, body);
}

/// Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits.
// local
[[nodiscard]] std::string der_bits(std::string body) {
  return der_wrap(int64_t{3}, al_cat(al_bytes_byte(int64_t{0}), body));
}

/// Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate.
[[nodiscard]] std::string quic_ed25519_cert(std::string seed, std::string pub) {
  const auto ed_oid = w::hexc("06032b6570");
  const auto sig_alg = der_seq(ed_oid);
  const auto ver = der_wrap(int64_t{160}, der_wrap(int64_t{2}, al_bytes_byte(int64_t{2})));
  const auto ser = der_wrap(int64_t{2}, al_bytes_byte(int64_t{1}));
  const auto cn_oid = w::hexc("550403");
  const auto name = der_seq(
    der_wrap(
      int64_t{49},
      der_seq(al_cat(der_wrap(int64_t{6}, cn_oid), der_wrap(int64_t{12}, "localhost")))
    )
  );
  const auto val = der_seq(al_cat(der_wrap(int64_t{23}, "240101000000Z"), der_wrap(int64_t{23}, "340101000000Z")));
  const auto spki = der_seq(al_cat(sig_alg, der_bits(pub)));
  const auto tbs = der_seq(al_cat(ver, ser, sig_alg, name, val, name, spki));
  const auto sig = tls::ed25519_sign(seed, tbs);
  return der_seq(al_cat(tbs, sig_alg, der_bits(sig)));
}

/// Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
/// ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
[[nodiscard]] std::optional<std::pair<std::string, std::string>> quic_mldsa_cert(int64_t level, std::string xi) {
  (void)(pqc::mldsa_key_from_seed(level, xi));
  if (false) {
    return std::nullopt;
  }
  if (false) {
    (void)(pqc::mldsa_spki_encode(level, pqc::mldsaprivkey_pk(k)));
    if (false) {
      return std::nullopt;
    }
    if (false) {
      const auto alg = pqc::mldsa_alg_id_der(level);
      const auto name = der_seq(
        der_wrap(
          int64_t{49},
          der_seq(al_cat(der_wrap(int64_t{6}, w::hexc("550403")), der_wrap(int64_t{12}, "localhost")))
        )
      );
      const auto val = der_seq(al_cat(der_wrap(int64_t{23}, "240101000000Z"), der_wrap(int64_t{23}, "340101000000Z")));
      const auto tbs = der_seq(al_cat(der_wrap(int64_t{160}, der_wrap(int64_t{2}, al_bytes_byte(int64_t{2}))), der_wrap(int64_t{2}, al_bytes_byte(level)), alg, name, val, name, spki));
      (void)(pqc::mldsa_sign_tbs(k, tbs, ""));
      if (false) {
        return al_cons(der_seq(al_cat(tbs, alg, der_bits(sig))), pqc::mldsaprivkey_pk(k));
      }
      if (false) {
        return std::nullopt;
      }
      return std::nullopt;
    }
    return std::nullopt;
  }
  return std::nullopt;
}

/// QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
/// certificate (a plain 32-byte seed stays an Ed25519 identity).
[[nodiscard]] std::string quic_mldsa_id_blob(int64_t level, std::string xi, std::string cert) {
  return al_cat("mldsa:", al_bytes_byte(level), xi, cert);
}

/// ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519).
[[nodiscard]] int64_t quic_id_mldsa_level(std::string seed) {
  if ((al_len(seed) < int64_t{40}) ||
    (!(al_equal(al_sub(seed, int64_t{0}, int64_t{6}), "mldsa:")))) {
    return int64_t{0};
  } else {
    const auto l = al_at_c<6>(seed);
    if ((l == int64_t{44}) || (l == int64_t{65}) || (l == int64_t{87})) {
      return l;
    } else {
      return int64_t{0};
    }
  }
}

/// Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one.
[[nodiscard]] std::string quic_server_cert(std::string seed, std::string pub) {
  if (quic_id_mldsa_level(seed) > int64_t{0}) {
    return al_sub(seed, int64_t{39}, al_len(seed));
  } else {
    return quic_ed25519_cert(seed, pub);
  }
}

/// SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519.
[[nodiscard]] int64_t quic_server_scheme(std::string seed, std::string pub) {
  if (quic_id_mldsa_level(seed) > int64_t{0}) {
    return sig_mldsa_for_key(pub);
  } else {
    return sig_ed25519();
  }
}

/// Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
/// the 32-byte rnd; "" when signing fails.
[[nodiscard]] std::string quic_server_cv(std::string seed, std::string pub, std::string th, std::string rnd) {
  const auto msg = w::cv_content(th);
  const auto scheme = quic_server_scheme(seed, pub);
  if (scheme == sig_ed25519()) {
    return tls_build_cv(tls::ed25519_sign(seed, msg));
  } else {
    const auto sig = tpq::tls_mldsa_sign(
      tpq::tls_mldsa_scheme_kind(scheme),
      al_sub(seed, int64_t{7}, int64_t{39}),
      msg,
      rnd
    );
    if (al_is_null(sig)) {
      return "";
    } else {
      return tls_build_cv_scheme(scheme, sig);
    }
  }
}

/// Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups.
// local
[[nodiscard]] std::string build_ch(std::string random, std::string ks, std::string groups, std::string alpn, std::string tp, int64_t cipher_pref) {
  const auto cp = pref_cipher(cipher_pref);
  const auto suites = [&]() -> AlVal {
    if (cp == cipher_aes_128_gcm()) {
      return u16be(cipher_aes_128_gcm());
    } else if (cp == cipher_aes_256_gcm()) {
      return u16be(cipher_aes_256_gcm());
    } else if (cp == cipher_chacha20_poly1305()) {
      return u16be(cipher_chacha20_poly1305());
    } else {
      return al_cat(u16be(cipher_aes_128_gcm()), u16be(cipher_aes_256_gcm()), u16be(cipher_chacha20_poly1305()));
    }
  }();
  const auto e_ver = tls_ext(int64_t{43}, al_cat(al_bytes_byte(int64_t{2}), u16be(int64_t{772})));
  const auto e_grp = tls_ext(int64_t{10}, vec16(groups));
  const auto e_sig = tls_ext(
    int64_t{13},
    vec16(al_cat(u16be(int64_t{2055}), u16be(int64_t{2308}), u16be(int64_t{2309}), u16be(int64_t{2310})))
  );
  const auto e_ks = tls_ext(int64_t{51}, vec16(ks));
  const auto e_alpn = tls_ext(int64_t{16}, vec16(w::alpn_bytes(alpn)));
  const auto e_tp = tls_ext(int64_t{57}, tp);
  const auto body = al_cat(u16be(int64_t{771}), random, al_bytes_byte(int64_t{0}), vec16(suites), al_bytes_byte(int64_t{1}), al_bytes_byte(int64_t{0}), vec16(al_cat(e_ver, e_grp, e_sig, e_ks, e_alpn, e_tp)));
  return w::hs_wrap(int64_t{1}, body);
}

/// Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
/// offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
/// ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
[[nodiscard]] std::string tls_build_ch(std::string random, std::string pub, std::string alpn, std::string tp, int64_t cipher_pref) {
  return build_ch(
    random,
    al_cat(u16be(int64_t{29}), vec16(pub)),
    u16be(int64_t{29}),
    alpn,
    tp,
    cipher_pref
  );
}

/// Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
/// a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
// local
[[nodiscard]] int64_t pick_cipher(std::string s, int64_t p, int64_t end, int64_t pref, bool has_aes, bool has_cc, bool has_256) {
  if (p >= end) {
    if (pref == cipher_aes_128_gcm()) {
      if (has_aes) {
        return cipher_aes_128_gcm();
      } else {
        return int64_t{0};
      }
    } else if (pref == cipher_aes_256_gcm()) {
      if (has_256) {
        return cipher_aes_256_gcm();
      } else {
        return int64_t{0};
      }
    } else if (pref == cipher_chacha20_poly1305()) {
      if (has_cc) {
        return cipher_chacha20_poly1305();
      } else {
        return int64_t{0};
      }
    } else if (has_aes) {
      return cipher_aes_128_gcm();
    } else if (has_256) {
      return cipher_aes_256_gcm();
    } else if (has_cc) {
      return cipher_chacha20_poly1305();
    } else {
      return int64_t{0};
    }
  } else {
    const auto cs = rd16(s, p);
    return pick_cipher(
      s,
      al_fx_add(p, int64_t{2}),
      end,
      pref,
      (has_aes || (cs == cipher_aes_128_gcm())),
      (has_cc || (cs == cipher_chacha20_poly1305())),
      (has_256 || (cs == cipher_aes_256_gcm()))
    );
  }
}

/// Check whether a 2-byte big-endian list in s[p..end) contains want.
// local
[[nodiscard]] bool has_u16(std::string s, int64_t p, int64_t end, int64_t want) {
  if (al_fx_add(p, int64_t{2}) > end) {
    return false;
  } else if (rd16(s, p) == want) {
    return true;
  } else {
    return has_u16(s, al_fx_add(p, int64_t{2}), end, want);
  }
}

/// Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
/// ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
// local
[[nodiscard]] std::vector<std::string> find_shares(std::string s, int64_t p, int64_t end, std::string x, std::string h) {
  if (p == end) {
    return std::vector<std::string>{x, h, "1"};
  } else if (al_fx_add(p, int64_t{4}) > end) {
    return std::vector<std::string>{"", "", "0"};
  } else {
    const auto grp = rd16(s, p);
    const auto kl = rd16(s, al_fx_add(p, int64_t{2}));
    const auto nxt = al_fx_add(al_fx_add(p, int64_t{4}), kl);
    if (nxt > end) {
      return std::vector<std::string>{"", "", "0"};
    } else if (grp == int64_t{29}) {
      if ((!(kl == int64_t{32})) || (al_len(x) > int64_t{0})) {
        return std::vector<std::string>{"", "", "0"};
      } else {
        return find_shares(s, nxt, end, al_sub(s, al_fx_add(p, int64_t{4}), nxt), h);
      }
    } else if (grp == int64_t{4588}) {
      if ((!(kl == int64_t{1216})) || (al_len(h) > int64_t{0})) {
        return std::vector<std::string>{"", "", "0"};
      } else {
        return find_shares(s, nxt, end, x, al_sub(s, al_fx_add(p, int64_t{4}), nxt));
      }
    } else {
      return find_shares(s, nxt, end, x, h);
    }
  }
}

/// True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with.
// local
[[nodiscard]] bool sig_any(std::string s, int64_t p, int64_t end) {
  return (has_u16(s, p, end, sig_ed25519()) ||
    has_u16(s, p, end, int64_t{2308}) ||
    has_u16(s, p, end, int64_t{2309}) ||
    has_u16(s, p, end, int64_t{2310}));
}

/// Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share).
// local
[[nodiscard]] std::vector<std::string> ch_err(std::string m) {
  return std::vector<std::string>{m, "", "", "", "0", "", "0"};
}

/// Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
/// QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
/// Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
/// neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
// local
[[nodiscard]] std::vector<std::string> scan_ch_exts(std::string s, int64_t p, int64_t end, std::string want_alpn, std::unordered_map<int64_t, bool> seen, int64_t cnt, bool v13, std::string pub, std::string alpn, std::string tp, bool got_tp, std::string hyb, bool ghyb) {
  if (p >= end) {
    return std::vector<std::string>{
      (v13 ? "1" : "0"),
      pub,
      alpn,
      tp,
      (got_tp ? "1" : "0"),
      hyb,
      (ghyb ? "1" : "0"),
    };
  } else if ((al_fx_add(p, int64_t{4}) > end) || (cnt >= int64_t{64})) {
    return ch_err("E");
  } else {
    const auto et = rd16(s, p);
    const auto el = rd16(s, al_fx_add(p, int64_t{2}));
    const auto b0 = al_fx_add(p, int64_t{4});
    const auto nxt = al_fx_add(b0, el);
    const auto sn = al_put(seen, et, true);
    const auto c1 = al_fx_add(cnt, int64_t{1});
    if (nxt > end) {
      return ch_err("E");
    } else if (al_has(seen, et)) {
      return ch_err("I");
    } else if (et == int64_t{43}) {
      const auto ok = ((el >= int64_t{3}) &&
        (al_fx_add(int64_t{1}, al_at(s, b0)) == el) &&
        has_u16(s, al_fx_add(b0, int64_t{1}), nxt, int64_t{772}));
      return scan_ch_exts(
        s,
        nxt,
        end,
        want_alpn,
        sn,
        c1,
        (v13 || al_truthy(ok)),
        pub,
        alpn,
        tp,
        got_tp,
        hyb,
        ghyb
      );
    } else if (et == int64_t{13}) {
      if ((el < int64_t{4}) ||
        (!((el & int64_t{1}) == int64_t{0})) ||
        (!(al_fx_add(int64_t{2}, rd16(s, b0)) == el))) {
        return ch_err("E");
      } else if (!(sig_any(s, al_fx_add(b0, int64_t{2}), nxt))) {
        return ch_err("S");
      } else {
        return scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, tp, got_tp, hyb, ghyb);
      }
    } else if (et == int64_t{10}) {
      if ((el < int64_t{4}) ||
        (!((el & int64_t{1}) == int64_t{0})) ||
        (!(al_fx_add(int64_t{2}, rd16(s, b0)) == el))) {
        return ch_err("E");
      } else {
        return scan_ch_exts(
          s,
          nxt,
          end,
          want_alpn,
          sn,
          c1,
          v13,
          pub,
          alpn,
          tp,
          got_tp,
          hyb,
          has_u16(s, al_fx_add(b0, int64_t{2}), nxt, int64_t{4588})
        );
      }
    } else if (et == int64_t{51}) {
      const auto k = al_if(((el >= int64_t{2}) && (al_fx_add(int64_t{2}, rd16(s, b0)) == el)), [&]() { return find_shares(s, al_fx_add(b0, int64_t{2}), nxt, "", ""); }, [&]() { return al_list("", "", "0"); });
      if (!(al_equal(al_nth(int64_t{2}, k), "1"))) {
        return ch_err("P");
      } else {
        return scan_ch_exts(
          s,
          nxt,
          end,
          want_alpn,
          sn,
          c1,
          v13,
          al_nth(int64_t{0}, k),
          alpn,
          tp,
          got_tp,
          al_nth(int64_t{1}, k),
          ghyb
        );
      }
    } else if (et == int64_t{16}) {
      const auto a = al_if(((el >= int64_t{2}) && (al_fx_add(int64_t{2}, rd16(s, b0)) == el)), [&]() { return find_alpn(s, al_fx_add(b0, int64_t{2}), nxt, want_alpn); }, [&]() { return ""; });
      return scan_ch_exts(
        s,
        nxt,
        end,
        want_alpn,
        sn,
        c1,
        v13,
        pub,
        ((al_len(a) > int64_t{0}) ? al_str(a) : al_str(alpn)),
        tp,
        got_tp,
        hyb,
        ghyb
      );
    } else if (et == int64_t{57}) {
      return scan_ch_exts(
        s,
        nxt,
        end,
        want_alpn,
        sn,
        c1,
        v13,
        pub,
        alpn,
        al_sub(s, b0, nxt),
        true,
        hyb,
        ghyb
      );
    } else {
      return scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, tp, got_tp, hyb, ghyb);
    }
  }
}

/// Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "".
// local
[[nodiscard]] std::string find_alpn(std::string s, int64_t p, int64_t end, std::string want) {
  if (p >= end) {
    return "";
  } else {
    const auto n = al_at(s, p);
    const auto nxt = al_fx_add(al_fx_add(p, int64_t{1}), n);
    if ((n == int64_t{0}) || (nxt > end)) {
      return "";
    } else if (al_equal(al_sub(s, al_fx_add(p, int64_t{1}), nxt), want)) {
      return want;
    } else {
      return find_alpn(s, nxt, end, want);
    }
  }
}

/// Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
/// (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
// local
[[nodiscard]] std::string select_share(std::string xpub, std::string hyb, int64_t pref) {
  if ((al_len(hyb) == int64_t{1216}) && (!pref_classic(pref))) {
    return hyb;
  } else if (pref_pq_only(pref)) {
    return "";
  } else {
    return xpub;
  }
}

/// Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP.
// local
[[nodiscard]] TlsChParsed ch_from_scan(std::vector<std::string> ex, std::string sid, int64_t cipher, std::string want_alpn, int64_t pref) {
  const auto v13 = al_nth(int64_t{0}, ex);
  const auto hyb = al_nth(int64_t{5}, ex);
  const auto share = select_share(al_nth(int64_t{1}, ex), hyb, pref);
  const auto alpn = al_nth(int64_t{2}, ex);
  if (al_equal(v13, "E")) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
  } else if (al_equal(v13, "I")) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{303});
  } else if (al_equal(v13, "P")) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{303});
  } else if (al_equal(v13, "S")) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{296});
  } else if (!(al_equal(v13, "1"))) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{326});
  } else if ((al_len(hyb) > int64_t{0}) && (!(al_equal(al_nth(int64_t{6}, ex), "1")))) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{303});
  } else if (cipher == int64_t{0}) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{296});
  } else if (al_len(share) == int64_t{0}) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{296});
  } else if (!(al_equal(alpn, want_alpn))) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{376});
  } else if (!(al_equal(al_nth(int64_t{4}, ex), "1"))) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{365});
  } else {
    return make_tlschparsed(sid, cipher, share, alpn, al_nth(int64_t{3}, ex), int64_t{0});
  }
}

/// Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
/// cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
[[nodiscard]] TlsChParsed tls_parse_ch(std::string body, std::string want_alpn, int64_t cipher_pref) {
  const auto n = al_len(body);
  if ((n < int64_t{39}) || (!(rd16(body, int64_t{0}) == int64_t{771}))) {
    return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
  } else {
    const auto sidl = al_at_c<34>(body);
    const auto p1 = al_fx_add(int64_t{35}, sidl);
    if ((sidl > int64_t{32}) || (al_fx_add(p1, int64_t{2}) > n)) {
      return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
    } else {
      const auto sid = al_sub(body, int64_t{35}, p1);
      const auto csl = rd16(body, p1);
      const auto p2 = al_fx_add(al_fx_add(p1, int64_t{2}), csl);
      if ((csl < int64_t{2}) ||
        (!((csl & int64_t{1}) == int64_t{0})) ||
        (al_fx_add(p2, int64_t{1}) > n)) {
        return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
      } else {
        const auto cipher = pick_cipher(
          body,
          al_fx_add(p1, int64_t{2}),
          p2,
          pref_cipher(cipher_pref),
          false,
          false,
          false
        );
        const auto cml = al_at(body, p2);
        const auto p3 = al_fx_add(al_fx_add(p2, int64_t{1}), cml);
        if ((!(cml == int64_t{1})) ||
          (al_fx_add(p3, int64_t{2}) > n) ||
          (!(al_at(body, al_fx_add(p2, int64_t{1})) == int64_t{0}))) {
          return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
        } else {
          const auto extl = rd16(body, p3);
          const auto e0 = al_fx_add(p3, int64_t{2});
          if (!(al_fx_add(e0, extl) == n)) {
            return make_tlschparsed("", int64_t{0}, "", "", "", int64_t{306});
          } else {
            return ch_from_scan(
              scan_ch_exts(
                body,
                e0,
                n,
                want_alpn,
                {},
                int64_t{0},
                false,
                "",
                "",
                "",
                false,
                "",
                false
              ),
              sid,
              cipher,
              want_alpn,
              cipher_pref
            );
          }
        }
      }
    }
  }
}

/// Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
/// 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
[[nodiscard]] std::string tls_build_sh(std::string random, std::string session_id, int64_t cipher, std::string pub) {
  const auto e_ver = tls_ext(int64_t{43}, u16be(int64_t{772}));
  const auto e_ks = tls_ext(
    int64_t{51},
    al_cat(u16be(((al_len(pub) == int64_t{1120}) ? int64_t{4588} : int64_t{29})), vec16(pub))
  );
  const auto body = al_cat(u16be(int64_t{771}), random, al_bytes_byte(al_len(session_id)), session_id, u16be(cipher), al_bytes_byte(int64_t{0}), vec16(al_cat(e_ver, e_ks)));
  return w::hs_wrap(int64_t{2}, body);
}

/// True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size.
// local
[[nodiscard]] bool sh_share_ok(std::string s, int64_t b0, int64_t el, int64_t pref) {
  const auto grp = rd16(s, b0);
  const auto kl = rd16(s, al_fx_add(b0, int64_t{2}));
  if ((el == int64_t{36}) && (grp == int64_t{29}) && (kl == int64_t{32})) {
    return (!pref_pq_only(pref));
  } else if ((el == int64_t{1124}) && (grp == int64_t{4588}) && (kl == int64_t{1120})) {
    return pref_offer_pq(pref);
  } else {
    return false;
  }
}

/// Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
/// > 64 extensions and a group the client did not offer.
// local
[[nodiscard]] std::optional<std::string> scan_sh_exts(std::string s, int64_t p, int64_t end, std::unordered_map<int64_t, bool> seen, int64_t cnt, bool v13, std::string pub, int64_t pref) {
  if (p >= end) {
    if (v13 && (al_len(pub) > int64_t{0})) {
      return pub;
    } else {
      return std::nullopt;
    }
  } else if ((al_fx_add(p, int64_t{4}) > end) || (cnt >= int64_t{64})) {
    return std::nullopt;
  } else {
    const auto et = rd16(s, p);
    const auto el = rd16(s, al_fx_add(p, int64_t{2}));
    const auto b0 = al_fx_add(p, int64_t{4});
    const auto nxt = al_fx_add(b0, el);
    if ((nxt > end) || al_has(seen, et)) {
      return std::nullopt;
    } else if (et == int64_t{43}) {
      if ((el == int64_t{2}) && (rd16(s, b0) == int64_t{772})) {
        return scan_sh_exts(
          s,
          nxt,
          end,
          al_put(seen, et, true),
          al_fx_add(cnt, int64_t{1}),
          true,
          pub,
          pref
        );
      } else {
        return std::nullopt;
      }
    } else if (et == int64_t{51}) {
      if ((el >= int64_t{4}) && sh_share_ok(s, b0, el, pref)) {
        return scan_sh_exts(
          s,
          nxt,
          end,
          al_put(seen, et, true),
          al_fx_add(cnt, int64_t{1}),
          v13,
          al_sub(s, al_fx_add(b0, int64_t{4}), nxt),
          pref
        );
      } else {
        return std::nullopt;
      }
    } else {
      return scan_sh_exts(
        s,
        nxt,
        end,
        al_put(seen, et, true),
        al_fx_add(cnt, int64_t{1}),
        v13,
        pub,
        pref
      );
    }
  }
}

/// RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
// local
[[nodiscard]] std::string hrr_random() {
  return w::hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
}

/// Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
/// X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
/// Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_parse_sh(std::string body, int64_t cipher_pref) {
  const auto n = al_len(body);
  const auto cp = pref_cipher(cipher_pref);
  if ((n < int64_t{40}) ||
    (!(rd16(body, int64_t{0}) == int64_t{771})) ||
    al_equal(al_sub(body, int64_t{2}, int64_t{34}), hrr_random())) {
    return std::nullopt;
  } else {
    const auto sidl = al_at_c<34>(body);
    const auto p1 = al_fx_add(int64_t{35}, sidl);
    if ((!(sidl == int64_t{0})) || (al_fx_add(p1, int64_t{5}) > n)) {
      return std::nullopt;
    } else {
      const auto cs = rd16(body, p1);
      const auto comp = al_at(body, al_fx_add(p1, int64_t{2}));
      const auto extl = rd16(body, al_fx_add(p1, int64_t{3}));
      const auto e0 = al_fx_add(p1, int64_t{5});
      const auto cs_ok = (((cs == cipher_aes_128_gcm()) ||
          (cs == cipher_aes_256_gcm()) ||
          (cs == cipher_chacha20_poly1305())) &&
        ((cp == int64_t{0}) || (cs == cp)));
      if ((!al_truthy(cs_ok)) || (!(comp == int64_t{0})) || (!(al_fx_add(e0, extl) == n))) {
        return std::nullopt;
      } else {
        const auto pub = scan_sh_exts(body, e0, n, {}, int64_t{0}, false, "", cipher_pref);
        if (al_is_null(pub)) {
          return std::nullopt;
        } else {
          return al_cons(cs, pub);
        }
      }
    }
  }
}

/// Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039).
[[nodiscard]] std::string tls_build_ee(std::string alpn, std::string tp) {
  const auto exts = al_cat(tls_ext(int64_t{16}, vec16(w::alpn_bytes(alpn))), tls_ext(int64_t{57}, tp));
  return w::hs_wrap(int64_t{8}, vec16(exts));
}

/// Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions.
// local
[[nodiscard]] std::optional<std::pair<std::string, std::string>> scan_ee_exts(std::string s, int64_t p, int64_t end, std::unordered_map<int64_t, bool> seen, int64_t cnt, std::string alpn, std::string tp, bool got_tp) {
  if (p >= end) {
    if (got_tp) {
      return al_cons(alpn, tp);
    } else {
      return std::nullopt;
    }
  } else if ((al_fx_add(p, int64_t{4}) > end) || (cnt >= int64_t{64})) {
    return std::nullopt;
  } else {
    const auto et = rd16(s, p);
    const auto el = rd16(s, al_fx_add(p, int64_t{2}));
    const auto b0 = al_fx_add(p, int64_t{4});
    const auto nxt = al_fx_add(b0, el);
    if ((nxt > end) || al_has(seen, et)) {
      return std::nullopt;
    } else if (et == int64_t{16}) {
      if ((el < int64_t{4}) || (!(al_fx_add(int64_t{2}, rd16(s, b0)) == el))) {
        return std::nullopt;
      } else {
        const auto al = al_at(s, al_fx_add(b0, int64_t{2}));
        if (!(al_fx_add(al_fx_add(b0, int64_t{3}), al) == nxt)) {
          return std::nullopt;
        } else {
          return scan_ee_exts(
            s,
            nxt,
            end,
            al_put(seen, et, true),
            al_fx_add(cnt, int64_t{1}),
            al_sub(s, al_fx_add(b0, int64_t{3}), nxt),
            tp,
            got_tp
          );
        }
      }
    } else if (et == int64_t{57}) {
      return scan_ee_exts(
        s,
        nxt,
        end,
        al_put(seen, et, true),
        al_fx_add(cnt, int64_t{1}),
        alpn,
        al_sub(s, b0, nxt),
        true
      );
    } else {
      return scan_ee_exts(
        s,
        nxt,
        end,
        al_put(seen, et, true),
        al_fx_add(cnt, int64_t{1}),
        alpn,
        tp,
        got_tp
      );
    }
  }
}

/// Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil.
[[nodiscard]] std::optional<std::pair<std::string, std::string>> tls_parse_ee(std::string body) {
  const auto n = al_len(body);
  if (n < int64_t{2}) {
    return std::nullopt;
  } else {
    const auto extl = rd16(body, int64_t{0});
    if (!(al_fx_add(int64_t{2}, extl) == n)) {
      return std::nullopt;
    } else {
      return scan_ee_exts(body, int64_t{2}, n, {}, int64_t{0}, "", "", false);
    }
  }
}

/// Build a standard RFC 8446 Certificate message containing one X.509 DER certificate.
[[nodiscard]] std::string tls_build_cert(std::string cert_der) {
  const auto entry = al_cat(vec24(cert_der), u16be(int64_t{0}));
  return w::hs_wrap(int64_t{11}, al_cat(al_bytes_byte(int64_t{0}), vec24(entry)));
}

/// Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation.
// local
[[nodiscard]] bool walk_cert_entries(std::string body, int64_t p, int64_t end) {
  if (p == end) {
    return true;
  } else if (al_fx_add(p, int64_t{5}) > end) {
    return false;
  } else {
    const auto clen = w::rd24(body, p);
    const auto c1 = al_fx_add(al_fx_add(p, int64_t{3}), clen);
    if ((clen == int64_t{0}) || (al_fx_add(c1, int64_t{2}) > end)) {
      return false;
    } else {
      const auto extl = rd16(body, c1);
      const auto nxt = al_fx_add(al_fx_add(c1, int64_t{2}), extl);
      if (nxt > end) {
        return false;
      } else {
        return walk_cert_entries(body, nxt, end);
      }
    }
  }
}

/// Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil.
[[nodiscard]] std::optional<std::string> tls_parse_cert(std::string body) {
  const auto leaf = cert_leaf(body);
  if (al_is_null(leaf)) {
    return std::nullopt;
  } else {
    return tls::acr_tls_cert_pubkey(leaf);
  }
}

/// Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil.
// local
[[nodiscard]] std::optional<std::string> cert_leaf(std::string body) {
  const auto n = al_len(body);
  if (n < int64_t{7}) {
    return std::nullopt;
  } else {
    const auto ctxl = al_at_c<0>(body);
    const auto p1 = al_fx_add(int64_t{1}, ctxl);
    if ((!(ctxl == int64_t{0})) || (al_fx_add(p1, int64_t{6}) > n)) {
      return std::nullopt;
    } else {
      const auto listl = w::rd24(body, p1);
      const auto p2 = al_fx_add(p1, int64_t{3});
      if ((listl < int64_t{5}) || (!(al_fx_add(p2, listl) == n))) {
        return std::nullopt;
      } else {
        const auto clen = w::rd24(body, p2);
        const auto c0 = al_fx_add(p2, int64_t{3});
        const auto c1 = al_fx_add(c0, clen);
        if ((clen == int64_t{0}) || (al_fx_add(c1, int64_t{2}) > n)) {
          return std::nullopt;
        } else {
          const auto extl = rd16(body, c1);
          const auto nxt = al_fx_add(al_fx_add(c1, int64_t{2}), extl);
          if ((nxt > n) || (!(walk_cert_entries(body, nxt, n)))) {
            return std::nullopt;
          } else {
            return al_sub(body, c0, c1);
          }
        }
      }
    }
  }
}

/// Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
/// ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
[[nodiscard]] std::optional<std::pair<AlSym, std::string>> tls_parse_cert_key(std::string body) {
  const auto leaf = cert_leaf(body);
  if (al_is_null(leaf)) {
    return std::nullopt;
  } else {
    const auto ed = tls::acr_tls_cert_pubkey(leaf);
    if ((!al_is_null(ed)) && (al_len(ed) == int64_t{32})) {
      return al_cons(al_sym("ed25519"), ed);
    } else {
      const auto cs = asn1::x509_parse_list(al_list(leaf), nullptr);
      if (al_is_null(cs) || al_is_null(al_head(cs))) {
        return std::nullopt;
      } else {
        const auto pk = asn1::x509certificate_public_key(al_head(cs));
        const auto kind = asn1::x509publickey_kind(pk);
        if (tpq::tls_mldsa_level(kind) > int64_t{0}) {
          return al_cons(kind, asn1::x509publickey_key(pk));
        } else {
          return std::nullopt;
        }
      }
    }
  }
}

/// Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
[[nodiscard]] std::string tls_build_cv(std::string sig) {
  return tls_build_cv_scheme(sig_ed25519(), sig);
}

/// Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme.
[[nodiscard]] std::string tls_build_cv_scheme(int64_t scheme, std::string sig) {
  return w::hs_wrap(int64_t{15}, al_cat(u16be(scheme), vec16(sig)));
}

/// RFC 8032 Ed25519 SignatureScheme (0x0807).
[[nodiscard]] int64_t sig_ed25519() {
  return int64_t{2055};
}

/// ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0.
[[nodiscard]] int64_t sig_mldsa_for_key(std::string pk) {
  if (al_len(pk) == int64_t{1312}) {
    return int64_t{2308};
  } else if (al_len(pk) == int64_t{1952}) {
    return int64_t{2309};
  } else if (al_len(pk) == int64_t{2592}) {
    return int64_t{2310};
  } else {
    return int64_t{0};
  }
}

/// Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
/// certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
[[nodiscard]] bool quic_cv_verify(std::string pk, int64_t scheme, std::string sig, std::string th) {
  const auto msg = w::cv_content(th);
  if ((scheme == sig_ed25519()) && (al_len(pk) == int64_t{32}) && (al_len(sig) == int64_t{64})) {
    return al_truthy(tls::ed25519_verify(pk, msg, sig));
  } else if ((scheme > int64_t{0}) && (scheme == sig_mldsa_for_key(pk))) {
    return al_truthy(tpq::tls_mldsa_verify(tpq::tls_mldsa_scheme_kind(scheme), pk, msg, sig));
  } else {
    return false;
  }
}

/// True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms.
[[nodiscard]] bool tls_ch_sig_offered(std::string body, int64_t scheme) {
  const auto p1 = al_fx_add(int64_t{35}, al_at_c<34>(body));
  const auto p2 = al_fx_add(al_fx_add(p1, int64_t{2}), rd16(body, p1));
  const auto p3 = al_fx_add(al_fx_add(p2, int64_t{1}), al_at(body, p2));
  return ch_sig_scan(body, al_fx_add(p3, int64_t{2}), al_len(body), scheme);
}

/// Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme.
// local
[[nodiscard]] bool ch_sig_scan(std::string s, int64_t p, int64_t end, int64_t scheme) {
  if (al_fx_add(p, int64_t{4}) > end) {
    return false;
  } else {
    const auto nxt = al_fx_add(al_fx_add(p, int64_t{4}), rd16(s, al_fx_add(p, int64_t{2})));
    if (nxt > end) {
      return false;
    } else if ((rd16(s, p) == int64_t{13}) && (al_fx_sub(nxt, p) >= int64_t{6})) {
      return has_u16(s, al_fx_add(p, int64_t{6}), nxt, scheme);
    } else {
      return ch_sig_scan(s, nxt, end, scheme);
    }
  }
}

/// Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil.
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_parse_cv(std::string body) {
  const auto n = al_len(body);
  if (n < int64_t{4}) {
    return std::nullopt;
  } else {
    const auto alg = rd16(body, int64_t{0});
    const auto sl = rd16(body, int64_t{2});
    if (!(al_fx_add(int64_t{4}, sl) == n)) {
      return std::nullopt;
    } else {
      return al_cons(alg, al_sub(body, int64_t{4}, n));
    }
  }
}

/// Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
/// the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
// local
[[nodiscard]] std::string kex_derive(std::string priv, std::string label, int64_t n) {
  return tls::hkdf_expand_label(priv, label, "", n);
}

/// True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
/// constant time; crypto already rejects low-order points, this guards the combined value too).
// local
[[nodiscard]] bool hybrid_ss_ok(std::string ss) {
  return ((al_len(ss) == int64_t{64}) &&
    (!(al_truthy(w::ct_eq(al_sub(ss, int64_t{32}, int64_t{64}), w::zeros(int64_t{32}))))) &&
    (!(al_truthy(w::ct_eq(al_sub(ss, int64_t{0}, int64_t{32}), w::zeros(int64_t{32}))))));
}

/// Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "".
[[nodiscard]] std::string quic_hybrid_client_share(std::string priv) {
  (void)(kem::x25519_mlkem768_client_share(
    kex_derive(priv, "quic mlkem seed", int64_t{64}),
    kex_derive(priv, "quic hybrid x25519", int64_t{32})
  ));
  if (false) {
    return s;
  }
  if (false) {
    return "";
  }
  return {};
}

/// Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
/// gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
/// modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
/// Any failure returns ("" . "").
[[nodiscard]] std::pair<std::string, std::string> quic_srv_kex(std::string priv, std::string peer) {
  if (al_len(peer) == int64_t{32}) {
    const auto ss = tls::x25519_scalarmult(priv, peer);
    if (al_truthy(w::ct_eq(ss, w::zeros(int64_t{32})))) {
      return std::pair<std::string, std::string>{"", ""};
    } else {
      return std::pair<std::string, std::string>{tls::x25519_base(priv), ss};
    }
  } else if (al_len(peer) == int64_t{1216}) {
    (void)(kem::x25519_mlkem768_server_encaps(
      peer,
      kex_derive(priv, "quic mlkem m", int64_t{32}),
      kex_derive(priv, "quic hybrid x25519", int64_t{32})
    ));
    if (false) {
      if (hybrid_ss_ok(kem::kemenc_ss(enc))) {
        return std::pair<std::string, std::string>{kem::kemenc_ct(enc), kem::kemenc_ss(enc)};
      } else {
        return std::pair<std::string, std::string>{"", ""};
      }
    }
    if (false) {
      return std::pair<std::string, std::string>{"", ""};
    }
    return {};
  } else {
    return std::pair<std::string, std::string>{"", ""};
  }
}

/// Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
/// degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
/// rejection secret, which then fails the server Finished check.
[[nodiscard]] std::string quic_cli_kex(std::string priv, std::string peer) {
  if (al_len(peer) == int64_t{32}) {
    const auto ss = tls::x25519_scalarmult(priv, peer);
    if (al_truthy(w::ct_eq(ss, w::zeros(int64_t{32})))) {
      return "";
    } else {
      return ss;
    }
  } else if (al_len(peer) == int64_t{1120}) {
    (void)(kem::x25519_mlkem768_client_decaps(
      kex_derive(priv, "quic mlkem seed", int64_t{64}),
      kex_derive(priv, "quic hybrid x25519", int64_t{32}),
      peer
    ));
    if (false) {
      if (hybrid_ss_ok(ss)) {
        return ss;
      } else {
        return "";
      }
    }
    if (false) {
      return "";
    }
    return {};
  } else {
    return "";
  }
}

/// Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
/// X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
/// The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
[[nodiscard]] std::string quic_build_ch(std::string random, std::string priv, std::string alpn, std::string tp, int64_t cipher_pref) {
  const auto xks = al_cat(u16be(int64_t{29}), vec16(tls::x25519_base(priv)));
  const auto hyb = al_if(pref_offer_pq(cipher_pref), [&]() { return quic_hybrid_client_share(priv); }, [&]() { return ""; });
  const auto hks = al_if((al_len(hyb) == int64_t{1216}), [&]() { return al_cat(u16be(int64_t{4588}), vec16(hyb)); }, [&]() { return ""; });
  if (al_len(hks) == int64_t{0}) {
    return build_ch(random, xks, u16be(int64_t{29}), alpn, tp, cipher_pref);
  } else if (pref_pq_only(cipher_pref)) {
    return build_ch(random, hks, u16be(int64_t{4588}), alpn, tp, cipher_pref);
  } else {
    return build_ch(
      random,
      al_cat(hks, xks),
      al_cat(u16be(int64_t{4588}), u16be(int64_t{29})),
      alpn,
      tp,
      cipher_pref
    );
  }
}

}  // namespace acr_quic_crypto

