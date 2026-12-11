// [Alien pure view (cpp) | 104 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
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
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_body(auto vb_nm, auto vh_nm, auto hvars, auto evars, auto xv, auto ta, auto tb, auto iv, auto fx, auto taken);
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_exit(auto ve_nm, auto lp, auto spec, auto fx, auto taken);
[[nodiscard]] AlVal xa_air_opt_l_fabs_insts_fcmp_p(std::vector<AlVal> insts, int64_t i, int64_t n);
[[nodiscard]] AlVal xa_air_opt_l_fabs_term_brefs(auto args, auto vn, auto blocks, auto blkidx, auto wl);
[[nodiscard]] AlVal xa_air_opt_l_fabs_any_nil_check_for_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto rname, auto sb, auto blkidx);
[[nodiscard]] AlVal xa_air_opt_l_fabs_insts_has_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn);
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_brefs(auto args, auto sb, auto blocks, auto blkidx, auto wl);
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_params(auto bargs, auto params, auto sb, auto wl);
[[nodiscard]] AlVal xa_air_opt_l_fabs_match_b(int64_t bid, int64_t tid, auto x, auto z, auto nx, std::vector<AlVal> tins, int64_t tni, auto tjref, auto fref, auto blocks, auto blkidx, auto valtbl, auto pred_cnt);
[[nodiscard]] AlVal xa_air_opt_l_ubnd_used_outside_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, int64_t skip_b, auto v1, auto v2);
[[nodiscard]] AlVal xa_air_opt_h_mv_pick_fact(auto fl);

/// Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
[[nodiscard]] AlVal xa_air_opt_lv_u8_idx_off(auto idx, auto lp, auto iv, auto fx) {
  const auto pn = al_at_c<1>(iv);
  const auto pval = al_at_c<2>(iv);
  const auto op = xa_air_opt_loop_def_op(idx, fx);
  const auto args = xa_air_opt_loop_def_args(idx, fx);
  if (al_truthy(xa_air_opt_loop_u_p(idx, pn, pval, fx))) {
    return al_cons(al_sym("zero"), nullptr);
  } else if (al_truthy(pval) &&
    al_equal(op, "l.sar") &&
    (xa_list_len(args) == int64_t{2}) &&
    al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, args)), int64_t{3}) &&
    al_equal(xa_air_opt_loop_def_op(al_nth(int64_t{0}, args), fx), "l.add")) {
    const auto aa = xa_air_opt_loop_def_args(al_nth(int64_t{0}, args), fx);
    if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{0}, aa), pn, true, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{1}, aa), lp, fx))) {
      return al_cons(al_sym("tag"), al_nth(int64_t{1}, aa));
    } else if (al_truthy(xa_air_opt_loop_x_p(al_nth(int64_t{1}, aa), pn, true, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{0}, aa), lp, fx))) {
      return al_cons(al_sym("tag"), al_nth(int64_t{0}, aa));
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.add") && (xa_list_len(args) == int64_t{2})) {
    if (al_truthy(xa_air_opt_loop_u_p(al_nth(int64_t{0}, args), pn, pval, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{1}, args), lp, fx))) {
      return al_cons(al_sym("raw"), al_nth(int64_t{1}, args));
    } else if (al_truthy(xa_air_opt_loop_u_p(al_nth(int64_t{1}, args), pn, pval, fx)) &&
      al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(int64_t{0}, args), lp, fx))) {
      return al_cons(al_sym("raw"), al_nth(int64_t{0}, args));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
[[nodiscard]] AlVal xa_air_opt_lv_u8_loadx_off(auto a, auto lp, auto iv, auto fx) {
  const auto ins = al_if(al_truthy(xa_air_opt_licm_var_p(a)), [&]() { return xa_air_opt_loop_def(al_nth(int64_t{1}, a), fx); }, [&]() { return nullptr; });
  const auto args = al_if(((!al_is_null(ins)) && al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.loadx")), [&]() { return xa_air_inst_args(ins); }, [&]() { return nullptr; });
  const auto io = [&]() -> AlVal {
    if ((xa_list_len(args) == int64_t{5}) &&
      al_is_pair(al_nth(int64_t{0}, args)) &&
      al_eq(al_head(al_nth(int64_t{0}, args)), al_sym("imm-type")) &&
      al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{0}, args))), "i8") &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{3}, args)), int64_t{1}) &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{4}, args)), int64_t{11}) &&
      al_truthy(xa_air_opt_licm_var_p(al_nth(int64_t{1}, args))) &&
      al_truthy(xa_air_opt_loop_kind_p(
        xa_air_opt_licm_facts_of(al_nth(int64_t{1}, al_nth(int64_t{1}, args)), al_at_c<2>(fx)),
        "u8-vec"
      )) &&
      al_truthy(xa_air_opt_loop_inv_p(al_nth(int64_t{1}, args), lp, fx))) {
      return xa_air_opt_lv_u8_idx_off(al_nth(int64_t{2}, args), lp, iv, fx);
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(io)) {
    return nullptr;
  } else {
    return al_cons(al_nth(int64_t{1}, args), io);
  }
}

/// Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_u8_zext_off(auto a, auto tag_p, auto lp, auto iv, auto fx) {
  const auto op = xa_air_opt_loop_def_op(a, fx);
  const auto args = xa_air_opt_loop_def_args(a, fx);
  const auto z = [&]() -> AlVal {
    if (!al_truthy(tag_p)) {
      return a;
    } else if (al_equal(op, "l.shl") &&
      (xa_list_len(args) == int64_t{2}) &&
      al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, args)), int64_t{3})) {
      return al_nth(int64_t{0}, args);
    } else {
      return nullptr;
    }
  }();
  const auto za = al_if(((!al_is_null(z)) && al_equal(xa_air_opt_loop_def_op(z, fx), "l.zext")), [&]() { return xa_air_opt_loop_def_args(z, fx); }, [&]() { return nullptr; });
  if (al_is_pair(za) && (xa_list_len(za) == int64_t{2})) {
    return xa_air_opt_lv_u8_loadx_off(al_nth(int64_t{1}, za), lp, iv, fx);
  } else {
    return nullptr;
  }
}

/// Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
[[nodiscard]] AlVal xa_air_opt_lv_s8_term(auto a, auto tag_p, auto lp, auto iv, auto fx) {
  const auto op = xa_air_opt_loop_def_op(a, fx);
  const auto args = xa_air_opt_loop_def_args(a, fx);
  const auto bias = (al_truthy(tag_p) ? int64_t{1024} : int64_t{128});
  const auto a0 = al_if(al_is_pair(args), [&]() { return al_nth(int64_t{0}, args); }, [&]() { return nullptr; });
  const auto a1 = al_if((xa_list_len(args) >= int64_t{2}), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return nullptr; });
  const auto k1 = al_if(al_is_null(a1), [&]() { return nullptr; }, [&]() { return xa_air_opt_loop_imm(a1); });
  if ((!al_truthy(tag_p)) && al_equal(op, "l.sar") && al_equal(k1, int64_t{3})) {
    return xa_air_opt_lv_s8_term(a0, true, lp, iv, fx);
  } else if (al_truthy(tag_p) && al_equal(op, "l.shl") && al_equal(k1, int64_t{3})) {
    return xa_air_opt_lv_s8_term(a0, nullptr, lp, iv, fx);
  } else if (al_equal(op, "l.sub") &&
    al_equal(k1, bias) &&
    al_equal(xa_air_opt_loop_def_op(a0, fx), "l.xor")) {
    const auto xa = xa_air_opt_loop_def_args(a0, fx);
    const auto y = [&]() -> AlVal {
      if (al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa)), bias)) {
        return al_nth(int64_t{0}, xa);
      } else if (al_equal(xa_air_opt_loop_imm(al_nth(int64_t{0}, xa)), bias)) {
        return al_nth(int64_t{1}, xa);
      } else {
        return nullptr;
      }
    }();
    const auto ld = al_if(al_is_null(y), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx); });
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if ((!al_truthy(tag_p)) && al_equal(op, "l.sext") && (xa_list_len(args) == int64_t{2})) {
    const auto ld = xa_air_opt_lv_u8_loadx_off(a1, lp, iv, fx);
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if ((!al_truthy(tag_p)) &&
    al_equal(op, "l.sar") &&
    al_equal(k1, int64_t{56}) &&
    al_equal(xa_air_opt_loop_def_op(a0, fx), "l.shl") &&
    al_equal(xa_air_opt_loop_imm(al_nth(int64_t{1}, xa_air_opt_loop_def_args(a0, fx))), int64_t{56})) {
    const auto ld = xa_air_opt_lv_u8_zext_off(
      al_nth(int64_t{0}, xa_air_opt_loop_def_args(a0, fx)),
      nullptr,
      lp,
      iv,
      fx
    );
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("s8"), al_head(ld), al_tail(ld), nullptr);
    }
  } else if (al_equal(op, "l.and") && (xa_list_len(args) == int64_t{2})) {
    const auto k = al_if(al_is_int(k1), [&]() { return k1; }, [&]() { return xa_air_opt_loop_imm(a0); });
    const auto y = al_if(al_is_int(k1), [&]() { return a0; }, [&]() { return a1; });
    const auto m = [&]() -> AlVal {
      if (!al_is_int(k)) {
        return int64_t{-1};
      } else if (al_truthy(tag_p)) {
        if ((k & int64_t{7}) == int64_t{0}) {
          return al_shr(k, int64_t{3});
        } else {
          return int64_t{-1};
        }
      } else {
        return k;
      }
    }();
    const auto ld = al_if(((m >= int64_t{0}) && (m <= int64_t{127})), [&]() { return xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx); }, [&]() { return nullptr; });
    if (al_is_null(ld)) {
      return nullptr;
    } else {
      return al_list(al_sym("mask"), al_head(ld), al_tail(ld), m);
    }
  } else {
    return nullptr;
  }
}

/// Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
[[nodiscard]] AlVal xa_air_opt_lv_match_u8_mul(auto ma, auto k, auto aval, auto lp, auto iv, auto fx) {
  const auto s0 = xa_air_opt_lv_s8_term(al_nth(int64_t{0}, ma), nullptr, lp, iv, fx);
  const auto s1 = al_if(al_is_null(s0), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{1}, ma), aval, lp, iv, fx); });
  const auto t0 = al_if((al_truthy(aval) && (al_is_null(s0) || al_is_null(s1))), [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{0}, ma), true, lp, iv, fx); }, [&]() { return nullptr; });
  const auto t1 = al_if(al_is_null(t0), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_s8_term(al_nth(int64_t{1}, ma), nullptr, lp, iv, fx); });
  if ((!al_is_null(s0)) && (!al_is_null(s1))) {
    return std::vector<AlVal>{al_sym("u8sdot"), s0, s1, k, aval};
  } else if ((!al_is_null(t0)) && (!al_is_null(t1))) {
    return std::vector<AlVal>{al_sym("u8sdot"), t0, t1, k, aval};
  } else {
    return nullptr;
  }
}

/// Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
[[nodiscard]] AlVal xa_air_opt_lv_u8_chk_off(auto mb, auto os, auto pr, auto b0, auto lm1, auto iv, auto lp, auto fx, auto am, auto ms) {
  const auto mo = xa_air_opt_loop_mat(al_tail(os), lp, fx, am, ms, int64_t{0});
  if (al_is_null(mo)) {
    return nullptr;
  } else {
    const auto tag_p = al_eq(al_head(os), al_sym("tag"));
    const auto u0 = [&]() -> AlVal {
      if ((!al_truthy(tag_p)) && al_truthy(al_at_c<2>(iv))) {
        return xa_air_opt_loop_emit(
          al_tail(mo),
          "lv_u0",
          "i64",
          "l.sar",
          al_list(b0, sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(b0, al_tail(mo));
      }
    }();
    const auto lo_r = xa_air_opt_loop_emit2(
      al_tail(u0),
      "lv_ol",
      "i64",
      "lv_ov0",
      "b1",
      "l.add.ovf",
      al_list(al_head(mo), al_head(u0)),
      fx
    );
    const auto hi_r = xa_air_opt_loop_emit2(
      al_nth(int64_t{2}, lo_r),
      "lv_oh",
      "i64",
      "lv_ov1",
      "b1",
      "l.add.ovf",
      al_list(
        al_head(mo),
        al_if(al_truthy(tag_p), [&]() { return lm1; }, [&]() { return al_at_c<3>(pr); })
      ),
      fx
    );
    const auto z0 = xa_air_opt_loop_emit(
      al_nth(int64_t{2}, hi_r),
      "lv_z0",
      "i64",
      "l.zext",
      al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, lo_r)),
      fx
    );
    const auto z1 = xa_air_opt_loop_emit(
      al_tail(z0),
      "lv_z1",
      "i64",
      "l.zext",
      al_list(sexp(al_sym("imm-type"), "i64"), al_nth(int64_t{1}, hi_r)),
      fx
    );
    const auto zo = xa_air_opt_loop_emit(
      al_tail(z1),
      "lv_zo",
      "i64",
      "l.or",
      al_list(al_head(z0), al_head(z1)),
      fx
    );
    const auto c_ov = xa_air_opt_loop_emit(
      al_tail(zo),
      "lv_no",
      "b1",
      "l.eq",
      al_list(al_head(zo), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto ilo = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(c_ov),
          "lv_il",
          "i64",
          "l.sar",
          al_list(al_nth(int64_t{0}, lo_r), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_nth(int64_t{0}, lo_r), al_tail(c_ov));
      }
    }();
    const auto ihi = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(ilo),
          "lv_ih",
          "i64",
          "l.sar",
          al_list(al_nth(int64_t{0}, hi_r), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_nth(int64_t{0}, hi_r), al_tail(ilo));
      }
    }();
    const auto c_ge = xa_air_opt_loop_emit(
      al_tail(ihi),
      "lv_ge",
      "b1",
      "l.ge",
      al_list(al_head(ilo), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto c_lt = xa_air_opt_lv_chk_len(mb, int64_t{3}, al_head(ihi), al_tail(c_ge), fx);
    const auto ob = [&]() -> AlVal {
      if (al_truthy(tag_p)) {
        return xa_air_opt_loop_emit(
          al_tail(c_lt),
          "lv_ou",
          "i64",
          "l.sar",
          al_list(al_head(mo), sexp(al_sym("imm-i"), int64_t{3})),
          fx
        );
      } else {
        return al_cons(al_head(mo), al_tail(c_lt));
      }
    }();
    const auto boff = xa_air_opt_loop_emit(
      al_tail(ob),
      "lv_bo",
      "i64",
      "l.add",
      al_list(al_head(ob), sexp(al_sym("imm-i"), int64_t{11})),
      fx
    );
    const auto cs0 = al_list(al_head(c_ov), al_head(c_ge), al_head(c_lt));
    if (al_truthy(tag_p)) {
      const auto al = xa_air_opt_loop_emit(
        al_tail(boff),
        "lv_oa",
        "i64",
        "l.and",
        al_list(al_head(mo), sexp(al_sym("imm-i"), int64_t{7})),
        fx
      );
      const auto c_al = xa_air_opt_loop_emit(
        al_tail(al),
        "lv_oc",
        "b1",
        "l.eq",
        al_list(al_head(al), sexp(al_sym("imm-i"), int64_t{0})),
        fx
      );
      return al_list(al_head(boff), al_cons(al_head(c_al), cs0), al_tail(c_al));
    } else {
      return al_list(al_head(boff), cs0, al_tail(boff));
    }
  }
}

/// Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
[[nodiscard]] AlVal xa_air_opt_lv_u8_chk_term(auto term, auto pr, auto b0, auto lm1, auto iv, auto lp, auto fx, auto am, auto ms) {
  const auto mb = xa_air_opt_loop_mat(al_nth(int64_t{1}, term), lp, fx, am, ms, int64_t{0});
  const auto os = al_nth(int64_t{2}, term);
  const auto vbty = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto prep = [&]() -> AlVal {
    if (al_is_null(mb)) {
      return nullptr;
    } else if (al_eq(al_head(os), al_sym("zero"))) {
      const auto cl = xa_air_opt_lv_chk_len(al_head(mb), int64_t{3}, al_at_c<3>(pr), al_tail(mb), fx);
      return al_list(nullptr, al_list(al_head(cl)), al_tail(cl));
    } else {
      return xa_air_opt_lv_u8_chk_off(al_head(mb), os, pr, b0, lm1, iv, lp, fx, am, al_tail(mb));
    }
  }();
  if (al_is_null(prep)) {
    return nullptr;
  } else if (al_eq(al_head(term), al_sym("mask"))) {
    const auto vm = xa_air_opt_loop_emit(
      al_nth(int64_t{2}, prep),
      "lv_vm",
      vbty,
      "v.broadcast",
      al_list(
        al_list(al_sym("imm-type"), vbty),
        al_list(al_sym("imm-i"), al_nth(int64_t{3}, term))
      ),
      fx
    );
    return al_list(
      al_head(mb),
      al_nth(int64_t{0}, prep),
      al_head(vm),
      al_nth(int64_t{1}, prep),
      al_tail(vm)
    );
  } else {
    return al_list(
      al_head(mb),
      al_nth(int64_t{0}, prep),
      nullptr,
      al_nth(int64_t{1}, prep),
      al_nth(int64_t{2}, prep)
    );
  }
}

/// Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_emit_u8_sdot(auto fn, auto fx, auto lp, auto iv, auto spec) {
  const auto dk = xa_air_opt_loop_disp(lp, fx, AlMap{});
  const auto am = al_at_c<2>(dk);
  const auto pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, int64_t{16});
  const auto b0 = al_if(al_is_null(pr), [&]() { return nullptr; }, [&]() { return xa_air_opt_loop_b0(iv, dk, al_at_c<4>(pr), fx); });
  const auto lm1 = [&]() -> AlVal {
    if (al_is_null(b0)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(b0),
        "lv_lm",
        "i64",
        "l.sub",
        al_list(al_at_c<2>(pr), sexp(al_sym("imm-i"), int64_t{1})),
        fx
      );
    }
  }();
  const auto tc = [&]() -> AlVal {
    if (al_is_null(lm1)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(lm1),
        "lv_tc",
        "i64",
        "l.sub",
        al_list(al_at_c<2>(pr), al_head(b0)),
        fx
      );
    }
  }();
  const auto c_tc = [&]() -> AlVal {
    if (al_is_null(tc)) {
      return nullptr;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(tc),
        "lv_cm",
        "b1",
        "l.le",
        al_list(
          al_head(tc),
          al_list(
            al_sym("imm-i"),
            (al_truthy(al_at_c<2>(iv)) ? int64_t{4194176} : int64_t{524272})
          )
        ),
        fx
      );
    }
  }();
  const auto c_al = [&]() -> AlVal {
    if (al_is_null(c_tc)) {
      return nullptr;
    } else if (al_truthy(al_at_c<2>(iv))) {
      const auto ba = xa_air_opt_loop_emit(
        al_tail(c_tc),
        "lv_ba",
        "i64",
        "l.and",
        al_list(al_head(b0), sexp(al_sym("imm-i"), int64_t{7})),
        fx
      );
      return xa_air_opt_loop_emit(
        al_tail(ba),
        "lv_bc",
        "b1",
        "l.eq",
        al_list(al_head(ba), sexp(al_sym("imm-i"), int64_t{0})),
        fx
      );
    } else {
      return al_cons(nullptr, al_tail(c_tc));
    }
  }();
  const auto ta = [&]() -> AlVal {
    if (al_is_null(c_al)) {
      return nullptr;
    } else {
      return xa_air_opt_lv_u8_chk_term(
        al_at_c<1>(spec),
        pr,
        al_head(b0),
        al_head(lm1),
        iv,
        lp,
        fx,
        am,
        al_tail(c_al)
      );
    }
  }();
  const auto tb = [&]() -> AlVal {
    if (al_is_null(ta)) {
      return nullptr;
    } else {
      return xa_air_opt_lv_u8_chk_term(
        al_at_c<2>(spec),
        pr,
        al_head(b0),
        al_head(lm1),
        iv,
        lp,
        fx,
        am,
        al_nth(int64_t{4}, ta)
      );
    }
  }();
  if (al_is_null(tb)) {
    return nullptr;
  } else {
    const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
    const auto vz = xa_air_opt_loop_emit(
      al_nth(int64_t{4}, tb),
      "lv_vz",
      vty,
      "v.broadcast",
      al_list(al_list(al_sym("imm-type"), vty), sexp(al_sym("imm-i"), int64_t{0})),
      fx
    );
    const auto cs0 = al_append(al_nth(int64_t{3}, ta), al_append(al_nth(int64_t{3}, tb), al_cons(al_head(c_tc), al_at_c<0>(pr))));
    const auto all = xa_air_opt_loop_all(
      al_if(al_is_null(al_head(c_al)), [&]() { return cs0; }, [&]() { return al_cons(al_head(c_al), cs0); }),
      al_tail(vz),
      fx
    );
    const auto tk0 = al_at_c<1>(al_tail(all));
    const auto vb_nm = xa_air_opt_loop_fresh_blk(al_at_c<5>(lp), "_vb", int64_t{0}, al_at_c<1>(fx), tk0);
    const auto ve_nm = xa_air_opt_loop_fresh_blk(
      al_at_c<5>(lp),
      "_ve",
      int64_t{0},
      al_at_c<1>(fx),
      al_put(tk0, vb_nm, true)
    );
    const auto tk1 = al_put(al_put(tk0, vb_nm, true), ve_nm, true);
    const auto va_n = xa_air_opt_licm_fresh("lv_va", "_", int64_t{0}, al_at_c<2>(fx), tk1);
    const auto vh = xa_air_opt_lv_mk_vhdr(
      lp,
      iv,
      fx,
      al_at_c<1>(pr),
      al_list(al_list(va_n, vty)),
      vb_nm,
      ve_nm,
      al_put(tk1, va_n, true)
    );
    const auto vbody = xa_air_opt_lv_u8_sdot_body(
      vb_nm,
      al_nth(int64_t{1}, vh),
      al_nth(int64_t{2}, vh),
      al_nth(int64_t{3}, vh),
      al_nth(int64_t{4}, vh),
      ta,
      tb,
      iv,
      fx,
      al_nth(int64_t{5}, vh)
    );
    const auto dps = xa_air_opt_loop_param_vars(al_at_c<1>(dk), nullptr);
    const auto dterm = xa_air_mk_term(
      "br",
      al_list(
        al_head(all),
        al_list(al_sym("blk-ref"), al_nth(int64_t{1}, vh), al_append(dps, al_list(al_head(vz)))),
        al_list(al_sym("blk-ref"), al_at_c<5>(lp), dps)
      ),
      nullptr,
      nullptr
    );
    return al_cons(xa_air_opt_loop_assemble(
      fn,
      fx,
      lp,
      AlMap{},
      al_list(
        xa_air_opt_loop_disp_blk(dk, al_tail(all), dterm),
        al_nth(int64_t{0}, vh),
        al_head(vbody),
        xa_air_opt_lv_u8_sdot_exit(ve_nm, lp, spec, fx, al_tail(vbody))
      ),
      al_at_c<0>(dk)
    ), al_nth(int64_t{1}, vh));
  }
}

/// Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_body(auto vb_nm, auto vh_nm, auto hvars, auto evars, auto xv, auto ta, auto tb, auto iv, auto fx, auto taken) {
  const auto vbty = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
  const auto ms0 = xa_air_opt_loop_ms(taken);
  const auto u = [&]() -> AlVal {
    if (al_truthy(al_at_c<2>(iv))) {
      return xa_air_opt_loop_emit(
        ms0,
        "lv_vu",
        "i64",
        "l.sar",
        al_list(xv, sexp(al_sym("imm-i"), int64_t{3})),
        fx
      );
    } else {
      return al_cons(xv, ms0);
    }
  }();
  const auto oa = xa_air_opt_loop_emit(
    al_tail(u),
    "lv_oa",
    "i64",
    "l.add",
    al_list(
      al_head(u),
      al_if(al_is_null(al_nth(int64_t{1}, ta)), [&]() { return sexp(al_sym("imm-i"), int64_t{11}); }, [&]() { return al_nth(int64_t{1}, ta); })
    ),
    fx
  );
  const auto ob = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{1}, ta)) && al_is_null(al_nth(int64_t{1}, tb))) {
      return oa;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(oa),
        "lv_ob",
        "i64",
        "l.add",
        al_list(
          al_head(u),
          al_if(al_is_null(al_nth(int64_t{1}, tb)), [&]() { return sexp(al_sym("imm-i"), int64_t{11}); }, [&]() { return al_nth(int64_t{1}, tb); })
        ),
        fx
      );
    }
  }();
  const auto la0 = xa_air_opt_loop_emit(
    al_tail(ob),
    "lv_la",
    vbty,
    "v.load",
    al_list(al_list(al_sym("imm-type"), vbty), al_nth(int64_t{0}, ta), al_head(oa)),
    fx
  );
  const auto la = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{2}, ta))) {
      return la0;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(la0),
        "lv_ma",
        vbty,
        "v.and",
        al_list(al_head(la0), al_nth(int64_t{2}, ta)),
        fx
      );
    }
  }();
  const auto lb0 = xa_air_opt_loop_emit(
    al_tail(la),
    "lv_lb",
    vbty,
    "v.load",
    al_list(al_list(al_sym("imm-type"), vbty), al_nth(int64_t{0}, tb), al_head(ob)),
    fx
  );
  const auto lb = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{2}, tb))) {
      return lb0;
    } else {
      return xa_air_opt_loop_emit(
        al_tail(lb0),
        "lv_mb",
        vbty,
        "v.and",
        al_list(al_head(lb0), al_nth(int64_t{2}, tb)),
        fx
      );
    }
  }();
  const auto va2 = xa_air_opt_loop_emit(
    al_tail(lb),
    "lv_vd",
    vty,
    "v.sdot",
    al_list(al_nth(int64_t{0}, evars), al_head(la), al_head(lb)),
    fx
  );
  const auto in = xa_air_opt_lv_step_iv(xv, iv, int64_t{16}, al_tail(va2), fx);
  const auto blk = xa_air_mk_blk(
    int64_t{-1},
    vb_nm,
    nullptr,
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(in)))),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        vh_nm,
        al_append(xa_air_opt_lv_set_nth(hvars, al_at_c<0>(iv), al_head(in), int64_t{0}, nullptr), al_list(al_head(va2)))
      )
    ),
    nullptr
  );
  return al_cons(blk, al_at_c<1>(al_tail(in)));
}

/// Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
[[nodiscard]] AlVal xa_air_opt_lv_u8_sdot_exit(auto ve_nm, auto lp, auto spec, auto fx, auto taken) {
  const auto vty = al_list(al_sym("vec"), "i32", int64_t{4});
  const auto hps = xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), al_at_c<0>(lp)));
  const auto r = xa_air_opt_loop_name_vals(hps, fx, AlMap{}, taken);
  const auto eps0 = xa_air_opt_loop_ren_params(hps, al_head(r), nullptr);
  const auto hvs = xa_air_opt_loop_param_vars(eps0, nullptr);
  const auto va_n = xa_air_opt_licm_fresh("lv_ea", "_", int64_t{0}, al_at_c<2>(fx), al_tail(r));
  const auto sm = xa_air_opt_lv_red4_i32(
    al_list(al_sym("var"), va_n),
    "l.add",
    xa_air_opt_loop_ms(al_put(al_tail(r), va_n, true)),
    fx
  );
  const auto aidx = al_at_c<3>(spec);
  const auto comb = xa_air_opt_lv_add_acc(al_head(sm), al_nth(aidx, hvs), al_at_c<4>(spec), al_tail(sm), fx);
  return xa_air_mk_blk(
    int64_t{-1},
    ve_nm,
    al_append(eps0, al_list(al_list(va_n, vty))),
    xa_air_list_to_vec(al_reverse(al_at_c<0>(al_tail(comb)))),
    xa_air_opt_loop_jump(
      al_list(
        al_sym("blk-ref"),
        al_at_c<5>(lp),
        xa_air_opt_lv_set_nth(hvs, aidx, al_head(comb), int64_t{0}, nullptr)
      )
    ),
    nullptr
  );
}

/// True when `op` with `attrs` is a plain non-safepoint memory store that cannot allocate, move objects, or run GC.
[[nodiscard]] AlVal xa_air_opt_gvn_store_only_p(auto op, auto attrs) {
  return ((!al_truthy(xa_air_opt_gvn_special_attrs_p(attrs))) &&
    (al_equal(op, "l.store") || al_equal(op, "l.storex") || al_equal(op, "v.store")));
}

/// True when GVN key `k` remains valid across a plain non-safepoint store: all non-memory expressions (including
/// `l.val.bits` and `#` arithmetic), plus immutable length loads of proven `string` (offset 6) or packed vectors (offset 3).
// local
[[nodiscard]] AlVal xa_air_opt_gvn_store_keep_p(auto k, auto valtbl) {
  if (!al_truthy(xa_air_opt_gvn_key_mem_p(k))) {
    return true;
  } else if ((al_len(k) > int64_t{17}) && al_string_eq_at(k, int64_t{0}, "l.load:var:6:i64:")) {
    return xa_air_opt_licm_str_kind_p(xa_air_v_val_facts(al_sub(k, int64_t{17}, al_len(k)), valtbl));
  } else if ((al_len(k) > int64_t{17}) && al_string_eq_at(k, int64_t{0}, "l.load:var:3:i64:")) {
    return xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(al_sub(k, int64_t{17}, al_len(k)), valtbl));
  } else {
    return nullptr;
  }
}

/// True when every key of `ks` survives a plain store, letting the caller reuse `av` without allocation.
// local
[[nodiscard]] AlVal xa_air_opt_gvn_store_all_p(auto ks, auto valtbl) {
  if (al_is_null(ks)) {
    return true;
  } else if (al_truthy(xa_air_opt_gvn_store_keep_p(al_head(ks), valtbl))) {
    return xa_air_opt_gvn_store_all_p(al_tail(ks), valtbl);
  } else {
    return nullptr;
  }
}

/// Rebuilds a GVN pmap keeping only keys that survive a plain non-safepoint store.
// local
[[nodiscard]] AlVal xa_air_opt_gvn_store_rebuild(auto ks, auto src, auto valtbl, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto keep = xa_air_opt_gvn_store_keep_p(k, valtbl);
    return xa_air_opt_gvn_store_rebuild(
      al_tail(ks),
      src,
      valtbl,
      al_if(al_truthy(keep), [&]() { return xa_air_opt_pmap_put(acc, k, al_get(src, k)); }, [&]() { return acc; })
    );
  }
}

/// Handles a GVN barrier in `xa-air-opt-gvn-insts`: on `-O2` AIR-L (`vctx` non-nil) plain stores keep pure scalar and
/// immutable length keys; calls, allocations, write-barrier stores, and `-O1`/AIR-H keep the full barrier filter.
[[nodiscard]] AlVal xa_air_opt_gvn_on_barrier(auto op, auto attrs, auto av, auto vctx, auto valtbl) {
  if ((!al_is_null(vctx)) && al_truthy(xa_air_opt_gvn_store_only_p(op, attrs))) {
    const auto m = al_at_c<0>(av);
    const auto ks = al_map_keys(m);
    if (al_truthy(xa_air_opt_gvn_store_all_p(ks, valtbl))) {
      return av;
    } else {
      const auto pm = xa_air_opt_gvn_store_rebuild(ks, m, valtbl, xa_air_opt_pmap_empty());
      return std::vector<AlVal>{
        al_at_c<0>(pm),
        al_at_c<1>(pm),
        al_at_c<2>(pm),
        xa_air_opt_gvn_av_safe(av),
      };
    }
  } else {
    return xa_air_opt_gvn_filter_pure(av);
  }
}

/// Extracts `(root-var . delta)` when `ins` is `(= (d i64) (l.add/l.sub (var x) (imm-i k)))`, flattening `add-m` chains.
// local
[[nodiscard]] AlVal xa_air_opt_l_idx_add_entry(auto op, auto args, auto add_m) {
  if (!(al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_null(al_tail(al_tail(args))))) {
    return nullptr;
  } else {
    const auto a0 = al_nth(int64_t{0}, args);
    const auto a1 = al_nth(int64_t{1}, args);
    const auto t0 = xa_air_v_op_tag(a0);
    const auto t1 = xa_air_v_op_tag(a1);
    const auto pair = [&]() -> AlVal {
      if (al_equal(op, "l.add") && al_eq(t0, al_sym("var")) && al_eq(t1, al_sym("imm-i"))) {
        return al_cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1));
      } else if (al_equal(op, "l.add") && al_eq(t0, al_sym("imm-i")) && al_eq(t1, al_sym("var"))) {
        return al_cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0));
      } else if (al_equal(op, "l.sub") && al_eq(t0, al_sym("var")) && al_eq(t1, al_sym("imm-i"))) {
        const auto k = xa_air_v_op_arg1(a1);
        if (al_is_int(k) && (!al_is_f64(k)) && al_truthy(xa_air_l_fixnum_fits(k))) {
          return al_cons(xa_air_v_op_arg1(a0), (int64_t{0} - k));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(pair) ||
      (!al_is_int(al_tail(pair))) ||
      al_is_f64(al_tail(pair)) ||
      (!al_truthy(xa_air_l_fixnum_fits(al_tail(pair))))) {
      return nullptr;
    } else {
      const auto prev = al_get(add_m, al_head(pair));
      if (al_is_null(prev)) {
        return pair;
      } else {
        const auto sum = (al_tail(prev) + al_tail(pair));
        if (al_truthy(xa_air_l_fixnum_fits(sum))) {
          return al_cons(al_head(prev), sum);
        } else {
          return pair;
        }
      }
    }
  }
}

