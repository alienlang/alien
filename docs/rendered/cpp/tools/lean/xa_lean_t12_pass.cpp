// [Alien pure view (cpp) | 100 fns, 0 structs | 0 effectful]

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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_forward_pass(AlVal forms, std::unordered_map<AlVal, AlVal> acc);
[[nodiscard]] std::pair<bool, AlVal> xal_t12_resolve_refine(AlVal ty, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, bool> active, int64_t depth);
[[nodiscard]] std::vector<AlVal> xal_t12_sym_subject(AlVal ty, AlVal subject);
[[nodiscard]] AlVal xal_t12_struct_invariant(AlVal ty, AlVal subject, std::unordered_map<AlVal, AlVal> srefs);
[[nodiscard]] std::vector<AlVal> xal_t12_field_facts(AlVal entries, AlVal subject, std::vector<AlVal> acc);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_amap_minus_tparams(std::unordered_map<AlVal, AlVal> amap, AlVal tps);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_add_setter_refs(AlVal sn, AlVal cents, std::unordered_map<AlVal, AlVal> crefs, AlVal nfs);
[[nodiscard]] bool xal_t12_rest_has_t12_p(AlVal rest, std::unordered_map<AlVal, AlVal> amap, AlVal tmap);
[[nodiscard]] bool xal_t12_nested_lenvar_list(AlVal xs, AlVal tparams);
[[nodiscard]] bool xal_t12_lenvar_any_p(AlVal types, AlVal lv, AlVal tparams);
[[nodiscard]] bool xal_t12_params_only_list(AlVal xs, std::unordered_map<AlVal, bool> pset);
[[nodiscard]] bool xal_t12_case_has_default_p(AlVal cls);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_narrow_symof_list(AlVal cs, bool pol, std::unordered_map<AlVal, AlVal> symof);
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_expr(AlVal e, std::unordered_map<AlVal, AlVal> symof);
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_defun_in(AlVal f, AlVal hr, AlVal praw, AlVal tparams, bool hasret, AlVal rawret, bool hascap, AlVal rawcap, AlVal bforms, AlVal names, AlVal types, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs, std::unordered_map<AlVal, bool> decls, std::unordered_map<AlVal, AlVal> lvsigs);
[[nodiscard]] std::unordered_map<AlVal, int64_t> xal_t12_bump(std::unordered_map<AlVal, int64_t> counts, AlVal v);
[[nodiscard]] std::unordered_map<AlVal, int64_t> xal_t12_bump_keys(AlVal ks, std::unordered_map<AlVal, int64_t> counts);
[[nodiscard]] std::vector<AlVal> xal_t12_match_pats(AlVal cls, std::vector<AlVal> acc);
[[nodiscard]] std::pair<AlVal, AlVal> xal_t12_scope_info(AlVal body);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_drop_shadowed(AlVal ks, std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, int64_t> counts);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_scope_env(std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, int64_t> counts, std::unordered_map<AlVal, AlVal> als, int64_t n);
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_scope_env_loop(std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, AlVal> als, std::unordered_map<AlVal, int64_t> counts, int64_t n);
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_collect_blocked(AlVal forms, std::unordered_map<AlVal, bool> acc);
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_add_variant_names(AlVal vs, std::unordered_map<AlVal, bool> acc);
[[nodiscard]] std::optional<std::string> xal_t12_binder_scan_one(AlVal e, AlVal tmap, std::unordered_map<AlVal, bool> blocked, AlVal self);
[[nodiscard]] std::optional<std::string> xal_t12_check_binders(AlVal forms, AlVal tmap, std::unordered_map<AlVal, bool> blocked);
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_keys_set(std::vector<AlVal> ks, std::unordered_map<AlVal, bool> acc);

/// Pairs an error message with the failure convention the pass uses throughout.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_err(std::string msg) {
  return std::pair<bool, AlVal>{nullptr, msg};
}

/// Is this top-level form a function declaration the pass must rewrite?
// local
[[nodiscard]] bool xal_t12_defun_form_p(AlVal f) {
  return (al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    (xal_proper_list_len(f) >= int64_t{4}) &&
    (al_truthy(xaln_tag_p(f, al_sym("def"))) ||
      al_truthy(xaln_tag_p(f, al_sym("def-"))) ||
      al_truthy(xaln_tag_p(f, al_sym("defun"))) ||
      al_truthy(xaln_tag_p(f, al_sym("defun-local")))));
}

/// Lowercased head name of a top-level form, or the empty string for anything unreadable.
// local
[[nodiscard]] std::string xal_t12_head_name(AlVal f) {
  if (al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    al_is_sym(al_head(f)) &&
    (!al_is_null(al_head(f))) &&
    (!(al_eq(al_head(f), true)))) {
    return al_string_downcase(al_str(al_head(f)));
  } else {
    return "";
  }
}

/// A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
/// function may ASSUME an implicit precondition, matching the existing literal length-index gate.
// local
[[nodiscard]] bool xal_t12_pure_p(bool hascap, AlVal rawcap) {
  if (al_is_null(hascap)) {
    return true;
  } else {
    const auto cv = xal_parse_fn_cap_spec(rawcap);
    return ((!al_is_null(cv)) && al_eq(al_at_c<0>(cv), al_sym("pure")));
  }
}

/// Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
/// symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
// local
[[nodiscard]] std::optional<AlSym> xal_t12_alias_kind(AlVal target, AlVal tmap) {
  if (!al_is_null(xal_t12_symset_kind(target))) {
    return al_sym("symset");
  } else if (al_truthy(xal_t12_refine_form_p(target, tmap))) {
    return al_sym("refine");
  } else {
    return std::nullopt;
  }
}

/// Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
/// (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_collect_aliases(AlVal forms, AlVal tmap, std::unordered_map<AlVal, AlVal> acc) {
  if (!al_is_pair(forms)) {
    return std::pair<bool, AlVal>{true, acc};
  } else {
    const auto f = al_head(forms);
    if (!(al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      (!al_is_null(al_head(al_tail(f)))))) {
      return xal_t12_collect_aliases(al_tail(forms), tmap, acc);
    } else {
      const auto nm = al_head(al_tail(f));
      const auto target = al_nth(int64_t{2}, f);
      const auto serr = xal_t12_symtype_error(target);
      const auto oerr = al_if(al_truthy(xal_t12_refine_form_p(target, tmap)), [&]() { return xal_t12_refine_open_error(target); }, [&]() { return nullptr; });
      if (!al_is_null(serr)) {
        return xal_t12_err(serr);
      } else if (al_truthy(xal_t12_refine_zero_pred_p(target, tmap))) {
        return xal_t12_err(al_cat("Type error: refinement type alias ", al_str(nm), " declares a binder but no predicate: ", al_format_sexp(target)));
      } else if (!al_is_null(oerr)) {
        return xal_t12_err(oerr);
      } else {
        const auto k = xal_t12_alias_kind(target, tmap);
        if (al_is_null(k)) {
          return xal_t12_collect_aliases(al_tail(forms), tmap, acc);
        } else {
          return xal_t12_collect_aliases(al_tail(forms), tmap, al_put(acc, nm, al_cons(k, target)));
        }
      }
    }
  }
}

/// Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
/// the same implicit facts.  Without this a union reached through a second alias would be typed but
/// carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_forward_aliases(AlVal forms, std::unordered_map<AlVal, AlVal> acc, int64_t n) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    const auto next = xal_t12_forward_pass(forms, acc);
    if (al_len(next) == al_len(acc)) {
      return acc;
    } else {
      return xal_t12_forward_aliases(forms, next, al_fx_sub(n, int64_t{1}));
    }
  }
}

/// One forwarding pass over the declaration list.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_forward_pass(AlVal forms, std::unordered_map<AlVal, AlVal> acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      (!al_is_null(al_head(al_tail(f)))) &&
      (!(al_has(acc, al_head(al_tail(f))))) &&
      al_is_sym(al_nth(int64_t{2}, f)) &&
      (!(al_is_null(al_nth(int64_t{2}, f)))) &&
      al_has(acc, al_nth(int64_t{2}, f))) {
      return xal_t12_forward_pass(
        al_tail(forms),
        al_put(acc, al_head(al_tail(f)), al_get(acc, al_nth(int64_t{2}, f)))
      );
    } else if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      (!al_is_null(al_head(al_tail(f)))) &&
      (!(al_has(acc, al_head(al_tail(f))))) &&
      al_is_pair(al_nth(int64_t{2}, f)) &&
      al_truthy(xal_proper_list_p(al_nth(int64_t{2}, f))) &&
      al_is_sym(al_head(al_nth(int64_t{2}, f))) &&
      al_truthy(xal_t18_compound_ctr_head_p(xal_unbang_type_str(al_head(al_nth(int64_t{2}, f))))) &&
      al_truthy(xal_t18_has_ref_anywhere_p(al_nth(int64_t{2}, f), acc, nullptr, int64_t{16}))) {
      return xal_t12_forward_pass(
        al_tail(forms),
        al_put(acc, al_head(al_tail(f)), al_cons(al_sym("ctr"), al_nth(int64_t{2}, f)))
      );
    } else {
      return xal_t12_forward_pass(al_tail(forms), acc);
    }
  }
}

/// Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
/// when nothing in the program ever uses the alias.
// local
[[nodiscard]] std::optional<std::string> xal_t12_validate_aliases(AlVal ks, std::unordered_map<AlVal, AlVal> amap, AlVal tmap) {
  if (!al_is_pair(ks)) {
    return std::nullopt;
  } else {
    const auto k = al_head(ks);
    const auto ent = al_get(amap, k);
    const auto r = al_if(al_eq(al_head(ent), al_sym("refine")), [&]() { return xal_t12_resolve_refine(al_tail(ent), amap, tmap, al_put(AlMap{}, k, true), int64_t{32}); }, [&]() { return al_cons(true, nullptr); });
    if (al_is_null(al_head(r))) {
      return al_tail(r);
    } else {
      return xal_t12_validate_aliases(al_tail(ks), amap, tmap);
    }
  }
}

/// Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
/// into the inherited predicates and rejecting direct or mutual cycles with a clear message.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_resolve_refine(AlVal ty, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, bool> active, int64_t depth) {
  if (depth <= int64_t{0}) {
    return xal_t12_err("Type error: refinement type alias expansion depth exceeded");
  } else if (!(al_truthy(xal_t12_refine_form_p(ty, tmap)))) {
    return xal_t12_err(al_cat("Type error: malformed refinement type ", al_format_sexp(ty)));
  } else {
    const auto base = al_head(ty);
    const auto binder = al_head(al_tail(ty));
    const auto own = al_tail(al_tail(ty));
    if (al_has(active, base)) {
      return xal_t12_err(al_cat("Type error: cyclic refinement type alias involving ", al_str(base)));
    } else if (al_has(amap, base) && al_eq(al_head(al_get(amap, base)), al_sym("refine"))) {
      const auto inner = xal_t12_resolve_refine(
        al_tail(al_get(amap, base)),
        amap,
        tmap,
        al_put(active, base, true),
        al_fx_sub(depth, int64_t{1})
      );
      if (al_is_null(al_head(inner))) {
        return inner;
      } else {
        const auto ib = al_head(al_tail(inner));
        const auto ipreds = al_tail(al_tail(inner));
        const auto ibinder = al_head(al_tail(al_tail(al_get(amap, base))));
        const auto lifted = xal_t12_subst_list(ipreds, ibinder, binder, nullptr);
        return std::pair<bool, AlVal>{true, al_cons(ib, xal_append_fast(lifted, own))};
      }
    } else if (al_has(amap, base)) {
      return xal_t12_err(al_cat("Type error: refinement base ", al_str(base), " is a singleton symbol type, which carries no refinable value"));
    } else {
      return std::pair<bool, AlVal>{true, al_cons(base, own)};
    }
  }
}

/// Resolves a declared alias name used in a value position into its Wave-T12 meaning:
/// `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
// local
[[nodiscard]] std::optional<std::pair<AlVal, AlVal>> xal_t12_lookup_alias(AlVal ty, std::unordered_map<AlVal, AlVal> amap, [[maybe_unused]] AlVal tmap) {
  if (al_is_sym(ty) && (!al_is_null(ty)) && al_has(amap, ty)) {
    return al_narrow<std::optional<std::pair<AlVal, AlVal>>>(al_get(amap, ty));
  } else {
    return std::nullopt;
  }
}

/// Membership disjunction of a closed singleton symbol union over a subject expression; this is
/// the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
// local
[[nodiscard]] AlVal xal_t12_symset_fact(std::vector<std::string> members, AlVal subject, std::vector<AlVal> acc) {
  if (al_list_empty(members)) {
    const auto xs = al_reverse(acc);
    if (al_list_empty(xs)) {
      return nullptr;
    } else if (al_list_empty(al_tail(xs))) {
      return al_head(xs);
    } else {
      return al_cons(al_sym("or"), xs);
    }
  } else {
    return xal_t12_symset_fact(
      al_tail(members),
      subject,
      al_cons(al_list(al_sym("eq"), subject, al_list(al_sym("quote"), al_sym(al_head(members)))), acc)
    );
  }
}

/// Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
/// contract the annotation contributes over `subject` (nil when it contributes none).
// local
[[nodiscard]] std::vector<AlVal> xal_t12_rw_type(AlVal ty, AlVal subject, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs) {
  const auto serr = xal_t12_symtype_error(ty);
  const auto al = xal_t12_lookup_alias(ty, amap, tmap);
  if (!al_is_null(serr)) {
    return std::vector<AlVal>{nullptr, serr};
  } else if ((!al_is_null(al)) && al_eq(al_head(al), al_sym("symset"))) {
    return xal_t12_sym_subject(al_tail(al), subject);
  } else if ((!al_is_null(al)) && al_eq(al_head(al), al_sym("ctr"))) {
    const auto cr = xal_t18_rw_container(al_tail(al), subject, amap, tmap);
    if (al_eq(al_at_c<0>(cr), al_sym("none"))) {
      return std::vector<AlVal>{al_sym("ok"), ty, nullptr};
    } else {
      return cr;
    }
  } else if (!al_is_null(al)) {
    const auto r = xal_t12_resolve_refine(al_tail(al), amap, tmap, al_put(AlMap{}, ty, true), int64_t{32});
    if (al_is_null(al_head(r))) {
      return std::vector<AlVal>{nullptr, al_tail(r)};
    } else {
      return std::vector<AlVal>{
        al_sym("ok"),
        al_head(al_tail(r)),
        xal_t12_conj(xal_t12_subst_list(al_tail(al_tail(r)), al_head(al_tail(al_tail(al))), subject, nullptr)),
      };
    }
  } else if (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(ty) == int64_t{2}) &&
    al_is_sym(al_head(ty)) &&
    al_equal(al_string_downcase(al_str(al_head(ty))), "?") &&
    (!(al_is_null(xal_t12_lookup_alias(al_head(al_tail(ty)), amap, tmap)))) &&
    al_eq(al_head(xal_t12_lookup_alias(al_head(al_tail(ty)), amap, tmap)), al_sym("refine"))) {
    const auto inner = al_head(al_tail(ty));
    const auto ial = xal_t12_lookup_alias(inner, amap, tmap);
    const auto r = xal_t12_resolve_refine(
      al_tail(ial),
      amap,
      tmap,
      al_put(AlMap{}, inner, true),
      int64_t{32}
    );
    if (al_is_null(al_head(r))) {
      return std::vector<AlVal>{nullptr, al_tail(r)};
    } else {
      return std::vector<AlVal>{
        al_sym("ok"),
        al_list(al_sym("?"), al_head(al_tail(r))),
        al_list(
          al_sym("if"),
          al_list(al_sym("null"), subject),
          true,
          xal_t12_conj(
            xal_t12_subst_list(
              al_tail(al_tail(r)),
              al_head(al_tail(al_tail(ial))),
              subject,
              nullptr
            )
          )
        ),
      };
    }
  } else if (!al_is_null(xal_t12_symset_kind(ty))) {
    return xal_t12_sym_subject(ty, subject);
  } else if (al_truthy(xal_t12_refine_form_p(ty, tmap))) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: inline refinement type ", al_format_sexp(ty), " is not allowed in parameter or return position; declare a (type ...) alias"),
    };
  } else if (al_truthy(xal_t12_refine_zero_pred_p(ty, tmap))) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: refinement type declares a binder but no predicate: ", al_format_sexp(ty)),
    };
  } else if (!(al_is_null(xal_t12_struct_invariant(ty, subject, srefs)))) {
    return std::vector<AlVal>{al_sym("ok"), ty, xal_t12_struct_invariant(ty, subject, srefs)};
  } else if (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(ty) == int64_t{2}) &&
    al_is_sym(al_head(ty)) &&
    al_equal(al_string_downcase(al_str(al_head(ty))), "?") &&
    (!(al_is_null(xal_t12_struct_invariant(al_head(al_tail(ty)), subject, srefs))))) {
    return std::vector<AlVal>{
      al_sym("ok"),
      ty,
      al_list(
        al_sym("if"),
        al_list(al_sym("null"), subject),
        true,
        xal_t12_struct_invariant(al_head(al_tail(ty)), subject, srefs)
      ),
    };
  } else {
    const auto cr = xal_t18_rw_container(ty, subject, amap, tmap);
    if (al_eq(al_at_c<0>(cr), al_sym("none"))) {
      return std::vector<AlVal>{al_sym("ok"), ty, nullptr};
    } else {
      return cr;
    }
  }
}

/// Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_sym_subject(AlVal ty, AlVal subject) {
  const auto k = xal_t12_symset_kind(ty);
  if (al_is_null(k)) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: not a closed singleton symbol union: ", al_format_sexp(ty)),
    };
  } else {
    return std::vector<AlVal>{
      al_sym("ok"),
      ty,
      xal_t12_symset_fact(xal_t12_symset_members(k), subject, {}),
    };
  }
}

/// Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
/// accessors of one subject value, so the invariant travels with the value through contracts.
[[nodiscard]] AlVal xal_t12_struct_invariant(AlVal ty, AlVal subject, std::unordered_map<AlVal, AlVal> srefs) {
  if (!(al_is_sym(ty) && (!al_is_null(ty)) && al_has(srefs, ty))) {
    return nullptr;
  } else {
    return xal_t12_conj(xal_t12_field_facts(al_get(srefs, ty), subject, {}));
  }
}

/// Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`.
[[nodiscard]] std::vector<AlVal> xal_t12_field_facts(AlVal entries, AlVal subject, std::vector<AlVal> acc) {
  if (!al_is_pair(entries)) {
    return al_reverse(acc);
  } else {
    const auto e = al_head(entries);
    const auto acc_sym = al_head(e);
    const auto binder = al_head(al_tail(e));
    const auto preds = al_tail(al_tail(e));
    const auto term = al_list(acc_sym, subject);
    return xal_t12_field_facts(
      al_tail(entries),
      subject,
      xal_rev_append(al_reverse(xal_t12_subst_list(preds, binder, term, nullptr)), acc)
    );
  }
}

/// Fresh binder for a field invariant derived from a symbol-union field type, which has no
/// user-written binder of its own.
// local
[[nodiscard]] AlSym xal_t12_field_binder() {
  return al_sym("__xal_t12_fv");
}

/// Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
/// field carries no Wave-T12 invariant.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_rw_field_type(AlVal ty, std::unordered_map<AlVal, AlVal> amap, AlVal tmap) {
  const auto b = xal_t12_field_binder();
  const auto nt_hit = al_if(al_truthy(xal_t21a_ntbase_p(ty)), [&]() { return nullptr; }, [&]() { return xal_t21a_field_ntref(ty, amap, b); });
  const auto serr = xal_t12_symtype_error(ty);
  const auto al = xal_t12_lookup_alias(ty, amap, tmap);
  if (al_truthy(xal_t21a_ntbase_p(ty))) {
    return xal_t21a_rw_ntbase(ty, amap, tmap);
  } else if (!al_is_null(nt_hit)) {
    return nt_hit;
  } else if (!al_is_null(serr)) {
    return std::vector<AlVal>{nullptr, serr};
  } else if ((!al_is_null(al)) && al_eq(al_head(al), al_sym("symset"))) {
    return std::vector<AlVal>{
      al_sym("ok"),
      al_tail(al),
      b,
      al_list(xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(al_tail(al))), b, {})),
    };
  } else if ((!al_is_null(al)) && al_eq(al_head(al), al_sym("ctr"))) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Lean verify error: refined container ", al_str(ty), " is only modelled at function parameter and return boundaries"),
    };
  } else if (!al_is_null(al)) {
    const auto r = xal_t12_resolve_refine(al_tail(al), amap, tmap, al_put(AlMap{}, ty, true), int64_t{32});
    if (al_is_null(al_head(r))) {
      return std::vector<AlVal>{nullptr, al_tail(r)};
    } else {
      return std::vector<AlVal>{
        al_sym("ok"),
        al_head(al_tail(r)),
        al_head(al_tail(al_tail(al))),
        al_tail(al_tail(r)),
      };
    }
  } else if (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(ty) == int64_t{2}) &&
    al_is_sym(al_head(ty)) &&
    al_equal(al_string_downcase(al_str(al_head(ty))), "?") &&
    (!(al_is_null(xal_t12_lookup_alias(al_head(al_tail(ty)), amap, tmap)))) &&
    al_eq(al_head(xal_t12_lookup_alias(al_head(al_tail(ty)), amap, tmap)), al_sym("refine"))) {
    const auto inner = al_head(al_tail(ty));
    const auto ial = xal_t12_lookup_alias(inner, amap, tmap);
    const auto r = xal_t12_resolve_refine(
      al_tail(ial),
      amap,
      tmap,
      al_put(AlMap{}, inner, true),
      int64_t{32}
    );
    if (al_is_null(al_head(r))) {
      return std::vector<AlVal>{nullptr, al_tail(r)};
    } else {
      return std::vector<AlVal>{
        al_sym("ok"),
        al_list(al_sym("?"), al_head(al_tail(r))),
        al_head(al_tail(al_tail(ial))),
        al_list(
          al_list(
            al_sym("if"),
            al_list(al_sym("null"), al_head(al_tail(al_tail(ial)))),
            true,
            xal_t12_conj(al_tail(al_tail(r)))
          )
        ),
      };
    }
  } else if (!al_is_null(xal_t12_symset_kind(ty))) {
    return std::vector<AlVal>{
      al_sym("ok"),
      ty,
      b,
      al_list(xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(ty)), b, {})),
    };
  } else if (al_truthy(xal_t12_refine_form_p(ty, tmap)) &&
    (!(al_is_null(xal_t12_lookup_alias(al_head(ty), amap, tmap)))) &&
    al_eq(al_head(xal_t12_lookup_alias(al_head(ty), amap, tmap)), al_sym("refine"))) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: inline refined field may not refine the refinement alias ", al_str(al_head(ty)), "; declare a named (type ...) chain instead"),
    };
  } else if (al_truthy(xal_t12_refine_form_p(ty, tmap)) && (!al_is_null(xal_t12_refine_open_error(ty)))) {
    return std::vector<AlVal>{nullptr, xal_t12_refine_open_error(ty)};
  } else if (al_truthy(xal_t12_refine_form_p(ty, tmap))) {
    const auto r = xal_t12_resolve_refine(ty, amap, tmap, {}, int64_t{32});
    if (al_is_null(al_head(r))) {
      return std::vector<AlVal>{nullptr, al_tail(r)};
    } else {
      return std::vector<AlVal>{
        al_sym("ok"),
        al_head(al_tail(r)),
        al_head(al_tail(ty)),
        al_tail(al_tail(r)),
      };
    }
  } else if (al_truthy(xal_t12_refine_zero_pred_p(ty, tmap))) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: refined field declares a binder but no predicate: ", al_format_sexp(ty)),
    };
  } else if (!(al_is_null(xal_t18_check_field_ctr(ty, amap, tmap)))) {
    return std::vector<AlVal>{nullptr, xal_t18_check_field_ctr(ty, amap, tmap)};
  } else {
    return std::vector<AlVal>{al_sym("ok"), ty, nullptr, nullptr};
  }
}

/// Rewrites fields for constructor checks, retaining their proofs only in the ADT model.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_fields(AlVal fs, int64_t idx, std::function<AlVal(AlVal)> accfn, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, bool adt, std::vector<AlVal> facc, std::vector<AlVal> iacc, std::vector<AlVal> cacc) {
  if (!al_is_pair(fs)) {
    return std::pair<bool, AlVal>{true, std::vector<AlVal>{al_reverse(facc), al_reverse(iacc), al_reverse(cacc)}};
  } else {
    const auto fld = al_head(fs);
    if (!(al_is_pair(fld) &&
      al_truthy(xal_proper_list_p(fld)) &&
      (xal_proper_list_len(fld) == int64_t{2}) &&
      al_is_sym(al_head(fld)) &&
      (!al_is_null(al_head(fld))))) {
      return xal_t12_rw_fields(
        al_tail(fs),
        al_fx_add(idx, int64_t{1}),
        accfn,
        amap,
        tmap,
        adt,
        al_cons(fld, facc),
        iacc,
        cacc
      );
    } else {
      const auto r = xal_t12_rw_field_type(al_head(al_tail(fld)), amap, tmap);
      if (al_is_null(al_at_c<0>(r))) {
        return xal_t12_err(al_at_c<1>(r));
      } else if (al_is_null(al_at_c<2>(r))) {
        return xal_t12_rw_fields(
          al_tail(fs),
          al_fx_add(idx, int64_t{1}),
          accfn,
          amap,
          tmap,
          adt,
          al_cons(fld, facc),
          iacc,
          cacc
        );
      } else {
        const auto base = al_at_c<1>(r);
        const auto binder = al_at_c<2>(r);
        const auto preds = al_at_c<3>(r);
        const auto ty = al_if(adt, [&]() { return xal_t14_ref_type(base, binder, preds); }, [&]() { return base; });
        const auto nf = al_list(al_head(fld), ty);
        const auto ent = al_cons(accfn(al_head(fld)), al_cons(binder, preds));
        const auto cent = al_cons(idx, al_cons(binder, preds));
        return xal_t12_rw_fields(
          al_tail(fs),
          al_fx_add(idx, int64_t{1}),
          accfn,
          amap,
          tmap,
          adt,
          al_cons(nf, facc),
          al_cons(ent, iacc),
          al_cons(cent, cacc)
        );
      }
    }
  }
}

/// Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
/// positions) and its constructor and `-with-` obligations.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_struct(AlVal f, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs) {
  const auto hdr = al_if(al_is_pair(al_tail(f)), [&]() { return xal_parse_type_header(al_head(al_tail(f))); }, [&]() { return nullptr; });
  if (al_is_null(hdr)) {
    return std::pair<bool, AlVal>{true, std::vector<AlVal>{f, srefs, crefs}};
  } else {
    const auto sn = al_at_c<0>(hdr);
    const auto fields = xal_defstruct_raw_fields_with(al_tail(al_tail(f)), tmap, al_at_c<2>(hdr));
    const auto r = xal_t12_rw_fields(
      fields,
      int64_t{0},
      [=](auto fn) -> AlVal {
        return xal_struct_op_sym_get(sn, fn);
      },
      xal_t12_amap_minus_tparams(amap, al_at_c<1>(hdr)),
      tmap,
      false,
      {},
      {},
      {}
    );
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      const auto info = al_tail(r);
      const auto nfs = al_at_c<0>(info);
      const auto ents = al_at_c<1>(info);
      const auto cents = al_at_c<2>(info);
      const auto nf = [&]() -> AlVal {
        if (al_is_pair(nfs) &&
          al_is_null(al_tail(nfs)) &&
          al_is_pair(al_head(nfs)) &&
          al_is_pair(al_head(al_head(nfs)))) {
          return al_list(al_head(f), al_head(al_tail(f)), nfs);
        } else {
          return al_cons(al_head(f), al_cons(al_head(al_tail(f)), nfs));
        }
      }();
      if (al_is_null(ents)) {
        return std::pair<bool, AlVal>{true, std::vector<AlVal>{f, srefs, crefs}};
      } else {
        return std::pair<bool, AlVal>{true, std::vector<AlVal>{
          nf,
          al_put(srefs, sn, ents),
          xal_t12_add_setter_refs(
            sn,
            cents,
            al_put(crefs, xal_struct_op_sym_make(sn), cents),
            nfs
          ),
        }};
      }
    }
  }
}

/// A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
/// `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_amap_minus_tparams(std::unordered_map<AlVal, AlVal> amap, AlVal tps) {
  if (!al_is_pair(tps)) {
    return amap;
  } else if (al_is_sym(al_head(tps)) && al_has(amap, al_head(tps))) {
    return xal_t12_amap_minus_tparams(al_del(amap, al_head(tps)), al_tail(tps));
  } else {
    return xal_t12_amap_minus_tparams(amap, al_tail(tps));
  }
}

/// Registers the `-with-<field>` obligation of every refined field: the setter takes the record
/// first, so the checked argument sits at index 1.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_add_setter_refs(AlVal sn, AlVal cents, std::unordered_map<AlVal, AlVal> crefs, AlVal nfs) {
  if (!al_is_pair(cents)) {
    return crefs;
  } else {
    const auto e = al_head(cents);
    const auto fidx = al_head(e);
    const auto fld = al_nth(fidx, nfs);
    const auto setter = xal_struct_op_sym_set(sn, al_head(fld));
    return xal_t12_add_setter_refs(
      sn,
      al_tail(cents),
      al_put(crefs, setter, al_list(al_cons(int64_t{1}, al_tail(e)))),
      nfs
    );
  }
}

/// Rewrites one `data` variant, registering its constructor obligations under the variant name.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_variant(AlVal v, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> crefs, std::vector<AlVal> acc) {
  if (!(al_is_pair(v) &&
    al_truthy(xal_proper_list_p(v)) &&
    al_is_sym(al_head(v)) &&
    (!al_is_null(al_head(v))))) {
    return std::pair<bool, AlVal>{true, al_cons(al_cons(v, acc), crefs)};
  } else {
    const auto vn = al_head(v);
    const auto r = xal_t12_rw_fields(
      al_tail(v),
      int64_t{0},
      [=](auto fn) -> AlVal {
        return xal_sym_perm(al_cat(al_str(vn), "-", al_str(fn)));
      },
      amap,
      tmap,
      true,
      {},
      {},
      {}
    );
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      const auto info = al_tail(r);
      const auto cents = al_at_c<2>(info);
      const auto nv = al_if(al_is_null(cents), [&]() { return v; }, [&]() { return al_cons(vn, al_at_c<0>(info)); });
      return std::pair<bool, AlVal>{true, al_cons(al_cons(nv, acc), al_if(al_is_null(cents), [&]() { return crefs; }, [&]() { return al_put(crefs, vn, cents); }))};
    }
  }
}

/// Rewrites every variant of a `data` declaration in order.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_variants(AlVal vs, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> crefs, std::vector<AlVal> acc) {
  if (!al_is_pair(vs)) {
    return std::pair<bool, AlVal>{true, al_cons(al_reverse(acc), crefs)};
  } else {
    const auto r = xal_t12_rw_variant(al_head(vs), amap, tmap, crefs, acc);
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      return xal_t12_rw_variants(al_tail(vs), amap, tmap, al_tail(al_tail(r)), al_head(al_tail(r)));
    }
  }
}

/// Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
/// The original form is kept untouched when no variant field carried a Wave-T12 annotation.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_data(AlVal f, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> crefs) {
  const auto hdr = al_if(al_is_pair(al_tail(f)), [&]() { return xal_parse_type_header(al_head(al_tail(f))); }, [&]() { return nullptr; });
  const auto r = xal_t12_rw_variants(
    al_tail(al_tail(f)),
    xal_t12_amap_minus_tparams(
      amap,
      al_if(al_is_null(hdr), [&]() { return nullptr; }, [&]() { return al_at_c<1>(hdr); })
    ),
    tmap,
    crefs,
    {}
  );
  if (al_is_null(al_head(r))) {
    return r;
  } else if (al_equal(al_tail(al_tail(r)), crefs)) {
    return std::pair<bool, AlVal>{true, al_cons(f, crefs)};
  } else {
    return std::pair<bool, AlVal>{true, al_cons(al_cons(al_head(f), al_cons(al_head(al_tail(f)), al_head(al_tail(r)))), al_tail(al_tail(r)))};
  }
}

/// Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
/// bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_params(AlVal ps, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::vector<AlVal> pacc, std::vector<AlVal> facts) {
  if (al_is_null(ps)) {
    return std::pair<bool, AlVal>{true, al_cons(al_reverse(pacc), al_reverse(facts))};
  } else if (!al_is_pair(ps)) {
    return std::pair<bool, AlVal>{true, al_cons(xal_append_fast(al_reverse(pacc), ps), al_reverse(facts))};
  } else if (al_truthy(xal_rest_sym_p(al_head(ps)))) {
    if (xal_t12_rest_has_t12_p(al_tail(ps), amap, tmap)) {
      return xal_t12_err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter");
    } else {
      return std::pair<bool, AlVal>{true, al_cons(xal_append_fast(al_reverse(pacc), ps), al_reverse(facts))};
    }
  } else {
    const auto p = al_head(ps);
    if (!(al_is_pair(p) &&
      al_truthy(xal_proper_list_p(p)) &&
      ((xal_proper_list_len(p) == int64_t{2}) || (xal_proper_list_len(p) == int64_t{3})) &&
      al_is_sym(al_head(p)) &&
      (!al_is_null(al_head(p))))) {
      return xal_t12_rw_params(al_tail(ps), amap, tmap, srefs, al_cons(p, pacc), facts);
    } else {
      const auto r = xal_t12_rw_type(al_head(al_tail(p)), al_head(p), amap, tmap, srefs);
      if (al_is_null(al_at_c<0>(r))) {
        return xal_t12_err(al_at_c<1>(r));
      } else {
        const auto np = al_if((xal_proper_list_len(p) == int64_t{2}), [&]() { return al_list(al_head(p), al_at_c<1>(r)); }, [&]() { return al_list(al_head(p), al_at_c<1>(r), al_nth(int64_t{2}, p)); });
        return xal_t12_rw_params(
          al_tail(ps),
          amap,
          tmap,
          srefs,
          al_cons(np, pacc),
          al_if(al_is_null(al_at_c<2>(r)), [&]() { return facts; }, [&]() { return al_cons(al_at_c<2>(r), facts); })
        );
      }
    }
  }
}

/// Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
/// rejected rather than silently losing its refinement.
// local
[[nodiscard]] bool xal_t12_rest_has_t12_p(AlVal rest, std::unordered_map<AlVal, AlVal> amap, AlVal tmap) {
  if (!al_is_pair(rest)) {
    return false;
  } else if (al_is_pair(al_head(rest)) &&
    al_truthy(xal_proper_list_p(al_head(rest))) &&
    (xal_proper_list_len(al_head(rest)) == int64_t{2})) {
    const auto ty = al_head(al_tail(al_head(rest)));
    return ((!(al_is_null(xal_t12_lookup_alias(ty, amap, tmap)))) ||
      (!al_is_null(xal_t12_symset_kind(ty))) ||
      al_truthy(xal_t12_refine_form_p(ty, tmap)));
  } else {
    return false;
  }
}

/// Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_rw_ret(AlVal rawret, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs) {
  if (al_is_null(rawret)) {
    return std::vector<AlVal>{al_sym("ok"), rawret, nullptr};
  } else {
    return xal_t12_rw_type(rawret, al_sym("result"), amap, tmap, srefs);
  }
}

/// Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
/// occurrences stay rejected exactly as they are for a literal index.
// local
[[nodiscard]] bool xal_t12_nested_lenvar_p(AlVal ty, bool top_p, AlVal tparams) {
  if (!al_is_pair(ty)) {
    return false;
  } else if (!al_truthy(xal_proper_list_p(ty))) {
    return false;
  } else if ((!top_p) &&
    ((!(al_is_null(xal_t12_type_lenvar(ty, tparams)))) ||
      al_truthy([&]() -> AlVal {
        const auto p = xal_t12_vec_type_parts(ty);
        return al_and((!al_is_null(p)), [&]() -> AlVal { return xal_t21c_lin_shape_p(al_tail(p)); });
      }()))) {
    return true;
  } else {
    return xal_t12_nested_lenvar_list(al_tail(ty), tparams);
  }
}

/// Walks the type-argument list looking for a nested length index.
// local
[[nodiscard]] bool xal_t12_nested_lenvar_list(AlVal xs, AlVal tparams) {
  if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t12_nested_lenvar_p(al_head(xs), false, tparams)) {
    return true;
  } else {
    return xal_t12_nested_lenvar_list(al_tail(xs), tparams);
  }
}

/// Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
/// in declaration order; float lanes contribute nothing, so they never become an anchor.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_lenvar_params(AlVal names, AlVal types, AlVal lv, AlVal tparams, std::vector<AlVal> acc) {
  if ((!al_is_pair(names)) || (!al_is_pair(types))) {
    return al_reverse(acc);
  } else {
    const auto ty = al_head(types);
    return xal_t12_lenvar_params(
      al_tail(names),
      al_tail(types),
      lv,
      tparams,
      [&]() -> AlVal {
        if (al_eq(xal_t12_type_lenvar(ty, tparams), lv) &&
          (!(al_is_null(xal_t12_len_term(ty, al_head(names)))))) {
          return al_cons(al_cons(al_head(names), ty), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Emits one relational entry precondition per non-anchor parameter sharing a length variable.
/// Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_lenvar_reqs(std::vector<AlVal> ps, AlVal anchor, std::vector<AlVal> acc) {
  if (!al_is_pair(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    const auto lt = xal_t12_len_term(al_tail(p), al_head(p));
    const auto at0 = xal_t12_len_term(al_tail(anchor), al_head(anchor));
    return xal_t12_lenvar_reqs(al_tail(ps), anchor, al_cons(al_list(al_sym("="), lt, at0), acc));
  }
}

/// Builds the implicit length facts of one length variable: the entry preconditions for its
/// parameters and, when the return type carries it, the length-preserving proof obligation.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_lenvar_facts(AlVal lv, AlVal names, AlVal types, AlVal rawret, AlVal tparams) {
  const auto ps = xal_t12_lenvar_params(names, types, lv, tparams, {});
  const auto ret_has = al_eq(xal_t12_type_lenvar(rawret, tparams), lv);
  const auto ret_modelled = al_and(
    ret_has,
    [&]() -> AlVal {
      return (!(al_is_null(xal_t12_len_term(rawret, al_sym("result")))));
    }
  );
  if (al_truthy(ret_has) && al_is_null(ret_modelled)) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: length variable ", al_str(lv), " appears in an unmodelled float-lane return type, which carries no provable ", "length obligation"),
    };
  } else if (al_truthy(ret_has) && al_list_empty(ps)) {
    return std::vector<AlVal>{
      nullptr,
      al_cat("Type error: length variable ", al_str(lv), " appears in the return type with no modelled anchor parameter to discharge it"),
    };
  } else if (al_list_empty(ps)) {
    return std::vector<AlVal>{al_sym("ok"), nullptr, nullptr};
  } else {
    const auto anchor = al_head(ps);
    const auto reqs = xal_t12_lenvar_reqs(al_tail(ps), anchor, {});
    const auto ens = [&]() -> AlVal {
      if (al_truthy(ret_modelled)) {
        return al_list(
          al_list(
            al_sym("="),
            xal_t12_len_term(rawret, al_sym("result")),
            xal_t12_len_term(al_tail(anchor), al_head(anchor))
          )
        );
      } else {
        return nullptr;
      }
    }();
    return std::vector<AlVal>{al_sym("ok"), reqs, ens};
  }
}

/// Rejects a header parameter used as a length variable and an element type variable at once, in
/// ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
// local
[[nodiscard]] bool xal_t12_lenvar_elem_clash(AlVal types, AlVal lv, AlVal rawret) {
  if (!al_is_pair(types)) {
    return al_truthy(xal_t12_ty_nonlen_mentions_p(rawret, lv));
  } else if (al_truthy(xal_t12_ty_nonlen_mentions_p(al_head(types), lv))) {
    return true;
  } else {
    return xal_t12_lenvar_elem_clash(al_tail(types), lv, rawret);
  }
}

/// Walks every header type parameter, validating it and accumulating its implicit length facts.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_lenvar_loop(AlVal tps, AlVal names, AlVal types, AlVal rawret, AlVal tparams, std::vector<AlVal> racc, std::vector<AlVal> eacc) {
  if (!al_is_pair(tps)) {
    return std::pair<bool, AlVal>{true, al_cons(al_reverse(racc), al_reverse(eacc))};
  } else {
    const auto lv = al_head(tps);
    if (al_list_empty(xal_t12_lenvar_params(names, types, lv, tparams, {})) &&
      (!(al_eq(xal_t12_type_lenvar(rawret, tparams), lv))) &&
      al_is_null(xal_t12_lenvar_any_p(types, lv, tparams))) {
      return xal_t12_lenvar_loop(al_tail(tps), names, types, rawret, tparams, racc, eacc);
    } else if (xal_t12_lenvar_elem_clash(types, lv, rawret)) {
      return xal_t12_err(al_cat("Type error: header parameter ", al_str(lv), " is used as both a length variable and an element type variable"));
    } else {
      const auto r = xal_t12_lenvar_facts(lv, names, types, rawret, tparams);
      if (al_is_null(al_at_c<0>(r))) {
        return xal_t12_err(al_at_c<1>(r));
      } else {
        return xal_t12_lenvar_loop(
          al_tail(tps),
          names,
          types,
          rawret,
          tparams,
          xal_rev_append(al_reverse(al_at_c<1>(r)), racc),
          xal_rev_append(al_reverse(al_at_c<2>(r)), eacc)
        );
      }
    }
  }
}

/// Does any parameter type mention `lv` in its top-level length slot, modelled lane or not?
// local
[[nodiscard]] bool xal_t12_lenvar_any_p(AlVal types, AlVal lv, AlVal tparams) {
  if (!al_is_pair(types)) {
    return false;
  } else if (al_eq(xal_t12_type_lenvar(al_head(types), tparams), lv)) {
    return true;
  } else {
    return xal_t12_lenvar_any_p(al_tail(types), lv, tparams);
  }
}

/// Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_len_shapes(AlVal types, AlVal rawret, AlVal tparams) {
  if (al_is_pair(types)) {
    const auto fv = xal_t12_free_lenvar(al_head(types), tparams);
    if (!al_is_null(fv)) {
      return al_cat("Type error: free length variable ", al_str(fv), " is not bound by the enclosing generic header");
    } else if (xal_t12_nested_lenvar_p(al_head(types), true, tparams)) {
      return "Type error: a length index is only allowed at the top level of a parameter or return type";
    } else {
      return xal_t12_check_len_shapes(al_tail(types), rawret, tparams);
    }
  } else {
    const auto fv = xal_t12_free_lenvar(rawret, tparams);
    if (!al_is_null(fv)) {
      return al_cat("Type error: free length variable ", al_str(fv), " is not bound by the enclosing generic header");
    } else if (xal_t12_nested_lenvar_p(rawret, true, tparams)) {
      return "Type error: a length index is only allowed at the top level of a parameter or return type";
    } else {
      return std::nullopt;
    }
  }
}

/// Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
/// must not descend into them.
// local
[[nodiscard]] bool xal_t12_case_form_p(AlVal e) {
  return (al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    (xal_proper_list_len(e) >= int64_t{2}) &&
    al_eq(al_head(e), al_sym("case")));
}

/// Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_push_case(AlVal cls, std::vector<AlVal> stk) {
  if (!al_is_pair(cls)) {
    return stk;
  } else {
    const auto cl = al_head(cls);
    return xal_t12_push_case(
      al_tail(cls),
      al_if((al_is_pair(cl) && al_is_pair(al_tail(cl))), [&]() { return xal_rev_append(al_tail(cl), stk); }, [&]() { return stk; })
    );
  }
}

/// Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
/// constructor pattern, so descending into it would read a constructor application that is not there.
// local
[[nodiscard]] bool xal_t12_match_form_p(AlVal e) {
  return (al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    (xal_proper_list_len(e) >= int64_t{2}) &&
    (al_eq(al_head(e), al_sym("match")) || al_eq(al_head(e), al_sym("recv-match"))));
}

/// Pushes only the guard and body of every `match` clause, never its pattern.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_push_match(AlVal cls, std::vector<AlVal> stk) {
  if (!al_is_pair(cls)) {
    return stk;
  } else {
    const auto sr = xal_split_match_clause(al_head(cls));
    return xal_t12_push_match(
      al_tail(cls),
      [&]() -> AlVal {
        if (al_is_null(al_at_c<0>(sr))) {
          return stk;
        } else {
          return xal_rev_append(
            al_at_c<4>(sr),
            al_if(al_truthy(al_at_c<2>(sr)), [&]() { return al_cons(al_at_c<3>(sr), stk); }, [&]() { return stk; })
          );
        }
      }()
    );
  }
}

/// Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
/// as opaque data so a key or pattern named like an operator can never be mistaken for a call.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_walk(std::vector<AlVal> stk, std::vector<AlVal> acc) {
  if (al_list_empty(stk)) {
    return acc;
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (xal_t12_case_form_p(e)) {
      return xal_t12_walk(
        al_cons(al_head(al_tail(e)), xal_t12_push_case(al_tail(al_tail(e)), rem)),
        al_cons(e, acc)
      );
    } else if (xal_t12_match_form_p(e)) {
      return xal_t12_walk(
        al_cons(al_head(al_tail(e)), xal_t12_push_match(al_tail(al_tail(e)), rem)),
        acc
      );
    } else if (al_is_pair(e) &&
      al_truthy(xal_proper_list_p(e)) &&
      al_is_sym(al_head(e)) &&
      (!al_is_null(al_head(e)))) {
      return xal_t12_walk(xal_rev_append(al_tail(e), rem), al_cons(e, acc));
    } else if (al_is_pair(e)) {
      return xal_t12_walk(al_cons(al_head(e), al_cons(al_tail(e), rem)), acc);
    } else {
      return xal_t12_walk(rem, acc);
    }
  }
}

/// Every compound node of a function body, in an unspecified but stable order.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_body_nodes(AlVal body) {
  return xal_t12_walk(std::vector<AlVal>{body}, {});
}

/// Is every symbol occurring in an argument position of this expression a function parameter?
/// Only such an expression can be lifted into a contract, where no local binding is in scope.
// local
[[nodiscard]] bool xal_t12_params_only_p(AlVal e, std::unordered_map<AlVal, bool> pset) {
  if (al_truthy(xal_t12_quote_form_p(e))) {
    return true;
  } else if (al_is_sym(e) && (!al_is_null(e)) && (!(al_eq(e, true)))) {
    return al_has(pset, e);
  } else if (!al_is_pair(e)) {
    return true;
  } else if (!al_truthy(xal_proper_list_p(e))) {
    return false;
  } else if (al_is_sym(al_head(e))) {
    return xal_t12_params_only_list(al_tail(e), pset);
  } else {
    return false;
  }
}

/// Applies the parameter-scope test across an argument list.
// local
[[nodiscard]] bool xal_t12_params_only_list(AlVal xs, std::unordered_map<AlVal, bool> pset) {
  if (!al_is_pair(xs)) {
    return true;
  } else if (xal_t12_params_only_p(al_head(xs), pset)) {
    return xal_t12_params_only_list(al_tail(xs), pset);
  } else {
    return false;
  }
}

/// Turns one constructor entry into the obligation its argument must satisfy, or reports that the
/// argument is not expressible as a contract term in parameter scope.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_ctor_obls(AlVal ents, AlVal args, std::unordered_map<AlVal, bool> pset, std::string what, std::vector<AlVal> acc) {
  if (!al_is_pair(ents)) {
    return std::pair<bool, AlVal>{true, al_reverse(acc)};
  } else {
    const auto e = al_head(ents);
    const auto idx = al_head(e);
    const auto binder = al_head(al_tail(e));
    const auto preds = al_tail(al_tail(e));
    if (idx >= xal_proper_list_len(args)) {
      return std::pair<bool, AlVal>{true, al_reverse(acc)};
    } else {
      const auto a = al_nth(idx, args);
      if (!(xal_t12_params_only_p(a, pset))) {
        return xal_t12_err(al_cat("Lean verify error: cannot discharge the field invariant of ", what, " because argument ", al_format_sexp(a), " is not expressible over the function parameters"));
      } else {
        return xal_t12_ctor_obls(
          al_tail(ents),
          args,
          pset,
          what,
          xal_rev_append(al_reverse(xal_t12_subst_list(preds, binder, a, nullptr)), acc)
        );
      }
    }
  }
}

/// Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
/// value that would violate its declared invariant is refuted by the kernel instead of accepted.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_collect_ctor_ens(std::vector<AlVal> nodes, std::unordered_map<AlVal, AlVal> crefs, std::unordered_map<AlVal, bool> pset, std::vector<AlVal> acc) {
  if (al_list_empty(nodes)) {
    return std::pair<bool, AlVal>{true, al_reverse(acc)};
  } else {
    const auto e = al_head(nodes);
    if (!(al_is_pair(e) &&
      al_truthy(xal_proper_list_p(e)) &&
      al_is_sym(al_head(e)) &&
      al_has(crefs, al_head(e)))) {
      return xal_t12_collect_ctor_ens(al_tail(nodes), crefs, pset, acc);
    } else {
      const auto r = xal_t12_ctor_obls(al_get(crefs, al_head(e)), al_tail(e), pset, al_str(al_head(e)), {});
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t12_collect_ctor_ens(
          al_tail(nodes),
          crefs,
          pset,
          xal_rev_append(al_reverse(al_tail(r)), acc)
        );
      }
    }
  }
}

/// A raw positional vector write could install a field value violating a declared invariant, so it
/// is rejected on any value whose static type is a declared `struct` or `data` type.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_vec_set(std::vector<AlVal> nodes, std::unordered_map<AlVal, AlVal> tyof, std::unordered_map<AlVal, bool> decls) {
  if (al_list_empty(nodes)) {
    return std::nullopt;
  } else {
    const auto e = al_head(nodes);
    if (!(al_is_pair(e) &&
      al_truthy(xal_proper_list_p(e)) &&
      (xal_proper_list_len(e) >= int64_t{2}) &&
      al_is_sym(al_head(e)) &&
      (al_eq(al_head(e), al_sym("vec-set")) ||
        al_eq(al_head(e), al_sym("vec-set!")) ||
        al_eq(al_head(e), al_sym("pvec-set")) ||
        al_eq(al_head(e), al_sym("put"))) &&
      al_is_sym(al_head(al_tail(e))) &&
      al_has(tyof, al_head(al_tail(e))) &&
      al_has(decls, al_get(tyof, al_head(al_tail(e)))))) {
      return xal_t12_check_vec_set(al_tail(nodes), tyof, decls);
    } else {
      return al_cat("Lean verify error: ", al_str(al_head(e)), " on a value of declared type ", al_str(al_get(tyof, al_head(al_tail(e)))), " is rejected: a raw positional write could violate a field invariant");
    }
  }
}

/// Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
/// error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
/// against a symbol, so it is rejected rather than silently translated.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_case_key(AlVal k, AlVal members, bool closed) {
  if (al_truthy(xal_t12_quote_form_p(k))) {
    return xal_t12_err(al_cat("Lean verify error: quoted-symbol case key ", al_format_sexp(k), " can never match a symbol scrutinee; write the bare key (", al_format_sexp(al_head(al_tail(k))), ")"));
  } else if (!al_truthy(xal_t12_sym_ok_p(k))) {
    if (closed) {
      return xal_t12_err(al_cat("Lean verify error: unreachable case key ", al_format_sexp(k), " against a closed singleton symbol union"));
    } else {
      return std::pair<bool, AlVal>{true, nullptr};
    }
  } else if (closed && al_is_null(xal_t12_member_p(al_str(k), members))) {
    return xal_t12_err(al_cat("Lean verify error: unreachable case key ", al_str(k), " is not a member of the closed singleton symbol union"));
  } else {
    return std::pair<bool, AlVal>{true, al_str(k)};
  }
}

/// Walks one arm's key list, rejecting duplicates within the arm and across arms.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_case_keys(AlVal ks, AlVal members, bool closed, std::unordered_map<std::string, bool> seen) {
  if (!al_is_pair(ks)) {
    return std::pair<bool, AlVal>{true, seen};
  } else {
    const auto r = xal_t12_case_key(al_head(ks), members, closed);
    if (al_is_null(al_head(r))) {
      return r;
    } else if (al_is_null(al_tail(r))) {
      return xal_t12_case_keys(al_tail(ks), members, closed, seen);
    } else if (al_has(seen, al_tail(r))) {
      return xal_t12_err(al_cat("Lean verify error: duplicate case key ", al_tail(r), " in a case over a symbol scrutinee"));
    } else {
      return xal_t12_case_keys(al_tail(ks), members, closed, al_put(seen, al_tail(r), true));
    }
  }
}

/// Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
/// catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_case_arms(AlVal cls, AlVal members, bool closed, std::unordered_map<std::string, bool> seen, bool catch_all) {
  if (!al_is_pair(cls)) {
    return std::pair<bool, AlVal>{true, al_cons(seen, catch_all)};
  } else {
    const auto cl = al_head(cls);
    if (!(al_is_pair(cl) && al_is_pair(al_tail(cl)))) {
      return xal_t12_case_arms(al_tail(cls), members, closed, seen, catch_all);
    } else {
      const auto keys = al_head(cl);
      if (al_eq(keys, true) || al_eq(keys, al_sym("else"))) {
        return xal_t12_case_arms(al_tail(cls), members, closed, seen, true);
      } else {
        const auto r = xal_t12_case_keys(
          al_if((al_is_pair(keys) && al_truthy(xal_proper_list_p(keys))), [&]() { return keys; }, [&]() { return al_list(keys); }),
          members,
          closed,
          seen
        );
        if (al_is_null(al_head(r))) {
          return r;
        } else {
          return xal_t12_case_arms(al_tail(cls), members, closed, al_tail(r), catch_all);
        }
      }
    }
  }
}

/// Names the first union member no arm covers, so the diagnostic points at the missing arm.
// local
[[nodiscard]] std::optional<std::string> xal_t12_first_uncovered(AlVal members, std::unordered_map<std::string, bool> seen) {
  if (!al_is_pair(members)) {
    return std::nullopt;
  } else if (al_has(seen, al_head(members))) {
    return xal_t12_first_uncovered(al_tail(members), seen);
  } else {
    return al_head(members);
  }
}

/// Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
/// or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
/// stays open under a catch-all while enforcing exact coverage without one.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_one_case(AlVal e, AlVal members, bool closed, bool inf) {
  const auto hasdef = xal_t12_case_has_default_p(al_tail(al_tail(e)));
  const auto strict_keys = al_and(closed, [&]() -> AlVal { return (!(al_truthy(hasdef) && inf)); });
  const auto r = xal_t12_case_arms(al_tail(al_tail(e)), members, al_truthy(strict_keys), {}, false);
  if (al_is_null(al_head(r))) {
    return al_tail(r);
  } else if (al_truthy(al_tail(al_tail(r)))) {
    return std::nullopt;
  } else if (!closed) {
    return al_cat("Lean verify error: case on the plain sym scrutinee ", al_format_sexp(al_head(al_tail(e))), " needs a t/else arm; a bare sym is not a closed union");
  } else {
    const auto miss = xal_t12_first_uncovered(members, al_head(al_tail(r)));
    if (al_is_null(miss)) {
      return std::nullopt;
    } else {
      return al_cat("Lean verify error: case over a closed singleton symbol union does not cover member ", miss, " and has no t/else arm");
    }
  }
}

/// True when any clause of a `case` form is a `t`/`else` catch-all.
// local
[[nodiscard]] bool xal_t12_case_has_default_p(AlVal cls) {
  if (!al_is_pair(cls)) {
    return false;
  } else if (al_is_pair(al_head(cls)) &&
    (al_eq(al_head(al_head(cls)), true) || al_eq(al_head(al_head(cls)), al_sym("else")))) {
    return true;
  } else {
    return xal_t12_case_has_default_p(al_tail(cls));
  }
}

/// Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_narrow_symof(AlVal cond_e, bool pol, std::unordered_map<AlVal, AlVal> symof) {
  if (!(al_is_pair(cond_e) && al_truthy(xal_proper_list_p(cond_e)) && al_is_sym(al_head(cond_e)))) {
    return symof;
  } else {
    const auto hd = al_head(cond_e);
    const auto args = al_tail(cond_e);
    const auto n = xal_proper_list_len(al_tail(cond_e));
    if (al_eq(hd, al_sym("not")) && (n == int64_t{1})) {
      return xal_t12_narrow_symof(al_head(args), (!pol), symof);
    } else if (al_eq(hd, al_sym("and")) && pol) {
      return xal_t12_narrow_symof_list(args, true, symof);
    } else if (al_eq(hd, al_sym("or")) && (!pol)) {
      return xal_t12_narrow_symof_list(args, false, symof);
    } else if ((al_eq(hd, al_sym("eq")) || al_eq(hd, al_sym("equal"))) && (n == int64_t{2})) {
      const auto a = al_nth(int64_t{0}, args);
      const auto b = al_nth(int64_t{1}, args);
      const auto an = xal_t12_symlit_name(a);
      const auto bn = xal_t12_symlit_name(b);
      const auto v = [&]() -> AlVal {
        if (al_is_sym(a) && (!al_is_null(bn))) {
          return a;
        } else if (al_is_sym(b) && (!al_is_null(an))) {
          return b;
        } else {
          return nullptr;
        }
      }();
      const auto nm = al_if(al_is_null(an), [&]() { return bn; }, [&]() { return an; });
      if (al_is_null(v) || al_is_null(nm) || (!(al_has(symof, v)))) {
        return symof;
      } else {
        const auto ent = al_get(symof, v);
        if (al_is_null(al_at_c<0>(ent))) {
          if (pol) {
            return al_put(symof, v, std::vector<AlVal>{true, al_list(nm), true});
          } else {
            return symof;
          }
        } else {
          const auto ms = al_at_c<1>(ent);
          if (pol) {
            if (al_truthy(xal_t12_member_p(nm, ms))) {
              return al_put(symof, v, std::vector<AlVal>{true, al_list(nm), true});
            } else {
              return symof;
            }
          } else {
            const auto rest = xal_t12_drop_member(nm, ms, nullptr);
            if (al_is_null(rest)) {
              return symof;
            } else {
              return al_put(symof, v, std::vector<AlVal>{true, rest, true});
            }
          }
        }
      }
    } else {
      return symof;
    }
  }
}

/// Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_narrow_symof_list(AlVal cs, bool pol, std::unordered_map<AlVal, AlVal> symof) {
  if (!al_is_pair(cs)) {
    return symof;
  } else {
    return xal_t12_narrow_symof_list(
      al_tail(cs),
      pol,
      xal_t12_narrow_symof(al_head(cs), pol, symof)
    );
  }
}

/// Walks an expression list validating every `case` with flow-sensitive `symof` narrowing.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_list(AlVal es, std::unordered_map<AlVal, AlVal> symof) {
  if (!al_is_pair(es)) {
    return std::nullopt;
  } else {
    const auto m = xal_t12_check_cases_expr(al_head(es), symof);
    if (al_is_null(m)) {
      return xal_t12_check_cases_list(al_tail(es), symof);
    } else {
      return al_narrow<std::optional<std::string>>(m);
    }
  }
}

/// Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_cond(AlVal cls, std::unordered_map<AlVal, AlVal> symof) {
  if (!al_is_pair(cls)) {
    return std::nullopt;
  } else {
    const auto cl = al_head(cls);
    if (!al_is_pair(cl)) {
      return xal_t12_check_cases_cond(al_tail(cls), symof);
    } else {
      const auto test = al_head(cl);
      const auto m1 = xal_t12_check_cases_expr(test, symof);
      if (!al_is_null(m1)) {
        return al_narrow<std::optional<std::string>>(m1);
      } else {
        const auto m2 = xal_t12_check_cases_list(al_tail(cl), xal_t12_narrow_symof(test, true, symof));
        if (!al_is_null(m2)) {
          return al_narrow<std::optional<std::string>>(m2);
        } else {
          return xal_t12_check_cases_cond(al_tail(cls), xal_t12_narrow_symof(test, false, symof));
        }
      }
    }
  }
}

/// Walks `case` clause bodies without descending into datum key lists.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_cls(AlVal cls, std::unordered_map<AlVal, AlVal> symof) {
  if (!al_is_pair(cls)) {
    return std::nullopt;
  } else {
    const auto cl = al_head(cls);
    if (al_is_pair(cl) && al_is_pair(al_tail(cl))) {
      const auto m = xal_t12_check_cases_list(al_tail(cl), symof);
      if (al_is_null(m)) {
        return xal_t12_check_cases_cls(al_tail(cls), symof);
      } else {
        return al_narrow<std::optional<std::string>>(m);
      }
    } else {
      return xal_t12_check_cases_cls(al_tail(cls), symof);
    }
  }
}

/// Walks `match` clause guards and bodies, skipping patterns.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_match(AlVal cls, std::unordered_map<AlVal, AlVal> symof) {
  if (!al_is_pair(cls)) {
    return std::nullopt;
  } else {
    const auto sr = xal_split_match_clause(al_head(cls));
    if (al_is_null(al_at_c<0>(sr))) {
      return xal_t12_check_cases_match(al_tail(cls), symof);
    } else {
      const auto m1 = al_if(al_truthy(al_at_c<2>(sr)), [&]() { return xal_t12_check_cases_expr(al_at_c<3>(sr), symof); }, [&]() { return nullptr; });
      if (!al_is_null(m1)) {
        return m1;
      } else {
        const auto m2 = xal_t12_check_cases_list(al_at_c<4>(sr), symof);
        if (al_is_null(m2)) {
          return xal_t12_check_cases_match(al_tail(cls), symof);
        } else {
          return al_narrow<std::optional<std::string>>(m2);
        }
      }
    }
  }
}

/// Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_cases_expr(AlVal e, std::unordered_map<AlVal, AlVal> symof) {
  if (!(al_is_pair(e) && al_truthy(xal_proper_list_p(e)))) {
    return std::nullopt;
  } else {
    const auto hd = al_head(e);
    const auto args = al_tail(e);
    if (!al_is_sym(hd)) {
      return xal_t12_check_cases_list(e, symof);
    } else if (al_eq(hd, al_sym("quote"))) {
      return std::nullopt;
    } else if (al_eq(hd, al_sym("if")) && (xal_proper_list_len(args) >= int64_t{2})) {
      const auto c = al_nth(int64_t{0}, args);
      const auto m1 = xal_t12_check_cases_expr(c, symof);
      if (!al_is_null(m1)) {
        return al_narrow<std::optional<std::string>>(m1);
      } else {
        const auto m2 = xal_t12_check_cases_expr(al_nth(int64_t{1}, args), xal_t12_narrow_symof(c, true, symof));
        if (!al_is_null(m2)) {
          return al_narrow<std::optional<std::string>>(m2);
        } else if (xal_proper_list_len(args) >= int64_t{3}) {
          return xal_t12_check_cases_expr(
            al_nth(int64_t{2}, args),
            xal_t12_narrow_symof(c, false, symof)
          );
        } else {
          return std::nullopt;
        }
      }
    } else if (al_eq(hd, al_sym("cond"))) {
      return xal_t12_check_cases_cond(args, symof);
    } else if (xal_t12_case_form_p(e)) {
      const auto m1 = xal_t12_check_cases_expr(al_head(al_tail(e)), symof);
      if (!al_is_null(m1)) {
        return al_narrow<std::optional<std::string>>(m1);
      } else {
        const auto m2 = [&]() -> AlVal {
          if (al_is_sym(al_head(al_tail(e))) && al_has(symof, al_head(al_tail(e)))) {
            const auto ent = al_get(symof, al_head(al_tail(e)));
            return xal_t12_check_one_case(
              e,
              al_at_c<1>(ent),
              al_truthy(al_at_c<0>(ent)),
              al_truthy(al_at_c<2>(ent))
            );
          } else {
            return nullptr;
          }
        }();
        if (!al_is_null(m2)) {
          return m2;
        } else {
          return xal_t12_check_cases_cls(al_tail(al_tail(e)), symof);
        }
      }
    } else if (xal_t12_match_form_p(e)) {
      const auto m1 = xal_t12_check_cases_expr(al_head(al_tail(e)), symof);
      if (al_is_null(m1)) {
        return xal_t12_check_cases_match(al_tail(al_tail(e)), symof);
      } else {
        return al_narrow<std::optional<std::string>>(m1);
      }
    } else {
      return xal_t12_check_cases_list(args, symof);
    }
  }
}

/// Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
/// carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
// local
[[nodiscard]] AlVal xal_t12_arg_len_desc(AlVal a, std::unordered_map<AlVal, AlVal> tyof, AlVal tparams) {
  if (!(al_is_sym(a) && al_has(tyof, a))) {
    return nullptr;
  } else {
    const auto ty = al_get(tyof, a);
    const auto parts = xal_t12_vec_type_parts(ty);
    if (al_is_null(parts)) {
      return nullptr;
    } else if (!al_is_null(xal_vec_len_lit_p(al_tail(parts)))) {
      return al_cons(al_sym("lit"), al_tail(parts));
    } else if (!(al_is_null(xal_t12_type_lenvar(ty, tparams)))) {
      return al_cons(al_sym("var"), al_tail(parts));
    } else {
      return nullptr;
    }
  }
}

/// Prints a length descriptor for the rejection message.
// local
[[nodiscard]] std::string xal_t12_desc_str(AlVal d) {
  if (al_eq(al_head(d), al_sym("lit"))) {
    return al_str(al_tail(d));
  } else {
    return al_cat("rigid ", al_str(al_tail(d)));
  }
}

/// Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
/// would instantiate it two different ways.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_one_lv(AlVal descs, AlVal args, AlVal lv, AlVal callee, std::unordered_map<AlVal, AlVal> tyof, AlVal tparams, AlVal known, bool modelled, bool unknown) {
  if (!al_is_pair(descs)) {
    if (unknown && al_is_null(modelled)) {
      return al_cat("Type error: call to ", al_str(callee), " cannot pin length variable ", al_str(lv), " on an unmodelled float lane; no proof obligation would check it");
    } else {
      return std::nullopt;
    }
  } else {
    const auto d = al_head(descs);
    const auto a = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
    const auto hit = (al_is_pair(d) && al_eq(al_head(d), lv));
    const auto cur = al_if(al_truthy(hit), [&]() { return xal_t12_arg_len_desc(a, tyof, tparams); }, [&]() { return nullptr; });
    const auto rest = al_if(al_is_pair(args), [&]() { return al_tail(args); }, [&]() { return nullptr; });
    const auto mod2 = al_or(
      modelled,
      [&]() -> AlVal {
        return al_and(hit, [&]() -> AlVal { return al_tail(d); });
      }
    );
    const auto unk2 = al_or(
      unknown,
      [&]() -> AlVal {
        return al_and(hit, [&]() -> AlVal { return al_is_null(cur); });
      }
    );
    if (al_is_null(cur)) {
      return xal_t12_check_one_lv(
        al_tail(descs),
        rest,
        lv,
        callee,
        tyof,
        tparams,
        known,
        al_truthy(mod2),
        al_truthy(unk2)
      );
    } else if (al_is_null(known)) {
      return xal_t12_check_one_lv(
        al_tail(descs),
        rest,
        lv,
        callee,
        tyof,
        tparams,
        cur,
        al_truthy(mod2),
        al_truthy(unk2)
      );
    } else if (al_equal(known, cur)) {
      return xal_t12_check_one_lv(
        al_tail(descs),
        rest,
        lv,
        callee,
        tyof,
        tparams,
        known,
        al_truthy(mod2),
        al_truthy(unk2)
      );
    } else {
      return al_cat("Type error: call to ", al_str(callee), " instantiates length variable ", al_str(lv), " as both ", xal_t12_desc_str(known), " and ", xal_t12_desc_str(cur));
    }
  }
}

/// Checks every length variable a callee binds, at one call site.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_call_lvs(AlVal lvs, AlVal descs, AlVal args, AlVal callee, std::unordered_map<AlVal, AlVal> tyof, AlVal tparams) {
  if (!al_is_pair(lvs)) {
    return std::nullopt;
  } else {
    const auto msg = xal_t12_check_one_lv(
      descs,
      args,
      al_head(lvs),
      callee,
      tyof,
      tparams,
      nullptr,
      false,
      false
    );
    if (al_is_null(msg)) {
      return xal_t12_check_call_lvs(al_tail(lvs), descs, args, callee, tyof, tparams);
    } else {
      return al_narrow<std::optional<std::string>>(msg);
    }
  }
}

/// Validates length agreement at every call to a length-indexed callee inside one body.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_calls(std::vector<AlVal> nodes, std::unordered_map<AlVal, AlVal> lvsigs, std::unordered_map<AlVal, AlVal> tyof, AlVal tparams) {
  if (al_list_empty(nodes)) {
    return std::nullopt;
  } else {
    const auto e = al_head(nodes);
    if (!(al_is_pair(e) &&
      al_truthy(xal_proper_list_p(e)) &&
      al_is_sym(al_head(e)) &&
      al_has(lvsigs, al_head(e)))) {
      return xal_t12_check_calls(al_tail(nodes), lvsigs, tyof, tparams);
    } else {
      const auto sig = al_get(lvsigs, al_head(e));
      const auto msg = xal_t12_check_call_lvs(
        al_head(sig),
        al_tail(sig),
        al_tail(e),
        al_head(e),
        tyof,
        tparams
      );
      if (al_is_null(msg)) {
        return xal_t12_check_calls(al_tail(nodes), lvsigs, tyof, tparams);
      } else {
        return al_narrow<std::optional<std::string>>(msg);
      }
    }
  }
}

/// Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
/// raw-positional-write checks.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_type_env(AlVal names, AlVal types, std::unordered_map<AlVal, AlVal> acc) {
  if ((!al_is_pair(names)) || (!al_is_pair(types))) {
    return acc;
  } else {
    return xal_t12_type_env(
      al_tail(names),
      al_tail(types),
      al_if(al_is_null(al_head(types)), [&]() { return acc; }, [&]() { return al_put(acc, al_head(names), al_head(types)); })
    );
  }
}

/// Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
/// union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
// local
[[nodiscard]] AlVal xal_t12_sym_entry(AlVal ty, std::unordered_map<AlVal, AlVal> amap, AlVal tmap) {
  const auto al = xal_t12_lookup_alias(ty, amap, tmap);
  const auto eff = al_if(((!al_is_null(al)) && al_eq(al_head(al), al_sym("symset"))), [&]() { return al_tail(al); }, [&]() { return ty; });
  const auto k = xal_t12_symset_kind(eff);
  if (!al_is_null(k)) {
    return std::vector<AlVal>{true, xal_t12_symset_members(k), nullptr};
  } else if (al_is_sym(ty) &&
    (!al_is_null(ty)) &&
    al_truthy([&]() -> AlVal {
      const auto s = xal_unbang_type_str(ty);
      return (al_equal(s, "sym") || al_equal(s, "symbol"));
    }())) {
    return std::vector<AlVal>{nullptr, nullptr, nullptr};
  } else {
    return nullptr;
  }
}

/// Builds the symbol-scrutinee environment the `case` audit consults.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_sym_env(AlVal names, AlVal types, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> acc) {
  if ((!al_is_pair(names)) || (!al_is_pair(types))) {
    return acc;
  } else {
    const auto e = xal_t12_sym_entry(al_head(types), amap, tmap);
    return xal_t12_sym_env(
      al_tail(names),
      al_tail(types),
      amap,
      tmap,
      al_if(al_is_null(e), [&]() { return acc; }, [&]() { return al_put(acc, al_head(names), e); })
    );
  }
}

/// Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_decl_env(AlVal names, AlVal types, std::unordered_map<AlVal, AlVal> acc) {
  if ((!al_is_pair(names)) || (!al_is_pair(types))) {
    return acc;
  } else {
    return xal_t12_decl_env(
      al_tail(names),
      al_tail(types),
      al_if((al_is_sym(al_head(types)) && (!al_is_null(al_head(types)))), [&]() { return al_put(acc, al_head(names), al_head(types)); }, [&]() { return acc; })
    );
  }
}

/// Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_contract_forms(AlSym kw, AlVal xs, std::vector<AlVal> acc) {
  if (!al_is_pair(xs)) {
    return al_reverse(acc);
  } else {
    return xal_t12_contract_forms(kw, al_tail(xs), al_cons(al_list(kw, al_head(xs)), acc));
  }
}

/// Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
/// the raw positional write guard, and static call-site length agreement.
// local
[[nodiscard]] std::optional<std::string> xal_t12_body_audits(AlVal bforms, std::vector<AlVal> nodes, std::unordered_map<AlVal, AlVal> symof, std::unordered_map<AlVal, AlVal> tyof, std::unordered_map<AlVal, bool> decls, std::unordered_map<AlVal, AlVal> lvsigs, AlVal tparams, std::unordered_map<AlVal, AlVal> denv) {
  const auto m1 = xal_t12_check_cases_list(bforms, symof);
  if (!al_is_null(m1)) {
    return al_narrow<std::optional<std::string>>(m1);
  } else {
    const auto m2 = xal_t12_check_vec_set(nodes, denv, decls);
    if (!al_is_null(m2)) {
      return al_narrow<std::optional<std::string>>(m2);
    } else {
      return xal_t12_check_calls(nodes, lvsigs, tyof, tparams);
    }
  }
}

/// Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
/// types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_defun(AlVal f, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs, std::unordered_map<AlVal, bool> decls, std::unordered_map<AlVal, AlVal> lvsigs) {
  const auto hres = xal_parse_defun_header_checked(al_head(al_tail(f)));
  const auto praw = al_nth(int64_t{2}, f);
  if (al_is_null(al_head(hres)) || (!al_truthy(xal_proper_list_p(praw)))) {
    return std::pair<bool, AlVal>{true, f};
  } else {
    const auto hr = al_tail(hres);
    const auto tparams = al_at_c<1>(hr);
    const auto sig = xal_mod_split_defun_sig(al_tail(al_tail(al_tail(f))));
    const auto hasret = al_at_c<0>(sig);
    const auto rawret = al_at_c<1>(sig);
    const auto hascap = al_at_c<2>(sig);
    const auto rawcap = al_at_c<3>(sig);
    const auto bforms = al_at_c<4>(sig);
    const auto pinfo = xal_parse_param_list_with(praw, true);
    if (al_is_null(al_head(pinfo))) {
      return std::pair<bool, AlVal>{true, f};
    } else {
      const auto info = al_tail(pinfo);
      const auto names = al_at_c<0>(info);
      const auto types = al_at_c<1>(info);
      const auto has_cmp = xal_t21c_sig_has_compound_p(
        types,
        al_if(al_truthy(hasret), [&]() { return rawret; }, [&]() { return nullptr; })
      );
      const auto shape_msg = [&]() -> AlVal {
        if (al_truthy(has_cmp)) {
          return nullptr;
        } else {
          return xal_t12_check_len_shapes(
            types,
            al_if(al_truthy(hasret), [&]() { return rawret; }, [&]() { return nullptr; }),
            tparams
          );
        }
      }();
      if (!al_is_null(shape_msg)) {
        return xal_t12_err(shape_msg);
      } else {
        return xal_t12_rw_defun_in(
          f,
          hr,
          praw,
          tparams,
          al_truthy(hasret),
          rawret,
          al_truthy(hascap),
          rawcap,
          bforms,
          names,
          types,
          amap,
          tmap,
          srefs,
          crefs,
          decls,
          lvsigs
        );
      }
    }
  }
}

