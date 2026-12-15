// [Alien pure view (cpp) | 93 fns, 0 structs | 0 effectful]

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
[[nodiscard]] bool xct_cg_reaches_p(XctAmap adj, std::string want, std::vector<AlVal> wl, XctAmap vis);
[[nodiscard]] XctAmap xct_air_cg_blks(auto bs, XaiCfgMap fns, bool rt_mode, XctAmap seen);
[[nodiscard]] XctAmap xct_air_cg_forms(auto forms, XaiCfgMap fns, bool rt_mode, XctAmap seen);
[[nodiscard]] XctAmap xcb_mir_cg_insts(auto insts, XaiCfgMap mfns, bool a64_p, XctAmap seen);
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_resolve_mir_lbl_loop(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, std::string by_air, bool all_in_fns, int64_t bp, auto bl, bool tied);
[[nodiscard]] XaiCfgMap xct_rec_mark_loop(XaiCfgMap c, std::vector<AlVal> stk, std::string stop);
[[nodiscard]] bool xct_zc_attr_ptr_p(auto v);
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

/// Build entry argument values, tagging exact boxed `(rawbuf, fix)` entry span pairs `(i, i+1)` with
/// `"p:arg<i>"` and `"c:arg<i>"` in slot 13 for proven-disjoint `rt_ffi_zc_*` output span verification.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_entry_args_zc(XaiCfgMap c, XaiStrList kinds, int64_t i, std::vector<AlVal> idxs, XctAmap ovr, auto prev_id, std::vector<AlVal> acc) {
  if (al_is_null(kinds)) {
    return std::make_tuple(c, al_reverse(acc));
  } else {
    const auto ki = al_head(kinds);
    const auto oi = al_get(ovr, i);
    const auto k = al_if(al_is_null(oi), [&]() { return ki; }, [&]() { return oi; });
    const auto sec = xav_list_any_p(
      [=](auto j) -> bool {
        return (j == i);
      },
      idxs
    );
    const auto id = al_cat("arg", al_str(i));
    const auto pair_p = al_and(
      al_is_null(prev_id),
      [&]() -> AlVal {
        return al_and(
          (al_equal(oi, "rawbuf-s") || al_equal(oi, "rawbuf-p")),
          [&]() -> AlVal {
            return al_and(
              (al_equal(ki, "fix") || al_equal(ki, "val")),
              [&]() -> AlVal {
                return al_and(
                  al_is_pair(al_tail(kinds)),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_head(al_tail(kinds)), "fix"),
                      [&]() -> AlVal {
                        return al_and(
                          [&]() -> AlVal {
                            const auto on = al_get(ovr, al_fx_add(i, int64_t{1}));
                            return (al_is_null(on) || al_equal(on, "fix"));
                          }(),
                          [&]() -> AlVal {
                            return (!(al_truthy(xav_list_any_p(
                              [=](auto j) -> bool {
                                return (j == al_fx_add(i, int64_t{1}));
                              },
                              idxs
                            ))));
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
    const auto [c2, av0] = xct_entry_arg(c, k, i, sec);
    const auto av = [&]() -> AlVal {
      if (al_truthy(pair_p)) {
        return al_put(av0, int64_t{13}, al_cat("p:", id));
      } else if (al_is_str(prev_id)) {
        return al_put(av0, int64_t{13}, al_cat("c:", prev_id));
      } else {
        return av0;
      }
    }();
    return xct_entry_args_zc(
      c2,
      al_tail(kinds),
      al_fx_add(i, int64_t{1}),
      idxs,
      ovr,
      al_if(al_truthy(pair_p), [&]() { return id; }, [&]() { return nullptr; }),
      al_cons(av, acc)
    );
  }
}

/// Return the set of functions in call graph `adj` (`fn -> (list callee)`) lying on any directed cycle (`u ->+ u`).
// local
[[nodiscard]] XctAmap xct_cg_rec_fns(XctAmap adj) {
  return xav_list_fold(
    [=](XctAmap acc, std::string u) -> XctAmap {
      if (xct_cg_reaches_p(adj, u, al_narrow<std::vector<AlVal>>(al_get(adj, u)), AlMap{})) {
        return al_put(acc, u, true);
      } else {
        return acc;
      }
    },
    AlMap{},
    al_map_keys(adj)
  );
}

/// True when `want` is reachable from worklist `wl` in call graph `adj` (BFS/DFS with visited map `vis`).
// local
[[nodiscard]] bool xct_cg_reaches_p(XctAmap adj, std::string want, std::vector<AlVal> wl, XctAmap vis) {
  if (al_list_empty(wl)) {
    return false;
  } else {
    const auto v = al_head(wl);
    if (al_equal(v, want)) {
      return true;
    } else if (al_has(vis, v)) {
      return xct_cg_reaches_p(adj, want, al_tail(wl), vis);
    } else {
      return xct_cg_reaches_p(
        adj,
        want,
        xav_append_fast(al_map_get_or(adj, v, nullptr), al_tail(wl)),
        al_put(vis, v, true)
      );
    }
  }
}

/// Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` before memoized rounds.
[[nodiscard]] XctAmap xct_precompute_rec_fns(XaiCfgMap fns, bool rt_mode) {
  const auto adj = xav_list_fold(
    [=](XctAmap acc, std::string fn) -> XctAmap {
      const auto f = al_get(fns, fn);
      const auto bs = al_if((al_is_pair(f) && (xav_list_len(f) >= int64_t{4})), [&]() { return al_tail(al_tail(al_tail(f))); }, [&]() { return nullptr; });
      return al_put(acc, fn, al_map_keys(xct_air_cg_blks(bs, fns, rt_mode, AlMap{})));
    },
    AlMap{},
    al_map_keys(fns)
  );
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

/// Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns`.
[[nodiscard]] XctAmap xcb_precompute_rec_fns(XaiCfgMap mfns, bool a64_p) {
  const auto adj = xav_list_fold(
    [=](XctAmap acc, std::string lbl) -> XctAmap {
      const auto ent = al_get(mfns, lbl);
      const auto insts = al_if((al_is_pair(ent) && (xav_list_len(ent) >= int64_t{5})), [&]() { return al_nth(int64_t{4}, ent); }, [&]() { return nullptr; });
      return al_put(acc, lbl, al_map_keys(xcb_mir_cg_insts(insts, mfns, a64_p, AlMap{})));
    },
    AlMap{},
    al_map_keys(mfns)
  );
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
/// `(air-fn NAME)` tags when AIR-L is present instead of silently falling back to raw GPR argument kinds.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_mir_air_fn(XaiCfgMap fns, auto by_air, auto fe, std::string lbl, bool all_in_fns) {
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
  } else if (xcb_exact_lbl_ok_p(lbl, all_in_fns) && al_has(fns, lbl)) {
    return std::make_tuple(al_get(fns, lbl), nullptr);
  } else {
    return std::make_tuple(nullptr, nullptr);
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

/// Resolve the unique highest-priority MIR label matching AIR name `by-air`: `(values lbl err)`, rejecting ties.
[[nodiscard]] AlVal xcb_resolve_mir_lbl(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, std::string by_air, bool all_in_fns) {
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

/// Pick the unique MIR label for `want`/`by-air`, checking AIR-name priority/ties before eligible raw MIR label fallback.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_pick_mir_lbl(XaiCfgMap mfns, XaiCfgMap mnames, std::vector<AlVal> labels, auto by_air, std::string want, bool exact_p, bool all_in_fns) {
  if (!al_is_null(by_air)) {
    const auto [rl, re] = xcb_resolve_mir_lbl(mfns, mnames, labels, al_narrow<std::string>(by_air), all_in_fns);
    if (!al_is_null(re)) {
      return std::make_tuple(nullptr, re);
    } else if (!al_is_null(rl)) {
      return std::make_tuple(rl, nullptr);
    } else if ((!exact_p) &&
      al_has(mfns, want) &&
      (al_is_str(xcb_mir_air_tag(al_get(mfns, want))) ||
        (xcb_exact_lbl_ok_p(want, all_in_fns) && al_equal(al_get(mnames, want), by_air)))) {
      return std::make_tuple(want, nullptr);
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

/// True when `mir` and `lnames` have equal length and no explicit `(air-fn NAME)` tag contradicts its positional `lnames` entry.
[[nodiscard]] bool xcb_mir_pos_order_ok_p(std::vector<AlVal> mir, std::vector<AlVal> lnames) {
  if (al_list_empty(mir) && al_list_empty(lnames)) {
    return true;
  } else if (al_list_empty(mir) || al_list_empty(lnames)) {
    return false;
  } else {
    const auto tag = xcb_mir_air_tag(al_head(mir));
    if (al_is_str(tag) && (!(al_equal(tag, al_head(lnames))))) {
      return false;
    } else {
      return xcb_mir_pos_order_ok_p(al_tail(mir), al_tail(lnames));
    }
  }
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

/// Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
/// (`all-in-fns` or non-`xfn_<digits>` label when positional order is absent or all untagged labels match), else positional `lnames`.
[[nodiscard]] XaiCfgMap xcb_mir_put_name(XaiCfgMap nm, std::string lbl, auto fe, XaiCfgMap fns, std::vector<AlVal> lnames, bool all_in_fns) {
  const auto tag = xcb_mir_air_tag(fe);
  if (al_is_str(tag)) {
    return al_put(nm, lbl, tag);
  } else if (al_has(fns, lbl) && (all_in_fns || (al_list_empty(lnames) && (!xcb_gen_mir_lbl_p(lbl))))) {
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

/// Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
[[nodiscard]] AlVal xct_di_inter(auto a, auto b) {
  if (al_is_null(a)) {
    return b;
  } else if (al_is_null(b)) {
    return a;
  } else {
    return xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        if (al_has(b, k)) {
          return al_put(acc, k, true);
        } else {
          return acc;
        }
      },
      AlMap{},
      al_map_keys(a)
    );
  }
}

/// Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
[[nodiscard]] XctAmap xct_di_union(auto dst, auto src) {
  const auto d = al_if(al_is_map(dst), [&]() { return dst; }, [&]() { return AlMap{}; });
  if (!al_is_map(src)) {
    return d;
  } else {
    return xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        return al_put(acc, k, true);
      },
      d,
      al_map_keys(src)
    );
  }
}

/// Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
[[nodiscard]] XctAmap xct_di_only(auto fm) {
  if (!al_is_map(fm)) {
    return AlMap{};
  } else {
    return xav_list_fold(
      [=](XctAmap acc, std::string k) -> XctAmap {
        if (al_truthy(xav_str_starts_with_p(k, "di:"))) {
          return al_put(acc, k, true);
        } else {
          return acc;
        }
      },
      AlMap{},
      al_map_keys(fm)
    );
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
        const auto nv = al_if((al_is_int(xct_uub(nv0)) && (xct_uub(nv0) <= int64_t{65536})), [&]() { return al_put(al_put(xct_with_nn(nv0), int64_t{3}, true), int64_t{4}, true); }, [&]() { return nv0; });
        return xct_refine_u_facts(al_tail(ks), n, vn, nv);
      } else {
        return xct_refine_u_facts(al_tail(ks), n, vn, v);
      }
    } else {
      return xct_refine_u_facts(al_tail(ks), n, vn, v);
    }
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

/// Join of two object positions: exact match stays unchanged; two distinct exact integers widen immediately (stopping
/// `p += k` streaming pointer loops in 1 step); merging with a finite interval `(lo . hi)` up to 4096 preserves bounded
/// `l.alloca` loop offsets in Level A SSA joins without climbing on streaming pointers.
[[nodiscard]] AlVal xct_po_join(auto a, auto b) {
  if (al_is_null(a) || al_is_null(b)) {
    return nullptr;
  } else if (al_equal(a, b)) {
    return a;
  } else {
    const auto lo = al_if((xct_po_lb(a) < xct_po_lb(b)), [&]() { return xct_po_lb(a); }, [&]() { return xct_po_lb(b); });
    const auto ua = xct_po_ub(a);
    const auto ub = xct_po_ub(b);
    if (al_is_int(a) && al_is_int(b)) {
      return al_list(lo);
    } else if (al_is_int(ua) && al_is_int(ub) && (lo >= int64_t{0})) {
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

/// Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
[[nodiscard]] std::string xct_di_ser(auto m) {
  if (al_is_null(m)) {
    return "_";
  } else if (al_eq(m, al_sym("bot"))) {
    return "!";
  } else {
    return xav_list_fold(
      [=](std::string acc, std::string k) -> std::string {
        return al_cat(acc, ";", k);
      },
      "",
      al_map_keys(m)
    );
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

/// Drop all `di` and `diz` entries matching prefix `pfx` from register map `regs`.
[[nodiscard]] XctAmap xcb_regs_drop_di_pfx(XctAmap regs, std::string pfx) {
  const auto r1 = al_if(al_has(regs, "di"), [&]() { return al_put(regs, "di", xcb_di_drop_pfx(al_get(regs, "di"), pfx)); }, [&]() { return regs; });
  const auto r2 = al_if(al_has(r1, "diz"), [&]() { return al_put(r1, "diz", xcb_di_drop_pfx(al_get(r1, "diz"), pfx)); }, [&]() { return r1; });
  return r2;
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
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return ((!(al_equal(id, "unk"))) &&
          (!(al_equal(id, "tcb"))) &&
          (al_is_null(alsz) || (!(al_has(alsz, id)))) &&
          al_equal(al_at_c<3>(xct_rg_get(c, id)), "rawbuf"));
      },
      al_map_keys(rs)
    )));
}

/// True when `(pv, cv)` is an exact, unmodified boxed entry borrowed-buffer `(ptr, cap)` span pair (`"p:arg<i>"`
/// paired with fixnum `"c:arg<i>"` on single `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_u64(pv)`
/// and `rt_ffi_val_to_i64(cv)` decode the exact caller-borrowed span validated by `rt_zc_span_bad` before any write.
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
        (xav_list_len(al_map_keys(rs)) == int64_t{1}) &&
        al_has(rs, id));
    }()));
}

/// True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
/// entry borrowed-buffer parameter pair (proven disjoint from saved-LR slot `entry_sp - 8` and every Alien frame).
[[nodiscard]] bool xcb_zc_ffi_disjoint_p(XaiCfgMap c, std::string name, std::vector<AlVal> args) {
  if (al_equal(name, "rt_ffi_zc_sha256")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{2}), xct_arg(args, int64_t{3}));
  } else if (al_equal(name, "rt_ffi_zc_hmac_sha256")) {
    return xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{4}), xct_arg(args, int64_t{5}));
  } else if (al_truthy(xav_str_ends_with_p(name, "_seal"))) {
    return (xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{8}), xct_arg(args, int64_t{9})) &&
      xcb_zc_ffi_span_ok_p(c, xct_arg(args, int64_t{10}), xct_arg(args, int64_t{11})));
  } else if (al_truthy(xav_str_ends_with_p(name, "_open"))) {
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

/// Level B helper: apply conditional zero-return definite-init map `diz:<vn>` onto `st` when `vn == 0` holds.
[[nodiscard]] AlVal xcb_apply_diz(auto st, auto vn) {
  if (al_is_null(vn)) {
    return st;
  } else {
    const auto diz = al_get(al_at_c<3>(st), al_cat("diz:", al_str(vn)));
    if (al_is_map(diz) && (al_len(diz) > int64_t{0})) {
      return xcb_set_di(st, xct_di_union(xcb_di(st), diz));
    } else {
      return st;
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

/// True when every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
// local
[[nodiscard]] bool xct_zc_attr_ptr_p(auto v) {
  const auto rs = xct_rs(v);
  return ((!al_is_null(rs)) &&
    al_truthy(xav_list_all_p(
      [=](std::string id) -> bool {
        return ((!(al_equal(id, "unk"))) && (!(al_equal(id, "tcb"))));
      },
      al_map_keys(rs)
    )));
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

/// True when `fn` is one of the 5 audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
/// single `--ct-leaf`-audited MAC verdict branch.
// local
[[nodiscard]] bool xct_zc_hw_open_owner_p(std::string fn) {
  return (al_equal(fn, "rt_zc_aes_gcm_open_k") ||
    al_equal(fn, "rt_zc_aes128_gcm_open_ctx") ||
    al_equal(fn, "rt_zc_aes256_gcm_open_ctx") ||
    al_equal(fn, "rt_zc_cc_aead_hw") ||
    al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx"));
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

/// Exact CT summary for the `--ct-leaf`-audited GCM and ChaCha20-Poly1305 HW leaves in `--ct-rt` mode only.
/// Validates `ctx`, `outp`, `tagp`, and all input spans (`kp`, `np`, `ap`, `inp`) against `l.alloca` sizes.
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
      const auto dec_known = al_and(
        xct_known_p(isdec),
        [&]() -> AlVal {
          return ((xct_ko(isdec) == int64_t{0}) || (xct_ko(isdec) == int64_t{1}));
        }
      );
      const auto fast_ok = [&]() -> AlVal {
        if (gcm_p) {
          return al_and(
            xct_known_p(al_get(wm, int64_t{88})),
            [&]() -> AlVal {
              return al_and(
                (xct_ko(al_get(wm, int64_t{88})) == int64_t{0}),
                [&]() -> AlVal {
                  return al_and(
                    xct_known_p(al_get(wm, int64_t{96})),
                    [&]() -> AlVal {
                      return al_and(
                        (xct_ko(al_get(wm, int64_t{96})) == int64_t{0}),
                        [&]() -> AlVal {
                          return al_and(
                            xct_known_p(al_get(wm, int64_t{104})),
                            [&]() -> AlVal {
                              return (xct_ko(al_get(wm, int64_t{104})) == int64_t{0});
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
        } else {
          return al_and(
            xct_known_p(al_get(wm, int64_t{72})),
            [&]() -> AlVal {
              return (xct_ko(al_get(wm, int64_t{72})) == int64_t{0});
            }
          );
        }
      }();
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
        if (al_truthy(fast_ok)) {
          return c4a;
        } else {
          return xct_viol(
            c4a,
            al_cat(where, ": non-zero auxiliary ctx slot outside exact ZC fast path in ", name, " (fail closed)")
          );
        }
      }();
      const auto dst_ok = (xct_zc_attr_ptr_p(outp) && xct_zc_attr_ptr_p(tagp));
      const auto klen = (al_equal(name, "rt_aead_aes128_gcm_hw") ? int64_t{16} : int64_t{32});
      const auto nlen = [&]() -> AlVal {
        if (gcm_p) {
          if (al_truthy(xct_known_p(al_get(wm, int64_t{80})))) {
            return xct_ko(al_get(wm, int64_t{80}));
          } else {
            return nullptr;
          }
        } else {
          return int64_t{12};
        }
      }();
      const auto an = al_if(al_truthy(xct_known_p(alen)), [&]() { return xct_ko(alen); }, [&]() { return nullptr; });
      const auto in_n = al_if(al_truthy(xct_known_p(ilen)), [&]() { return xct_ko(ilen); }, [&]() { return nullptr; });
      const auto buf_ae = al_or(
        xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
        [&]() -> AlVal {
          return al_or(
            xct_zc_buf_alloca_err(c4, tagp, int64_t{16}, "tag", name),
            [&]() -> AlVal {
              return al_or(
                xct_zc_buf_alloca_err(c4, kp, klen, "key", name),
                [&]() -> AlVal {
                  return al_or(
                    xct_zc_buf_alloca_err(c4, np, nlen, "nonce", name),
                    [&]() -> AlVal {
                      return al_or(
                        xct_zc_buf_alloca_err(c4, ap, an, "aad", name),
                        [&]() -> AlVal {
                          return xct_zc_buf_alloca_err(c4, inp, in_n, "in", name);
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
      const auto c5 = [&]() -> AlVal {
        if (!al_truthy(dst_ok)) {
          return xct_viol(
            c4,
            al_cat(where, ": unattributed out/tag pointer in ctx passed to ", name, " (fail closed)")
          );
        } else if (!al_is_null(buf_ae)) {
          return xct_viol(c4, al_cat(where, ": ", buf_ae));
        } else {
          return c4;
        }
      }();
      const auto in_ids = al_append(xct_base_ids(kp), al_append(xct_base_ids(np), al_append(xct_base_ids(ap), al_append(xct_base_ids(inp), xct_base_ids(tagp)))));
      const auto [cs, _cfx] = xct_rg_read_loop(c5, in_ids, nullptr, nullptr, true);
      const auto c6 = xct_rg_write_loop(c5, xct_base_ids(outp), nullptr, cs, nullptr);
      const auto open_only = al_and(dec_known, [&]() -> AlVal { return (xct_ko(isdec) == int64_t{1}); });
      const auto c7 = al_if(al_truthy(open_only), [&]() { return c6; }, [&]() { return xct_rg_write_loop(c6, xct_base_ids(tagp), nullptr, cs, nullptr); });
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
  const auto st_ok = xct_zc_attr_ptr_p(st);
  const auto st_ae = al_if(al_truthy(st_ok), [&]() { return xct_zc_buf_alloca_err(c1, st, int64_t{32}, "state", name); }, [&]() { return nullptr; });
  const auto blk_ae = xct_zc_buf_alloca_err(
    c1,
    blk,
    [&]() -> AlVal {
      if (al_truthy(xct_known_p(nblks)) &&
        (xct_ko(nblks) >= int64_t{0}) &&
        (xct_ko(nblks) <= int64_t{67108864})) {
        return al_fx_mul(xct_ko(nblks), int64_t{64});
      } else {
        return nullptr;
      }
    }(),
    "block",
    name
  );
  const auto c2 = [&]() -> AlVal {
    if (!al_truthy(st_ok)) {
      return xct_viol(
        c1,
        al_cat(where, ": unattributed state pointer passed to ", name, " (fail closed)")
      );
    } else if (!al_is_null(st_ae)) {
      return xct_viol(c1, al_cat(where, ": ", st_ae));
    } else if (!al_is_null(blk_ae)) {
      return xct_viol(c1, al_cat(where, ": ", blk_ae));
    } else {
      return c1;
    }
  }();
  const auto [cs, _cfx] = xct_rg_read_loop(
    c2,
    al_append(xct_base_ids(st), xct_base_ids(blk)),
    nullptr,
    nullptr,
    true
  );
  return std::make_tuple(xct_rg_write_loop(c2, xct_base_ids(st), nullptr, cs, nullptr), xct_sec());
}

/// Conservatively record an arbitrary raw-pointer secret write from `rt_ffi_zc_*`: kills every field-tracked
/// slot and taints every non-TCB heap/global/borrowed-buffer region in `c["store"]` (preserving `"rawbuf"` kind
/// on external borrowed buffers) without poisoning `TCB[504]` stack guards or `TCB[512..]` extra-argument spill words.
// local
[[nodiscard]] XaiCfgMap xct_zc_ffi_taint_mem(XaiCfgMap c) {
  const auto c1 = xav_list_fold(
    [=](XaiCfgMap acc, std::string id) -> XaiCfgMap {
      return xct_fld_kill(acc, id);
    },
    c,
    al_map_keys(al_get(c, "fld"))
  );
  return xav_list_fold(
    [=](XaiCfgMap acc, std::string id) -> XaiCfgMap {
      if (al_equal(id, "tcb")) {
        return acc;
      } else {
        const auto k = (al_equal(al_at_c<3>(xct_rg_get(acc, id)), "rawbuf") ? "rawbuf" : "obj");
        return xct_rg_put(xct_mark_dhdr(acc, id), id, true, true, nullptr, k);
      }
    },
    c1,
    al_map_keys(al_get(c1, "store"))
  );
}

/// Exact CT summary for the 8 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`):
/// requires all 4 / 6 / 12 boxed `(ptr, len)` arguments public (never secret pointers or secret lengths), conservatively
/// applies an unattributed secret memory write over all non-TCB heap/global/buffer regions (killing all `fld` slots),
/// and returns a secret fixnum on `*_open` unless explicitly `--ct-declassify`'d.
[[nodiscard]] std::tuple<AlVal, AlVal> xct_rt_zc_ffi(XaiCfgMap c, std::string name, std::vector<AlVal> args, std::string where) {
  const auto n = [&]() -> AlVal {
    if (al_equal(name, "rt_ffi_zc_sha256")) {
      return int64_t{4};
    } else if (al_equal(name, "rt_ffi_zc_hmac_sha256")) {
      return int64_t{6};
    } else {
      return int64_t{12};
    }
  }();
  const auto c1 = al_if((xav_list_len(args) < n), [&]() { return xct_viol(c, al_cat(where, ": missing arguments to ", name, " (fail closed)")); }, [&]() { return xct_rt_zc_ffi_chk(c, args, int64_t{0}, n, name, where); });
  const auto c2 = xct_zc_ffi_taint_mem(c1);
  const auto open_p = xav_str_ends_with_p(name, "_open");
  const auto sec_ret = al_and(open_p, [&]() -> AlVal { return (!(al_truthy(xct_declass_p(c, al_get(c, "fn"))))); });
  return std::make_tuple(c2, xct_fixnum_av(sec_ret));
}

/// Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no secret pointer targets or raw stack pointers.
// local
[[nodiscard]] XaiCfgMap xct_rt_zc_ffi_chk(XaiCfgMap c, std::vector<AlVal> args, int64_t i, int64_t n, std::string name, std::string where) {
  if (i >= n) {
    return c;
  } else {
    const auto v = xct_arg(args, i);
    const auto c1 = xct_need_pub(c, v, al_cat("argument #", al_str(i), " passed to ", name), where);
    const auto c2 = [&]() -> AlVal {
      if (!al_is_null(xct_so(v))) {
        return xct_viol(
          c1,
          al_cat(where, ": raw stack pointer argument #", al_str(i), " passed to ", name, " (fail closed)")
        );
      } else if (al_truthy(xct_reach_secret_p(c1, v)) &&
        (!(((i & int64_t{1}) == int64_t{0}) && xct_zc_rawbuf_ptr_p(c1, v)))) {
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
  } else if (al_equal(kind, "zc-ffi-aead")) {
    return al_fx_sub(int64_t{12}, nreg);
  } else {
    return int64_t{0};
  }
}

/// Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc`: `(values c args)`.
[[nodiscard]] std::tuple<AlVal, AlVal> xcb_rt_load_extra(XaiCfgMap c, auto st, int64_t i, int64_t k, std::string where, std::vector<AlVal> acc) {
  if (i >= k) {
    return std::make_tuple(c, xav_append_fast(acc, nullptr));
  } else {
    const auto [c1, v] = xcb_tc_path_load(c, st, al_fx_add(int64_t{512}, al_fx_mul(int64_t{8}, i)), where);
    return xcb_rt_load_extra(
      c1,
      st,
      al_fx_add(i, int64_t{1}),
      k,
      where,
      xav_append_fast(acc, al_list(v))
    );
  }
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
    const auto fname = al_map_get_or(al_get(c, "mnames"), lbl, lbl);
    const auto afns = al_get(c, "afns");
    const auto afn = al_get(afns, fname);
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