/// Folds `(l.loadx (type T) base (l.add x k) sc [d])` into `(l.loadx (type T) base x sc (d + k*sc))` when disp is 0..4095.
// local
[[nodiscard]] AlVal xa_air_opt_l_idx_fold_loadx(auto ins, auto args, auto add_m) {
  const auto n = xa_list_len(args);
  if ((n < int64_t{4}) ||
    (n > int64_t{5}) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-type")))) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("var")))) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, args)), al_sym("imm-i"))))) {
    return nullptr;
  } else {
    const auto hit = al_get(add_m, xa_air_v_op_arg1(al_nth(int64_t{2}, args)));
    const auto sc = xa_air_v_op_arg1(al_nth(int64_t{3}, args));
    const auto d = [&]() -> AlVal {
      if (n == int64_t{4}) {
        return int64_t{0};
      } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, args)), al_sym("imm-i"))) {
        return xa_air_v_op_arg1(al_nth(int64_t{4}, args));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(hit) ||
      al_is_null(d) ||
      (!al_is_int(sc)) ||
      (!al_is_int(d)) ||
      al_is_f64(d) ||
      (!((sc == int64_t{1}) || (sc == int64_t{2}) || (sc == int64_t{4}) || (sc == int64_t{8})))) {
      return nullptr;
    } else {
      const auto nd = (d + (al_tail(hit) * sc));
      if ((nd >= int64_t{0}) && (nd <= int64_t{4095})) {
        return xa_air_mk_inst(
          xa_air_inst_dsts(ins),
          "l.loadx",
          al_list(
            al_nth(int64_t{0}, args),
            al_nth(int64_t{1}, args),
            al_list(al_sym("var"), al_head(hit)),
            al_nth(int64_t{3}, args),
            al_list(al_sym("imm-i"), nd)
          ),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Folds `(l.storex (type T) base (l.add x k) sc [d] val)` into `(l.storex (type T) base x sc (d + k*sc) val)`.
// local
[[nodiscard]] AlVal xa_air_opt_l_idx_fold_storex(auto ins, auto args, auto add_m) {
  const auto n = xa_list_len(args);
  if ((n < int64_t{5}) ||
    (n > int64_t{6}) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("imm-type")))) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("var")))) ||
    (!(al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, args)), al_sym("imm-i"))))) {
    return nullptr;
  } else {
    const auto hit = al_get(add_m, xa_air_v_op_arg1(al_nth(int64_t{2}, args)));
    const auto sc = xa_air_v_op_arg1(al_nth(int64_t{3}, args));
    const auto d = [&]() -> AlVal {
      if (n == int64_t{5}) {
        return int64_t{0};
      } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, args)), al_sym("imm-i"))) {
        return xa_air_v_op_arg1(al_nth(int64_t{4}, args));
      } else {
        return nullptr;
      }
    }();
    const auto vop = al_if((n == int64_t{6}), [&]() { return al_nth(int64_t{5}, args); }, [&]() { return al_nth(int64_t{4}, args); });
    if (al_is_null(hit) ||
      al_is_null(d) ||
      (!al_is_int(sc)) ||
      (!al_is_int(d)) ||
      al_is_f64(d) ||
      (!((sc == int64_t{1}) || (sc == int64_t{2}) || (sc == int64_t{4}) || (sc == int64_t{8})))) {
      return nullptr;
    } else {
      const auto nd = (d + (al_tail(hit) * sc));
      if ((nd >= int64_t{0}) && (nd <= int64_t{4095})) {
        return xa_air_mk_inst(
          nullptr,
          "l.storex",
          al_list(
            al_nth(int64_t{0}, args),
            al_nth(int64_t{1}, args),
            al_list(al_sym("var"), al_head(hit)),
            al_nth(int64_t{3}, args),
            al_list(al_sym("imm-i"), nd),
            vop
          ),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Rewrites one block's indexed loads and stores without crossing any safepoint barrier.
// local
[[nodiscard]] AlVal xa_air_opt_l_idx_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto add_m, auto acc, auto chg) {
  if (i >= n) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }), chg);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto rw = [&]() -> AlVal {
      if (al_len(add_m) == int64_t{0}) {
        return nullptr;
      } else if (al_equal(op, "l.loadx")) {
        return xa_air_opt_l_idx_fold_loadx(ins, args, add_m);
      } else if (al_equal(op, "l.storex")) {
        return xa_air_opt_l_idx_fold_storex(ins, args, add_m);
      } else {
        return nullptr;
      }
    }();
    const auto ins1 = al_if(al_is_null(rw), [&]() { return ins; }, [&]() { return rw; });
    const auto chg1 = al_or(chg, [&]() -> AlVal { return (!al_is_null(rw)); });
    const auto nacc = [&]() -> AlVal {
      if (al_truthy(chg)) {
        return al_cons(ins1, acc);
      } else if (!al_is_null(rw)) {
        return al_cons(ins1, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
      } else {
        return nullptr;
      }
    }();
    const auto nadd = [&]() -> AlVal {
      if (al_equal(op, "h.arena.exit") ||
        (al_truthy(xa_air_opt_gvn_barrier_p(op, attrs)) &&
          (!(al_truthy(xa_air_opt_gvn_store_only_p(op, attrs)))))) {
        return AlMap{};
      } else if ((al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
        al_is_pair(dsts) &&
        al_is_null(al_tail(dsts)) &&
        al_equal(xa_air_v_dst_type(al_head(dsts)), "i64")) {
        const auto e = xa_air_opt_l_idx_add_entry(op, args, add_m);
        if (al_is_null(e)) {
          return add_m;
        } else {
          return al_put(add_m, xa_air_v_dst_name(al_head(dsts)), e);
        }
      } else {
        return add_m;
      }
    }();
    return xa_air_opt_l_idx_insts(insts, al_fx_add(i, int64_t{1}), n, nadd, nacc, chg1);
  }
}

/// Applies `xa-air-opt-l-idx-insts` across blocks `b..nb-1`, returning `(blocks . changed)`.
// local
[[nodiscard]] AlVal xa_air_opt_l_idx_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto r = xa_air_opt_l_idx_insts(insts, int64_t{0}, al_len(insts), AlMap{}, nullptr, nullptr);
    const auto nblk = [&]() -> AlVal {
      if (al_truthy(al_tail(r))) {
        return xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_head(r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        );
      } else {
        return blk;
      }
    }();
    return xa_air_opt_l_idx_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_cons(nblk, acc),
      al_or(chg, [&]() -> AlVal { return al_tail(r); })
    );
  }
}

/// Post-loop `-O2` pass folding intra-block `(l.add x k)` offsets directly into `l.loadx`/`l.storex` displacements.
[[nodiscard]] AlVal xa_air_opt_l_idx_disp_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto r = xa_air_opt_l_idx_blks(blocks, int64_t{0}, al_len(blocks), nullptr, nullptr);
    if (!al_truthy(al_tail(r))) {
      return fn;
    } else {
      return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, al_head(r), xa_air_fn_blkidx(fn)));
    }
  }
}

/// True when `insts[i..n)` contains an overflow-checked arithmetic op (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`).
// local
[[nodiscard]] AlVal xa_air_opt_l_has_ovf_p(std::vector<AlVal> insts, int64_t i, int64_t n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)));
    if (al_equal(op, "l.add.ovf") || al_equal(op, "l.sub.ovf") || al_equal(op, "l.mul.ovf")) {
      return true;
    } else {
      return xa_air_opt_l_has_ovf_p(insts, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Canonical string representation of one scalar operand (`var` or `imm-i`) for intra-block CSE keys, else nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_op_str(auto opnd) {
  const auto tg = xa_air_v_op_tag(opnd);
  if (al_eq(tg, al_sym("var"))) {
    return al_cat("v:", xa_air_v_op_arg1(opnd));
  } else if (al_eq(tg, al_sym("imm-i"))) {
    return al_cat("i:", al_str(xa_air_v_op_arg1(opnd)));
  } else if (al_eq(tg, al_sym("imm-type"))) {
    return al_cat("t:", al_str(xa_air_v_op_arg1(opnd)));
  } else {
    return nullptr;
  }
}

/// Lexicographic `a > b` over strings in pure Stage-0 Lisp for canonicalizing commutative CSE keys.
// local
[[nodiscard]] bool xa_air_opt_l_ovf_str_gt_loop(std::string a, std::string b, int64_t i, int64_t na, int64_t nb) {
  if (i >= na) {
    return false;
  } else if (i >= nb) {
    return true;
  } else {
    const auto ca = al_at(a, i);
    const auto cb = al_at(b, i);
    if (ca > cb) {
      return true;
    } else if (ca < cb) {
      return false;
    } else {
      return xa_air_opt_l_ovf_str_gt_loop(a, b, al_fx_add(i, int64_t{1}), na, nb);
    }
  }
}

/// Builds a canonical key for a 1- or 2-arg pure op, ordering commutative operands lexicographically.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_key(auto op, auto args, auto comm_p) {
  if (!al_is_pair(args)) {
    return nullptr;
  } else if (al_is_null(al_tail(args))) {
    const auto s0 = xa_air_opt_l_ovf_op_str(al_head(args));
    if (al_is_null(s0)) {
      return nullptr;
    } else {
      return al_cat(op, "|", s0);
    }
  } else if (al_is_null(al_tail(al_tail(args)))) {
    const auto s0 = xa_air_opt_l_ovf_op_str(al_nth(int64_t{0}, args));
    const auto s1 = xa_air_opt_l_ovf_op_str(al_nth(int64_t{1}, args));
    if (al_is_null(s0) || al_is_null(s1)) {
      return nullptr;
    } else if (al_truthy(comm_p) &&
      xa_air_opt_l_ovf_str_gt_loop(s0, s1, int64_t{0}, al_len(s0), al_len(s1))) {
      return al_cat(op, "|", s1, "|", s0);
    } else {
      return al_cat(op, "|", s0, "|", s1);
    }
  } else {
    return nullptr;
  }
}

/// Merges two small variable sets (maps `v -> t`) up to cap 48 for `l.and`/`l.or` idempotence tracking.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_set_merge(auto ks, auto m, auto cap) {
  if (al_is_null(ks) || (al_len(m) >= cap)) {
    return m;
  } else {
    return xa_air_opt_l_ovf_set_merge(al_tail(ks), al_put(m, al_head(ks), true), cap);
  }
}

/// Returns the combined operand set of `(op va vb)` for associative/idempotent `l.and` or `l.or`.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_chain_set(auto va, auto vb, auto cm) {
  const auto sa = al_get(cm, va);
  const auto sb = al_get(cm, vb);
  const auto m0 = al_put(al_put(al_if(al_is_null(sa), [&]() { return AlMap{}; }, [&]() { return sa; }), va, true), vb, true);
  if (al_is_null(sb)) {
    return m0;
  } else {
    return xa_air_opt_l_ovf_set_merge(al_map_keys(sb), m0, int64_t{48});
  }
}

/// Checks whether `(l.and va vb)` or `(l.or va vb)` is redundant with an operand already folded into the chain.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_idemp(auto a0, auto a1, auto cm) {
  if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) && al_eq(xa_air_v_op_tag(a1), al_sym("var"))) {
    const auto va = xa_air_v_op_arg1(a0);
    const auto vb = xa_air_v_op_arg1(a1);
    const auto sa = al_get(cm, va);
    const auto sb = al_get(cm, vb);
    if (al_equal(va, vb)) {
      return a0;
    } else if ((!al_is_null(sa)) && al_has(sa, vb)) {
      return a0;
    } else if ((!al_is_null(sb)) && al_has(sb, va)) {
      return a1;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Classifies pure 1-result ops eligible for intra-block CSE alongside `*.ovf` dispatch deduplication.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_pure_comm(auto op) {
  if (al_equal(op, "l.add") ||
    al_equal(op, "l.mul") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne")) {
    return al_sym("comm");
  } else if (al_equal(op, "l.zext") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.ult") ||
    al_equal(op, "l.ule") ||
    al_equal(op, "l.ugt") ||
    al_equal(op, "l.uge") ||
    al_equal(op, "l.sar") ||
    al_equal(op, "l.shl")) {
    return al_sym("ord");
  } else {
    return nullptr;
  }
}

/// Deduplicates 2-result `*.ovf`, 1-result pure ops, and redundant `l.and`/`l.or` chain ops inside one block.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto subst, auto ovf_m, auto pure_m, auto and_m, auto or_m, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      subst,
      chg
    );
  } else {
    const auto orig = al_vec_ref(insts, i);
    const auto ins = al_if((al_len(subst) == int64_t{0}), [&]() { return orig; }, [&]() { return xa_air_opt_subst_inst(orig, subst); });
    const auto sub_chg = (!(al_eq(ins, orig)));
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto attrs = xa_air_inst_attrs(ins);
    const auto nacc_keep = [&]() -> AlVal {
      if (al_truthy(chg)) {
        return al_cons(ins, acc);
      } else if (al_truthy(sub_chg)) {
        return al_cons(ins, xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr));
      } else {
        return nullptr;
      }
    }();
    const auto chg_keep = al_or(chg, [&]() -> AlVal { return sub_chg; });
    if (al_equal(op, "h.arena.exit") ||
      (al_truthy(xa_air_opt_gvn_barrier_p(op, attrs)) &&
        (!(al_truthy(xa_air_opt_gvn_store_only_p(op, attrs)))))) {
      return xa_air_opt_l_ovf_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        subst,
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        nacc_keep,
        chg_keep
      );
    } else if (al_is_null(attrs) &&
      (al_equal(op, "l.add.ovf") || al_equal(op, "l.sub.ovf") || al_equal(op, "l.mul.ovf")) &&
      al_is_pair(dsts) &&
      al_is_pair(al_tail(dsts)) &&
      al_is_null(al_tail(al_tail(dsts)))) {
      const auto k = xa_air_opt_l_ovf_key(op, args, (!(al_equal(op, "l.sub.ovf"))));
      const auto hit = al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return al_get(ovf_m, k); });
      const auto d0 = xa_air_v_dst_name(al_nth(int64_t{0}, dsts));
      const auto d1 = xa_air_v_dst_name(al_nth(int64_t{1}, dsts));
      if (!al_is_null(hit)) {
        return xa_air_opt_l_ovf_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(al_put(subst, d0, al_list(al_sym("var"), al_head(hit))), d1, al_list(al_sym("var"), al_tail(hit))),
          ovf_m,
          pure_m,
          and_m,
          or_m,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else {
        return xa_air_opt_l_ovf_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          subst,
          al_if(al_is_null(k), [&]() { return ovf_m; }, [&]() { return al_put(ovf_m, k, al_cons(d0, d1)); }),
          pure_m,
          and_m,
          or_m,
          nacc_keep,
          chg_keep
        );
      }
    } else if (al_is_null(attrs) && al_is_pair(dsts) && al_is_null(al_tail(dsts))) {
      const auto d0 = xa_air_v_dst_name(al_head(dsts));
      const auto is_and = (al_equal(op, "l.and") && al_is_pair(args) && al_is_pair(al_tail(args)));
      const auto is_or = (al_equal(op, "l.or") && al_is_pair(args) && al_is_pair(al_tail(args)));
      const auto idemp = [&]() -> AlVal {
        if (al_truthy(is_and)) {
          return xa_air_opt_l_ovf_idemp(al_nth(int64_t{0}, args), al_nth(int64_t{1}, args), and_m);
        } else if (al_truthy(is_or)) {
          return xa_air_opt_l_ovf_idemp(al_nth(int64_t{0}, args), al_nth(int64_t{1}, args), or_m);
        } else {
          return nullptr;
        }
      }();
      const auto pk = al_if((!al_is_null(idemp)), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_ovf_pure_comm(op); });
      const auto k = al_if(al_is_null(pk), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_ovf_key(op, args, al_eq(pk, al_sym("comm"))); });
      const auto hit = al_if(al_is_null(k), [&]() { return nullptr; }, [&]() { return al_get(pure_m, k); });
      if (!al_is_null(idemp)) {
        return xa_air_opt_l_ovf_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(subst, d0, idemp),
          ovf_m,
          pure_m,
          and_m,
          or_m,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else if (!al_is_null(hit)) {
        return xa_air_opt_l_ovf_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(subst, d0, al_list(al_sym("var"), hit)),
          ovf_m,
          pure_m,
          and_m,
          or_m,
          al_if(al_truthy(chg), [&]() { return acc; }, [&]() { return xa_air_opt_gvn_prefix(insts, int64_t{0}, i, nullptr); }),
          true
        );
      } else {
        const auto npure = al_if(al_is_null(k), [&]() { return pure_m; }, [&]() { return al_put(pure_m, k, d0); });
        const auto nand = [&]() -> AlVal {
          if (al_truthy(is_and) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var"))) {
            return al_put(and_m, d0, xa_air_opt_l_ovf_chain_set(
              xa_air_v_op_arg1(al_nth(int64_t{0}, args)),
              xa_air_v_op_arg1(al_nth(int64_t{1}, args)),
              and_m
            ));
          } else {
            return and_m;
          }
        }();
        const auto nor = [&]() -> AlVal {
          if (al_truthy(is_or) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, args)), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var"))) {
            return al_put(or_m, d0, xa_air_opt_l_ovf_chain_set(
              xa_air_v_op_arg1(al_nth(int64_t{0}, args)),
              xa_air_v_op_arg1(al_nth(int64_t{1}, args)),
              or_m
            ));
          } else {
            return or_m;
          }
        }();
        return xa_air_opt_l_ovf_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          subst,
          ovf_m,
          npure,
          nand,
          nor,
          nacc_keep,
          chg_keep
        );
      }
    } else {
      return xa_air_opt_l_ovf_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        subst,
        ovf_m,
        pure_m,
        and_m,
        or_m,
        nacc_keep,
        chg_keep
      );
    }
  }
}

/// Walks blocks `b..nb-1`, running `xa-air-opt-l-ovf-insts` on any block that contains a `*.ovf` instruction.
// local
[[nodiscard]] AlVal xa_air_opt_l_ovf_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto gsubst, auto acc, auto chg) {
  if (b >= nb) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }),
      gsubst,
      chg
    );
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ni = al_len(insts);
    if (!(al_truthy(xa_air_opt_l_has_ovf_p(insts, int64_t{0}, ni)))) {
      return xa_air_opt_l_ovf_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        gsubst,
        al_cons(blk, acc),
        chg
      );
    } else {
      const auto r = xa_air_opt_l_ovf_insts(
        insts,
        int64_t{0},
        ni,
        gsubst,
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr,
        nullptr
      );
      const auto nsubst = al_nth(int64_t{1}, r);
      const auto term0 = xa_air_blk_term(blk);
      const auto nterm = al_if((al_len(nsubst) == int64_t{0}), [&]() { return term0; }, [&]() { return xa_air_opt_subst_term(term0, nsubst); });
      const auto bchg = al_or(al_nth(int64_t{2}, r), [&]() -> AlVal { return (!(al_eq(nterm, term0))); });
      const auto nblk = [&]() -> AlVal {
        if (al_truthy(bchg)) {
          return xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            al_nth(int64_t{0}, r),
            nterm,
            xa_air_blk_attrs(blk)
          );
        } else {
          return blk;
        }
      }();
      return xa_air_opt_l_ovf_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        nsubst,
        al_cons(nblk, acc),
        al_or(chg, [&]() -> AlVal { return bchg; })
      );
    }
  }
}