/// Second half of the function rewrite: fact generation, body audits and reassembly.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_rw_defun_in(AlVal f, AlVal hr, AlVal praw, AlVal tparams, bool hasret, AlVal rawret, bool hascap, AlVal rawcap, AlVal bforms, AlVal names, AlVal types, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs, std::unordered_map<AlVal, bool> decls, std::unordered_map<AlVal, AlVal> lvsigs) {
  const auto lvr = [&]() -> AlVal {
    if (al_truthy(xal_t21c_sig_has_compound_p(
      types,
      al_if(hasret, [&]() { return rawret; }, [&]() { return nullptr; })
    ))) {
      return xal_t21c_vlen_sig_facts(
        names,
        types,
        al_if(hasret, [&]() { return rawret; }, [&]() { return nullptr; }),
        tparams,
        al_str(al_at_c<0>(hr))
      );
    } else {
      return xal_t12_lenvar_loop(
        tparams,
        names,
        types,
        al_if(hasret, [&]() { return rawret; }, [&]() { return nullptr; }),
        tparams,
        {},
        {}
      );
    }
  }();
  const auto pr = xal_t12_rw_params(praw, amap, tmap, srefs, {}, {});
  const auto rr = xal_t12_rw_ret(
    al_if(hasret, [&]() { return rawret; }, [&]() { return nullptr; }),
    amap,
    tmap,
    srefs
  );
  if (al_is_null(al_head(lvr))) {
    return lvr;
  } else if (al_is_null(al_head(pr))) {
    return pr;
  } else if (al_is_null(al_at_c<0>(rr))) {
    return xal_t12_err(al_at_c<1>(rr));
  } else {
    const auto scope = xal_t12_scope_info(bforms);
    const auto counts = al_head(scope);
    const auto als = al_tail(scope);
    const auto pset = xal_t12_drop_shadowed(
      al_map_keys(counts),
      xal_t12_syms_loop(al_list(names), AlMap{}),
      counts
    );
    const auto nodes = xal_t12_body_nodes(bforms);
    const auto tyof = xal_t12_scope_env(xal_t12_type_env(names, types, {}), counts, als, int64_t{4});
    const auto denv = xal_t12_scope_env(xal_t12_decl_env(names, types, {}), counts, als, int64_t{4});
    const auto symof = xal_t12_scope_env(
      xal_t12_sym_env(names, types, amap, tmap, {}),
      counts,
      als,
      int64_t{4}
    );
    const auto audit = xal_t12_body_audits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv);
    const auto ctor = al_if(al_is_null(audit), [&]() { return xal_t12_collect_ctor_ens(nodes, crefs, pset, {}); }, [&]() { return al_cons(true, nullptr); });
    if (!al_is_null(audit)) {
      return xal_t12_err((*audit));
    } else if (al_is_null(al_head(ctor))) {
      return ctor;
    } else {
      const auto pure_p = xal_t12_pure_p(hascap, rawcap);
      const auto reqs = al_if(al_truthy(pure_p), [&]() { return xal_append_fast(al_tail(al_tail(pr)), al_head(al_tail(lvr))); }, [&]() { return nullptr; });
      const auto ens = xal_append_fast(
        al_if(al_is_null(al_at_c<2>(rr)), [&]() { return nullptr; }, [&]() { return al_list(al_at_c<2>(rr)); }),
        xal_append_fast(al_tail(al_tail(lvr)), al_tail(ctor))
      );
      const auto cforms = xal_append_fast(
        xal_t12_contract_forms(al_sym("requires"), reqs, {}),
        xal_t12_contract_forms(al_sym("ensures"), ens, {})
      );
      const auto tail = xal_append_fast(cforms, bforms);
      const auto withcap = al_if(hascap, [&]() { return al_cons(rawcap, tail); }, [&]() { return tail; });
      const auto nrest = al_if(hasret, [&]() { return al_cons(al_sym("->"), al_cons(al_at_c<1>(rr), withcap)); }, [&]() { return withcap; });
      return std::pair<bool, AlVal>{true, al_cons(al_head(f), al_cons(al_head(al_tail(f)), al_cons(al_head(al_tail(pr)), nrest)))};
    }
  }
}

/// `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
/// `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
/// may not shadow a declared type name.
// local
[[nodiscard]] AlVal xal_t12_add_alias_names(AlVal forms, AlVal tmap) {
  if (!al_is_pair(forms)) {
    return tmap;
  } else {
    const auto f = al_head(forms);
    if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) >= int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      (!al_is_null(al_head(al_tail(f)))) &&
      (!(al_eq(al_head(al_tail(f)), true)))) {
      return xal_t12_add_alias_names(al_tail(forms), al_put(tmap, al_head(al_tail(f)), int64_t{0}));
    } else {
      return xal_t12_add_alias_names(al_tail(forms), tmap);
    }
  }
}

/// Collects the names of every declared `struct` and `data` type, whose values may only be built
/// through their generated constructors.
// local
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_collect_decls(AlVal forms, std::unordered_map<AlVal, bool> acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    const auto hn = xal_t12_head_name(f);
    if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data")) &&
      (xal_proper_list_len(f) >= int64_t{2})) {
      const auto hdr = xal_parse_type_header(al_head(al_tail(f)));
      return xal_t12_collect_decls(
        al_tail(forms),
        al_if(al_is_null(hdr), [&]() { return acc; }, [&]() { return al_put(acc, al_at_c<0>(hdr), true); })
      );
    } else {
      return xal_t12_collect_decls(al_tail(forms), acc);
    }
  }
}

/// Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
/// no length variable), paired with the distinct length variables the signature binds.
// local
[[nodiscard]] std::pair<AlVal, AlVal> xal_t12_sig_descs(AlVal types, AlVal tparams, std::vector<AlVal> acc, std::vector<AlVal> lvs) {
  if (!al_is_pair(types)) {
    return std::pair<AlVal, AlVal>{al_reverse(lvs), al_reverse(acc)};
  } else {
    const auto lv = xal_t12_type_lenvar(al_head(types), tparams);
    return xal_t12_sig_descs(
      al_tail(types),
      tparams,
      al_cons(al_if(al_is_null(lv), [&]() { return nullptr; }, [&]() { return al_cons(lv, (!(al_is_null(xal_t12_len_term(al_head(types), al_sym("x")))))); }), acc),
      al_if((al_is_null(lv) || (!(al_is_null(al_member(lv, lvs))))), [&]() { return lvs; }, [&]() { return al_cons(lv, lvs); })
    );
  }
}

/// Builds the table of length-indexed callee signatures the call-site agreement check consults.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_collect_lvsigs(AlVal forms, std::unordered_map<AlVal, AlVal> acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    if (!xal_t12_defun_form_p(f)) {
      return xal_t12_collect_lvsigs(al_tail(forms), acc);
    } else {
      const auto hres = xal_parse_defun_header_checked(al_head(al_tail(f)));
      const auto pinfo = al_if(al_truthy(xal_proper_list_p(al_nth(int64_t{2}, f))), [&]() { return xal_parse_param_list_with(al_nth(int64_t{2}, f), true); }, [&]() { return al_cons(nullptr, nullptr); });
      if (al_is_null(al_head(hres)) ||
        al_is_null(al_head(pinfo)) ||
        al_is_null(al_at_c<1>(al_tail(hres)))) {
        return xal_t12_collect_lvsigs(al_tail(forms), acc);
      } else {
        const auto hr = al_tail(hres);
        const auto sd = xal_t12_sig_descs(al_at_c<1>(al_tail(pinfo)), al_at_c<1>(hr), {}, {});
        return xal_t12_collect_lvsigs(
          al_tail(forms),
          al_if(al_is_null(al_head(sd)), [&]() { return acc; }, [&]() { return al_put(acc, al_at_c<0>(hr), sd); })
        );
      }
    }
  }
}

/// First rewriting pass: `struct` and `data` declarations, which must be known before any function
/// can reference their field invariants.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_pass_decls(AlVal forms, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::vector<AlVal> acc, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs) {
  if (!al_is_pair(forms)) {
    return std::pair<bool, AlVal>{true, std::vector<AlVal>{al_reverse(acc), srefs, crefs}};
  } else {
    const auto f = al_head(forms);
    const auto hn = xal_t12_head_name(f);
    if ((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
      (xal_proper_list_len(f) >= int64_t{2})) {
      const auto r = xal_t12_rw_struct(f, amap, tmap, srefs, crefs);
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t12_pass_decls(
          al_tail(forms),
          amap,
          tmap,
          al_cons(al_at_c<0>(al_tail(r)), acc),
          al_at_c<1>(al_tail(r)),
          al_at_c<2>(al_tail(r))
        );
      }
    } else if (al_equal(hn, "data") && (xal_proper_list_len(f) >= int64_t{2})) {
      const auto r = xal_t12_rw_data(f, amap, tmap, crefs);
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t12_pass_decls(
          al_tail(forms),
          amap,
          tmap,
          al_cons(al_head(al_tail(r)), acc),
          srefs,
          al_tail(al_tail(r))
        );
      }
    } else {
      return xal_t12_pass_decls(al_tail(forms), amap, tmap, al_cons(f, acc), srefs, crefs);
    }
  }
}

/// Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
/// `(type ...)` alias forms, which have no meaning left once their targets are inlined.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t12_pass_defuns(AlVal forms, std::unordered_map<AlVal, AlVal> amap, AlVal tmap, std::unordered_map<AlVal, AlVal> srefs, std::unordered_map<AlVal, AlVal> crefs, std::unordered_map<AlVal, bool> decls, std::unordered_map<AlVal, AlVal> lvsigs, std::vector<AlVal> acc) {
  if (!al_is_pair(forms)) {
    return std::pair<bool, AlVal>{true, al_reverse(acc)};
  } else {
    const auto f = al_head(forms);
    if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      al_has(amap, al_head(al_tail(f))) &&
      al_eq(al_head(al_get(amap, al_head(al_tail(f)))), al_sym("refine"))) {
      const auto r = xal_t12_rw_field_type(al_head(al_tail(f)), amap, tmap);
      if (al_is_null(al_at_c<0>(r))) {
        return xal_t12_err(al_at_c<1>(r));
      } else {
        return xal_t12_pass_defuns(
          al_tail(forms),
          amap,
          tmap,
          srefs,
          crefs,
          decls,
          lvsigs,
          al_cons(al_list(
            al_sym("type"),
            al_head(al_tail(f)),
            xal_t14_ref_type(al_at_c<1>(r), al_at_c<2>(r), al_at_c<3>(r))
          ), acc)
        );
      }
    } else if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_is_sym(al_head(al_tail(f))) &&
      al_has(amap, al_head(al_tail(f))) &&
      al_eq(al_head(al_get(amap, al_head(al_tail(f)))), al_sym("ctr"))) {
      const auto cr = xal_t18_rw_container(
        al_tail(al_get(amap, al_head(al_tail(f)))),
        al_sym("__xal_a"),
        amap,
        tmap
      );
      if (al_eq(al_at_c<0>(cr), al_sym("ok"))) {
        return xal_t12_pass_defuns(
          al_tail(forms),
          amap,
          tmap,
          srefs,
          crefs,
          decls,
          lvsigs,
          al_cons(al_list(al_sym("type"), al_head(al_tail(f)), al_at_c<1>(cr)), acc)
        );
      } else {
        return xal_t12_err(al_at_c<1>(cr));
      }
    } else if (xal_t12_defun_form_p(f)) {
      const auto r = xal_t12_rw_defun(f, amap, tmap, srefs, crefs, decls, lvsigs);
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t12_pass_defuns(
          al_tail(forms),
          amap,
          tmap,
          srefs,
          crefs,
          decls,
          lvsigs,
          al_cons(al_tail(r), acc)
        );
      }
    } else {
      return xal_t12_pass_defuns(
        al_tail(forms),
        amap,
        tmap,
        srefs,
        crefs,
        decls,
        lvsigs,
        al_cons(f, acc)
      );
    }
  }
}

/// Rejects a singleton symbol literal left in a container, map, option or any other nested type
/// position, where nothing can discharge its membership fact.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_nested(AlVal forms) {
  if (!al_is_pair(forms)) {
    return std::nullopt;
  } else {
    const auto f = al_head(forms);
    if (al_equal(xal_t12_head_name(f), "type") &&
      (xal_proper_list_len(f) == int64_t{3}) &&
      al_truthy(xal_t12_nested_symlit_p(al_nth(int64_t{2}, f), true))) {
      return al_cat("Type error: singleton symbol type is only valid in parameter, return, field and ", "alias positions, not nested in ", al_format_sexp(al_nth(int64_t{2}, f)));
    } else {
      return xal_t12_check_nested(al_tail(forms));
    }
  }
}

/// Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
/// pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
/// the extractor only ever sees syntax it already models.
[[nodiscard]] std::pair<bool, AlVal> xal_t12_desugar_forms(AlVal forms) {
  const auto tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, AlMap{}));
  return xal_let_ok(
    (amap0(xal_t12_collect_aliases(forms, tmap, {})))(),
    [&]() -> AlVal {
      const auto amap = xal_t12_forward_aliases(forms, amap0, int64_t{8});
      const auto nested = xal_t12_check_nested(forms);
      const auto cyc = xal_t12_validate_aliases(al_map_keys(amap), amap, tmap);
      const auto hyg = al_if(al_is_null(nested), [&]() { return xal_t12_check_binders(forms, tmap, xal_t12_collect_blocked(forms, {})); }, [&]() { return nullptr; });
      const auto pre = [&]() -> AlVal {
        if (!al_is_null(nested)) {
          return nested;
        } else if (!al_is_null(cyc)) {
          return cyc;
        } else {
          return hyg;
        }
      }();
      if (!al_is_null(pre)) {
        return xal_t12_err(pre);
      } else {
        return xal_let_ok(
          (d1(xal_t12_pass_decls(forms, xal_t21a_with_ntrefs(forms, amap, tmap), tmap, {}, {}, {})))(),
          [&]() -> AlVal {
            const auto forms1 = al_at_c<0>(d1);
            const auto srefs = al_at_c<1>(d1);
            const auto crefs = al_at_c<2>(d1);
            return xal_t12_pass_defuns(
              forms1,
              amap,
              tmap,
              srefs,
              crefs,
              xal_t12_collect_decls(forms1, {}),
              xal_t12_collect_lvsigs(forms1, {}),
              {}
            );
          }()
        );
      }
    }()
  );
}

/// Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
/// bound to when there is one, which is what makes an alias resolvable.
// local
[[nodiscard]] std::pair<AlVal, AlVal> xal_t12_let_binders(AlVal binds, std::unordered_map<AlVal, int64_t> counts, std::unordered_map<AlVal, AlVal> als) {
  if (!al_is_pair(binds)) {
    return std::pair<AlVal, AlVal>{counts, als};
  } else {
    const auto b = al_head(binds);
    const auto lp = al_if((al_is_pair(b) && (xal_proper_list_len(b) == int64_t{2})), [&]() { return xal_let_lhs_parts(al_head(b)); }, [&]() { return nullptr; });
    if (al_is_null(lp)) {
      return xal_t12_let_binders(
        al_tail(binds),
        al_if(al_is_pair(b), [&]() { return xal_t12_bump(counts, xal_let_lhs_sym(al_head(b))); }, [&]() { return counts; }),
        als
      );
    } else {
      const auto v = al_at_c<0>(lp);
      const auto rhs = al_head(al_tail(b));
      return xal_t12_let_binders(
        al_tail(binds),
        xal_t12_bump(counts, v),
        al_if((al_is_sym(rhs) && (!al_is_null(rhs)) && (!(al_eq(rhs, true)))), [&]() { return al_put(als, v, rhs); }, [&]() { return als; })
      );
    }
  }
}

/// Counts one more lexical binding of a name; a name bound more than once never yields an alias.
// local
[[nodiscard]] std::unordered_map<AlVal, int64_t> xal_t12_bump(std::unordered_map<AlVal, int64_t> counts, AlVal v) {
  if (!(al_is_sym(v) && (!al_is_null(v)) && (!(al_eq(v, true))))) {
    return counts;
  } else {
    return al_put(counts, v, al_fx_add(int64_t{1}, al_map_get_or(counts, v, int64_t{0})));
  }
}

/// Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
/// list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
// local
[[nodiscard]] std::unordered_map<AlVal, int64_t> xal_t12_bump_all(AlVal e, std::unordered_map<AlVal, int64_t> counts) {
  return xal_t12_bump_keys(al_map_keys(xal_t12_syms_loop(al_list(e), AlMap{})), counts);
}

/// Folds a collected symbol set into the shadowing counts.
// local
[[nodiscard]] std::unordered_map<AlVal, int64_t> xal_t12_bump_keys(AlVal ks, std::unordered_map<AlVal, int64_t> counts) {
  if (!al_is_pair(ks)) {
    return counts;
  } else {
    return xal_t12_bump_keys(al_tail(ks), xal_t12_bump(counts, al_head(ks)));
  }
}

/// Walks a body recording every lexically bound name and every single-binding `let` alias of a
/// bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
/// name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
// local
[[nodiscard]] std::pair<AlVal, AlVal> xal_t12_scope_loop(std::vector<AlVal> stk, std::unordered_map<AlVal, int64_t> counts, std::unordered_map<AlVal, AlVal> als) {
  if (al_list_empty(stk)) {
    return std::pair<AlVal, AlVal>{counts, als};
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (!al_is_pair(e)) {
      return xal_t12_scope_loop(rem, counts, als);
    } else if (!al_truthy(xal_proper_list_p(e))) {
      return xal_t12_scope_loop(al_cons(al_head(e), al_cons(al_tail(e), rem)), counts, als);
    } else if (al_is_sym(al_head(e)) &&
      (xal_proper_list_len(e) >= int64_t{2}) &&
      (al_eq(al_head(e), al_sym("let")) ||
        al_eq(al_head(e), al_sym("let*")) ||
        al_eq(al_head(e), al_sym("par-let"))) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto r = xal_t12_let_binders(al_head(al_tail(e)), counts, als);
      return xal_t12_scope_loop(xal_rev_append(al_tail(e), rem), al_head(r), al_tail(r));
    } else if (al_is_sym(al_head(e)) &&
      (xal_proper_list_len(e) >= int64_t{2}) &&
      (al_eq(al_head(e), al_sym("bind")) ||
        al_eq(al_head(e), al_sym("mv-let")) ||
        al_eq(al_head(e), al_sym("lambda")))) {
      return xal_t12_scope_loop(
        xal_rev_append(al_tail(al_tail(e)), rem),
        xal_t12_bump_all(al_head(al_tail(e)), counts),
        als
      );
    } else if (xal_t12_match_form_p(e)) {
      return xal_t12_scope_loop(
        xal_rev_append(al_tail(al_tail(e)), al_cons(al_head(al_tail(e)), rem)),
        xal_t12_bump_all(xal_t12_match_pats(al_tail(al_tail(e)), {}), counts),
        als
      );
    } else {
      return xal_t12_scope_loop(
        al_if(al_is_pair(al_head(e)), [&]() { return al_cons(al_head(e), xal_rev_append(al_tail(e), rem)); }, [&]() { return xal_rev_append(al_tail(e), rem); }),
        counts,
        als
      );
    }
  }
}

/// Collects every `match` clause pattern of one form, for the shadowing count.
// local
[[nodiscard]] std::vector<AlVal> xal_t12_match_pats(AlVal cls, std::vector<AlVal> acc) {
  if (!al_is_pair(cls)) {
    return al_reverse(acc);
  } else {
    const auto sr = xal_split_match_clause(al_head(cls));
    return xal_t12_match_pats(
      al_tail(cls),
      al_if(al_truthy(al_at_c<0>(sr)), [&]() { return al_cons(al_at_c<1>(sr), acc); }, [&]() { return acc; })
    );
  }
}

/// Scope summary of one function body.
// local
[[nodiscard]] std::pair<AlVal, AlVal> xal_t12_scope_info(AlVal body) {
  return xal_t12_scope_loop(std::vector<AlVal>{body}, {}, {});
}

/// Drops every shadowed name from an environment: inside the body that name no longer denotes the
/// parameter, so no fact about the parameter may be attached to it.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_drop_shadowed(AlVal ks, std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, int64_t> counts) {
  if (!al_is_pair(ks)) {
    return env;
  } else {
    return xal_t12_drop_shadowed(
      al_tail(ks),
      al_if(al_has(counts, al_head(ks)), [&]() { return al_del(env, al_head(ks)); }, [&]() { return env; }),
      counts
    );
  }
}

/// Extends an environment with the `let` aliases that resolve to an entry already in it, so a
/// `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_add_aliases(AlVal ks, std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, AlVal> als, std::unordered_map<AlVal, int64_t> counts) {
  if (!al_is_pair(ks)) {
    return env;
  } else {
    const auto k = al_head(ks);
    const auto src = al_get(als, k);
    return xal_t12_add_aliases(
      al_tail(ks),
      al_if(((al_map_get_or(counts, k, int64_t{0}) == int64_t{1}) && al_has(env, src)), [&]() { return al_put(env, k, al_get(env, src)); }, [&]() { return env; }),
      als,
      counts
    );
  }
}

/// Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_scope_env(std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, int64_t> counts, std::unordered_map<AlVal, AlVal> als, int64_t n) {
  const auto e0 = xal_t12_drop_shadowed(al_map_keys(counts), env, counts);
  return xal_t12_scope_env_loop(e0, als, counts, n);
}

/// Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too.
// local
[[nodiscard]] std::unordered_map<AlVal, AlVal> xal_t12_scope_env_loop(std::unordered_map<AlVal, AlVal> env, std::unordered_map<AlVal, AlVal> als, std::unordered_map<AlVal, int64_t> counts, int64_t n) {
  if (n <= int64_t{0}) {
    return env;
  } else {
    return xal_t12_scope_env_loop(
      xal_t12_add_aliases(al_map_keys(als), env, als, counts),
      als,
      counts,
      al_fx_sub(n, int64_t{1})
    );
  }
}

/// Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
/// `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
// local
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_collect_blocked(AlVal forms, std::unordered_map<AlVal, bool> acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    const auto hn = xal_t12_head_name(f);
    if (!((xal_proper_list_len(f) >= int64_t{2}) &&
      (al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data")))) {
      return xal_t12_collect_blocked(al_tail(forms), acc);
    } else {
      const auto hdr = xal_parse_type_header(al_head(al_tail(f)));
      const auto a1 = al_if(al_is_null(hdr), [&]() { return acc; }, [&]() { return al_put(acc, al_at_c<0>(hdr), true); });
      return xal_t12_collect_blocked(
        al_tail(forms),
        al_if(al_equal(hn, "data"), [&]() { return xal_t12_add_variant_names(al_tail(al_tail(f)), a1); }, [&]() { return a1; })
      );
    }
  }
}

/// Adds every `data` variant name to the blocked-binder set.
// local
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_add_variant_names(AlVal vs, std::unordered_map<AlVal, bool> acc) {
  if (!al_is_pair(vs)) {
    return acc;
  } else {
    const auto v = al_head(vs);
    return xal_t12_add_variant_names(
      al_tail(vs),
      [&]() -> AlVal {
        if (al_is_sym(v) && (!al_is_null(v)) && (!(al_eq(v, true)))) {
          return al_put(acc, v, true);
        } else if (al_is_pair(v) && al_is_sym(al_head(v)) && (!al_is_null(al_head(v)))) {
          return al_put(acc, al_head(v), true);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
/// `self` is the enclosing alias name, the one name a binder is allowed to shadow.
// local
[[nodiscard]] std::optional<std::string> xal_t12_binder_scan(std::vector<AlVal> stk, AlVal tmap, std::unordered_map<AlVal, bool> blocked, AlVal self) {
  if (al_list_empty(stk)) {
    return std::nullopt;
  } else {
    const auto e = al_head(stk);
    const auto rem = al_tail(stk);
    if (!al_is_pair(e)) {
      return xal_t12_binder_scan(rem, tmap, blocked, self);
    } else if (!al_truthy(xal_proper_list_p(e))) {
      return xal_t12_binder_scan(al_cons(al_head(e), al_cons(al_tail(e), rem)), tmap, blocked, self);
    } else if (al_truthy(xal_t12_refine_form_p(e, tmap))) {
      const auto msg = xal_t12_binder_scan_one(e, tmap, blocked, self);
      if (al_is_null(msg)) {
        return xal_t12_binder_scan(rem, tmap, blocked, self);
      } else {
        return al_narrow<std::optional<std::string>>(msg);
      }
    } else {
      return xal_t12_binder_scan(xal_rev_append(e, rem), tmap, blocked, self);
    }
  }
}

/// Hygiene and cap verdict for one refinement shape.
// local
[[nodiscard]] std::optional<std::string> xal_t12_binder_scan_one(AlVal e, [[maybe_unused]] AlVal tmap, std::unordered_map<AlVal, bool> blocked, AlVal self) {
  const auto hyg = xal_t12_binder_hygiene_error(al_head(al_tail(e)), blocked, self);
  const auto cap = xal_t12_pred_cap_error(e);
  if (al_is_null(hyg)) {
    return cap;
  } else {
    return hyg;
  }
}

/// Checks every alias target and every struct or ADT field of the program for binder hygiene and
/// the shared predicate cap, before any rewriting happens.
// local
[[nodiscard]] std::optional<std::string> xal_t12_check_binders(AlVal forms, AlVal tmap, std::unordered_map<AlVal, bool> blocked) {
  if (!al_is_pair(forms)) {
    return std::nullopt;
  } else {
    const auto f = al_head(forms);
    const auto hn = xal_t12_head_name(f);
    const auto self = [&]() -> AlVal {
      if (al_equal(hn, "type") &&
        (xal_proper_list_len(f) >= int64_t{3}) &&
        al_is_sym(al_head(al_tail(f)))) {
        return al_head(al_tail(f));
      } else {
        return nullptr;
      }
    }();
    const auto msg = [&]() -> AlVal {
      if ((!al_is_null(self)) ||
        al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data")) {
        return xal_t12_binder_scan(std::vector<AlVal>{al_tail(al_tail(f))}, tmap, blocked, self);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(msg)) {
      return xal_t12_check_binders(al_tail(forms), tmap, blocked);
    } else {
      return msg;
    }
  }
}

/// Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
/// the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
/// the main pass reports them.
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_ctor_ref_names(AlVal forms) {
  const auto tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, AlMap{}));
  const auto ar = xal_t12_collect_aliases(forms, tmap, {});
  if (al_is_null(al_head(ar))) {
    return {};
  } else {
    const auto d1 = xal_t12_pass_decls(
      forms,
      xal_t21a_with_ntrefs(
        forms,
        xal_t12_forward_aliases(forms, al_tail(ar), int64_t{8}),
        tmap
      ),
      tmap,
      {},
      {},
      {}
    );
    if (al_is_null(al_head(d1))) {
      return {};
    } else {
      return xal_t12_keys_set(al_map_keys(al_at_c<2>(al_tail(d1))), {});
    }
  }
}

/// Folds a key list into a name set.
// local
[[nodiscard]] std::unordered_map<AlVal, bool> xal_t12_keys_set(std::vector<AlVal> ks, std::unordered_map<AlVal, bool> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    return xal_t12_keys_set(al_tail(ks), al_put(acc, al_head(ks), true));
  }
}

