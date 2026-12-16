// [Alien pure view (cpp) | 52 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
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
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

[[nodiscard]] std::vector<std::string> xal_as_live_vars(std::vector<std::pair<std::string, AlSym>> mslots, std::unordered_map<std::string, std::string> live, std::vector<std::string> acc);
[[nodiscard]] std::vector<std::string> xal_as_emit_pure_list(std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::string> acc);
[[nodiscard]] std::vector<AlVal> xal_as_emit_expr(AlVal x, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps);

/// Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier.
[[nodiscard]] std::string xal_as_fn_ident(std::string raw) {
  const auto r = xal_as_lean_def_ident(raw);
  if (al_truthy(al_head(r))) {
    return al_tail(r);
  } else {
    return xal_lean_ident(raw);
  }
}

/// Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255.
// local
[[nodiscard]] std::string xal_as_hex_escape(int64_t b) {
  const auto hex = "0123456789abcdef";
  const auto hi = (al_shr(b, int64_t{4}) & int64_t{15});
  const auto lo = (b & int64_t{15});
  return al_cat("_x", al_sub(hex, hi, al_fx_add(hi, int64_t{1})), al_sub(hex, lo, al_fx_add(lo, int64_t{1})), "_");
}

/// Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`).
// local
[[nodiscard]] std::string xal_as_var_encode_loop(std::string s, int64_t i, int64_t n, std::vector<std::string> acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto c = al_at(s, i);
    if (((c >= int64_t{65}) && (c <= int64_t{90})) ||
      ((c >= int64_t{97}) && (c <= int64_t{122})) ||
      ((c >= int64_t{48}) && (c <= int64_t{57}))) {
      return xal_as_var_encode_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_sub(s, i, al_fx_add(i, int64_t{1})), acc)
      );
    } else if (c == int64_t{95}) {
      return xal_as_var_encode_loop(s, al_fx_add(i, int64_t{1}), n, al_cons("_u", acc));
    } else if (c == int64_t{45}) {
      return xal_as_var_encode_loop(s, al_fx_add(i, int64_t{1}), n, al_cons("_d", acc));
    } else {
      return xal_as_var_encode_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(xal_as_hex_escape(c), acc)
      );
    }
  }
}

/// Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols.
[[nodiscard]] std::string xal_as_var_base(std::string raw) {
  return al_cat("v_", xal_as_var_encode_loop(raw, int64_t{0}, al_len(raw), {}));
}

/// Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token.
// local
[[nodiscard]] bool xal_as_ident_byte_p(int64_t c) {
  return (((c >= int64_t{65}) && (c <= int64_t{90})) ||
    ((c >= int64_t{97}) && (c <= int64_t{122})) ||
    ((c >= int64_t{48}) && (c <= int64_t{57})) ||
    (c == int64_t{95}) ||
    (c == int64_t{39}));
}

/// Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`.
// local
[[nodiscard]] bool xal_as_ident_used_loop(std::string nm, int64_t nlen, std::string src, int64_t slen, int64_t i, bool in_str) {
  if (i >= slen) {
    return false;
  } else {
    const auto c = al_at(src, i);
    if (in_str) {
      if (c == int64_t{92}) {
        return xal_as_ident_used_loop(nm, nlen, src, slen, al_fx_add(i, int64_t{2}), true);
      } else if (c == int64_t{34}) {
        return xal_as_ident_used_loop(nm, nlen, src, slen, al_fx_add(i, int64_t{1}), false);
      } else {
        return xal_as_ident_used_loop(nm, nlen, src, slen, al_fx_add(i, int64_t{1}), true);
      }
    } else if (c == int64_t{34}) {
      return xal_as_ident_used_loop(nm, nlen, src, slen, al_fx_add(i, int64_t{1}), true);
    } else if ((al_fx_add(i, nlen) <= slen) &&
      al_string_eq_at(src, i, nm) &&
      ((i == int64_t{0}) || (!(xal_as_ident_byte_p(al_at(src, al_fx_sub(i, int64_t{1})))))) &&
      ((al_fx_add(i, nlen) == slen) || (!(xal_as_ident_byte_p(al_at(src, al_fx_add(i, nlen))))))) {
      return true;
    } else {
      return xal_as_ident_used_loop(nm, nlen, src, slen, al_fx_add(i, int64_t{1}), false);
    }
  }
}

/// Returns true when Lean identifier `nm` is referenced outside string literals in `src`.
[[nodiscard]] bool xal_as_ident_used_p(std::string nm, std::string src) {
  if ((al_len(nm) == int64_t{0}) || al_equal(nm, "_")) {
    return false;
  } else {
    return xal_as_ident_used_loop(nm, al_len(nm), src, al_len(src), int64_t{0}, false);
  }
}

/// Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings.
[[nodiscard]] std::string xal_as_blank_unused(std::string nm, std::string body) {
  if (xal_as_ident_used_p(nm, body)) {
    return nm;
  } else {
    return "_";
  }
}

/// Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty).
[[nodiscard]] std::string xal_as_tuple_type(std::vector<std::string> tys) {
  if (al_list_empty(tys)) {
    return "Unit";
  } else if (al_list_empty(al_tail(tys))) {
    return al_head(tys);
  } else {
    return al_cat(al_head(tys), " × (", xal_as_tuple_type(al_tail(tys)), ")");
  }
}

/// Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty).
[[nodiscard]] std::string xal_as_tuple_val(std::vector<std::string> vs) {
  if (al_list_empty(vs)) {
    return "()";
  } else if (al_list_empty(al_tail(vs))) {
    return al_head(vs);
  } else {
    return al_cat("(", al_head(vs), ", ", xal_as_tuple_val(al_tail(vs)), ")");
  }
}

/// Formats a right-nested Lean pattern tuple blanking any variable unused in `body`.
[[nodiscard]] std::string xal_as_tuple_pat(std::vector<std::string> vs, std::string body) {
  if (al_list_empty(vs)) {
    return "_";
  } else if (al_list_empty(al_tail(vs))) {
    return xal_as_blank_unused(al_head(vs), body);
  } else {
    return al_cat("(", xal_as_blank_unused(al_head(vs), body), ", ", xal_as_tuple_pat(al_tail(vs), body), ")");
  }
}

/// Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings.
[[nodiscard]] std::vector<std::string> xal_as_mslots_types(std::vector<std::pair<std::string, AlSym>> mslots, std::vector<std::string> acc) {
  if (al_list_empty(mslots)) {
    return al_reverse(acc);
  } else {
    return xal_as_mslots_types(
      al_tail(mslots),
      al_cons((al_eq(al_tail(al_head(mslots)), al_sym("io")) ? "IoEnv σ" : "Slice"), acc)
    );
  }
}

/// Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression.
[[nodiscard]] std::string xal_as_pack_ms(std::vector<std::pair<std::string, AlSym>> mslots, std::unordered_map<std::string, std::string> live) {
  return xal_as_tuple_val(xal_as_live_vars(mslots, live, {}));
}

/// Collects current live Lean variable names for `mslots` in slot order.
[[nodiscard]] std::vector<std::string> xal_as_live_vars(std::vector<std::pair<std::string, AlSym>> mslots, std::unordered_map<std::string, std::string> live, std::vector<std::string> acc) {
  if (al_list_empty(mslots)) {
    return al_reverse(acc);
  } else {
    return xal_as_live_vars(
      al_tail(mslots),
      live,
      al_cons(al_get(live, al_head(al_head(mslots))), acc)
    );
  }
}

/// Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`.
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_fresh_var([[maybe_unused]] std::string _pfx, std::vector<AlVal> est) {
  const auto id = al_at_c<0>(est);
  const auto nm = al_cat("t_", al_str(id));
  return std::pair<std::string, std::vector<AlVal>>{nm, std::vector<AlVal>{
    al_fx_add(id, int64_t{1}),
    al_at_c<1>(est),
    al_at_c<2>(est),
    al_at_c<3>(est),
    al_at_c<4>(est),
    al_at_c<5>(est),
    al_at_c<6>(est),
  }};
}

/// Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`.
[[nodiscard]] std::pair<int64_t, std::vector<AlVal>> xal_as_fresh_lid(std::vector<AlVal> est) {
  const auto lid = al_at_c<1>(est);
  return std::pair<int64_t, std::vector<AlVal>>{lid, std::vector<AlVal>{
    al_at_c<0>(est),
    al_fx_add(lid, int64_t{1}),
    al_at_c<2>(est),
    al_at_c<3>(est),
    al_at_c<4>(est),
    al_at_c<5>(est),
    al_at_c<6>(est),
  }};
}

/// Updates `est`'s `live` map for one mutable state slot `key -> new-var`.
[[nodiscard]] std::vector<AlVal> xal_as_set_live(std::vector<AlVal> est, std::string key, std::string v) {
  return std::vector<AlVal>{
    al_at_c<0>(est),
    al_at_c<1>(est),
    al_at_c<2>(est),
    al_at_c<3>(est),
    al_put(al_at_c<4>(est), key, v),
    al_at_c<5>(est),
    al_at_c<6>(est),
  };
}

/// Replaces `est`'s `live` map completely.
[[nodiscard]] std::vector<AlVal> xal_as_replace_live(std::vector<AlVal> est, std::unordered_map<std::string, std::string> nlive) {
  return std::vector<AlVal>{
    al_at_c<0>(est),
    al_at_c<1>(est),
    al_at_c<2>(est),
    al_at_c<3>(est),
    nlive,
    al_at_c<5>(est),
    al_at_c<6>(est),
  };
}

/// Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`.
[[nodiscard]] std::vector<AlVal> xal_as_replace_scope(std::vector<AlVal> est, std::unordered_map<std::string, int64_t> nscope) {
  return std::vector<AlVal>{
    al_at_c<0>(est),
    al_at_c<1>(est),
    nscope,
    al_at_c<3>(est),
    al_at_c<4>(est),
    al_at_c<5>(est),
    al_at_c<6>(est),
  };
}

/// Updates `est`'s `vals` map for lexical id `lid -> new-var`.
[[nodiscard]] std::vector<AlVal> xal_as_set_val(std::vector<AlVal> est, int64_t lid, std::string v) {
  return std::vector<AlVal>{
    al_at_c<0>(est),
    al_at_c<1>(est),
    al_at_c<2>(est),
    al_put(al_at_c<3>(est), lid, v),
    al_at_c<4>(est),
    al_at_c<5>(est),
    al_at_c<6>(est),
  };
}

/// Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`.
[[nodiscard]] std::vector<AlVal> xal_as_bind_scalar(std::vector<AlVal> est, std::string src_nm, std::string lv) {
  const auto r = xal_as_fresh_lid(est);
  const auto lid = al_head(r);
  const auto e1 = al_tail(r);
  return std::vector<AlVal>{
    al_at_c<0>(e1),
    al_at_c<1>(e1),
    al_put(al_at_c<2>(e1), src_nm, lid),
    al_put(al_at_c<3>(e1), lid, lv),
    al_at_c<4>(e1),
    al_at_c<5>(e1),
    al_at_c<6>(e1),
  };
}

/// Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`.
[[nodiscard]] std::vector<AlVal> xal_as_fresh_slots(std::vector<std::pair<std::string, AlSym>> slots, std::unordered_map<std::string, std::string> live, std::vector<AlVal> est, std::vector<std::string> acc) {
  if (al_list_empty(slots)) {
    return std::vector<AlVal>{al_reverse(acc), live, est};
  } else {
    const auto sl = al_head(slots);
    const auto k = al_head(sl);
    const auto pfx = al_if(al_eq(al_tail(sl), al_sym("io")), [&]() { return "io"; }, [&]() { return xal_as_var_base(k); });
    const auto fv = xal_as_fresh_var(pfx, est);
    return xal_as_fresh_slots(
      al_tail(slots),
      al_put(live, k, al_head(fv)),
      al_tail(fv),
      al_cons(al_head(fv), acc)
    );
  }
}

/// Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`.
// local
[[nodiscard]] int64_t xal_as_scan_ident_end(std::string src, int64_t slen, int64_t i) {
  if ((i < slen) && xal_as_ident_byte_p(al_at(src, i))) {
    return xal_as_scan_ident_end(src, slen, al_fx_add(i, int64_t{1}));
  } else {
    return i;
  }
}

/// Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_as_collect_idents_loop(std::string src, int64_t slen, int64_t i, bool in_str, std::unordered_map<std::string, bool> acc) {
  if (i >= slen) {
    return acc;
  } else {
    const auto c = al_at(src, i);
    if (in_str) {
      if (c == int64_t{92}) {
        return xal_as_collect_idents_loop(src, slen, al_fx_add(i, int64_t{2}), true, acc);
      } else if (c == int64_t{34}) {
        return xal_as_collect_idents_loop(src, slen, al_fx_add(i, int64_t{1}), false, acc);
      } else {
        return xal_as_collect_idents_loop(src, slen, al_fx_add(i, int64_t{1}), true, acc);
      }
    } else if (c == int64_t{34}) {
      return xal_as_collect_idents_loop(src, slen, al_fx_add(i, int64_t{1}), true, acc);
    } else if (xal_as_ident_byte_p(c)) {
      const auto j = xal_as_scan_ident_end(src, slen, al_fx_add(i, int64_t{1}));
      const auto tok = al_sub(src, i, j);
      const auto acc2 = al_if(al_has(acc, tok), [&]() { return acc; }, [&]() { return al_put(acc, tok, true); });
      return xal_as_collect_idents_loop(src, slen, j, false, acc2);
    } else {
      return xal_as_collect_idents_loop(src, slen, al_fx_add(i, int64_t{1}), false, acc);
    }
  }
}

/// Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings.
// local
[[nodiscard]] std::string xal_as_blank_from_set(std::string nm, std::unordered_map<std::string, bool> used) {
  if ((al_len(nm) > int64_t{0}) && (!(al_equal(nm, "_"))) && al_has(used, nm)) {
    return nm;
  } else {
    return "_";
  }
}

/// Appends `n` closing parentheses onto `sb`.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf xal_as_push_rparens(Strbuf sb, int64_t n) {
  if (n <= int64_t{0}) {
    return sb;
  } else {
    return xal_as_push_rparens(strbuf_push_byte_bang(sb, int64_t{41}), al_fx_sub(n, int64_t{1}));
  }
}

/// Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xal_as_tuple_pat_sb(std::vector<std::string> vs, std::unordered_map<std::string, bool> used, int64_t opens, Strbuf sb) {
  if (al_list_empty(al_tail(vs))) {
    const Strbuf sb1 = strbuf_push_str_bang(sb, xal_as_blank_from_set(al_head(vs), used)); // !unique
    const Strbuf sb2 = xal_as_push_rparens(sb1, opens); // !unique
    return strbuf_to_str(sb2);
  } else {
    const Strbuf sb1 = strbuf_push_byte_bang(sb, int64_t{40}); // !unique
    const Strbuf sb2 = strbuf_push_str_bang(sb1, xal_as_blank_from_set(al_head(vs), used)); // !unique
    const Strbuf sb3 = strbuf_push_str_bang(sb2, ", "); // !unique
    return xal_as_tuple_pat_sb(al_tail(vs), used, al_fx_add(opens, int64_t{1}), sb3);
  }
}

/// Formats a right-nested Lean pattern tuple blanking any variable absent from `used`.
// local
[[nodiscard]] std::string xal_as_tuple_pat_set(std::vector<std::string> vs, std::unordered_map<std::string, bool> used) {
  if (al_list_empty(vs)) {
    return "_";
  } else if (al_list_empty(al_tail(vs))) {
    return xal_as_blank_from_set(al_head(vs), used);
  } else {
    return xal_as_tuple_pat_sb(vs, used, int64_t{0}, strbuf_new(int64_t{64}));
  }
}

/// Appends `n` ASCII space bytes onto `sb` in 64-byte chunks.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf xal_as_push_spaces(Strbuf sb, int64_t n) {
  const auto sp64 = "                                                                ";
  if (n <= int64_t{0}) {
    return sb;
  } else if (n >= int64_t{64}) {
    return xal_as_push_spaces(strbuf_push_str_bang(sb, sp64), al_fx_sub(n, int64_t{64}));
  } else {
    return strbuf_push_slice_bang(sb, sp64, int64_t{0}, n);
  }
}

/// Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf xal_as_push_indented_loop(Strbuf sb, std::string s, int64_t i, int64_t n, int64_t sp) {
  const auto hit = al_bytes_find_byte(s, i, int64_t{10});
  if ((hit < int64_t{0}) || (al_fx_add(hit, int64_t{1}) == n)) {
    return strbuf_push_slice_bang(sb, s, i, n);
  } else {
    const Strbuf sb1 = strbuf_push_slice_bang(sb, s, i, al_fx_add(hit, int64_t{1})); // !unique
    const Strbuf sb2 = xal_as_push_spaces(sb1, sp); // !unique
    return xal_as_push_indented_loop(sb2, s, al_fx_add(hit, int64_t{1}), n, sp);
  }
}

/// Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
[[nodiscard]] Strbuf xal_as_push_indented(Strbuf sb, std::string s, int64_t sp) {
  if (sp <= int64_t{0}) {
    return strbuf_push_str_bang(sb, s);
  } else {
    return xal_as_push_indented_loop(xal_as_push_spaces(sb, sp), s, int64_t{0}, al_len(s), sp);
  }
}

/// Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xal_as_indent_sb(Strbuf sb, std::string s, int64_t i, int64_t n, std::string pad) {
  const auto hit = al_bytes_find_byte(s, i, int64_t{10});
  if ((hit < int64_t{0}) || (al_fx_add(hit, int64_t{1}) == n)) {
    return strbuf_to_str(strbuf_push_slice_bang(sb, s, i, n));
  } else {
    const Strbuf sb1 = strbuf_push_slice_bang(sb, s, i, al_fx_add(hit, int64_t{1})); // !unique
    const Strbuf sb2 = strbuf_push_str_bang(sb1, pad); // !unique
    return xal_as_indent_sb(sb2, s, al_fx_add(hit, int64_t{1}), n, pad);
  }
}

/// Formats an indented block by prefixing `pad` to every line of `s`.
[[nodiscard]] std::string xal_as_indent(std::string s, std::string pad) {
  const auto n = al_len(s);
  return xal_as_indent_sb(
    strbuf_push_str_bang(strbuf_new(al_fx_add(n, al_len(pad))), pad),
    s,
    int64_t{0},
    n,
    pad
  );
}

/// Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags.
// local
[[nodiscard]] std::pair<std::string, bool> xal_as_step_header(std::vector<AlVal> st, std::unordered_map<std::string, bool> used) {
  const auto tag = al_at_c<0>(st);
  if (al_eq(tag, al_sym("let-val"))) {
    return std::pair<std::string, bool>{al_cat("let ", xal_as_blank_from_set(al_at_c<1>(st), used), " : ", al_at_c<2>(st), " := ", al_at_c<3>(st), "\n"), nullptr};
  } else if (al_eq(tag, al_sym("let-tuple"))) {
    return std::pair<std::string, bool>{al_cat("let ", xal_as_tuple_pat_set(al_at_c<1>(st), used), " := ", al_at_c<2>(st), "\n"), nullptr};
  } else if (al_eq(tag, al_sym("opt-val"))) {
    return std::pair<std::string, bool>{al_cat("match ", al_at_c<2>(st), " with\n", "| none => SRes.trap ", al_at_c<3>(st), "\n", "| some ", xal_as_blank_from_set(al_at_c<1>(st), used), " =>\n"), true};
  } else if (al_eq(tag, al_sym("opt-pair"))) {
    return std::pair<std::string, bool>{al_cat("match ", al_at_c<3>(st), " with\n", "| none => SRes.trap ", al_at_c<4>(st), "\n", "| some (", xal_as_blank_from_set(al_at_c<1>(st), used), ", ", xal_as_blank_from_set(al_at_c<2>(st), used), ") =>\n"), true};
  } else if (al_eq(tag, al_sym("sres-sub"))) {
    return std::pair<std::string, bool>{al_cat("match ", al_at_c<3>(st), " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok ", xal_as_blank_from_set(al_at_c<1>(st), used), " ", xal_as_tuple_pat_set(al_at_c<2>(st), used), " =>\n"), true};
  } else if (al_eq(tag, al_sym("sres-call"))) {
    return std::pair<std::string, bool>{al_cat("match ", al_at_c<1>(st), " with\n", "| SRes.trap ", al_at_c<3>(st), " => SRes.trap ", al_at_c<4>(st), "\n", "| SRes.outOfFuel ", al_at_c<5>(st), " => SRes.outOfFuel ", al_at_c<6>(st), "\n", "| SRes.ok ", xal_as_blank_from_set(al_at_c<2>(st), used), " ", xal_as_tuple_pat_set(al_at_c<7>(st), used), " =>\n"), true};
  } else {
    return std::pair<std::string, bool>{"", nullptr};
  }
}

/// Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers.
// local
[[nodiscard]] std::vector<std::pair<std::string, bool>> xal_as_resolve_steps(std::vector<std::vector<AlVal>> steps, std::unordered_map<std::string, bool> used, std::vector<std::pair<std::string, bool>> acc) {
  if (al_list_empty(steps)) {
    return acc;
  } else {
    const auto item = xal_as_step_header(al_head(steps), used);
    const auto hdr = al_head(item);
    if (al_len(hdr) == int64_t{0}) {
      return xal_as_resolve_steps(al_tail(steps), used, acc);
    } else {
      return xal_as_resolve_steps(
        al_tail(steps),
        xal_as_collect_idents_loop(hdr, al_len(hdr), int64_t{0}, false, used),
        al_cons(item, acc)
      );
    }
  }
}

/// Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string xal_as_emit_steps_sb(std::vector<std::pair<std::string, bool>> items, int64_t depth, std::string body, Strbuf sb) {
  if (al_list_empty(items)) {
    if (al_len(body) == int64_t{0}) {
      return strbuf_to_str(sb);
    } else {
      return strbuf_to_str(xal_as_push_indented(sb, body, al_fx_mul(depth, int64_t{2})));
    }
  } else {
    const auto it = al_head(items);
    const Strbuf sb1 = xal_as_push_indented(sb, al_head(it), al_fx_mul(depth, int64_t{2})); // !unique
    const auto nd = al_if(al_truthy(al_tail(it)), [&]() { return al_fx_add(depth, int64_t{1}); }, [&]() { return depth; });
    return xal_as_emit_steps_sb(al_tail(items), nd, body, sb1);
  }
}

/// Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`.
[[nodiscard]] std::string xal_as_wrap_steps(std::vector<std::vector<AlVal>> steps, std::string body) {
  if (al_list_empty(steps)) {
    return body;
  } else {
    const auto used = xal_as_collect_idents_loop(body, al_len(body), int64_t{0}, false, {});
    const auto items = xal_as_resolve_steps(steps, used, {});
    if (al_list_empty(items)) {
      return body;
    } else {
      return xal_as_emit_steps_sb(
        items,
        int64_t{0},
        body,
        strbuf_new(al_fx_add(al_len(body), int64_t{256}))
      );
    }
  }
}

/// Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term).
[[nodiscard]] bool xal_as_expr_pure_p(AlVal x) {
  if (al_is_int(x) || al_is_sym(x)) {
    return true;
  } else if (!(al_is_pair(x) && al_truthy(xal_proper_list_p(x)) && al_is_sym(al_head(x)))) {
    return false;
  } else {
    const auto op = al_head(x);
    if (al_eq(op, al_sym("len")) || al_eq(op, al_sym("sizeof")) || al_eq(op, al_sym("offsetof"))) {
      return true;
    } else if (al_eq(op, al_sym("+")) ||
      al_eq(op, al_sym("-")) ||
      al_eq(op, al_sym("*")) ||
      al_eq(op, al_sym("umulh")) ||
      al_eq(op, al_sym("mulh")) ||
      al_eq(op, al_sym("bit-and")) ||
      al_eq(op, al_sym("bit-or")) ||
      al_eq(op, al_sym("bit-xor")) ||
      al_eq(op, al_sym("shl")) ||
      al_eq(op, al_sym("shr")) ||
      al_eq(op, al_sym("sar")) ||
      al_eq(op, al_sym("=")) ||
      al_eq(op, al_sym("!=")) ||
      al_eq(op, al_sym("<")) ||
      al_eq(op, al_sym("<=")) ||
      al_eq(op, al_sym(">")) ||
      al_eq(op, al_sym(">=")) ||
      al_eq(op, al_sym("u<")) ||
      al_eq(op, al_sym("u<=")) ||
      al_eq(op, al_sym("u>")) ||
      al_eq(op, al_sym("u>=")) ||
      al_eq(op, al_sym("ctz")) ||
      al_eq(op, al_sym("clz")) ||
      al_eq(op, al_sym("popcnt")) ||
      al_eq(op, al_sym("popcnt-swar")) ||
      al_eq(op, al_sym("bswap64")) ||
      al_eq(op, al_sym("neg")) ||
      al_eq(op, al_sym("bit-not")) ||
      al_eq(op, al_sym("and")) ||
      al_eq(op, al_sym("or")) ||
      al_eq(op, al_sym("not")) ||
      al_eq(op, al_sym("if"))) {
      return al_truthy(xal_list_all_p(xal_as_expr_pure_p, al_tail(x)));
    } else {
      return false;
    }
  }
}

/// Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param).
[[nodiscard]] std::string xal_as_slice_cur_var(std::string snm, std::vector<AlVal> ectx, std::vector<AlVal> est) {
  const auto live = al_at_c<4>(est);
  if (al_has(live, snm)) {
    return al_narrow<std::string>(al_get(live, snm));
  } else {
    return al_narrow<std::string>(al_get(al_at_c<8>(ectx), snm));
  }
}

/// Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`.
[[nodiscard]] std::string xal_as_emit_lit(AlVal n) {
  if (n < int64_t{0}) {
    return al_cat("(sWord (", al_str(n), "))");
  } else {
    return al_cat("(sWord ", al_str(n), ")");
  }
}

/// Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`.
// local
[[nodiscard]] std::string xal_as_fmt_binop(AlSym op, std::string a, std::string b) {
  if (al_eq(op, al_sym("+"))) {
    return al_cat("(", a, " + ", b, ")");
  } else if (al_eq(op, al_sym("-"))) {
    return al_cat("(", a, " - ", b, ")");
  } else if (al_eq(op, al_sym("*"))) {
    return al_cat("(", a, " * ", b, ")");
  } else if (al_eq(op, al_sym("umulh"))) {
    return al_cat("(sUmulh ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("mulh"))) {
    return al_cat("(sMulh ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("bit-and"))) {
    return al_cat("(", a, " &&& ", b, ")");
  } else if (al_eq(op, al_sym("bit-or"))) {
    return al_cat("(", a, " ||| ", b, ")");
  } else if (al_eq(op, al_sym("bit-xor"))) {
    return al_cat("(", a, " ^^^ ", b, ")");
  } else if (al_eq(op, al_sym("shl"))) {
    return al_cat("(sShl ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("shr"))) {
    return al_cat("(sShr ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("sar"))) {
    return al_cat("(sSar ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("="))) {
    return al_cat("(", a, " == ", b, ")");
  } else if (al_eq(op, al_sym("!="))) {
    return al_cat("(", a, " != ", b, ")");
  } else if (al_eq(op, al_sym("<"))) {
    return al_cat("(BitVec.slt ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("<="))) {
    return al_cat("(BitVec.sle ", a, " ", b, ")");
  } else if (al_eq(op, al_sym(">"))) {
    return al_cat("(BitVec.slt ", b, " ", a, ")");
  } else if (al_eq(op, al_sym(">="))) {
    return al_cat("(BitVec.sle ", b, " ", a, ")");
  } else if (al_eq(op, al_sym("u<"))) {
    return al_cat("(BitVec.ult ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("u<="))) {
    return al_cat("(BitVec.ule ", a, " ", b, ")");
  } else if (al_eq(op, al_sym("u>"))) {
    return al_cat("(BitVec.ult ", b, " ", a, ")");
  } else if (al_eq(op, al_sym("u>="))) {
    return al_cat("(BitVec.ule ", b, " ", a, ")");
  } else {
    return al_cat("(", a, " + ", b, ")");
  }
}

/// Emits a unary ALU expression over already-emitted Lean operand string `a`.
// local
[[nodiscard]] std::string xal_as_fmt_unop(AlSym op, std::string a) {
  if (al_eq(op, al_sym("ctz"))) {
    return al_cat("(sCtz ", a, ")");
  } else if (al_eq(op, al_sym("clz"))) {
    return al_cat("(sClz ", a, ")");
  } else if (al_eq(op, al_sym("popcnt"))) {
    return al_cat("(sPopcnt ", a, ")");
  } else if (al_eq(op, al_sym("popcnt-swar"))) {
    return al_cat("(sPopcntSwar ", a, ")");
  } else if (al_eq(op, al_sym("bswap64"))) {
    return al_cat("(sBswap64 ", a, ")");
  } else if (al_eq(op, al_sym("neg"))) {
    return al_cat("(-", a, ")");
  } else if (al_eq(op, al_sym("bit-not"))) {
    return al_cat("(~~~", a, ")");
  } else {
    return a;
  }
}

/// Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`.
// local
[[nodiscard]] std::string xal_as_emit_pure_logic(AlSym op, std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est) {
  const auto sep = (al_eq(op, al_sym("and")) ? " && " : " || ");
  const auto parts = xal_as_emit_pure_list(xs, ectx, est, {});
  if (al_list_empty(al_tail(parts))) {
    return al_head(parts);
  } else {
    return al_cat("(", xal_join(parts, sep), ")");
  }
}

/// Emits a list of guaranteed-pure expressions into Lean strings.
// local
[[nodiscard]] std::vector<std::string> xal_as_emit_pure_list(std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return al_reverse(acc);
  } else {
    const auto r = xal_as_emit_expr(al_head(xs), ectx, est, {});
    return xal_as_emit_pure_list(al_tail(xs), ectx, est, al_cons(al_at_c<0>(r), acc));
  }
}

/// Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_logic_sres(AlSym op, std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est) {
  const auto r = xal_as_emit_expr(al_head(xs), ectx, est, {});
  const auto v = al_at_c<0>(r);
  const auto e1 = al_at_c<1>(r);
  const auto st1 = al_at_c<2>(r);
  const auto ms1 = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
  if (al_list_empty(al_tail(xs))) {
    return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(st1, al_cat("SRes.ok ", v, " ", ms1)), e1};
  } else {
    const auto rest_r = xal_as_emit_logic_sres(op, al_tail(xs), ectx, e1);
    const auto rest_s = al_head(rest_r);
    const auto e2 = al_tail(rest_r);
    const auto branch = al_if(al_eq(op, al_sym("and")), [&]() { return al_cat("if !(", v, ") then\n  SRes.ok false ", ms1, "\nelse\n", xal_as_indent(rest_s, "  ")); }, [&]() { return al_cat("if ", v, " then\n  SRes.ok true ", ms1, "\nelse\n", xal_as_indent(rest_s, "  ")); });
    return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(st1, branch), e2};
  }
}

/// Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_if_expr_sres(AlVal c, AlVal a, AlVal b, std::vector<AlVal> ectx, std::vector<AlVal> est) {
  const auto rc = xal_as_emit_expr(c, ectx, est, {});
  const auto cv = al_at_c<0>(rc);
  const auto e1 = al_at_c<1>(rc);
  const auto stc = al_at_c<2>(rc);
  const auto ra = xal_as_emit_expr(a, ectx, e1, {});
  const auto ea = al_at_c<1>(ra);
  const auto sa = xal_as_wrap_steps(
    al_at_c<2>(ra),
    al_cat("SRes.ok ", al_at_c<0>(ra), " ", xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(ea)))
  );
  const auto e1b = std::vector<AlVal>{
    al_at_c<0>(ea),
    al_at_c<1>(ea),
    al_at_c<2>(e1),
    al_at_c<3>(e1),
    al_at_c<4>(e1),
    al_at_c<5>(ea),
    al_at_c<6>(ea),
  };
  const auto rb = xal_as_emit_expr(b, ectx, e1b, {});
  const auto eb = al_at_c<1>(rb);
  const auto sb = xal_as_wrap_steps(
    al_at_c<2>(rb),
    al_cat("SRes.ok ", al_at_c<0>(rb), " ", xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(eb)))
  );
  const auto body = al_cat("if ", cv, " then\n", xal_as_indent(sa, "  "), "\nelse\n", xal_as_indent(sb, "  "));
  return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(stc, body), eb};
}

/// Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_call_args(std::vector<AlVal> args, std::vector<std::vector<AlVal>> cparams, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps, std::vector<std::string> a_strs, std::unordered_map<std::string, std::string> sl_map) {
  if (al_list_empty(args)) {
    return std::vector<AlVal>{al_reverse(a_strs), sl_map, est, steps};
  } else {
    const auto a = al_head(args);
    const auto cp = al_head(cparams);
    const auto pnm = al_at_c<0>(cp);
    const auto pk = al_at_c<1>(cp);
    if (al_eq(pk, al_sym("i64"))) {
      const auto r = xal_as_emit_expr(a, ectx, est, steps);
      return xal_as_emit_call_args(
        al_tail(args),
        al_tail(cparams),
        ectx,
        al_at_c<1>(r),
        al_at_c<2>(r),
        al_cons(al_at_c<0>(r), a_strs),
        sl_map
      );
    } else {
      const auto snm = al_str(a);
      const auto svar = xal_as_slice_cur_var(snm, ectx, est);
      return xal_as_emit_call_args(
        al_tail(args),
        al_tail(cparams),
        ectx,
        est,
        steps,
        al_cons(svar, a_strs),
        al_put(sl_map, pnm, snm)
      );
    }
  }
}

/// Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback.
// local
[[nodiscard]] std::vector<std::pair<std::string, AlSym>> xal_as_map_callee_slots(std::vector<std::pair<std::string, AlSym>> cms, std::unordered_map<std::string, std::string> sl_map, std::vector<std::pair<std::string, AlSym>> acc) {
  if (al_list_empty(cms)) {
    return al_reverse(acc);
  } else {
    const auto sl = al_head(cms);
    const auto k = al_head(sl);
    const auto kind = al_tail(sl);
    const auto ck = al_if(al_eq(kind, al_sym("io")), [&]() { return "io"; }, [&]() { return al_get(sl_map, k); });
    return xal_as_map_callee_slots(al_tail(cms), sl_map, al_cons(al_cons(ck, kind), acc));
  }
}

/// Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_call_leaf(std::vector<AlVal> x, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  const auto cnm = al_str(al_nth(int64_t{1}, x));
  const auto cal = al_get(al_at_c<2>(ectx), cnm);
  const auto cparams = al_at_c<1>(cal);
  const auto cio = al_at_c<4>(cal);
  const auto cms = al_at_c<6>(cal);
  const auto ar = xal_as_emit_call_args(al_tail(al_tail(x)), cparams, ectx, est, steps, {}, {});
  const auto a_strs = al_at_c<0>(ar);
  const auto sl_map = al_at_c<1>(ar);
  const auto e1 = al_at_c<2>(ar);
  const auto st1 = al_at_c<3>(ar);
  const auto live_before = al_at_c<4>(e1);
  const auto full_args = al_if(al_truthy(cio), [&]() { return xal_append_fast(a_strs, al_list("oracle", al_get(live_before, "io"))); }, [&]() { return a_strs; });
  const auto cal_ref = al_cat(al_at_c<9>(ectx), ".", xal_as_fn_ident(cnm));
  const auto call_expr = al_if(al_is_null(full_args), [&]() { return cal_ref; }, [&]() { return al_cat(cal_ref, " ", xal_join(full_args, " ")); });
  const auto mapped = xal_as_map_callee_slots(cms, sl_map, {});
  const auto rv = xal_as_fresh_var("rv", e1);
  const auto tr = xal_as_fresh_slots(mapped, live_before, al_tail(rv), {});
  const auto of = xal_as_fresh_slots(mapped, live_before, al_at_c<2>(tr), {});
  const auto ok = xal_as_fresh_slots(mapped, live_before, al_at_c<2>(of), {});
  const auto tpat = al_if(al_is_null(al_at_c<0>(tr)), [&]() { return "_"; }, [&]() { return xal_as_tuple_val(al_at_c<0>(tr)); });
  const auto tms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<1>(tr));
  const auto opat = al_if(al_is_null(al_at_c<0>(of)), [&]() { return "_"; }, [&]() { return xal_as_tuple_val(al_at_c<0>(of)); });
  const auto oms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<1>(of));
  const auto e2 = xal_as_replace_live(al_at_c<2>(ok), al_at_c<1>(ok));
  const auto step = std::vector<AlVal>{
    al_sym("sres-call"),
    call_expr,
    al_head(rv),
    tpat,
    tms,
    opat,
    oms,
    al_at_c<0>(ok),
  };
  return std::vector<AlVal>{al_head(rv), e2, al_cons(step, st1)};
}

/// Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_isa_expr(std::vector<AlVal> x, AlSym op, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  const auto r_op = [&]() -> AlVal {
    if (al_eq(op, al_sym("a64-mrs"))) {
      const auto si = xal_as_sysreg_info(al_str(al_nth(int64_t{1}, x)));
      const auto sr = al_if(al_is_null(si), [&]() { return ""; }, [&]() { return al_head(si); });
      return std::vector<AlVal>{al_cat("(IoOp.a64Mrs \"", sr, "\")"), est, steps};
    } else if (al_eq(op, al_sym("x64-rdtsc"))) {
      return std::vector<AlVal>{"IoOp.x64Rdtsc", est, steps};
    } else {
      const auto ra = xal_as_emit_expr(al_nth(int64_t{1}, x), ectx, est, steps);
      const auto av = al_at_c<0>(ra);
      const auto ops = [&]() -> AlVal {
        if (al_eq(op, al_sym("x64-in8"))) {
          return al_cat("(IoOp.x64In 1 ", av, ")");
        } else if (al_eq(op, al_sym("x64-in16"))) {
          return al_cat("(IoOp.x64In 2 ", av, ")");
        } else if (al_eq(op, al_sym("x64-in32"))) {
          return al_cat("(IoOp.x64In 4 ", av, ")");
        } else {
          return al_cat("(IoOp.x64Rdmsr ", av, ")");
        }
      }();
      return std::vector<AlVal>{ops, al_at_c<1>(ra), al_at_c<2>(ra)};
    }
  }();
  const auto e1 = al_at_c<1>(r_op);
  const auto st1 = al_at_c<2>(r_op);
  const auto io_cur = al_get(al_at_c<4>(e1), "io");
  const auto rv = xal_as_fresh_var("isa", e1);
  const auto nio = xal_as_fresh_var("io", al_tail(rv));
  const auto e2 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
  const auto rhs = al_cat("sIsaWord oracle ", al_at_c<0>(r_op), " ", io_cur);
  const auto step = std::vector<AlVal>{al_sym("let-tuple"), al_list(al_head(rv), al_head(nio)), rhs};
  return std::vector<AlVal>{al_head(rv), e2, al_cons(step, st1)};
}

/// Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_mem_expr(std::vector<AlVal> x, AlSym op, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  if (al_eq(op, al_sym("len"))) {
    return std::vector<AlVal>{
      al_cat(xal_as_slice_cur_var(al_str(al_nth(int64_t{1}, x)), ectx, est), ".len"),
      est,
      steps,
    };
  } else if (al_eq(op, al_sym("at")) ||
    al_eq(op, al_sym("at-unchecked")) ||
    al_eq(op, al_sym("load-u16")) ||
    al_eq(op, al_sym("load-u32")) ||
    al_eq(op, al_sym("load-u64"))) {
    const auto w = [&]() -> AlVal {
      if (al_eq(op, al_sym("at")) || al_eq(op, al_sym("at-unchecked"))) {
        return int64_t{1};
      } else if (al_eq(op, al_sym("load-u16"))) {
        return int64_t{2};
      } else if (al_eq(op, al_sym("load-u32"))) {
        return int64_t{4};
      } else {
        return int64_t{8};
      }
    }();
    const auto snm = al_str(al_nth(int64_t{1}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, steps);
    const auto e1 = al_at_c<1>(ri);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto rv = xal_as_fresh_var("ld", e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto step = std::vector<AlVal>{
      al_sym("opt-val"),
      al_head(rv),
      al_cat("Slice.load ", al_str(w), " ", svar, " ", al_at_c<0>(ri)),
      ms,
    };
    return std::vector<AlVal>{al_head(rv), al_tail(rv), al_cons(step, al_at_c<2>(ri))};
  } else if (al_eq(op, al_sym("field-get"))) {
    const auto srec = al_get(al_at_c<1>(ectx), al_str(al_nth(int64_t{1}, x)));
    const auto frec = al_get(al_at_c<5>(srec), al_str(al_nth(int64_t{2}, x)));
    const auto snm = al_str(al_nth(int64_t{3}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{4}, x), ectx, est, steps);
    const auto e1 = al_at_c<1>(ri);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto rv = xal_as_fresh_var("fld", e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto expr = al_cat("Slice.fieldLoad ", al_str(al_at_c<1>(frec)), " ", al_str(al_at_c<2>(frec)), " ", svar, " ", al_at_c<0>(ri));
    const auto step = std::vector<AlVal>{al_sym("opt-val"), al_head(rv), expr, ms};
    return std::vector<AlVal>{al_head(rv), al_tail(rv), al_cons(step, al_at_c<2>(ri))};
  } else if (al_eq(op, al_sym("mmio-load-u8")) ||
    al_eq(op, al_sym("mmio-load-u16")) ||
    al_eq(op, al_sym("mmio-load-u32")) ||
    al_eq(op, al_sym("mmio-load-u64"))) {
    const auto w = [&]() -> AlVal {
      if (al_eq(op, al_sym("mmio-load-u8"))) {
        return int64_t{1};
      } else if (al_eq(op, al_sym("mmio-load-u16"))) {
        return int64_t{2};
      } else if (al_eq(op, al_sym("mmio-load-u32"))) {
        return int64_t{4};
      } else {
        return int64_t{8};
      }
    }();
    const auto snm = al_str(al_nth(int64_t{1}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, steps);
    const auto e1 = al_at_c<1>(ri);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto rv = xal_as_fresh_var("mv", e1);
    if (al_equal(al_at_c<3>(ectx), "trace")) {
      const auto nio = xal_as_fresh_var("io", al_tail(rv));
      const auto io_cur = al_get(al_at_c<4>(e1), "io");
      const auto expr = al_cat("Slice.mmioLoad ", al_str(w), " oracle ", svar, " ", al_at_c<0>(ri), " ", io_cur);
      const auto e2 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
      const auto step = std::vector<AlVal>{al_sym("opt-pair"), al_head(rv), al_head(nio), expr, ms};
      return std::vector<AlVal>{al_head(rv), e2, al_cons(step, al_at_c<2>(ri))};
    } else {
      const auto step = std::vector<AlVal>{
        al_sym("opt-val"),
        al_head(rv),
        al_cat("Slice.mmioLoadRam ", al_str(w), " ", svar, " ", al_at_c<0>(ri)),
        ms,
      };
      return std::vector<AlVal>{al_head(rv), al_tail(rv), al_cons(step, al_at_c<2>(ri))};
    }
  } else if (al_eq(op, al_sym("atomic-load-acq-u64"))) {
    const auto snm = al_str(al_nth(int64_t{1}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, steps);
    const auto e1 = al_at_c<1>(ri);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto rv = xal_as_fresh_var("al", e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto step = std::vector<AlVal>{
      al_sym("opt-val"),
      al_head(rv),
      al_cat("Slice.atomicLoadAcq ", svar, " ", al_at_c<0>(ri)),
      ms,
    };
    return std::vector<AlVal>{al_head(rv), al_tail(rv), al_cons(step, al_at_c<2>(ri))};
  } else if (al_eq(op, al_sym("atomic-xadd-u64!"))) {
    const auto snm = al_str(al_nth(int64_t{1}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, steps);
    const auto rd = xal_as_emit_expr(al_nth(int64_t{3}, x), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto e1 = al_at_c<1>(rd);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto rv = xal_as_fresh_var("ax", e1);
    const auto ns = xal_as_fresh_var(xal_as_var_base(snm), al_tail(rv));
    const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
    const auto step = std::vector<AlVal>{
      al_sym("opt-pair"),
      al_head(rv),
      al_head(ns),
      al_cat("Slice.atomicXadd ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rd)),
      ms,
    };
    return std::vector<AlVal>{al_head(rv), e2, al_cons(step, al_at_c<2>(rd))};
  } else {
    const auto snm = al_str(al_nth(int64_t{1}, x));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, steps);
    const auto re = xal_as_emit_expr(al_nth(int64_t{3}, x), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto rd = xal_as_emit_expr(al_nth(int64_t{4}, x), ectx, al_at_c<1>(re), al_at_c<2>(re));
    const auto e1 = al_at_c<1>(rd);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto rv = xal_as_fresh_var("ac", e1);
    const auto ns = xal_as_fresh_var(xal_as_var_base(snm), al_tail(rv));
    const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
    const auto expr = al_cat("Slice.atomicCas ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(re), " ", al_at_c<0>(rd));
    const auto step = std::vector<AlVal>{al_sym("opt-pair"), al_head(rv), al_head(ns), expr, ms};
    return std::vector<AlVal>{al_head(rv), e2, al_cons(step, al_at_c<2>(rd))};
  }
}

/// Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`.
[[nodiscard]] std::vector<AlVal> xal_as_emit_expr(AlVal x, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  if (al_is_int(x)) {
    return std::vector<AlVal>{xal_as_emit_lit(x), est, steps};
  } else if (al_is_sym(x)) {
    const auto lid = al_get(al_at_c<2>(est), al_str(x));
    return std::vector<AlVal>{al_get(al_at_c<3>(est), lid), est, steps};
  } else {
    const auto op = al_head(x);
    if (al_eq(op, al_sym("and")) || al_eq(op, al_sym("or"))) {
      if (xal_as_expr_pure_p(x)) {
        return std::vector<AlVal>{xal_as_emit_pure_logic(op, al_tail(x), ectx, est), est, steps};
      } else {
        const auto sr = xal_as_emit_logic_sres(op, al_tail(x), ectx, est);
        const auto rv = xal_as_fresh_var("b", al_tail(sr));
        const auto fs = xal_as_fresh_slots(al_at_c<5>(ectx), al_at_c<4>(al_tail(rv)), al_tail(rv), {});
        const auto e2 = xal_as_replace_live(al_at_c<2>(fs), al_at_c<1>(fs));
        const auto step = std::vector<AlVal>{
          al_sym("sres-sub"),
          al_head(rv),
          al_at_c<0>(fs),
          al_cat("(", al_head(sr), ")"),
        };
        return std::vector<AlVal>{al_head(rv), e2, al_cons(step, steps)};
      }
    } else if (al_eq(op, al_sym("not"))) {
      const auto r = xal_as_emit_expr(al_nth(int64_t{1}, x), ectx, est, steps);
      return std::vector<AlVal>{al_cat("(!(", al_at_c<0>(r), "))"), al_at_c<1>(r), al_at_c<2>(r)};
    } else if (al_eq(op, al_sym("if"))) {
      if (xal_as_expr_pure_p(x)) {
        const auto rc = xal_as_emit_expr(al_nth(int64_t{1}, x), ectx, est, {});
        const auto ra = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, est, {});
        const auto rb = xal_as_emit_expr(al_nth(int64_t{3}, x), ectx, est, {});
        return std::vector<AlVal>{
          al_cat("(if ", al_at_c<0>(rc), " then ", al_at_c<0>(ra), " else ", al_at_c<0>(rb), ")"),
          est,
          steps,
        };
      } else {
        const auto sr = xal_as_emit_if_expr_sres(
          al_nth(int64_t{1}, x),
          al_nth(int64_t{2}, x),
          al_nth(int64_t{3}, x),
          ectx,
          est
        );
        const auto rv = xal_as_fresh_var("iv", al_tail(sr));
        const auto fs = xal_as_fresh_slots(al_at_c<5>(ectx), al_at_c<4>(al_tail(rv)), al_tail(rv), {});
        const auto e2 = xal_as_replace_live(al_at_c<2>(fs), al_at_c<1>(fs));
        const auto step = std::vector<AlVal>{
          al_sym("sres-sub"),
          al_head(rv),
          al_at_c<0>(fs),
          al_cat("(", al_head(sr), ")"),
        };
        return std::vector<AlVal>{al_head(rv), e2, al_cons(step, steps)};
      }
    } else if (al_eq(op, al_sym("+")) ||
      al_eq(op, al_sym("-")) ||
      al_eq(op, al_sym("*")) ||
      al_eq(op, al_sym("umulh")) ||
      al_eq(op, al_sym("mulh")) ||
      al_eq(op, al_sym("bit-and")) ||
      al_eq(op, al_sym("bit-or")) ||
      al_eq(op, al_sym("bit-xor")) ||
      al_eq(op, al_sym("shl")) ||
      al_eq(op, al_sym("shr")) ||
      al_eq(op, al_sym("sar")) ||
      al_eq(op, al_sym("=")) ||
      al_eq(op, al_sym("!=")) ||
      al_eq(op, al_sym("<")) ||
      al_eq(op, al_sym("<=")) ||
      al_eq(op, al_sym(">")) ||
      al_eq(op, al_sym(">=")) ||
      al_eq(op, al_sym("u<")) ||
      al_eq(op, al_sym("u<=")) ||
      al_eq(op, al_sym("u>")) ||
      al_eq(op, al_sym("u>="))) {
      const auto r1 = xal_as_emit_expr(al_nth(int64_t{1}, x), ectx, est, steps);
      const auto r2 = xal_as_emit_expr(al_nth(int64_t{2}, x), ectx, al_at_c<1>(r1), al_at_c<2>(r1));
      return std::vector<AlVal>{
        xal_as_fmt_binop(op, al_at_c<0>(r1), al_at_c<0>(r2)),
        al_at_c<1>(r2),
        al_at_c<2>(r2),
      };
    } else if (al_eq(op, al_sym("ctz")) ||
      al_eq(op, al_sym("clz")) ||
      al_eq(op, al_sym("popcnt")) ||
      al_eq(op, al_sym("popcnt-swar")) ||
      al_eq(op, al_sym("bswap64")) ||
      al_eq(op, al_sym("neg")) ||
      al_eq(op, al_sym("bit-not"))) {
      const auto r1 = xal_as_emit_expr(al_nth(int64_t{1}, x), ectx, est, steps);
      return std::vector<AlVal>{xal_as_fmt_unop(op, al_at_c<0>(r1)), al_at_c<1>(r1), al_at_c<2>(r1)};
    } else if (al_eq(op, al_sym("sizeof"))) {
      return std::vector<AlVal>{
        xal_as_emit_lit(al_at_c<1>(al_get(al_at_c<1>(ectx), al_str(al_nth(int64_t{1}, x))))),
        est,
        steps,
      };
    } else if (al_eq(op, al_sym("offsetof"))) {
      const auto srec = al_get(al_at_c<1>(ectx), al_str(al_nth(int64_t{1}, x)));
      const auto frec = al_get(al_at_c<5>(srec), al_str(al_nth(int64_t{2}, x)));
      return std::vector<AlVal>{xal_as_emit_lit(al_at_c<1>(frec)), est, steps};
    } else if (al_eq(op, al_sym("call-leaf"))) {
      return xal_as_emit_call_leaf(x, ectx, est, steps);
    } else if (!al_is_null(xal_as_isa_info(op))) {
      return xal_as_emit_isa_expr(x, op, ectx, est, steps);
    } else {
      return xal_as_emit_mem_expr(x, op, ectx, est, steps);
    }
  }
}