/// Post-loop `-O2` pass deduplicating 2-result `*.ovf` arithmetic and redundant `l.and`/`l.or` chains in dispatch blocks.
[[nodiscard]] AlVal xa_air_opt_l_ovf_cse_fn(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto r = xa_air_opt_l_ovf_blks(blocks, int64_t{0}, nb, AlMap{}, nullptr, nullptr);
    if (!(al_truthy(al_nth(int64_t{2}, r)))) {
      return fn;
    } else {
      const auto b1 = al_nth(int64_t{0}, r);
      const auto gs = al_nth(int64_t{1}, r);
      const auto b2 = al_if((al_len(gs) > int64_t{0}), [&]() { return xa_air_opt_apply_subst_blks(b1, int64_t{0}, nb, gs, nullptr); }, [&]() { return b1; });
      return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, b2, xa_air_fn_blkidx(fn)));
    }
  }
}

/// True when any block of `blocks[b..nb)` contains an `l.fcmp` instruction (fast gate for `xa-air-opt-l-fabs-fn`).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_has_fcmp_p(std::vector<AlVal> blocks, int64_t b, int64_t nb) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto insts = xa_air_blk_insts(al_vec_ref(blocks, b));
    if (al_truthy(xa_air_opt_l_fabs_insts_fcmp_p(insts, int64_t{0}, al_len(insts)))) {
      return true;
    } else {
      return xa_air_opt_l_fabs_has_fcmp_p(blocks, al_fx_add(b, int64_t{1}), nb);
    }
  }
}

/// True when `insts[i..n)` contains an `l.fcmp` instruction.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_insts_fcmp_p(std::vector<AlVal> insts, int64_t i, int64_t n) {
  if (i >= n) {
    return nullptr;
  } else if (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), "l.fcmp")) {
    return true;
  } else {
    return xa_air_opt_l_fabs_insts_fcmp_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when `op` is a `var` defined by `(l.bitcast (type f64) (i 0))` (exact IEEE-754 +0.0).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_zero_p(auto op, auto valtbl, auto blocks) {
  if (!(al_eq(xa_air_v_op_tag(op), al_sym("var")))) {
    return nullptr;
  } else {
    const auto ins = xa_air_opt_l_kgf_def(xa_air_v_op_arg1(op), valtbl, blocks);
    return al_and(
      (!al_is_null(ins)),
      [&]() -> AlVal {
        return al_and(
          al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.bitcast"),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto as = xa_air_inst_args(ins);
              return (al_is_pair(as) &&
                al_is_pair(al_tail(as)) &&
                al_is_null(al_tail(al_tail(as))) &&
                al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
                al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "f64") &&
                al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), int64_t{0}));
            }();
          }
        );
      }
    );
  }
}

/// Returns `(x-var z-var)` when `ins` is `(= (c b1) (l.fcmp (sym pred) (var x) (var z)))` with `z == +0.0`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_match_cmp(auto ins, auto pred, auto valtbl, auto blocks) {
  if (al_is_null(ins) || (!(al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.fcmp")))) {
    return nullptr;
  } else {
    const auto as = xa_air_inst_args(ins);
    if (al_is_pair(as) &&
      al_is_pair(al_tail(as)) &&
      al_is_pair(al_tail(al_tail(as))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), pred) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_truthy(xa_air_opt_l_fabs_zero_p(al_nth(int64_t{2}, as), valtbl, blocks))) {
      return al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), xa_air_v_op_arg1(al_nth(int64_t{2}, as)));
    } else {
      return nullptr;
    }
  }
}

/// True when `ins` is `(= (nx f64) (l.fsub (var z) (var x)))`, returning `nx` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_fsub_dst(auto ins, auto x, auto z) {
  if (al_is_null(ins) || (!(al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.fsub")))) {
    return nullptr;
  } else {
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), z) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), x)) {
      return xa_air_v_dst_name(al_head(ds));
    } else {
      return nullptr;
    }
  }
}

/// True when `ins` is `(= (nv val) (h.const nil))`, returning `nv` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_nil_dst(auto ins) {
  if (al_is_null(ins) || (!(al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "h.const")))) {
    return nullptr;
  } else {
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    if (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_is_pair(as) &&
      al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-nil"))) {
      return xa_air_v_dst_name(al_head(ds));
    } else {
      return nullptr;
    }
  }
}

/// Returns index where `xs` equals `(var vx)` and `ys` equals `(var vy)` with all other elements equal, else -1.
// local
[[nodiscard]] int64_t xa_air_opt_l_fabs_diff_pos(auto xs, auto ys, auto vx, auto vy, int64_t i, int64_t pos) {
  if (al_is_null(xs) && al_is_null(ys)) {
    return pos;
  } else if (al_is_null(xs) || al_is_null(ys)) {
    return int64_t{-1};
  } else if (al_equal(al_head(xs), al_head(ys))) {
    return xa_air_opt_l_fabs_diff_pos(
      al_tail(xs),
      al_tail(ys),
      vx,
      vy,
      al_fx_add(i, int64_t{1}),
      pos
    );
  } else if ((pos < int64_t{0}) &&
    al_equal(al_head(xs), al_list(al_sym("var"), vx)) &&
    al_equal(al_head(ys), al_list(al_sym("var"), vy))) {
    return xa_air_opt_l_fabs_diff_pos(
      al_tail(xs),
      al_tail(ys),
      vx,
      vy,
      al_fx_add(i, int64_t{1}),
      i
    );
  } else {
    return int64_t{-1};
  }
}

/// Replaces element `pos` of list `xs` with `nv`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_set_nth(auto xs, int64_t pos, auto nv, int64_t i, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_air_opt_l_fabs_set_nth(
      al_tail(xs),
      pos,
      nv,
      al_fx_add(i, int64_t{1}),
      al_cons(al_if((i == pos), [&]() { return nv; }, [&]() { return al_head(xs); }), acc)
    );
  }
}

/// True when operand list `ops` references variable `vn` (directly, not inside blk-refs).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_ops_has_p(auto ops, auto vn) {
  if (al_is_null(ops)) {
    return nullptr;
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(ops)), vn)) {
    return true;
  } else {
    return xa_air_opt_l_fabs_ops_has_p(al_tail(ops), vn);
  }
}

/// Collects target block parameter names that receive `vn` across `blk-ref` args in `ops`, or `'bad` on non-f64/other use.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_bref_targets(auto bargs, auto params, auto vn, auto acc) {
  if (al_is_null(bargs) || al_is_null(params)) {
    return acc;
  } else if (al_eq(xa_air_v_op_tag(al_head(bargs)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(bargs)), vn)) {
    if (al_equal(xa_air_v_param_type(al_head(params)), "f64")) {
      return xa_air_opt_l_fabs_bref_targets(
        al_tail(bargs),
        al_tail(params),
        vn,
        al_cons(xa_air_v_param_name(al_head(params)), acc)
      );
    } else {
      return al_sym("bad");
    }
  } else {
    return xa_air_opt_l_fabs_bref_targets(al_tail(bargs), al_tail(params), vn, acc);
  }
}

/// Walks `insts[i..n)` checking that every use of `vn` is an `l.fcmp` instruction.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_insts_fcmp_only_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    if (al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(ins), vn)) &&
      (!(al_equal(op, "l.fcmp")))) {
      return nullptr;
    } else {
      return xa_air_opt_l_fabs_insts_fcmp_only_p(insts, al_fx_add(i, int64_t{1}), n, vn);
    }
  }
}

/// Checks terminator uses of `vn` in block `blk`, pushing receiving `f64` block params onto `wl`, or returning `'bad`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_term_flow(auto term, auto vn, auto blocks, auto blkidx, auto wl) {
  if (al_is_null(term)) {
    return wl;
  } else {
    const auto op = xa_air_opt_licm_opstr(xa_air_term_op(term));
    const auto args = xa_air_term_args(term);
    if (al_equal(op, "jump") || al_equal(op, "br")) {
      return xa_air_opt_l_fabs_term_brefs(args, vn, blocks, blkidx, wl);
    } else if (al_truthy(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(args, nullptr)))) {
      return al_sym("bad");
    } else {
      return wl;
    }
  }
}

/// Walks `blk-ref` operands of a `jump`/`br` terminator collecting `f64` params receiving `vn`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_term_brefs(auto args, auto vn, auto blocks, auto blkidx, auto wl) {
  if (al_is_null(args)) {
    return wl;
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("blk-ref"))) {
    const auto tid = al_get(blkidx, xa_air_v_op_arg1(al_head(args)));
    const auto tblk = al_if(al_is_null(tid), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, tid); });
    const auto r = [&]() -> AlVal {
      if (al_is_null(tblk)) {
        return al_sym("bad");
      } else {
        return xa_air_opt_l_fabs_bref_targets(
          xa_air_v_op_arg2(al_head(args)),
          xa_air_blk_params(tblk),
          vn,
          wl
        );
      }
    }();
    if (al_eq(r, al_sym("bad"))) {
      return al_sym("bad");
    } else {
      return xa_air_opt_l_fabs_term_brefs(al_tail(args), vn, blocks, blkidx, r);
    }
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(args)), vn)) {
    return al_sym("bad");
  } else {
    return xa_air_opt_l_fabs_term_brefs(al_tail(args), vn, blocks, blkidx, wl);
  }
}

/// Scans all blocks `b..nb-1` checking that `vn` only feeds `l.fcmp` and `f64` block params (returning new `wl` or `'bad`).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_scan_one(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto vn, auto wl) {
  if (b >= nb) {
    return wl;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    if (!(al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, int64_t{0}, al_len(insts), vn)))) {
      return al_sym("bad");
    } else {
      const auto wl1 = xa_air_opt_l_fabs_term_flow(xa_air_blk_term(blk), vn, blocks, blkidx, wl);
      if (al_eq(wl1, al_sym("bad"))) {
        return al_sym("bad");
      } else {
        return xa_air_opt_l_fabs_scan_one(blocks, al_fx_add(b, int64_t{1}), nb, blkidx, vn, wl1);
      }
    }
  }
}

/// True when `vn` (and every `f64` block parameter it flows into) is ONLY ever used by `l.fcmp` (bit-exact for -0.0 & -NaN).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_fcmp_only_p(auto wl, auto seen, auto blocks, auto blkidx, int64_t fuel) {
  if (al_is_null(wl)) {
    return true;
  } else if (fuel <= int64_t{0}) {
    return nullptr;
  } else if (al_has(seen, al_head(wl))) {
    return xa_air_opt_l_fabs_fcmp_only_p(al_tail(wl), seen, blocks, blkidx, fuel);
  } else {
    const auto r = xa_air_opt_l_fabs_scan_one(
      al_narrow<std::vector<AlVal>>(blocks),
      int64_t{0},
      al_len(blocks),
      blkidx,
      al_head(wl),
      al_tail(wl)
    );
    if (al_eq(r, al_sym("bad"))) {
      return nullptr;
    } else {
      return xa_air_opt_l_fabs_fcmp_only_p(
        r,
        al_put(seen, al_head(wl), true),
        blocks,
        blkidx,
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// True when `cvar` in `blk` is an ordered `l.fcmp` (`olt`/`ole`/`ogt`/`oge`/`oeq`) involving `vn` (so NaN is always false).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_ord_cmp_p(auto blk, auto cvar, auto vn) {
  const auto insts = xa_air_blk_insts(blk);
  const auto ci = xa_air_opt_l_fmm_def(insts, al_fx_sub(al_len(insts), int64_t{1}), cvar);
  if (al_is_null(ci) || (!(al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ci)), "l.fcmp")))) {
    return nullptr;
  } else {
    const auto as = xa_air_inst_args(ci);
    const auto pr = al_if((al_is_pair(as) && al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-sym"))), [&]() { return al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))); }, [&]() { return ""; });
    return ((al_equal(pr, "ogt") ||
        al_equal(pr, "oge") ||
        al_equal(pr, "olt") ||
        al_equal(pr, "ole") ||
        al_equal(pr, "oeq")) &&
      (al_equal(al_nth(int64_t{1}, as), al_list(al_sym("var"), vn)) ||
        al_equal(al_nth(int64_t{2}, as), al_list(al_sym("var"), vn))));
  }
}

/// True when every use of `vn` in blocks `b..nb-1` is `l.fcmp` or on the TRUE arm of an ordered `l.fcmp` of `vn`
/// (so a `-NaN` value can never escape `vn`, making Pattern B exact 3-arm `f64-abs` bit-identical to sign-bit clear).
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_no_nan_blks_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto vn) {
  if (b >= nb) {
    return true;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    if (!(al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, int64_t{0}, al_len(insts), vn)))) {
      return nullptr;
    } else {
      const auto op = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_term_op(term)); });
      const auto as = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
      const auto ok = [&]() -> AlVal {
        if (al_is_null(term)) {
          return true;
        } else if (al_equal(op, "br") &&
          (xa_list_len(as) == int64_t{3}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("blk-ref")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("blk-ref"))) {
          const auto in_t = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(al_nth(int64_t{1}, as)), vn);
          const auto in_f = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(al_nth(int64_t{2}, as)), vn);
          return al_and(
            (!al_truthy(in_f)),
            [&]() -> AlVal {
              return al_or(
                (!al_truthy(in_t)),
                [&]() -> AlVal {
                  return xa_air_opt_l_fabs_ord_cmp_p(blk, xa_air_v_op_arg1(al_nth(int64_t{0}, as)), vn);
                }
              );
            }
          );
        } else {
          return (!(al_truthy(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(as, nullptr)))));
        }
      }();
      if (al_truthy(ok)) {
        return xa_air_opt_l_fabs_no_nan_blks_p(blocks, al_fx_add(b, int64_t{1}), nb, vn);
      } else {
        return nullptr;
      }
    }
  }
}

/// True when `b1` is the exact 3-inst f64-boxing return block: `(l.alloc 16 4312)`, `(l.store f64 p 8 f)`, `(l.tag p 5)`, `(ret r)`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_box_ret_p(auto b1) {
  const auto ins = xa_air_blk_insts(b1);
  const auto tm = xa_air_blk_term(b1);
  if (!((al_len(ins) == int64_t{3}) &&
    (!al_is_null(tm)) &&
    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "ret"))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(ins);
    const auto i1 = al_at_c<1>(ins);
    const auto i2 = al_at_c<2>(ins);
    const auto p0 = xa_air_sroa_dst1(i0);
    const auto r2 = xa_air_sroa_dst1(i2);
    return al_and(
      (!al_is_null(p0)),
      [&]() -> AlVal {
        return al_and(
          (!al_is_null(r2)),
          [&]() -> AlVal {
            return al_and(
              al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.alloc"),
              [&]() -> AlVal {
                return al_and(
                  al_equal(xa_air_inst_args(i0), al_list(sexp(al_sym("imm-i"), int64_t{16}), sexp(al_sym("imm-i"), int64_t{4312}))),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.store"),
                      [&]() -> AlVal {
                        return al_and(
                          [&]() -> AlVal {
                            const auto a1 = xa_air_inst_args(i1);
                            return ((xa_list_len(a1) == int64_t{4}) &&
                              al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("imm-type")) &&
                              al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, a1))), "f64") &&
                              al_equal(al_nth(int64_t{1}, a1), al_list(al_sym("var"), p0)) &&
                              al_equal(al_nth(int64_t{2}, a1), sexp(al_sym("imm-i"), int64_t{8})));
                          }(),
                          [&]() -> AlVal {
                            return (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i2)), "l.tag") &&
                              al_equal(xa_air_inst_args(i2), al_list(al_list(al_sym("var"), p0), sexp(al_sym("imm-i"), int64_t{5}))) &&
                              al_equal(xa_air_term_args(tm), al_list(al_list(al_sym("var"), r2))));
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
}

/// True when `blk` is a shadow-box nil-check block: `(= (w i64) (l.val.bits sb))`, `(= (k b1) (l.eq w (i 7)))`,
/// `(br k box_b ret_b)` where `box_b` boxes the companion f64 and returns it and `ret_b` returns `sb`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_nil_check_blk_p(auto blk, auto sb, auto blocks, auto blkidx) {
  const auto insts = xa_air_blk_insts(blk);
  const auto ni = al_len(insts);
  const auto term = xa_air_blk_term(blk);
  if (!((ni == int64_t{2}) &&
    (!al_is_null(term)) &&
    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br"))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(insts);
    const auto i1 = al_at_c<1>(insts);
    const auto d0 = xa_air_sroa_dst1(i0);
    const auto d1 = xa_air_sroa_dst1(i1);
    const auto ta = xa_air_term_args(term);
    const auto t1 = [&]() -> AlVal {
      if ((xa_list_len(ta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("blk-ref"))) {
        return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, ta)));
      } else {
        return nullptr;
      }
    }();
    const auto t2 = [&]() -> AlVal {
      if ((xa_list_len(ta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref"))) {
        return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{2}, ta)));
      } else {
        return nullptr;
      }
    }();
    return al_and(
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.val.bits"),
      [&]() -> AlVal {
        return al_and(
          al_equal(xa_air_inst_args(i0), al_list(al_list(al_sym("var"), sb))),
          [&]() -> AlVal {
            return al_and(
              al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.eq"),
              [&]() -> AlVal {
                return al_and(
                  al_equal(xa_air_inst_args(i1), al_list(al_list(al_sym("var"), d0), sexp(al_sym("imm-i"), int64_t{7}))),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_nth(int64_t{0}, ta), al_list(al_sym("var"), d1)),
                      [&]() -> AlVal {
                        return al_and(
                          (!al_is_null(t1)),
                          [&]() -> AlVal {
                            return al_and(
                              (!al_is_null(t2)),
                              [&]() -> AlVal {
                                return [&]() -> AlVal {
                                  const auto b1 = al_vec_ref(blocks, t1);
                                  const auto b2 = al_vec_ref(blocks, t2);
                                  const auto tm2 = xa_air_blk_term(b2);
                                  return al_and(
                                    (al_len(xa_air_blk_insts(b2)) == int64_t{0}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (!al_is_null(tm2)),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm2)), "ret"),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_equal(xa_air_term_args(tm2), al_list(al_list(al_sym("var"), sb))),
                                                [&]() -> AlVal {
                                                  return xa_air_opt_l_fabs_box_ret_p(b1);
                                                }
                                              );
                                            }
                                          );
                                        }
                                      );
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
}

/// True when `blk` is a bare `(ret sb)` block entered solely as the non-nil return arm of a verified nil-check block.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_ret_blk_p(auto blk, auto sb, auto blocks, auto blkidx) {
  const auto tm = xa_air_blk_term(blk);
  return al_and(
    (al_len(xa_air_blk_insts(blk)) == int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        (!al_is_null(tm)),
        [&]() -> AlVal {
          return al_and(
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "ret"),
            [&]() -> AlVal {
              return al_and(
                al_equal(xa_air_term_args(tm), al_list(al_list(al_sym("var"), sb))),
                [&]() -> AlVal {
                  return xa_air_opt_l_fabs_any_nil_check_for_p(
                    al_narrow<std::vector<AlVal>>(blocks),
                    int64_t{0},
                    al_len(blocks),
                    xa_air_blk_name(blk),
                    sb,
                    blkidx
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

/// True when some block in `blocks[b..nb)` is a verified shadow-box nil-check for `sb` targeting `rname` on false.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_any_nil_check_for_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto rname, auto sb, auto blkidx) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    if ((xa_list_len(ta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, ta)), rname) &&
      al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx))) {
      return true;
    } else {
      return xa_air_opt_l_fabs_any_nil_check_for_p(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        rname,
        sb,
        blkidx
      );
    }
  }
}

/// Collects `val` block params receiving `sb` across `blk-ref`s, returning `'bad` on any other use.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_scan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto sb, auto wl) {
  if (b >= nb) {
    return wl;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ni = al_len(insts);
    const auto used_i = xa_air_opt_l_fabs_insts_has_p(insts, int64_t{0}, ni, sb);
    if (al_truthy(used_i) &&
      (!(al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx))))) {
      return al_sym("bad");
    } else if (al_truthy(used_i)) {
      return xa_air_opt_l_fabs_sb_scan(blocks, al_fx_add(b, int64_t{1}), nb, blkidx, sb, wl);
    } else if (al_truthy(xa_air_opt_l_fabs_sb_ret_blk_p(blk, sb, blocks, blkidx))) {
      return xa_air_opt_l_fabs_sb_scan(blocks, al_fx_add(b, int64_t{1}), nb, blkidx, sb, wl);
    } else {
      const auto term = xa_air_blk_term(blk);
      const auto op = al_if(al_is_null(term), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_term_op(term)); });
      const auto as = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_args(term); });
      if (al_is_null(term) || al_equal(op, "jump") || al_equal(op, "br")) {
        const auto wl1 = xa_air_opt_l_fabs_sb_brefs(as, sb, blocks, blkidx, wl);
        if (al_eq(wl1, al_sym("bad"))) {
          return al_sym("bad");
        } else {
          return xa_air_opt_l_fabs_sb_scan(blocks, al_fx_add(b, int64_t{1}), nb, blkidx, sb, wl1);
        }
      } else if (al_truthy(xa_air_opt_licm_str_in_p(sb, xa_air_opt_licm_term_vars(as, nullptr)))) {
        return al_sym("bad");
      } else {
        return xa_air_opt_l_fabs_sb_scan(blocks, al_fx_add(b, int64_t{1}), nb, blkidx, sb, wl);
      }
    }
  }
}

/// True when any instruction in `insts[i..n)` reads `vn`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_insts_has_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(al_vec_ref(insts, i)), vn))) {
    return true;
  } else {
    return xa_air_opt_l_fabs_insts_has_p(insts, al_fx_add(i, int64_t{1}), n, vn);
  }
}

/// Collects `val` block params receiving `sb` across `blk-ref` operands.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_brefs(auto args, auto sb, auto blocks, auto blkidx, auto wl) {
  if (al_is_null(args)) {
    return wl;
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("blk-ref"))) {
    const auto tid = al_get(blkidx, xa_air_v_op_arg1(al_head(args)));
    const auto tblk = al_if(al_is_null(tid), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, tid); });
    const auto r = [&]() -> AlVal {
      if (al_is_null(tblk)) {
        return al_sym("bad");
      } else {
        return xa_air_opt_l_fabs_sb_params(
          xa_air_v_op_arg2(al_head(args)),
          xa_air_blk_params(tblk),
          sb,
          wl
        );
      }
    }();
    if (al_eq(r, al_sym("bad"))) {
      return al_sym("bad");
    } else {
      return xa_air_opt_l_fabs_sb_brefs(al_tail(args), sb, blocks, blkidx, r);
    }
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(args)), sb)) {
    return al_sym("bad");
  } else {
    return xa_air_opt_l_fabs_sb_brefs(al_tail(args), sb, blocks, blkidx, wl);
  }
}

/// Collects `val` params receiving `sb` in one edge argument list.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_sb_params(auto bargs, auto params, auto sb, auto wl) {
  if (al_is_null(bargs) || al_is_null(params)) {
    return wl;
  } else if (al_eq(xa_air_v_op_tag(al_head(bargs)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(bargs)), sb)) {
    if (al_equal(xa_air_v_param_type(al_head(params)), "val")) {
      return xa_air_opt_l_fabs_sb_params(
        al_tail(bargs),
        al_tail(params),
        sb,
        al_cons(xa_air_v_param_name(al_head(params)), wl)
      );
    } else {
      return al_sym("bad");
    }
  } else {
    return xa_air_opt_l_fabs_sb_params(al_tail(bargs), al_tail(params), sb, wl);
  }
}

/// True when `sb` is strictly a shadow-box `val` phi only checked against `nil` before boxing on exit.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_shadow_nil_p(auto wl, auto seen, auto blocks, auto blkidx, int64_t fuel) {
  if (al_is_null(wl)) {
    return true;
  } else if (fuel <= int64_t{0}) {
    return nullptr;
  } else if (al_has(seen, al_head(wl))) {
    return xa_air_opt_l_fabs_shadow_nil_p(al_tail(wl), seen, blocks, blkidx, fuel);
  } else {
    const auto r = xa_air_opt_l_fabs_sb_scan(
      al_narrow<std::vector<AlVal>>(blocks),
      int64_t{0},
      al_len(blocks),
      blkidx,
      al_head(wl),
      al_tail(wl)
    );
    if (al_eq(r, al_sym("bad"))) {
      return nullptr;
    } else {
      return xa_air_opt_l_fabs_shadow_nil_p(
        r,
        al_put(seen, al_head(wl), true),
        blocks,
        blkidx,
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// Matches Pattern A (2-arm `x < 0 ? 0 - x : x` with `fcmp`-only uses) or Pattern B (3-arm exact `f64-abs` with
/// no-NaN-escape uses and optional shadow-box nil param) on block `blk`; returns `(kind x jname args pos)` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_match(auto blk, auto blocks, auto blkidx, auto valtbl, auto pred_cnt) {
  const auto term = xa_air_blk_term(blk);
  const auto ta = al_if(((!al_is_null(term)) && al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br")), [&]() { return xa_air_term_args(term); }, [&]() { return nullptr; });
  const auto cvar = [&]() -> AlVal {
    if ((xa_list_len(ta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref"))) {
      return xa_air_v_op_arg1(al_nth(int64_t{0}, ta));
    } else {
      return nullptr;
    }
  }();
  const auto insts = xa_air_blk_insts(blk);
  const auto ci = al_if(al_is_null(cvar), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_def(insts, al_fx_sub(al_len(insts), int64_t{1}), cvar); });
  const auto xz = xa_air_opt_l_fabs_match_cmp(ci, "olt", valtbl, blocks);
  const auto tref = al_if(al_is_null(xz), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, ta); });
  const auto fref = al_if(al_is_null(xz), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{2}, ta); });
  const auto tid = al_if(((!al_is_null(tref)) && al_is_null(xa_air_v_op_arg2(tref))), [&]() { return al_get(blkidx, xa_air_v_op_arg1(tref)); }, [&]() { return nullptr; });
  const auto tblk = [&]() -> AlVal {
    if ((!al_is_null(tid)) &&
      (!(tid == xa_air_blk_id(blk))) &&
      al_equal(al_get(pred_cnt, tid), int64_t{1}) &&
      al_is_null(xa_air_blk_params(al_vec_ref(blocks, tid)))) {
      return al_vec_ref(blocks, tid);
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(tblk)) {
    return nullptr;
  } else {
    const auto x = al_head(xz);
    const auto z = al_tail(xz);
    const auto tins = xa_air_blk_insts(tblk);
    const auto tni = al_len(tins);
    const auto ttm = xa_air_blk_term(tblk);
    const auto tjump = ((!al_is_null(ttm)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ttm)), "jump") &&
      al_is_pair(xa_air_term_args(ttm)) &&
      al_eq(xa_air_v_op_tag(al_head(xa_air_term_args(ttm))), al_sym("blk-ref")));
    const auto tjref = al_if(al_truthy(tjump), [&]() { return al_head(xa_air_term_args(ttm)); }, [&]() { return nullptr; });
    const auto nx = al_if((al_truthy(tjump) && (tni >= int64_t{1}) && (tni <= int64_t{2})), [&]() { return xa_air_opt_l_fabs_fsub_dst(al_at_c<0>(tins), x, z); }, [&]() { return nullptr; });
    if (al_is_null(nx)) {
      return nullptr;
    } else if ((tni == int64_t{1}) && al_equal(xa_air_v_op_arg1(tjref), xa_air_v_op_arg1(fref))) {
      const auto pos = xa_air_opt_l_fabs_diff_pos(
        xa_air_v_op_arg2(tjref),
        xa_air_v_op_arg2(fref),
        nx,
        x,
        int64_t{0},
        int64_t{-1}
      );
      const auto jid = al_if((pos >= int64_t{0}), [&]() { return al_get(blkidx, xa_air_v_op_arg1(tjref)); }, [&]() { return nullptr; });
      const auto jp = al_if(al_is_null(jid), [&]() { return nullptr; }, [&]() { return al_nth(pos, xa_air_blk_params(al_vec_ref(blocks, jid))); });
      if ((!al_is_null(jp)) &&
        al_equal(xa_air_v_param_type(jp), "f64") &&
        al_truthy(xa_air_opt_l_fabs_fcmp_only_p(
          al_list(xa_air_v_param_name(jp)),
          AlMap{},
          blocks,
          blkidx,
          int64_t{64}
        ))) {
        return al_list(al_sym("a"), x, xa_air_v_op_arg1(tjref), xa_air_v_op_arg2(fref), pos);
      } else {
        return nullptr;
      }
    } else if (al_is_null(xa_air_v_op_arg2(fref))) {
      return xa_air_opt_l_fabs_match_b(
        xa_air_blk_id(blk),
        tid,
        x,
        z,
        nx,
        tins,
        tni,
        tjref,
        fref,
        blocks,
        blkidx,
        valtbl,
        pred_cnt
      );
    } else {
      return nullptr;
    }
  }
}

/// True when `zblk`'s 1-inst shadow-box value `zb` is either `(h.const nil)` or `(h.const (data f64_...))`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_zbox_ok_p(auto zblk, auto zargs) {
  if (!(al_is_pair(zargs) &&
    al_is_pair(al_tail(zargs)) &&
    al_is_null(al_tail(al_tail(zargs))) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, zargs)), al_sym("var")))) {
    return nullptr;
  } else {
    const auto zins = xa_air_blk_insts(zblk);
    const auto zni = al_len(zins);
    const auto zbv = xa_air_v_op_arg1(al_nth(int64_t{1}, zargs));
    if (!(zni == int64_t{1})) {
      return nullptr;
    } else {
      const auto i0 = al_at_c<0>(zins);
      const auto as = xa_air_inst_args(i0);
      return al_and(
        al_equal(xa_air_sroa_dst1(i0), zbv),
        [&]() -> AlVal {
          return al_and(
            al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "h.const"),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(as),
                [&]() -> AlVal {
                  return al_or(
                    al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-nil")),
                    [&]() -> AlVal {
                      return (al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-data")) &&
                        al_string_eq_at(al_str(xa_air_v_op_arg1(al_head(as))), int64_t{0}, "f64_"));
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  }
}

/// Matches Pattern B (`els_blk` testing `x == 0.0` -> `zero_blk` -> `J`) and checks NaN non-escape + shadow box.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_match_b(int64_t bid, int64_t tid, auto x, auto z, auto nx, std::vector<AlVal> tins, int64_t tni, auto tjref, auto fref, auto blocks, auto blkidx, auto valtbl, auto pred_cnt) {
  const auto fid = al_get(blkidx, xa_air_v_op_arg1(fref));
  const auto fblk = [&]() -> AlVal {
    if ((!al_is_null(fid)) &&
      (!(fid == bid)) &&
      (!(fid == tid)) &&
      al_equal(al_get(pred_cnt, fid), int64_t{1}) &&
      al_is_null(xa_air_blk_params(al_vec_ref(blocks, fid)))) {
      return al_vec_ref(blocks, fid);
    } else {
      return nullptr;
    }
  }();
  const auto fins = al_if(al_is_null(fblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_insts(fblk); });
  const auto fni = (al_is_null(fins) ? int64_t{0} : al_len(fins));
  const auto ftm = al_if(al_is_null(fblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(fblk); });
  const auto fta = al_if(((!al_is_null(ftm)) && al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ftm)), "br")), [&]() { return xa_air_term_args(ftm); }, [&]() { return nullptr; });
  const auto eq_xz = [&]() -> AlVal {
    if ((fni >= int64_t{1}) &&
      (fni <= int64_t{2}) &&
      (xa_list_len(fta) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, fta)), al_sym("var"))) {
      return xa_air_opt_l_fabs_match_cmp(al_at_c<0>(fins), "oeq", valtbl, blocks);
    } else {
      return nullptr;
    }
  }();
  const auto c2v = al_if(al_is_null(eq_xz), [&]() { return nullptr; }, [&]() { return xa_air_sroa_dst1(al_at_c<0>(fins)); });
  const auto zref = [&]() -> AlVal {
    if ((!al_is_null(c2v)) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, fta)), c2v) &&
      al_equal(al_head(eq_xz), x) &&
      al_equal(al_tail(eq_xz), z) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, fta)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, fta))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, fta)), al_sym("blk-ref"))) {
      return al_nth(int64_t{1}, fta);
    } else {
      return nullptr;
    }
  }();
  const auto jnm = xa_air_v_op_arg1(tjref);
  const auto zid = al_if(((!al_is_null(zref)) && al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, fta)), jnm)), [&]() { return al_get(blkidx, xa_air_v_op_arg1(zref)); }, [&]() { return nullptr; });
  const auto zblk = [&]() -> AlVal {
    if ((!al_is_null(zid)) &&
      (!(zid == bid)) &&
      (!(zid == tid)) &&
      (!(zid == fid)) &&
      al_equal(al_get(pred_cnt, zid), int64_t{1}) &&
      al_is_null(xa_air_blk_params(al_vec_ref(blocks, zid)))) {
      return al_vec_ref(blocks, zid);
    } else {
      return nullptr;
    }
  }();
  const auto ztm = al_if(al_is_null(zblk), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(zblk); });
  const auto zjref = [&]() -> AlVal {
    if ((!al_is_null(ztm)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ztm)), "jump") &&
      al_is_pair(xa_air_term_args(ztm)) &&
      al_eq(xa_air_v_op_tag(al_head(xa_air_term_args(ztm))), al_sym("blk-ref"))) {
      return al_head(xa_air_term_args(ztm));
    } else {
      return nullptr;
    }
  }();
  const auto jid = al_if(((!al_is_null(zjref)) && al_equal(xa_air_v_op_arg1(zjref), jnm)), [&]() { return al_get(blkidx, jnm); }, [&]() { return nullptr; });
  const auto jps = al_if(al_is_null(jid), [&]() { return nullptr; }, [&]() { return xa_air_blk_params(al_vec_ref(blocks, jid)); });
  if (al_is_null(jps)) {
    return nullptr;
  } else if ((tni == int64_t{1}) &&
    (fni == int64_t{1}) &&
    (al_len(xa_air_blk_insts(zblk)) == int64_t{0}) &&
    (xa_list_len(jps) == int64_t{1}) &&
    al_equal(xa_air_v_param_type(al_head(jps)), "f64") &&
    al_equal(xa_air_v_op_arg2(tjref), al_list(al_list(al_sym("var"), nx))) &&
    al_equal(xa_air_v_op_arg2(al_nth(int64_t{2}, fta)), al_list(al_list(al_sym("var"), x))) &&
    al_equal(xa_air_v_op_arg2(zjref), al_list(al_list(al_sym("var"), z))) &&
    al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(
      al_narrow<std::vector<AlVal>>(blocks),
      int64_t{0},
      al_len(blocks),
      xa_air_v_param_name(al_head(jps))
    ))) {
    return al_list(al_sym("b1"), x, jnm, nullptr, int64_t{0});
  } else if ((tni == int64_t{2}) &&
    (fni == int64_t{2}) &&
    (al_len(xa_air_blk_insts(zblk)) == int64_t{1}) &&
    (xa_list_len(jps) == int64_t{2}) &&
    al_equal(xa_air_v_param_type(al_nth(int64_t{0}, jps)), "f64") &&
    al_equal(xa_air_v_param_type(al_nth(int64_t{1}, jps)), "val") &&
    al_truthy([&]() -> AlVal {
      const auto tn = xa_air_opt_l_fabs_nil_dst(al_at_c<1>(tins));
      const auto fn = xa_air_opt_l_fabs_nil_dst(al_at_c<1>(fins));
      return al_and(
        (!al_is_null(tn)),
        [&]() -> AlVal {
          return al_and(
            (!al_is_null(fn)),
            [&]() -> AlVal {
              return al_and(
                al_equal(xa_air_v_op_arg2(tjref), al_list(al_list(al_sym("var"), nx), al_list(al_sym("var"), tn))),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xa_air_v_op_arg2(al_nth(int64_t{2}, fta)), al_list(al_list(al_sym("var"), x), al_list(al_sym("var"), fn))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_pair(xa_air_v_op_arg2(zjref)),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(al_head(xa_air_v_op_arg2(zjref)), al_list(al_sym("var"), z)),
                            [&]() -> AlVal {
                              return xa_air_opt_l_fabs_zbox_ok_p(zblk, xa_air_v_op_arg2(zjref));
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
    }()) &&
    al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(
      al_narrow<std::vector<AlVal>>(blocks),
      int64_t{0},
      al_len(blocks),
      xa_air_v_param_name(al_nth(int64_t{0}, jps))
    )) &&
    al_truthy(xa_air_opt_l_fabs_shadow_nil_p(
      al_list(xa_air_v_param_name(al_nth(int64_t{1}, jps))),
      AlMap{},
      blocks,
      blkidx,
      int64_t{64}
    ))) {
    return al_list(al_sym("b2"), x, jnm, nullptr, int64_t{0});
  } else {
    return nullptr;
  }
}

/// Emits branchless sign-bit clear (`l.bitcast i64`, `l.and 0x7fffffffffffffff`, `l.bitcast f64`) on block `blk`.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_rewrite(auto blk, auto m, auto valtbl, auto taken) {
  const auto kind = al_nth(int64_t{0}, m);
  const auto x = al_nth(int64_t{1}, m);
  const auto jnm = al_nth(int64_t{2}, m);
  const auto vi = xa_air_opt_licm_fresh("fa_i", "_", int64_t{0}, valtbl, taken);
  const auto t1 = al_put(taken, vi, true);
  const auto va = xa_air_opt_licm_fresh("fa_a", "_", int64_t{0}, valtbl, t1);
  const auto t2 = al_put(t1, va, true);
  const auto vr = xa_air_opt_licm_fresh("fa_r", "_", int64_t{0}, valtbl, t2);
  const auto t3 = al_put(t2, vr, true);
  const auto vn = al_if(al_eq(kind, al_sym("b2")), [&]() { return xa_air_opt_licm_fresh("fa_n", "_", int64_t{0}, valtbl, t3); }, [&]() { return nullptr; });
  const auto t4 = al_if(al_is_null(vn), [&]() { return t3; }, [&]() { return al_put(t3, vn, true); });
  const auto i1 = xa_air_mk_inst(
    al_list(al_list(vi, "i64")),
    "l.bitcast",
    al_list(sexp(al_sym("imm-type"), "i64"), al_list(al_sym("var"), x)),
    nullptr,
    nullptr,
    nullptr
  );
  const auto i2 = xa_air_mk_inst(
    al_list(al_list(va, "i64")),
    "l.and",
    al_list(
      al_list(al_sym("var"), vi),
      sexp(al_sym("imm-i"), int64_t{9223372036854775807LL})
    ),
    nullptr,
    nullptr,
    nullptr
  );
  const auto i3 = xa_air_mk_inst(
    al_list(al_list(vr, "f64")),
    "l.bitcast",
    al_list(sexp(al_sym("imm-type"), "f64"), al_list(al_sym("var"), va)),
    nullptr,
    nullptr,
    nullptr
  );
  const auto added = [&]() -> AlVal {
    if (al_is_null(vn)) {
      return al_list(i1, i2, i3);
    } else {
      return al_list(
        i1,
        i2,
        i3,
        xa_air_mk_inst(
          al_list(al_list(vn, "val")),
          "h.const",
          al_list(sexp(al_sym("imm-nil"))),
          nullptr,
          nullptr,
          nullptr
        )
      );
    }
  }();
  const auto jargs = [&]() -> AlVal {
    if (al_eq(kind, al_sym("a"))) {
      return xa_air_opt_l_fabs_set_nth(
        al_nth(int64_t{3}, m),
        al_nth(int64_t{4}, m),
        al_list(al_sym("var"), vr),
        int64_t{0},
        nullptr
      );
    } else if (al_eq(kind, al_sym("b1"))) {
      return al_list(al_list(al_sym("var"), vr));
    } else {
      return al_list(al_list(al_sym("var"), vr), al_list(al_sym("var"), vn));
    }
  }();
  const auto insts = xa_air_blk_insts(blk);
  const auto nblk = xa_air_mk_blk(
    xa_air_blk_id(blk),
    xa_air_blk_name(blk),
    xa_air_blk_params(blk),
    xa_air_opt_licm_vec_append(insts, int64_t{0}, al_len(insts), added, nullptr),
    xa_air_mk_term(
      "jump",
      al_list(al_list(al_sym("blk-ref"), jnm, jargs)),
      nullptr,
      nullptr
    ),
    xa_air_blk_attrs(blk)
  );
  return al_cons(nblk, t4);
}

/// Scans blocks `b..nb-1` rewriting every verified branchless `f64-abs` diamond.
// local
[[nodiscard]] AlVal xa_air_opt_l_fabs_scan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto valtbl, auto pred_cnt, auto taken, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto m = xa_air_opt_l_fabs_match(blk, blocks, blkidx, valtbl, pred_cnt);
    if (al_is_null(m)) {
      return xa_air_opt_l_fabs_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        valtbl,
        pred_cnt,
        taken,
        al_cons(blk, acc),
        chg
      );
    } else {
      const auto rw = xa_air_opt_l_fabs_rewrite(blk, m, valtbl, taken);
      return xa_air_opt_l_fabs_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        valtbl,
        pred_cnt,
        al_tail(rw),
        al_cons(al_head(rw), acc),
        true
      );
    }
  }
}

/// Counts incoming CFG edges per block id across `blocks[b..nb)`.
// local
// !unique: pm: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_l_fabs_count_preds(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, AlMap pm) {
  if (b >= nb) {
    return pm;
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blocks, b));
    return xa_air_opt_l_fabs_count_preds(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      blkidx,
      al_if(al_is_null(tm), [&]() { return pm; }, [&]() { return xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm); })
    );
  }
}

/// `-O2` branchless `f64-abs` lowering: turns verified 2-arm (`fcmp`-only) and 3-arm (no-NaN-escape) abs diamonds into
/// bit-exact sign-bit masking (`l.bitcast` + `l.and 0x7fffffffffffffff` + `l.bitcast`), eliminating mispredicted branches.
[[nodiscard]] AlVal xa_air_opt_l_fabs_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb < int64_t{3}) ||
    (!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(int64_t{0}, nb, nullptr), blocks)) ||
    (!(al_truthy(xa_air_opt_l_fabs_has_fcmp_p(blocks, int64_t{0}, nb))))) {
    return fn;
  } else {
    const auto blkidx = xa_air_fn_blkidx(fn);
    const auto valtbl = xa_air_fn_valtbl(fn);
    const auto pc = xa_air_opt_l_fabs_count_preds(blocks, int64_t{0}, nb, blkidx, {});
    const auto r = xa_air_opt_l_fabs_scan(
      blocks,
      int64_t{0},
      nb,
      blkidx,
      valtbl,
      pc,
      AlMap{},
      nullptr,
      nullptr
    );
    if (!al_truthy(al_tail(r))) {
      return fn;
    } else {
      return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn, al_head(r))));
    }
  }
}

/// Matches a 2-instruction upper-bound check block: `(= (ik i64) (l.add idx K))`, `(= (c2 b1) (l.ult ik slen))`,
/// `(br c2 B_load Trap)` with `1 <= K <= 64`, returning `(idx K slen ik c2 b_load trap)` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_ubnd_match_b2(auto blk) {
  const auto insts = xa_air_blk_insts(blk);
  const auto tm = xa_air_blk_term(blk);
  if (!(al_is_null(xa_air_blk_params(blk)) &&
    (al_len(insts) == int64_t{2}) &&
    (!al_is_null(tm)) &&
    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br"))) {
    return nullptr;
  } else {
    const auto i0 = al_at_c<0>(insts);
    const auto i1 = al_at_c<1>(insts);
    const auto ik = xa_air_sroa_dst1(i0);
    const auto c2 = xa_air_sroa_dst1(i1);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto ta = xa_air_term_args(tm);
    if (!((!al_is_null(ik)) &&
      (!al_is_null(c2)) &&
      al_is_null(xa_air_inst_attrs(i0)) &&
      al_is_null(xa_air_inst_attrs(i1)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.add") &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.ult") &&
      (xa_list_len(a0) == int64_t{2}) &&
      (xa_list_len(a1) == int64_t{2}) &&
      (xa_list_len(ta) == int64_t{3}) &&
      al_equal(al_nth(int64_t{0}, ta), al_list(al_sym("var"), c2)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref")) &&
      al_equal(al_nth(int64_t{0}, a1), al_list(al_sym("var"), ik)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("var")))) {
      return nullptr;
    } else {
      const auto p0 = al_nth(int64_t{0}, a0);
      const auto p1 = al_nth(int64_t{1}, a0);
      const auto ivk = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(p0), al_sym("var")) && al_eq(xa_air_v_op_tag(p1), al_sym("imm-i"))) {
          return al_cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1));
        } else if (al_eq(xa_air_v_op_tag(p0), al_sym("imm-i")) && al_eq(xa_air_v_op_tag(p1), al_sym("var"))) {
          return al_cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0));
        } else {
          return nullptr;
        }
      }();
      if ((!al_is_null(ivk)) &&
        al_is_int(al_tail(ivk)) &&
        (!al_is_f64(al_tail(ivk))) &&
        (al_tail(ivk) >= int64_t{1}) &&
        (al_tail(ivk) <= int64_t{64})) {
        return al_list(
          al_head(ivk),
          al_tail(ivk),
          xa_air_v_op_arg1(al_nth(int64_t{1}, a1)),
          ik,
          c2,
          al_nth(int64_t{1}, ta),
          al_nth(int64_t{2}, ta)
        );
      } else {
        return nullptr;
      }
    }
  }
}

/// Fast scan: true when any block of `blocks[b..nb)` has the exact 2-inst upper-bound check shape.
// local
[[nodiscard]] AlVal xa_air_opt_l_ubnd_has_cand_p(std::vector<AlVal> blocks, int64_t b, int64_t nb) {
  if (b >= nb) {
    return nullptr;
  } else if (!(al_is_null(xa_air_opt_l_ubnd_match_b2(al_vec_ref(blocks, b))))) {
    return true;
  } else {
    return xa_air_opt_l_ubnd_has_cand_p(blocks, al_fx_add(b, int64_t{1}), nb);
  }
}

/// Runs the KB abstract walk on `fn` and returns its `av-m` map (`var -> (src s m lo hi)`).
// local
[[nodiscard]] AlVal xa_air_opt_l_run_kb_av(auto blocks, auto blkidx, auto valtbl) {
  const auto rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, nullptr);
  const auto rpo = al_head(rr);
  const auto rn = al_tail(rr);
  const auto back_m = xa_air_opt_kb_back(rpo, blocks, rn, blkidx, AlMap{});
  const auto wr = xa_air_opt_kb_walk(
    rpo,
    blocks,
    blkidx,
    rn,
    valtbl,
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    back_m,
    AlMap{},
    nullptr
  );
  return al_head(wr);
}

/// Returns a proven non-negative upper bound `<= max-hi` from KB abstract value `(src s m lo hi)`, using the
/// possible-set-bits mask `m` (`m >= 0` implies bit 63 is 0, so `0 <= V <= m`) even when `hi` is nil after `l.or`.
// local
[[nodiscard]] AlVal xa_air_opt_l_kb_nonneg_hi(auto av, auto max_hi) {
  if (al_is_null(av)) {
    return nullptr;
  } else {
    const auto m = al_nth(int64_t{2}, av);
    const auto lo0 = al_nth(int64_t{3}, av);
    const auto hi0 = al_nth(int64_t{4}, av);
    const auto m_ok = (al_is_int(m) && (!al_is_f64(m)) && (m >= int64_t{0}));
    const auto lo_ok = (al_is_int(lo0) && (!al_is_f64(lo0)));
    const auto hi_ok = (al_is_int(hi0) && (!al_is_f64(hi0)));
    const auto lo = [&]() -> AlVal {
      if (al_truthy(lo_ok) && (lo0 >= int64_t{0})) {
        return lo0;
      } else if (al_truthy(m_ok)) {
        return int64_t{0};
      } else {
        return nullptr;
      }
    }();
    const auto hi = [&]() -> AlVal {
      if (al_truthy(hi_ok) && al_truthy(m_ok)) {
        if (hi0 < m) {
          return hi0;
        } else {
          return m;
        }
      } else if (al_truthy(hi_ok)) {
        return hi0;
      } else if (al_truthy(m_ok)) {
        return m;
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(lo)) && (!al_is_null(hi)) && (lo >= int64_t{0}) && (hi <= max_hi)) {
      return hi;
    } else {
      return nullptr;
    }
  }
}

/// Scans blocks `b..nb-1` fusing redundant `br (l.ult idx slen) B2 Trap` + `B2: br (l.ult (idx+K) slen) B_load Trap`
/// whenever KB proves `0 <= idx <= 2^62 - 1` (so `idx + K` cannot wrap unsigned 64-bit).
// local
[[nodiscard]] AlVal xa_air_opt_l_ubnd_scan(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto valtbl, auto pred_cnt, auto av_m, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto b2id = [&]() -> AlVal {
      if ((xa_list_len(ta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("blk-ref")) &&
        al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, ta))) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref"))) {
        return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, ta)));
      } else {
        return nullptr;
      }
    }();
    const auto b2 = al_if(((!al_is_null(b2id)) && (!(b2id == b)) && al_equal(al_get(pred_cnt, b2id), int64_t{1})), [&]() { return al_vec_ref(blocks, b2id); }, [&]() { return nullptr; });
    const auto m2 = al_if(al_is_null(b2), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_ubnd_match_b2(b2); });
    const auto insts = xa_air_blk_insts(blk);
    const auto c1i = al_if(al_is_null(m2), [&]() { return nullptr; }, [&]() { return xa_air_opt_l_fmm_def_inst(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), blocks, valtbl); });
    const auto ok = ((!al_is_null(m2)) &&
      (!al_is_null(c1i)) &&
      al_is_null(xa_air_inst_attrs(c1i)) &&
      al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(c1i)), "l.ult") &&
      al_equal(xa_air_inst_args(c1i), al_list(
        al_list(al_sym("var"), al_nth(int64_t{0}, m2)),
        al_list(al_sym("var"), al_nth(int64_t{2}, m2))
      )) &&
      al_equal(al_nth(int64_t{6}, m2), al_nth(int64_t{2}, ta)) &&
      (!(al_is_null(xa_air_opt_l_kb_nonneg_hi(
        al_get(av_m, al_nth(int64_t{0}, m2)),
        int64_t{4611686018427387903LL}
      )))) &&
      (!(al_truthy(xa_air_opt_l_ubnd_used_outside_p(
        blocks,
        int64_t{0},
        nb,
        b2id,
        al_nth(int64_t{3}, m2),
        al_nth(int64_t{4}, m2)
      )))));
    if (!al_truthy(ok)) {
      return xa_air_opt_l_ubnd_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        valtbl,
        pred_cnt,
        av_m,
        al_cons(blk, acc),
        chg
      );
    } else {
      const auto b2i = xa_air_blk_insts(b2);
      const auto nblk = xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        xa_air_opt_licm_vec_append(
          insts,
          int64_t{0},
          al_len(insts),
          al_list(al_at_c<0>(b2i), al_at_c<1>(b2i)),
          nullptr
        ),
        xa_air_blk_term(b2),
        xa_air_blk_attrs(blk)
      );
      return xa_air_opt_l_ubnd_scan(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        valtbl,
        pred_cnt,
        av_m,
        al_cons(nblk, acc),
        true
      );
    }
  }
}

/// True when either `v1` or `v2` (defined in block `skip-b`) is referenced in any other block.
// local
[[nodiscard]] AlVal xa_air_opt_l_ubnd_used_outside_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, int64_t skip_b, auto v1, auto v2) {
  if (b >= nb) {
    return nullptr;
  } else if (b == skip_b) {
    return xa_air_opt_l_ubnd_used_outside_p(blocks, al_fx_add(b, int64_t{1}), nb, skip_b, v1, v2);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ni = al_len(insts);
    const auto tm = xa_air_blk_term(blk);
    const auto tvs = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_opt_licm_term_vars(xa_air_term_args(tm), nullptr); });
    if (al_truthy(xa_air_opt_l_fabs_insts_has_p(insts, int64_t{0}, ni, v1)) ||
      al_truthy(xa_air_opt_l_fabs_insts_has_p(insts, int64_t{0}, ni, v2)) ||
      al_truthy(xa_air_opt_licm_str_in_p(v1, tvs)) ||
      al_truthy(xa_air_opt_licm_str_in_p(v2, tvs))) {
      return true;
    } else {
      return xa_air_opt_l_ubnd_used_outside_p(blocks, al_fx_add(b, int64_t{1}), nb, skip_b, v1, v2);
    }
  }
}

/// `-O2` KnownBits double-bounds-check fusion: collapses `(idx <u len) && (idx+K <u len)` to `(idx+K <u len)`
/// when KB proves `0 <= idx <= 2^62 - 1`.
[[nodiscard]] AlVal xa_air_opt_l_ubnd_fuse_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb < int64_t{3}) ||
    (nb > int64_t{1500}) ||
    (!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(int64_t{0}, nb, nullptr), blocks)) ||
    (!(al_truthy(xa_air_opt_l_ubnd_has_cand_p(blocks, int64_t{0}, nb))))) {
    return fn;
  } else {
    const auto blkidx = xa_air_fn_blkidx(fn);
    const auto valtbl = xa_air_fn_valtbl(fn);
    const auto av_m = xa_air_opt_l_run_kb_av(blocks, blkidx, valtbl);
    const auto pc = xa_air_opt_l_fabs_count_preds(blocks, int64_t{0}, nb, blkidx, {});
    const auto r = xa_air_opt_l_ubnd_scan(
      blocks,
      int64_t{0},
      nb,
      blkidx,
      valtbl,
      pc,
      av_m,
      nullptr,
      nullptr
    );
    if (!al_truthy(al_tail(r))) {
      return fn;
    } else {
      return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn, al_head(r))));
    }
  }
}

/// True when variable `v` is loop-invariant for header `h`: defined outside `body`, or a header param of `h` passed
/// unchanged on every latch edge `largs`.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_inv_var_p(auto v, int64_t h, auto body, auto largs, auto fx) {
  const auto db = xa_air_opt_loop_dblk(v, fx);
  if (al_is_null(db)) {
    return nullptr;
  } else if (!(al_has(body, db))) {
    return true;
  } else if (db == h) {
    const auto pi = xa_air_opt_bw_pidx(xa_air_blk_params(al_vec_ref(al_at_c<0>(fx), h)), v, int64_t{0});
    return al_and(
      (!al_is_null(pi)),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(largs),
          [&]() -> AlVal {
            return xa_air_opt_licm_all_pass_p(largs, pi, v);
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Matches `len-op` as a direct `l.load` of an immutable string (`'str6`) or packed-vector (`'pvec3`) length word.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_load_spec(auto len_op, int64_t h, auto body, auto largs, auto fx) {
  if (!(al_eq(xa_air_v_op_tag(len_op), al_sym("var")))) {
    return nullptr;
  } else {
    const auto valtbl = al_at_c<2>(fx);
    const auto ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx);
    const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(ins)); });
    const auto as = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
    if (al_equal(op, "l.load") &&
      (xa_list_len(as) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i"))) {
      const auto v = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
      const auto off = xa_air_v_op_arg1(al_nth(int64_t{2}, as));
      const auto fs = xa_air_v_val_facts(v, valtbl);
      if (!(al_truthy(xa_air_opt_l_lut_inv_var_p(v, h, body, largs, fx)))) {
        return nullptr;
      } else if (al_equal(off, int64_t{6}) && al_truthy(xa_air_opt_licm_str_kind_p(fs))) {
        return al_cons(v, al_sym("str6"));
      } else if (al_equal(off, int64_t{3}) && al_truthy(xa_air_opt_licm_pvec_kind_p(fs))) {
        return al_cons(v, al_sym("pvec3"));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Matches `len-op` as an immutable length word of a loop-invariant string (`'str6`), packed vec (`'pvec3`), or
/// 8-scaled packed vec (`'pvec3s`), returning `(container-var . form)` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_len_spec(auto len_op, int64_t h, auto body, auto largs, auto fx) {
  const auto direct = xa_air_opt_l_lut_load_spec(len_op, h, body, largs, fx);
  if (!al_is_null(direct)) {
    return direct;
  } else if (!(al_eq(xa_air_v_op_tag(len_op), al_sym("var")))) {
    return nullptr;
  } else {
    const auto ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx);
    const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(ins)); });
    const auto as = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
    if (al_equal(op, "l.shl") &&
      (xa_list_len(as) == int64_t{2}) &&
      al_equal(al_nth(int64_t{1}, as), sexp(al_sym("imm-i"), int64_t{3}))) {
      const auto sub = xa_air_opt_l_lut_load_spec(al_nth(int64_t{0}, as), h, body, largs, fx);
      if ((!al_is_null(sub)) && al_eq(al_tail(sub), al_sym("pvec3"))) {
        return al_cons(al_head(sub), al_sym("pvec3s"));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Computes KnownBits upper bound `hi >= 0` for index operand `idx-op` (including `(l.add X K)` over KB-bounded `X`).
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_idx_hi(auto idx_op, auto av_m, auto fx, int64_t max_hi) {
  if (!(al_eq(xa_air_v_op_tag(idx_op), al_sym("var")))) {
    return nullptr;
  } else {
    const auto vn = xa_air_v_op_arg1(idx_op);
    const auto h0 = xa_air_opt_l_kb_nonneg_hi(al_get(av_m, vn), max_hi);
    if (!al_is_null(h0)) {
      return h0;
    } else {
      const auto ins = xa_air_opt_loop_def(vn, fx);
      const auto op = al_if(al_is_null(ins), [&]() { return ""; }, [&]() { return xa_air_opt_licm_opstr(xa_air_inst_op(ins)); });
      const auto as = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ins); });
      if (al_equal(op, "l.add") && (xa_list_len(as) == int64_t{2})) {
        const auto p0 = al_nth(int64_t{0}, as);
        const auto p1 = al_nth(int64_t{1}, as);
        const auto vk = [&]() -> AlVal {
          if (al_eq(xa_air_v_op_tag(p0), al_sym("var")) && al_eq(xa_air_v_op_tag(p1), al_sym("imm-i"))) {
            return al_cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1));
          } else if (al_eq(xa_air_v_op_tag(p0), al_sym("imm-i")) && al_eq(xa_air_v_op_tag(p1), al_sym("var"))) {
            return al_cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0));
          } else {
            return nullptr;
          }
        }();
        const auto hx = [&]() -> AlVal {
          if ((!al_is_null(vk)) &&
            al_is_int(al_tail(vk)) &&
            (!al_is_f64(al_tail(vk))) &&
            (al_tail(vk) >= int64_t{0}) &&
            (al_tail(vk) <= int64_t{64})) {
            return xa_air_opt_l_kb_nonneg_hi(al_get(av_m, al_head(vk)), max_hi);
          } else {
            return nullptr;
          }
        }();
        if ((!al_is_null(hx)) && ((hx + al_tail(vk)) <= max_hi)) {
          return (hx + al_tail(vk));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// Collects KnownBits-bounded LUT bounds-check blocks in `bids` grouped by `container|form -> (v form umax bids)`.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_collect(auto bids, int64_t h, auto body, auto largs, auto fx, auto av_m, auto grp) {
  if (al_is_null(bids)) {
    return grp;
  } else {
    const auto b = al_head(bids);
    const auto blk = al_vec_ref(al_at_c<0>(fx), b);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto ci = [&]() -> AlVal {
      if ((xa_list_len(ta) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, ta)), al_sym("blk-ref")) &&
        (!(al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ta)), xa_air_v_op_arg1(al_nth(int64_t{2}, ta)))))) {
        return xa_air_opt_loop_def(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), fx);
      } else {
        return nullptr;
      }
    }();
    const auto cas = [&]() -> AlVal {
      if ((!al_is_null(ci)) &&
        al_is_null(xa_air_inst_attrs(ci)) &&
        al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ci)), "l.ult")) {
        return xa_air_inst_args(ci);
      } else {
        return nullptr;
      }
    }();
    const auto ls = al_if((xa_list_len(cas) == int64_t{2}), [&]() { return xa_air_opt_l_lut_len_spec(al_nth(int64_t{1}, cas), h, body, largs, fx); }, [&]() { return nullptr; });
    const auto hi = [&]() -> AlVal {
      if (al_is_null(ls)) {
        return nullptr;
      } else {
        return xa_air_opt_l_lut_idx_hi(
          al_nth(int64_t{0}, cas),
          av_m,
          fx,
          (al_eq(al_tail(ls), al_sym("pvec3s")) ? int64_t{8388608} : int64_t{1048576})
        );
      }
    }();
    if (al_is_null(hi)) {
      return xa_air_opt_l_lut_collect(al_tail(bids), h, body, largs, fx, av_m, grp);
    } else {
      const auto gk = al_cat(al_head(ls), "|", al_str(al_tail(ls)));
      const auto old = al_get(grp, gk);
      const auto ne = [&]() -> AlVal {
        if (al_is_null(old)) {
          return al_list(al_head(ls), al_tail(ls), hi, al_list(b));
        } else {
          return al_list(
            al_head(ls),
            al_tail(ls),
            al_if((hi > al_nth(int64_t{2}, old)), [&]() { return hi; }, [&]() { return al_nth(int64_t{2}, old); }),
            al_cons(b, al_nth(int64_t{3}, old))
          );
        }
      }();
      return xa_air_opt_l_lut_collect(al_tail(bids), h, body, largs, fx, av_m, al_put(grp, gk, ne));
    }
  }
}

/// Picks the LUT group with the most check blocks (requiring at least 3 checks).
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_best_grp(auto ks, auto grp, auto best) {
  if (al_is_null(ks)) {
    return best;
  } else {
    const auto e = al_get(grp, al_head(ks));
    const auto n = xa_list_len(al_nth(int64_t{3}, e));
    const auto bn = al_if(al_is_null(best), [&]() { return int64_t{2}; }, [&]() { return xa_list_len(al_nth(int64_t{3}, best)); });
    return xa_air_opt_l_lut_best_grp(
      al_tail(ks),
      grp,
      al_if((n > bn), [&]() { return e; }, [&]() { return best; })
    );
  }
}

/// Versions one natural loop header `h` for KnownBits-bounded LUT bounds checks, returning `new-fn` or nil.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_try_hdr(auto h, auto fn, auto fx, auto av_m) {
  const auto blocks = al_at_c<0>(fx);
  const auto preds_m = al_at_c<3>(fx);
  const auto latches = al_get(al_at_c<6>(fx), h);
  const auto body = xa_air_opt_licm_body_wl(latches, al_put(AlMap{}, h, true), preds_m, al_at_c<7>(fx));
  const auto bids = xa_air_opt_licm_body_order(al_at_c<4>(fx), body, nullptr);
  const auto outs = xa_air_opt_licm_outside_preds(al_get(preds_m, h), body, nullptr);
  const auto hname = xa_air_blk_name(al_vec_ref(blocks, h));
  const auto pre = al_if((al_is_pair(outs) && al_is_null(al_tail(outs))), [&]() { return al_head(outs); }, [&]() { return nullptr; });
  if (al_is_null(pre) ||
    (xa_list_len(bids) > int64_t{200}) ||
    (al_string_find(hname, "_lut", int64_t{0}) >= int64_t{0})) {
    return nullptr;
  } else {
    const auto lp = std::vector<AlVal>{h, body, bids, al_head(latches), pre, hname, nullptr, nullptr};
    const auto rg = xa_air_opt_loop_region(lp, fx);
    const auto defs = xa_air_opt_loop_defs(al_tail(rg), blocks, AlMap{});
    const auto out_us = al_map_keys(xa_air_opt_loop_out_uses(blocks, int64_t{0}, al_len(blocks), al_head(rg), defs, AlMap{}));
    if (!al_list_empty(out_us)) {
      return nullptr;
    } else {
      const auto largs = xa_air_opt_licm_edge_args(latches, blocks, hname, nullptr);
      const auto grp = xa_air_opt_l_lut_collect(bids, al_narrow<int64_t>(h), body, largs, fx, av_m, AlMap{});
      const auto best = xa_air_opt_l_lut_best_grp(al_map_keys(grp), grp, nullptr);
      if (al_is_null(best)) {
        return nullptr;
      } else {
        const auto v = al_nth(int64_t{0}, best);
        const auto form = al_nth(int64_t{1}, best);
        const auto umax = al_nth(int64_t{2}, best);
        const auto ck_bids = al_nth(int64_t{3}, best);
        const auto dk = xa_air_opt_loop_disp(lp, fx, AlMap{});
        const auto am = al_at_c<2>(dk);
        const auto vop = al_if(al_has(am, v), [&]() { return al_get(am, v); }, [&]() { return al_list(al_sym("var"), v); });
        const auto tk0 = al_at_c<3>(dk);
        const auto ms0 = xa_air_opt_loop_ms(tk0);
        const auto l0 = xa_air_opt_loop_emit(
          ms0,
          "lut_l",
          "i64",
          "l.load",
          al_list(
            sexp(al_sym("imm-type"), "i64"),
            vop,
            al_list(al_sym("imm-i"), (al_eq(form, al_sym("str6")) ? int64_t{6} : int64_t{3}))
          ),
          fx
        );
        const auto l1 = [&]() -> AlVal {
          if (al_eq(form, al_sym("pvec3s"))) {
            return xa_air_opt_loop_emit(
              al_tail(l0),
              "lut_s",
              "i64",
              "l.shl",
              al_list(al_head(l0), sexp(al_sym("imm-i"), int64_t{3})),
              fx
            );
          } else {
            return l0;
          }
        }();
        const auto ok = xa_air_opt_loop_emit(
          al_tail(l1),
          "lut_ok",
          "b1",
          "l.ult",
          al_list(al_list(al_sym("imm-i"), umax), al_head(l1)),
          fx
        );
        const auto cl = xa_air_opt_loop_clone(
          xa_air_opt_loop_cur_blks(al_tail(rg), AlMap{}, blocks, nullptr),
          fx,
          "_lut",
          al_at_c<1>(al_tail(ok))
        );
        const auto bmap = al_at_c<1>(cl);
        const auto cblks = xa_air_opt_loop_force(al_at_c<0>(cl), ck_bids, blocks, bmap, int64_t{1});
        const auto fh = al_get(bmap, hname);
        const auto dps = xa_air_opt_loop_param_vars(al_at_c<1>(dk), nullptr);
        const auto dterm = xa_air_mk_term(
          "br",
          al_list(
            al_head(ok),
            al_list(al_sym("blk-ref"), fh, dps),
            al_list(al_sym("blk-ref"), hname, dps)
          ),
          nullptr,
          nullptr
        );
        const auto dblk = xa_air_opt_loop_disp_blk(dk, al_tail(ok), dterm);
        const auto nfn = xa_air_opt_loop_assemble(fn, fx, lp, AlMap{}, al_cons(dblk, cblks), al_at_c<0>(dk));
        if (al_truthy(xa_air_opt_loop_fn_ok_p(nfn))) {
          return nfn;
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Walks loop headers trying LUT versioning; canonicalizes an entry header (block 0) on demand.
// local
[[nodiscard]] AlVal xa_air_opt_l_lut_loop_hdrs(auto hdrs, auto fn, auto fx, auto av_m) {
  if (al_is_null(hdrs)) {
    return nullptr;
  } else {
    const auto h = al_head(hdrs);
    if (h == int64_t{0}) {
      const auto fn1 = xa_air_opt_loop_canon_entry(fn, fx);
      const auto fx1 = xa_air_opt_loop_fcx(fn1);
      if (al_is_null(fx1)) {
        return nullptr;
      } else {
        const auto av1 = xa_air_opt_l_run_kb_av(al_at_c<0>(fx1), al_at_c<1>(fx1), al_at_c<2>(fx1));
        const auto r = xa_air_opt_l_lut_try_hdr(int64_t{1}, fn1, fx1, av1);
        if (!al_is_null(r)) {
          return r;
        } else {
          return xa_air_opt_l_lut_loop_hdrs(al_tail(hdrs), fn, fx, av_m);
        }
      }
    } else {
      const auto r = xa_air_opt_l_lut_try_hdr(h, fn, fx, av_m);
      if (!al_is_null(r)) {
        return r;
      } else {
        return xa_air_opt_l_lut_loop_hdrs(al_tail(hdrs), fn, fx, av_m);
      }
    }
  }
}

/// `-O2` KnownBits-bounded LUT loop versioning: hoists `>= 3` bounded lookup-table checks on an invariant string/pvec
/// into a single preheader check `Umax <u len(V)` (zero trip-count threshold) with an untouched fallback loop.
[[nodiscard]] AlVal xa_air_opt_l_lut_bce_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  if ((nb < int64_t{3}) ||
    (nb > int64_t{250}) ||
    al_is_null(blkidx) ||
    (!al_truthy(xa_air_opt_loop_enabled_p(fn))) ||
    (!(al_truthy(xa_air_opt_licm_has_retreat_p(blocks, int64_t{0}, nb, blkidx)))) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(int64_t{0}, nb, nullptr), blocks)) ||
    (!(al_truthy(xa_air_opt_bw_has_checks_p(blocks, int64_t{0}, int64_t{3}))))) {
    return fn;
  } else {
    const auto fx = xa_air_opt_loop_fcx(fn);
    if (al_is_null(fx)) {
      return fn;
    } else {
      const auto av_m = xa_air_opt_l_run_kb_av(al_at_c<0>(fx), al_at_c<1>(fx), al_at_c<2>(fx));
      const auto hdrs = xa_air_opt_licm_headers(al_at_c<4>(fx), al_at_c<6>(fx), nullptr);
      const auto r = xa_air_opt_l_lut_loop_hdrs(hdrs, fn, fx, av_m);
      if (al_is_null(r)) {
        return fn;
      } else {
        return xa_air_opt_l_fn_core(r);
      }
    }
  }
}

/// Pre-loop `-O2` AIR-L passes (branchless `f64-abs`, KB double-bounds-check fusion, KB LUT loop versioning).
[[nodiscard]] AlVal xa_air_opt_l_o2_pre(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    return xa_air_opt_l_lut_bce_fn(xa_air_opt_l_ubnd_fuse_fn(xa_air_opt_l_fabs_fn(fn)));
  }
}

/// Post-loop `-O2` AIR-L passes (2-result `*.ovf` dispatch CSE and `l.loadx`/`l.storex` constant-add disp folding).
[[nodiscard]] AlVal xa_air_opt_l_o2_post(auto fn) {
  if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
    return fn;
  } else {
    return xa_air_opt_l_idx_disp_fn(xa_air_opt_l_ovf_cse_fn(fn));
  }
}

/// Extracts a single verified scalar/container fact ("fix" or (kind K)) from a `ret` operand, else nil.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_op_fact(auto opnd, auto valtbl) {
  const auto tag = xa_air_v_op_tag(opnd);
  if (al_eq(tag, al_sym("imm-i"))) {
    const auto v = xa_air_v_op_arg1(opnd);
    if (al_is_int(v) && (!al_is_f64(v)) && al_truthy(xa_air_l_fixnum_fits(v))) {
      return "fix";
    } else {
      return nullptr;
    }
  } else if (al_eq(tag, al_sym("imm-sym")) || al_eq(tag, al_sym("imm-t"))) {
    return al_list("kind", "symbol");
  } else if (al_eq(tag, al_sym("var"))) {
    return xa_air_opt_h_mv_pick_fact(xa_air_v_val_facts(xa_air_v_op_arg1(opnd), valtbl));
  } else {
    return nullptr;
  }
}

/// Picks "fix" or a concrete container `(kind K)` from a verified AIR fact list, else nil.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_pick_fact(auto fl) {
  if (al_is_null(fl)) {
    return nullptr;
  } else if (al_equal(al_head(fl), "fix")) {
    return "fix";
  } else if (al_is_pair(al_head(fl)) &&
    al_equal(al_head(al_head(fl)), "kind") &&
    al_is_pair(al_tail(al_head(fl))) &&
    al_truthy(xa_air_opt_licm_str_in_p(
      al_nth(int64_t{1}, al_head(fl)),
      al_list(
        "string",
        "map",
        "vec",
        "f64-vec",
        "i64-vec",
        "i32-vec",
        "f32-vec",
        "u8-vec",
        "strbuf",
        "pair",
        "symbol"
      )
    ))) {
    return al_head(fl);
  } else {
    return xa_air_opt_h_mv_pick_fact(al_tail(fl));
  }
}

/// Lattice meet of two slot facts ('top = seed, nil = unknown, else exact fact match).
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_meet1(auto a, auto b) {
  if (al_eq(a, al_sym("top"))) {
    return b;
  } else if (al_eq(b, al_sym("top"))) {
    return a;
  } else if (al_is_null(a) || al_is_null(b)) {
    return nullptr;
  } else if (al_equal(a, b)) {
    return a;
  } else {
    return nullptr;
  }
}

/// Elementwise meet of two equal-length slot fact lists.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_meet(auto xs, auto ys, auto acc) {
  if (al_is_null(xs) || al_is_null(ys)) {
    return al_reverse(acc);
  } else {
    return xa_air_opt_h_mv_meet(
      al_tail(xs),
      al_tail(ys),
      al_cons(xa_air_opt_h_mv_meet1(al_head(xs), al_head(ys)), acc)
    );
  }
}

/// Extracts per-slot facts for a `ret` operand list of length `nrets`.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_ret_args(auto args, auto valtbl, int64_t i, int64_t nrets, auto acc) {
  if (i >= nrets) {
    return al_reverse(acc);
  } else {
    const auto a = al_if((i < xa_list_len(args)), [&]() { return al_nth(i, args); }, [&]() { return nullptr; });
    return xa_air_opt_h_mv_ret_args(
      args,
      valtbl,
      al_fx_add(i, int64_t{1}),
      nrets,
      al_cons(al_if(al_is_null(a), [&]() { return nullptr; }, [&]() { return xa_air_opt_h_mv_op_fact(a, valtbl); }), acc)
    );
  }
}

/// Per-slot facts for one returning terminator (`ret` or direct `tailcall`/`tailcall.u`), else nil.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_term_facts(auto term, auto valtbl, auto fm, int64_t nrets) {
  const auto op = al_str(xa_air_term_op(term));
  const auto args = xa_air_term_args(term);
  if (al_equal(op, "ret")) {
    return xa_air_opt_h_mv_ret_args(args, valtbl, int64_t{0}, nrets, nullptr);
  } else if (al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) {
    const auto cn = al_if((al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))), [&]() { return al_str(xa_air_v_op_arg1(al_head(args))); }, [&]() { return nullptr; });
    const auto entry = al_if(al_is_null(cn), [&]() { return nullptr; }, [&]() { return al_get(fm, cn); });
    if ((!al_is_null(entry)) && (xa_list_len(entry) == nrets)) {
      return entry;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Visits blocks `b..nb-1` of one function meeting per-slot facts across returning exits (`trap` never returns).
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_visit_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto valtbl, auto fm, int64_t nrets, auto acc) {
  if (b >= nb) {
    if (al_is_null(acc)) {
      return xa_air_opt_h_mkbs(nrets, nullptr, nullptr);
    } else {
      return acc;
    }
  } else {
    const auto term = xa_air_blk_term(al_vec_ref(blocks, b));
    const auto op = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return al_str(xa_air_term_op(term)); });
    if (al_is_null(op) ||
      al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "trap")) {
      return xa_air_opt_h_mv_visit_blks(blocks, al_fx_add(b, int64_t{1}), nb, valtbl, fm, nrets, acc);
    } else if (al_equal(op, "ret") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) {
      const auto this_ = xa_air_opt_h_mv_term_facts(term, valtbl, fm, nrets);
      const auto this2 = al_if(al_is_null(this_), [&]() { return xa_air_opt_h_mkbs(nrets, nullptr, nullptr); }, [&]() { return this_; });
      const auto nacc = al_if(al_is_null(acc), [&]() { return this2; }, [&]() { return xa_air_opt_h_mv_meet(acc, this2, nullptr); });
      return xa_air_opt_h_mv_visit_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        valtbl,
        fm,
        nrets,
        nacc
      );
    } else {
      return xa_air_opt_h_mkbs(nrets, nullptr, nullptr);
    }
  }
}

/// Seeds GFP map with `'top` per slot for every local multi-value function lacking `dynamic-ret`.
// local
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_h_mv_init(auto funcs, AlMap acc) {
  if (al_is_null(funcs)) {
    return acc;
  } else {
    const auto fn = al_head(funcs);
    const auto nrets = xa_list_len(xa_air_fn_rets(fn));
    return xa_air_opt_h_mv_init(
      al_tail(funcs),
      [&]() -> AlVal {
        if ((nrets >= int64_t{2}) &&
          (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "dynamic-ret"))))) {
          return al_put(acc, xa_air_fn_name(fn), xa_air_opt_h_mkbs(nrets, al_sym("top"), nullptr));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// One GFP iteration over multi-value functions `funcs`.
// local
// !unique: acc: !map
[[nodiscard]] AlVal xa_air_opt_h_mv_iter(auto funcs, AlMap acc, auto chg, auto prev) {
  if (al_is_null(funcs)) {
    return al_cons(acc, chg);
  } else {
    const auto fn = al_head(funcs);
    const auto name = xa_air_fn_name(fn);
    const auto nrets = xa_list_len(xa_air_fn_rets(fn));
    if (!(al_has(prev, name))) {
      return xa_air_opt_h_mv_iter(al_tail(funcs), acc, chg, prev);
    } else {
      const auto blks = xa_air_fn_blocks(fn);
      const auto bs = xa_air_opt_h_mv_visit_blks(
        blks,
        int64_t{0},
        al_len(blks),
        xa_air_fn_valtbl(fn),
        prev,
        nrets,
        nullptr
      );
      return xa_air_opt_h_mv_iter(
        al_tail(funcs),
        al_put(acc, name, bs),
        al_or(chg, [&]() -> AlVal { return (!(al_equal(al_get(prev, name), bs))); }),
        prev
      );
    }
  }
}

/// Replaces any unconverged `'top` slot with nil and reports whether any slot holds a concrete fact.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_clean_slots(auto xs, auto acc, auto any) {
  if (al_is_null(xs)) {
    if (al_truthy(any)) {
      return al_reverse(acc);
    } else {
      return nullptr;
    }
  } else {
    const auto v = al_if(al_eq(al_head(xs), al_sym("top")), [&]() { return nullptr; }, [&]() { return al_head(xs); });
    return xa_air_opt_h_mv_clean_slots(
      al_tail(xs),
      al_cons(v, acc),
      al_or(any, [&]() -> AlVal { return (!al_is_null(v)); })
    );
  }
}

/// Filters converged GFP map `m` to entries with at least one proven slot fact.
// local
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_air_opt_h_mv_prune(auto ks, auto m, AlMap acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto cs = xa_air_opt_h_mv_clean_slots(al_get(m, al_head(ks)), nullptr, nullptr);
    return xa_air_opt_h_mv_prune(
      al_tail(ks),
      m,
      al_if(al_is_null(cs), [&]() { return acc; }, [&]() { return al_put(acc, al_head(ks), cs); })
    );
  }
}

/// Bounded GFP (<=8 sweeps) computing verified per-slot return facts for local multi-value functions.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_fp(auto funcs, auto prev, int64_t iter) {
  if (iter >= int64_t{8}) {
    return nullptr;
  } else {
    const auto r = xa_air_opt_h_mv_iter(funcs, {}, nullptr, prev);
    if (!al_truthy(al_tail(r))) {
      const auto p = xa_air_opt_h_mv_prune(al_map_keys(al_head(r)), al_head(r), {});
      if (al_len(p) > int64_t{0}) {
        return p;
      } else {
        return nullptr;
      }
    } else {
      return xa_air_opt_h_mv_fp(funcs, al_head(r), al_fx_add(iter, int64_t{1}));
    }
  }
}

/// Attaches `-O2` multi-value return-slot facts onto `literals` under key `'mv-fix-m` when `loop-opt` fns exist.
[[nodiscard]] AlVal xa_air_opt_h_mv_attach_literals(auto literals, auto funcs) {
  if (!al_truthy(xa_air_opt_par_any_loop_opt_p(funcs))) {
    return literals;
  } else {
    const auto init = xa_air_opt_h_mv_init(funcs, {});
    if (al_len(init) == int64_t{0}) {
      return literals;
    } else {
      const auto mv_m = xa_air_opt_h_mv_fp(funcs, init, int64_t{0});
      if (al_is_null(mv_m)) {
        return literals;
      } else {
        return al_put(al_if(al_is_null(literals), [&]() { return AlMap{}; }, [&]() { return literals; }), al_sym("mv-fix-m"), mv_m);
      }
    }
  }
}

/// True when `insts[i..n)` contains a direct multi-value `call` targeting a callee in `mv-m`.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_insts_has_call_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto mv_m) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = xa_air_inst_op(ins);
    const auto opstr = al_if(al_is_str(op), [&]() { return op; }, [&]() { return al_str(op); });
    const auto dsts = xa_air_inst_dsts(ins);
    const auto args = xa_air_inst_args(ins);
    if (al_equal(opstr, "call") &&
      al_is_pair(dsts) &&
      al_is_pair(al_tail(dsts)) &&
      al_is_pair(args) &&
      al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym")) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "ret-guard")))) &&
      al_has(mv_m, al_str(xa_air_v_op_arg1(al_head(args))))) {
      return true;
    } else {
      return xa_air_opt_h_mv_insts_has_call_p(insts, al_fx_add(i, int64_t{1}), n, mv_m);
    }
  }
}

/// True when any block in `blocks[b..nb)` calls a multi-value callee in `mv-m`.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_blks_has_call_p(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto mv_m) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto insts = xa_air_blk_insts(al_vec_ref(blocks, b));
    if (al_truthy(xa_air_opt_h_mv_insts_has_call_p(insts, int64_t{0}, al_len(insts), mv_m))) {
      return true;
    } else {
      return xa_air_opt_h_mv_blks_has_call_p(blocks, al_fx_add(b, int64_t{1}), nb, mv_m);
    }
  }
}

/// Applies multi-value return-slot fact narrowing to every `loop-opt` caller in `funcs` with a call into `mv-m`.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_stamp_loop(auto funcs, auto orig, auto mv_m, auto acc, auto chg) {
  if (al_is_null(funcs)) {
    if (al_truthy(chg)) {
      return al_reverse(acc);
    } else {
      return orig;
    }
  } else {
    const auto fn = al_head(funcs);
    const auto blks = xa_air_fn_blocks(fn);
    const auto hit = al_and(
      xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"),
      [&]() -> AlVal {
        return al_and(
          (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "h-final")))),
          [&]() -> AlVal {
            return xa_air_opt_h_mv_blks_has_call_p(blks, int64_t{0}, al_len(blks), mv_m);
          }
        );
      }
    );
    if (!al_truthy(hit)) {
      return xa_air_opt_h_mv_stamp_loop(al_tail(funcs), orig, mv_m, al_cons(fn, acc), chg);
    } else {
      const auto pt = xa_air_opt_h_passthru_core(blks);
      const auto fr = xa_air_opt_h_facts_with_rpo_mv(al_head(pt), xa_air_fn_blkidx(fn), mv_m);
      const auto fchg = al_or(al_tail(pt), [&]() -> AlVal { return al_nth(int64_t{1}, fr); });
      const auto nfn = al_if(al_truthy(fchg), [&]() { return xa_air_opt_rebuild_fn(fn, al_nth(int64_t{0}, fr)); }, [&]() { return fn; });
      return xa_air_opt_h_mv_stamp_loop(
        al_tail(funcs),
        orig,
        mv_m,
        al_cons(nfn, acc),
        al_or(chg, [&]() -> AlVal { return fchg; })
      );
    }
  }
}

/// Runs intra-function AIR-H fact narrowing on multi-value candidate callees in `init` so `h.fx.*` results and
/// loop-carried accumulator block parameters carry their verified facts before `xa-air-opt-h-mv-fp` runs.
// local
[[nodiscard]] AlVal xa_air_opt_h_mv_prefact_loop(auto funcs, auto orig, auto init, auto acc, auto chg) {
  if (al_is_null(funcs)) {
    if (al_truthy(chg)) {
      return al_reverse(acc);
    } else {
      return orig;
    }
  } else {
    const auto fn = al_head(funcs);
    const auto hit = al_and(
      al_has(init, xa_air_fn_name(fn)),
      [&]() -> AlVal {
        return al_and(
          xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"),
          [&]() -> AlVal {
            return (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "h-final"))));
          }
        );
      }
    );
    if (!al_truthy(hit)) {
      return xa_air_opt_h_mv_prefact_loop(al_tail(funcs), orig, init, al_cons(fn, acc), chg);
    } else {
      const auto pt = xa_air_opt_h_passthru_core(xa_air_fn_blocks(fn));
      const auto fr = xa_air_opt_h_facts_with_rpo_mv(al_head(pt), xa_air_fn_blkidx(fn), nullptr);
      const auto fchg = al_or(al_tail(pt), [&]() -> AlVal { return al_nth(int64_t{1}, fr); });
      const auto nfn = al_if(al_truthy(fchg), [&]() { return xa_air_opt_rebuild_fn(fn, al_nth(int64_t{0}, fr)); }, [&]() { return fn; });
      return xa_air_opt_h_mv_prefact_loop(
        al_tail(funcs),
        orig,
        init,
        al_cons(nfn, acc),
        al_or(chg, [&]() -> AlVal { return fchg; })
      );
    }
  }
}

/// Module-level `-O2` multi-value return-slot fact propagation for native pipelines (`xa-air-opt-h-inline-m4b-fns`
/// and `xa-air-opt-h-inline-mod`), preserving list identity with zero allocations on `-O1` modules.
[[nodiscard]] AlVal xa_air_opt_h_mv_stamp_fns(auto funcs) {
  if (!al_truthy(xa_air_opt_par_any_loop_opt_p(funcs))) {
    return funcs;
  } else {
    const auto init = xa_air_opt_h_mv_init(funcs, {});
    if (al_len(init) == int64_t{0}) {
      return funcs;
    } else {
      const auto funcs1 = xa_air_opt_h_mv_prefact_loop(funcs, funcs, init, nullptr, nullptr);
      const auto mv_m = xa_air_opt_h_mv_fp(funcs1, init, int64_t{0});
      if (al_is_null(mv_m)) {
        return funcs1;
      } else {
        return xa_air_opt_h_mv_stamp_loop(funcs1, funcs1, mv_m, nullptr, nullptr);
      }
    }
  }
}

/// Extracts the module multi-value return-slot fact map for `fn` when `fn` carries `loop-opt`, else nil.
[[nodiscard]] AlVal xa_air_opt_h_mv_map_of(auto fn, auto literals) {
  if ((!al_is_null(literals)) &&
    al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"))) {
    return al_get(literals, al_sym("mv-fix-m"));
  } else {
    return nullptr;
  }
}

/// Seeds `fm` with verified per-slot facts for `val` destinations of a direct multi-value `call`.
[[nodiscard]] AlVal xa_air_opt_h_mv_seed_loop(auto dsts, auto fs, auto fm) {
  if (al_is_null(dsts) || al_is_null(fs)) {
    return fm;
  } else {
    const auto d = al_head(dsts);
    const auto f = al_head(fs);
    const auto nfm = al_if(((!al_is_null(f)) && al_equal(xa_air_v_dst_type(d), "val")), [&]() { return xa_air_opt_fmap_add(fm, xa_air_v_dst_name(d), f); }, [&]() { return fm; });
    return xa_air_opt_h_mv_seed_loop(al_tail(dsts), al_tail(fs), nfm);
  }
}

/// Enriches `fm` with verified return-slot facts when `opstr` is a direct multi-value `call` in `mv-m`.
[[nodiscard]] AlVal xa_air_opt_h_mv_seed_fm(auto opstr, auto dsts, auto args, auto attrs, auto mv_m, auto fm) {
  if ((!al_is_null(mv_m)) &&
    al_equal(opstr, "call") &&
    al_is_pair(dsts) &&
    al_is_pair(al_tail(dsts)) &&
    al_is_pair(args) &&
    al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym")) &&
    (!(al_truthy(xa_air_v_has_attr_p(attrs, "ret-guard"))))) {
    const auto fs = al_get(mv_m, al_str(xa_air_v_op_arg1(al_head(args))));
    if (al_is_pair(fs) && (xa_list_len(fs) == xa_list_len(dsts))) {
      return xa_air_opt_h_mv_seed_loop(dsts, fs, fm);
    } else {
      return fm;
    }
  } else {
    return fm;
  }
}

