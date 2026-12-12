// [Alien pure view (cpp) | 52 fns, 0 structs | 48 effectful]
// effects: sys-exec=9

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
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline AlVal al_print(const AlVal&) { return nullptr; }
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }

[[nodiscard]] AlVal xao_st_w2c_type_decls(auto laws, auto tmp_dir);
[[nodiscard]] AlVal xao_st_w2c_gen_headers(auto laws, auto tmp_dir);
[[nodiscard]] AlVal xao_st_w2c_containers(auto laws, auto tmp_dir);
[[nodiscard]] AlVal xao_st_w2c_stdlib_helpers(auto laws, auto tmp_dir);
[[nodiscard]] AlVal xao_st_n07_unresolved(auto laws, auto tmp_dir, auto rel_root, auto empty_dir, auto body_src);
[[nodiscard]] AlVal xao_st_n07_dotted(auto laws, auto tmp_dir, auto rel_root, auto lib1, auto lib2, auto empty_dir, auto body_src);
[[nodiscard]] AlVal xao_st_n07_as_only(auto laws, auto tmp_dir, auto rel_root, auto empty_dir, auto body_src);
[[nodiscard]] AlVal xao_st_n07_cli_lib_dir(auto laws, auto tmp_dir, auto lib1, auto lib2);
[[nodiscard]] AlVal xao_st_t7_values_bind(auto laws, auto tmp_dir, auto lmap, auto iv_n);
[[nodiscard]] AlVal xao_st_t7_nullable(auto laws, auto tmp_dir, auto tp_a);
[[nodiscard]] AlVal xao_st_t7_typed_lambda(auto laws, auto tmp_dir, auto ep_e, auto lmap, auto iv_n);
[[nodiscard]] AlVal xao_st_t7_effect_headers(auto laws, auto tmp_dir, auto tp_a, auto ep_e);
[[nodiscard]] AlVal xao_st_t7_future_tuple(auto laws, auto tmp_dir);
[[nodiscard]] AlVal xao_st_t7_audit_regressions(auto laws, auto tmp_dir, auto ep_e);
[[nodiscard]] AlVal xao_st_kept_guarded(auto name, auto src, auto dir, auto laws);

/// Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
// effects: !io
[[nodiscard]] AlVal xao_st_report(auto name, auto ok, auto detail) {
  (void)(al_print(al_cat((al_truthy(ok) ? "[PASS] " : "[FAIL] "), name, al_if((al_len(detail) == int64_t{0}), [&]() { return ""; }, [&]() { return al_cat(" -- ", detail); }))));
  return ok;
}

/// Self-test assertion verifying an expression optimizes to expected output with a verified proof.
// effects: !io
[[nodiscard]] AlVal xao_st_check_opt(auto name, auto expr, auto expected, auto laws) {
  const auto [opt, steps, ok] = xao_optimize_expr(expr, laws, int64_t{4}, int64_t{250});
  const auto pass = al_and(ok, [&]() -> AlVal { return al_equal(opt, expected); });
  return xao_st_report(
    name,
    pass,
    al_cat(al_format_sexp(expr), " => ", al_format_sexp(opt), " (expected ", al_format_sexp(expected), ", steps=", al_str(xao_proper_list_len(steps)), ", verified=", (al_truthy(ok) ? "t" : "nil"), ")")
  );
}

/// Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_custom_laws(auto base_laws, auto tmp_dir) {
  const auto lpath = xao_path_join(tmp_dir, "custom-laws.aln");
  const auto lsrc = al_cat("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n", "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n", "(law comb-zero (x) (comb x zero) x)\n");
  (void)(al_write_file(lpath, lsrc));
  const auto lres = xao_load_laws_file(lpath);
  if (al_is_null(al_head(lres))) {
    return xao_st_report("custom-laws-load", nullptr, al_tail(lres));
  } else {
    const auto merged = xao_append_fast(base_laws, al_tail(lres));
    const auto ok1 = xao_st_check_opt(
      "custom-law-dir",
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("n"), int64_t{5})),
        sexp(al_sym("+"), sexp(al_sym("sq"), al_sym("n")), sexp(al_sym("sq"), al_sym("n")))
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("n"), int64_t{5})),
        sexp(al_sym("fxshl"), sexp(al_sym("sq"), al_sym("n")), int64_t{1})
      ),
      merged
    );
    const auto ok2 = xao_st_check_opt(
      "custom-law-bidi",
      sexp(al_sym("comb"), sexp(al_sym("comb"), al_sym("a"), al_sym("zero")), al_sym("b")),
      sexp(al_sym("comb"), al_sym("a"), al_sym("b")),
      merged
    );
    const auto sh_res = xao_parse_law_forms(
      sexp(
        sexp(
          al_sym("law"),
          al_sym("add-zero-r"),
          sexp(al_sym("x")),
          sexp(al_sym("+"), al_sym("x"), int64_t{0}),
          int64_t{999}
        )
      )
    );
    const auto cf_res = xao_parse_law_forms(
      sexp(
        sexp(
          al_sym("law"),
          al_sym("const-fold"),
          sexp(al_sym("x")),
          sexp(al_sym("+"), al_sym("x"), int64_t{0}),
          int64_t{999}
        )
      )
    );
    const auto ok3 = xao_st_report(
      "custom-law-builtin-collision-rejected",
      (al_is_null(al_head(sh_res)) && al_is_null(al_head(cf_res))),
      "rejected custom laws colliding with add-zero-r / const-fold"
    );
    return al_and(ok1, [&]() -> AlVal { return al_and(ok2, [&]() -> AlVal { return ok3; }); });
  }
}

/// Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
// effects: !io
[[nodiscard]] AlVal xao_st_test_tampered(auto laws) {
  const auto r1 = xao_verify_rewrite(
    sexp(al_sym("+"), al_sym("a"), int64_t{0}),
    al_sym("b"),
    al_list(
      al_list(
        sexp(al_sym("+"), al_sym("a"), int64_t{0}),
        al_sym("b"),
        al_sym("add-zero-r"),
        al_sym("fwd")
      )
    ),
    laws
  );
  const auto r2 = xao_verify_rewrite(
    al_sym("a"),
    sexp(al_sym("+"), al_sym("a"), int64_t{0}),
    al_list(
      al_list(
        al_sym("a"),
        sexp(al_sym("+"), al_sym("a"), int64_t{0}),
        al_sym("add-zero-r"),
        al_sym("bwd")
      )
    ),
    laws
  );
  const auto r3 = xao_verify_rewrite(
    sexp(al_sym("*"), sexp(al_sym("print"), int64_t{1}), int64_t{0}),
    int64_t{0},
    al_list(
      al_list(
        sexp(al_sym("*"), sexp(al_sym("print"), int64_t{1}), int64_t{0}),
        int64_t{0},
        al_sym("mul-zero-r"),
        al_sym("fwd")
      )
    ),
    laws
  );
  const auto r4 = xao_verify_rewrite(
    sexp(al_sym("+"), int64_t{2}, int64_t{3}),
    int64_t{6},
    al_list(
      al_list(
        sexp(al_sym("+"), int64_t{2}, int64_t{3}),
        int64_t{6},
        al_sym("const-fold"),
        al_sym("fwd")
      )
    ),
    laws
  );
  const auto r5 = xao_verify_rewrite(
    sexp(al_sym("+"), sexp(al_sym("+"), al_sym("a"), int64_t{0}), int64_t{0}),
    al_sym("a"),
    al_list(
      al_list(
        sexp(al_sym("+"), al_sym("a"), int64_t{0}),
        al_sym("a"),
        al_sym("add-zero-r"),
        al_sym("fwd")
      )
    ),
    laws
  );
  const auto pass = (al_is_null(r1) && al_is_null(r2) && al_is_null(r3) && al_is_null(r4) && al_is_null(r5));
  return xao_st_report(
    "tampered-proof-rejection",
    pass,
    (al_truthy(pass) ? "all 5 tampered proofs rejected" : "FAILURE: a tampered proof was accepted!")
  );
}

/// Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
// effects: (!fs-ro !exec)
[[nodiscard]] AlVal xao_resolve_compiler() {
  const auto ex = al_sys_exec(al_list("/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""), "");
  const auto path = al_nth(int64_t{1}, ex);
  const auto sib = [&]() -> AlVal {
    if ((al_head(ex) == int64_t{0}) &&
      (al_len(path) > int64_t{0}) &&
      (al_at_c<0>(path) == int64_t{47})) {
      return xao_path_join(xao_dirname(path), "alien-compiler");
    } else {
      return nullptr;
    }
  }();
  if ((!al_is_null(sib)) && al_truthy(xao_executable_p(sib))) {
    return sib;
  } else if (al_truthy(xao_executable_p("build/alien-compiler"))) {
    return "build/alien-compiler";
  } else {
    return nullptr;
  }
}

/// Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xao_st_e2e_parity(auto laws, auto tmp_dir) {
  const auto comp = xao_resolve_compiler();
  if (al_is_null(comp)) {
    return xao_st_report("e2e-compile-parity", nullptr, "alien-compiler binary not found");
  } else {
    const auto orig_src_p = xao_path_join(tmp_dir, "original.aln");
    const auto opt_src_p = xao_path_join(tmp_dir, "optimized.aln");
    const auto orig_bin_p = xao_path_join(tmp_dir, "original.elf");
    const auto opt_bin_p = xao_path_join(tmp_dir, "optimized.elf");
    const auto prog_txt = al_cat("(defun calc (a b c)\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n\n", "(defun list-id (x y z)\n", "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n", "(defun keep-effect (x) !io\n", "  (progn (* (print x) 0) (fx* x 4)))\n\n", "(defun bigint-id-run ()\n", "  (let ((x 1152921504606846976))\n", "    (eq x (+ x 0))))\n\n", "(defun main () !io\n", "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n");
    const auto pres = xao_parse_lisp(prog_txt);
    if (al_is_null(al_head(pres))) {
      return xao_st_report("e2e-compile-parity", nullptr, al_tail(pres));
    } else {
      const auto [oforms, dcnt, rcnt, vcnt, onodes, nnodes] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
      const auto opt_txt = format_program(oforms);
      (void)(al_write_file(orig_src_p, prog_txt));
      (void)(al_write_file(opt_src_p, opt_txt));
      const auto c1 = al_sys_exec(al_list(
        comp,
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        orig_src_p,
        "--out-elf",
        orig_bin_p
      ), "");
      const auto c2 = al_sys_exec(al_list(
        comp,
        "--call",
        "xa-compile-air-m4b-elf-packed",
        "--aln-file-arg",
        opt_src_p,
        "--out-elf",
        opt_bin_p
      ), "");
      const auto rc1 = al_nth(int64_t{0}, c1);
      const auto rc2 = al_nth(int64_t{0}, c2);
      if ((!(rc1 == int64_t{0})) || (!(rc2 == int64_t{0}))) {
        return xao_st_report(
          "e2e-compile-parity",
          nullptr,
          al_cat("compile failed rc1=", al_str(rc1), " rc2=", al_str(rc2))
        );
      } else {
        const auto r1 = al_sys_exec(al_list(orig_bin_p, "--call", "main"), "");
        const auto r2 = al_sys_exec(al_list(opt_bin_p, "--call", "main"), "");
        const auto big1 = al_sys_exec(al_list(orig_bin_p, "--call", "bigint-id-run"), "");
        const auto big2 = al_sys_exec(al_list(opt_bin_p, "--call", "bigint-id-run"), "");
        const auto rrc1 = al_nth(int64_t{0}, r1);
        const auto rrc2 = al_nth(int64_t{0}, r2);
        const auto out1 = al_nth(int64_t{1}, r1);
        const auto out2 = al_nth(int64_t{1}, r2);
        const auto pass = ((rrc1 == int64_t{0}) &&
          (rrc2 == int64_t{0}) &&
          al_equal(out1, out2) &&
          (al_head(big1) == int64_t{0}) &&
          (al_head(big2) == int64_t{0}) &&
          al_equal(al_nth(int64_t{1}, big1), "nil\n") &&
          al_equal(big1, big2) &&
          (rcnt == int64_t{2}) &&
          (vcnt == int64_t{2}) &&
          (nnodes < onodes));
        return xao_st_report(
          "e2e-compile-parity",
          pass,
          al_cat("defuns=", al_str(dcnt), " rewritten=", al_str(rcnt), " verified=", al_str(vcnt), " nodes=", al_str(onodes), "->", al_str(nnodes), " parity=", (al_equal(out1, out2) ? "EXACT" : "MISMATCH"))
        );
      }
    }
  }
}

/// Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
// effects: !io
[[nodiscard]] AlVal xao_st_check_prog(auto name, auto src, auto expected_forms, auto laws) {
  const auto pres = xao_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return xao_st_report(name, nullptr, al_tail(pres));
  } else {
    const auto [oforms, dcnt, rcnt, vcnt, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto pass = (al_equal(oforms, expected_forms) && (rcnt == vcnt));
    return xao_st_report(
      name,
      pass,
      al_cat(format_program(oforms), " (expected ", format_program(expected_forms), ")")
    );
  }
}

/// Self-test assertion checking whole-program optimization and print-back text formatting.
// effects: !io
[[nodiscard]] AlVal xao_st_check_text(auto name, auto src, auto expected_text, auto laws) {
  const auto pres = xao_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return xao_st_report(name, nullptr, al_tail(pres));
  } else {
    const auto [oforms, dcnt, rcnt, vcnt, _on, _nn] = xao_optimize_program(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto out = xao_format_out(oforms);
    const auto pass = (al_equal(out, expected_text) && (rcnt == vcnt));
    return xao_st_report(name, pass, al_cat(out, " (expected ", expected_text, ")"));
  }
}

/// Run a table of kept-expression checks in order, printing every result even after a failure.
// local
// effects: !io
[[nodiscard]] bool xao_st_kept_list(std::vector<std::pair<std::string, AlVal>> cases, std::vector<std::vector<AlVal>> laws) {
  if (al_list_empty(cases)) {
    return true;
  } else {
    const auto ok = xao_st_check_opt(
      al_head(al_head(cases)),
      al_tail(al_head(cases)),
      al_tail(al_head(cases)),
      laws
    );
    const auto rest = xao_st_kept_list(al_tail(cases), laws);
    return (al_truthy(ok) && al_truthy(rest));
  }
}

/// Run a table of (name expr expected) expression checks in order, printing every result even after a failure.
// local
// effects: !io
[[nodiscard]] bool xao_st_opt_list(std::vector<std::vector<AlVal>> cases, std::vector<std::vector<AlVal>> laws) {
  if (al_list_empty(cases)) {
    return true;
  } else {
    const auto ok = xao_st_check_opt(
      al_nth(int64_t{0}, al_head(cases)),
      al_nth(int64_t{1}, al_head(cases)),
      al_nth(int64_t{2}, al_head(cases)),
      laws
    );
    const auto rest = xao_st_opt_list(al_tail(cases), laws);
    return (al_truthy(ok) && al_truthy(rest));
  }
}

/// Run a table of (name src expected-text) whole-program text checks in order.
// local
// effects: !io
[[nodiscard]] bool xao_st_text_list(std::vector<std::vector<std::string>> cases, std::vector<std::vector<AlVal>> laws) {
  if (al_list_empty(cases)) {
    return true;
  } else {
    const auto ok = xao_st_check_text(
      al_nth(int64_t{0}, al_head(cases)),
      al_nth(int64_t{1}, al_head(cases)),
      al_nth(int64_t{2}, al_head(cases)),
      laws
    );
    const auto rest = xao_st_text_list(al_tail(cases), laws);
    return (al_truthy(ok) && al_truthy(rest));
  }
}

/// Run a table of (name . src) guarded kept-program checks in order.
// local
// effects: (!io !fs-ro !try)
[[nodiscard]] bool xao_st_kept_guarded_list(std::vector<std::pair<std::string, std::string>> cases, std::string dir, std::vector<std::vector<AlVal>> laws) {
  if (al_list_empty(cases)) {
    return true;
  } else {
    const auto ok = xao_st_kept_guarded(al_head(al_head(cases)), al_tail(al_head(cases)), dir, laws);
    const auto rest = xao_st_kept_guarded_list(al_tail(cases), dir, laws);
    return (al_truthy(ok) && al_truthy(rest));
  }
}

/// Type expressions that are not refinements must come back intact, with an empty predicate slot.
// local
[[nodiscard]] bool xao_st_unsplit_type_p(auto ty) {
  return al_equal(xao_split_ret_refinement_with(ty, nullptr), al_cons(ty, nullptr));
}

/// f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
/// 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
// effects: !io
[[nodiscard]] AlVal xao_st_test_float_literals(auto laws) {
  return xao_st_text_list(
    std::vector<std::vector<std::string>>{
      al_list("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n"),
      al_list(
        "float-add-zero-neg0-kept",
        "(def f (u) (+ -0.0 0))",
        "(def f (u) (+ -0.0 0))\n"
      ),
      al_list("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n"),
      al_list("float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n"),
      al_list(
        "float-var-laws-kept",
        "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
        "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n"
      ),
      al_list(
        "float-signed-zero-distinct",
        "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
        "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n"
      ),
      al_list(
        "float-quoted-signed-zero",
        "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
        "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n"
      ),
      al_list(
        "float-if-same-and-int-fold",
        "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
        "(def f (c) (list 1.5 5))\n"
      ),
    },
    al_narrow<std::vector<std::vector<AlVal>>>(laws)
  );
}

/// Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
// effects: !io
[[nodiscard]] AlVal xao_st_test_soundness(auto laws) {
  return xao_all_pass(
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("unsound-not-not-kept", sexp(al_sym("not"), sexp(al_sym("not"), al_sym("x")))),
        al_cons("unsound-and-x-t-kept", sexp(al_sym("and"), al_sym("x"), true)),
        al_cons("unsound-or-x-nil-kept", sexp(al_sym("or"), al_sym("x"), nullptr)),
        al_cons("untyped-mul-zero-kept", sexp(al_sym("*"), al_sym("x"), int64_t{0})),
        al_cons("untyped-sub-self-kept", sexp(al_sym("-"), al_sym("x"), al_sym("x"))),
        al_cons("untyped-add-zero-kept", sexp(al_sym("+"), al_sym("x"), int64_t{0})),
        al_cons("untyped-mul-one-kept", sexp(al_sym("*"), al_sym("x"), int64_t{1})),
        al_cons("untyped-cancel-kept", sexp(al_sym("-"), sexp(al_sym("+"), al_sym("x"), al_sym("y")), al_sym("y"))),
        al_cons("partial-vec-ref-if-same", sexp(
          al_sym("if"),
          al_sym("c"),
          sexp(al_sym("vec-ref"), al_sym("v"), int64_t{0}),
          sexp(al_sym("vec-ref"), al_sym("v"), int64_t{0})
        )),
        al_cons("shadow-op-let", sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("fx*"),
              sexp(
                al_sym("lambda"),
                sexp(al_sym("a"), al_sym("b")),
                sexp(al_sym("+"), al_sym("a"), al_sym("b"))
              )
            )
          ),
          sexp(al_sym("fx*"), al_sym("x"), int64_t{8})
        )),
        al_cons("shadow-rhs-op-let", sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("fxshl"),
              sexp(al_sym("lambda"), sexp(al_sym("a"), al_sym("b")), int64_t{0})
            )
          ),
          sexp(al_sym("fx*"), al_sym("x"), int64_t{8})
        )),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_prog(
      "def-typed-int-laws",
      "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f1"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("requires"), sexp(al_sym(">="), al_sym("x"), int64_t{0})),
          int64_t{0}
        ),
        sexp(
          al_sym("def-"),
          al_sym("f2"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          al_sym("x")
        )
      ),
      laws
    ),
    [&]() -> AlVal {
      const auto [opt, _st, ok] = xao_optimize_expr(
        sexp(al_sym("fx*"), al_sym("x"), int64_t{8}),
        laws,
        int64_t{0},
        int64_t{0}
      );
      return xao_st_report(
        "zero-cap-cutoff-safe",
        al_and(
          ok,
          [&]() -> AlVal {
            return al_equal(opt, sexp(al_sym("fx*"), al_sym("x"), int64_t{8}));
          }
        ),
        "cutoff preserved expr"
      );
    }(),
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("untyped-rev-rev-kept", sexp(al_sym("reverse"), sexp(al_sym("reverse"), al_sym("x")))),
        al_cons("untyped-append-nil-r-kept", sexp(al_sym("append"), al_sym("x"), nullptr)),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_kept(
      "improper-list-rev-rev-kept",
      al_list(
        al_sym("reverse"),
        al_list(al_sym("reverse"), al_list(al_sym("quote"), al_cons(int64_t{1}, int64_t{2})))
      ),
      laws
    ),
    xao_st_kept(
      "improper-list-append-nil-r-kept",
      al_list(
        al_sym("append"),
        al_list(al_sym("quote"), al_cons(int64_t{1}, int64_t{2})),
        nullptr
      ),
      laws
    ),
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("proper-list-rev-rev-keeps-copy", sexp(
          al_sym("reverse"),
          sexp(al_sym("reverse"), sexp(al_sym("list"), al_sym("a"), al_sym("b")))
        )),
        al_cons("proper-list-append-keeps-copy", sexp(al_sym("append"), sexp(al_sym("cons"), al_sym("a"), nullptr), nullptr)),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_prog(
      "list-copy-identity",
      "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("a"), al_sym("b")),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("xs"), sexp(al_sym("list"), al_sym("a"), al_sym("b")))),
            sexp(
              al_sym("list"),
              sexp(al_sym("eq"), al_sym("xs"), sexp(al_sym("append"), al_sym("xs"), nullptr)),
              sexp(
                al_sym("eq"),
                al_sym("xs"),
                sexp(al_sym("reverse"), sexp(al_sym("reverse"), al_sym("xs")))
              )
            )
          )
        )
      ),
      laws
    ),
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("trapping-cond-if-same-kept", sexp(al_sym("if"), sexp(al_sym("car"), int64_t{42}), int64_t{1}, int64_t{1})),
        al_cons("trapping-cdr-car-cons-kept", sexp(al_sym("car"), sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("car"), int64_t{42})))),
        al_cons("trapping-car-cdr-cons-kept", sexp(al_sym("cdr"), sexp(al_sym("cons"), sexp(al_sym("car"), int64_t{42}), int64_t{1}))),
        al_cons("impure-fxadd-assoc-kept", sexp(
          al_sym("fx+"),
          sexp(al_sym("fx+"), al_sym("a"), al_sym("b")),
          sexp(al_sym("print"), int64_t{1})
        )),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_prog(
      "bignum-fxmul-zero-kept",
      "(def f ((x i64) (y i64)) (fx* (+ x y) 0))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64")), sexp(al_sym("y"), al_sym("i64"))),
          sexp(al_sym("fx*"), sexp(al_sym("+"), al_sym("x"), al_sym("y")), int64_t{0})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "typed-fxmul-distrib-factor",
      "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(
            sexp(al_sym("a"), al_sym("i64")),
            sexp(al_sym("b"), al_sym("i64")),
            sexp(al_sym("c"), al_sym("i64"))
          ),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("fx*"), al_sym("a"), sexp(al_sym("fx+"), al_sym("b"), al_sym("c")))
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "bind-shadows-intvar",
      "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("bind"),
            sexp(al_sym("x"), al_sym("y")),
            sexp(al_sym("values"), "a", int64_t{1}),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "bind-preserves-outer-intvar",
      "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(
            al_sym("bind"),
            sexp(al_sym("a"), al_sym("b")),
            sexp(al_sym("values"), int64_t{1}, int64_t{2}),
            al_sym("x")
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "match-pat-shadows-intvar",
      "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64")), sexp(al_sym("p"), al_sym("any"))),
          sexp(
            al_sym("match"),
            al_sym("p"),
            sexp(
              sexp(al_sym("cons"), al_sym("x"), al_sym("y")),
              sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
            ),
            sexp(al_sym("_"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "let-shadow-kills-intvar",
      "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("x"), "str")),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "recv-match-pat-kills-intvar",
      "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("!actors"),
          sexp(
            al_sym("recv-match"),
            sexp(al_sym("x"), sexp(al_sym("fx+"), al_sym("x"), int64_t{0}))
          )
        )
      ),
      laws
    ),
    xao_all_pass(
      xao_st_check_prog(
        "fix-result-exact-arity-3arg-kept",
        "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))",
        sexp(
          sexp(
            al_sym("def"),
            al_sym("f"),
            sexp(sexp(al_sym("a"), al_sym("i64"))),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("y"), sexp(al_sym("fx+"), al_sym("a"), int64_t{1}, int64_t{2}))),
              sexp(al_sym("fx*"), al_sym("y"), int64_t{0})
            )
          )
        ),
        laws
      ),
      xao_st_check_prog(
        "fix-result-exact-arity-2arg-opt",
        "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))",
        sexp(
          sexp(
            al_sym("def"),
            al_sym("f"),
            sexp(sexp(al_sym("a"), al_sym("i64"))),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("y"), sexp(al_sym("fx+"), al_sym("a"), int64_t{1}))),
              int64_t{0}
            )
          )
        ),
        laws
      )
    ),
    xao_st_check_prog(
      "data-variant-top-shadow",
      "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))",
      sexp(
        sexp(
          al_sym("data"),
          al_sym("foo"),
          sexp(al_sym("car"), sexp(al_sym("x"), al_sym("i64")))
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("a")),
          sexp(al_sym("car"), sexp(al_sym("cons"), al_sym("a"), int64_t{1}))
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "letstar-bind-verify-int",
      "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(
            al_sym("let*"),
            sexp(sexp(al_sym("a"), al_sym("x")), sexp(al_sym("b"), al_sym("a"))),
            al_sym("b")
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "list-param-rev-rev-kept",
      "(def f ((xs list)) (reverse (reverse xs)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("xs"), al_sym("list"))),
          sexp(al_sym("reverse"), sexp(al_sym("reverse"), al_sym("xs")))
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "list-param-append-nil-kept",
      "(def f ((xs list)) (append xs nil))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("xs"), al_sym("list"))),
          sexp(al_sym("append"), al_sym("xs"), nullptr)
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "unchecked-let-ann-kept",
      "(def f () (let (((x i64) \"boom\")) (fx* x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          nullptr,
          sexp(
            al_sym("let"),
            sexp(sexp(sexp(al_sym("x"), al_sym("i64")), "boom")),
            sexp(al_sym("fx*"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "unchecked-letstar-ann-kept",
      "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          nullptr,
          sexp(
            al_sym("let*"),
            sexp(sexp(sexp(al_sym("x"), al_sym("i64")), "boom")),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "unchecked-lambda-ann-kept",
      "(def f () (lambda ((x i64)) (fx* x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          nullptr,
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64"))),
            sexp(al_sym("fx*"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "lambda-param-kills-intvar",
      "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("funcall"),
            sexp(al_sym("lambda"), sexp(al_sym("x")), sexp(al_sym("fx+"), al_sym("x"), int64_t{0})),
            "s"
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "letstar-shadow-kills-outer-intvar",
      "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          nullptr,
          sexp(
            al_sym("let*"),
            sexp(sexp(al_sym("x"), int64_t{1}), sexp(al_sym("x"), "s")),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
          )
        )
      ),
      laws
    ),
    [&]() -> AlVal {
      const auto t1 = xao_verify_rewrite(
        sexp(
          al_sym("fx+"),
          sexp(al_sym("fx/"), int64_t{1}, int64_t{0}),
          sexp(al_sym("car"), int64_t{5})
        ),
        sexp(
          al_sym("fx+"),
          sexp(al_sym("car"), int64_t{5}),
          sexp(al_sym("fx/"), int64_t{1}, int64_t{0})
        ),
        al_list(
          al_list(
            sexp(
              al_sym("fx+"),
              sexp(al_sym("fx/"), int64_t{1}, int64_t{0}),
              sexp(al_sym("car"), int64_t{5})
            ),
            sexp(
              al_sym("fx+"),
              sexp(al_sym("car"), int64_t{5}),
              sexp(al_sym("fx/"), int64_t{1}, int64_t{0})
            ),
            al_sym("fxadd-comm"),
            al_sym("fwd")
          )
        ),
        laws
      );
      const auto t2 = xao_verify_rewrite(
        sexp(al_sym("+"), sexp(al_sym("len"), int64_t{5}), sexp(al_sym("car"), int64_t{5})),
        sexp(al_sym("+"), sexp(al_sym("car"), int64_t{5}), sexp(al_sym("len"), int64_t{5})),
        al_list(
          al_list(
            sexp(al_sym("+"), sexp(al_sym("len"), int64_t{5}), sexp(al_sym("car"), int64_t{5})),
            sexp(al_sym("+"), sexp(al_sym("car"), int64_t{5}), sexp(al_sym("len"), int64_t{5})),
            al_sym("add-comm"),
            al_sym("fwd")
          )
        ),
        laws
      );
      const auto ok = (al_is_null(t1) && al_is_null(t2));
      return xao_st_report(
        "comm-trap-order-guarded",
        ok,
        "fxadd-comm and add-comm reject trapping operands"
      );
    }(),
    xao_st_check_prog(
      "allowbig-struct-ret-int-not-fix",
      "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))",
      sexp(
        sexp(
          al_sym("defstruct"),
          al_sym("pair2"),
          sexp(al_sym("a"), al_sym("i64")),
          sexp(al_sym("b"), al_sym("i64"))
        ),
        sexp(
          al_sym("def"),
          al_sym("mk"),
          sexp(sexp(al_sym("x"), al_sym("i64")), sexp(al_sym("y"), al_sym("i64"))),
          al_sym("->"),
          al_sym("pair2"),
          sexp(
            al_sym("make-pair2"),
            sexp(al_sym("fx+"), al_sym("x"), int64_t{0}),
            sexp(al_sym("fx*"), al_sym("y"), int64_t{0})
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "int-result-exact-arity-len-kept",
      "(def f (x) (let ((y (len x 1))) (fx+ y 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("x")),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("y"), sexp(al_sym("len"), al_sym("x"), int64_t{1}))),
            sexp(al_sym("fx+"), al_sym("y"), int64_t{0})
          )
        )
      ),
      laws
    ),
    [&]() -> AlVal {
      const auto imp_let = al_cons(al_sym("let"), al_cons(al_cons(al_list(al_sym("x"), sexp(al_sym("print"), int64_t{1})), al_sym("bad")), al_list(int64_t{1})));
      return xao_st_report(
        "improper-let-impure",
        al_is_null(xao_pure_expr_p(imp_let)),
        "improper let rejected as impure"
      );
    }(),
    xao_st_check_prog(
      "match-pattern-preserved",
      "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("p")),
          sexp(
            al_sym("match"),
            al_sym("p"),
            sexp(
              sexp(al_sym("cons"), sexp(al_sym("fx+"), int64_t{1}, int64_t{0}), al_sym("y")),
              int64_t{5}
            ),
            sexp(al_sym("_"), int64_t{0})
          )
        )
      ),
      laws
    ),
    [&]() -> AlVal {
      const auto sh = xao_collect_top_shadow(
        sexp(sexp(al_sym("defstruct"), al_sym("mybox"), sexp(al_sym("val"), al_sym("i64")))),
        AlMap{}
      );
      const auto ok = (al_has(sh, al_sym("mybox")) &&
        al_has(sh, al_sym("make-mybox")) &&
        al_has(sh, al_sym("mybox-p")) &&
        al_has(sh, al_sym("mybox-val")) &&
        al_has(sh, al_sym("mybox-with-val")));
      return xao_st_report(
        "struct-top-shadow-complete",
        ok,
        "struct ctor/pred/accessor/updater shadowed"
      );
    }(),
    xao_st_check_prog(
      "shadow-t-if-true-kept",
      "(def f (t) (if t 1 2))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(true),
          sexp(al_sym("if"), true, int64_t{1}, int64_t{2})
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "shadow-nil-append-kept",
      "(def f (nil) (append nil (list 1)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(nullptr),
          sexp(al_sym("append"), nullptr, sexp(al_sym("list"), int64_t{1}))
        )
      ),
      laws
    )
  );
}

/// t1: macro-call guard, custom-law honesty
// effects: (!io !fs-ro !try)
[[nodiscard]] AlVal xao_st_test_macro_guard_and_laws(auto laws) {
  const auto src1 = al_cat("(defmacro nm (x) (if (pairp x) (len x) -1))", "(defmacro qq (x) (quasiquote (quote (unquote x))))", "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))", "(def g ((x i64)) (fx+ x 0))");
  const auto exp1 = sexp(
    sexp(
      al_sym("defmacro"),
      al_sym("nm"),
      sexp(al_sym("x")),
      sexp(
        al_sym("if"),
        sexp(al_sym("pairp"), al_sym("x")),
        sexp(al_sym("len"), al_sym("x")),
        int64_t{-1}
      )
    ),
    sexp(
      al_sym("defmacro"),
      al_sym("qq"),
      sexp(al_sym("x")),
      sexp(al_sym("quasiquote"), sexp(al_sym("quote"), sexp(al_sym("unquote"), al_sym("x"))))
    ),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      sexp(
        al_sym("list"),
        sexp(al_sym("nm"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2})),
        sexp(al_sym("qq"), sexp(al_sym("fx+"), al_sym("x"), int64_t{0})),
        sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
      )
    ),
    sexp(al_sym("def"), al_sym("g"), sexp(sexp(al_sym("x"), al_sym("i64"))), al_sym("x"))
  );
  const auto p1 = xao_parse_lisp(src1);
  const auto r1 = [&]() -> AlVal {
    if (al_is_null(al_head(p1))) {
      return nullptr;
    } else {
      const auto [of, sv, cr] = xao_optimize_program_guarded(al_tail(p1), laws, int64_t{4}, int64_t{250}, nullptr, ".");
      return al_equal(of, exp1);
    }
  }();
  const auto a1 = xao_st_report(
    "macro-call-args-not-rewritten",
    r1,
    "defs calling macros are kept verbatim"
  );
  const auto src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))";
  const auto exp2 = sexp(
    sexp(al_sym("import"), al_sym("nosuchmod")),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(sexp(al_sym("x"), al_sym("int"))),
      sexp(al_sym("mystery"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2}))
    ),
    sexp(
      al_sym("def"),
      al_sym("g"),
      sexp(sexp(al_sym("x"), al_sym("int"))),
      sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
    )
  );
  const auto p2 = xao_parse_lisp(src2);
  const auto r2 = [&]() -> AlVal {
    if (al_is_null(al_head(p2))) {
      return nullptr;
    } else {
      const auto [of, sv, cr] = xao_optimize_program_guarded(al_tail(p2), laws, int64_t{4}, int64_t{250}, nullptr, ".");
      return (al_equal(of, exp2) &&
        (al_at_c<1>(sv) == int64_t{0}) &&
        (al_at_c<2>(sv) == int64_t{0}) &&
        al_is_null(cr));
    }
  }();
  const auto a2 = xao_st_report(
    "unresolved-import-unknown-head-kept",
    r2,
    "unresolved import fails closed (unknown heads and builtins kept verbatim)"
  );
  const auto bad = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("bad-inc"),
        sexp(al_sym("x")),
        sexp(al_sym("+"), al_sym("x"), int64_t{1}),
        al_sym("x")
      )
    )
  );
  const auto a3 = xao_st_report(
    "custom-law-differential-reject",
    al_is_null(al_head(bad)),
    "(law bad (x) (+ x 1) x) rejected"
  );
  const auto good = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("dsq-t1"),
        sexp(al_sym("x")),
        sexp(
          al_sym("+"),
          sexp(al_sym("*"), al_sym("x"), int64_t{2}),
          sexp(al_sym("*"), al_sym("x"), int64_t{2})
        ),
        sexp(al_sym("*"), al_sym("x"), int64_t{4})
      )
    )
  );
  const auto r4 = [&]() -> AlVal {
    if (al_is_null(al_head(good))) {
      return nullptr;
    } else {
      const auto p4 = xao_parse_lisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))");
      const auto [of, sv, cr] = xao_optimize_program_guarded(
        al_tail(p4),
        xao_append_fast(laws, al_tail(good)),
        int64_t{4},
        int64_t{250},
        nullptr,
        "."
      );
      return ((al_at_c<1>(sv) == int64_t{1}) &&
        (al_at_c<2>(sv) == int64_t{0}) &&
        (al_at_c<5>(sv) == int64_t{1}));
    }
  }();
  const auto a4 = xao_st_report(
    "custom-law-rewrite-not-counted-verified",
    r4,
    "rewritten=1 verified=0 unverified_custom=1"
  );
  const auto src5 = al_cat("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))", "(gen dm)", "(def f ((x int)) (dm (+ x 0)))", "(def g ((x int)) (+ x 0))");
  const auto exp5 = sexp(
    sexp(
      al_sym("defmacro"),
      al_sym("gen"),
      sexp(al_sym("name")),
      sexp(
        al_sym("quasiquote"),
        sexp(
          al_sym("defmacro"),
          sexp(al_sym("unquote"), al_sym("name")),
          sexp(al_sym("x")),
          sexp(al_sym("quasiquote"), sexp(al_sym("quote"), sexp(al_sym("unquote"), al_sym("x"))))
        )
      )
    ),
    sexp(al_sym("gen"), al_sym("dm")),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(sexp(al_sym("x"), al_sym("int"))),
      sexp(al_sym("dm"), sexp(al_sym("+"), al_sym("x"), int64_t{0}))
    ),
    sexp(
      al_sym("def"),
      al_sym("g"),
      sexp(sexp(al_sym("x"), al_sym("int"))),
      sexp(al_sym("+"), al_sym("x"), int64_t{0})
    )
  );
  const auto p5 = xao_parse_lisp(src5);
  const auto r5 = [&]() -> AlVal {
    if (al_is_null(al_head(p5))) {
      return nullptr;
    } else {
      const auto [of, sv, cr] = xao_optimize_program_guarded(al_tail(p5), laws, int64_t{4}, int64_t{250}, true, ".");
      return (al_equal(of, exp5) &&
        (al_at_c<0>(sv) == int64_t{2}) &&
        (al_at_c<1>(sv) == int64_t{0}) &&
        (al_at_c<2>(sv) == int64_t{0}) &&
        al_is_null(cr));
    }
  }();
  const auto a5 = xao_st_report(
    "macro-generated-macro-args-not-rewritten",
    r5,
    "a top-level macro call fails closed: every def kept, no Lean records"
  );
  const auto bigl = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("bigonly"),
        sexp(al_sym("x")),
        sexp(al_sym("fxand"), sexp(al_sym("*"), al_sym("x"), al_sym("x")), int64_t{1024}),
        int64_t{0}
      )
    )
  );
  const auto a6 = xao_st_report(
    "custom-law-big-values-rejected",
    al_is_null(al_head(bigl)),
    "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)"
  );
  const auto fxw = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("fxwrap"),
        sexp(al_sym("x")),
        sexp(al_sym("fx*"), al_sym("x"), al_sym("x")),
        sexp(al_sym("*"), al_sym("x"), al_sym("x"))
      )
    )
  );
  const auto a7 = xao_st_report(
    "custom-law-fx-wrap-semantics",
    al_is_null(al_head(fxw)),
    "fx* wraps at 61 bits, * does not"
  );
  const auto okl = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("fxcomm2"),
        sexp(al_sym("x"), al_sym("y")),
        sexp(al_sym("fx*"), al_sym("x"), al_sym("y")),
        sexp(al_sym("fx*"), al_sym("y"), al_sym("x"))
      ),
      sexp(
        al_sym("law"),
        al_sym("adist"),
        sexp(al_sym("x"), al_sym("y"), al_sym("z")),
        sexp(al_sym("*"), al_sym("x"), sexp(al_sym("+"), al_sym("y"), al_sym("z"))),
        sexp(
          al_sym("+"),
          sexp(al_sym("*"), al_sym("x"), al_sym("y")),
          sexp(al_sym("*"), al_sym("x"), al_sym("z"))
        )
      )
    )
  );
  const auto a8 = xao_st_report(
    "custom-law-valid-accepted",
    (!al_is_null(al_head(okl))),
    "valid fx/generic laws accepted"
  );
  const auto lenl = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("lenlaw"),
        sexp(al_sym("x")),
        sexp(al_sym("len"), al_sym("x")),
        sexp(al_sym("len"), al_sym("x"))
      )
    )
  );
  const auto a9 = xao_st_report(
    "custom-law-unsupported-op-noted",
    ((!al_is_null(al_head(lenl))) &&
      al_equal(xao_ls_unsupported(xao_law_lhs(al_head(al_tail(lenl)))), "len")),
    "laws with unevaluable operators are reported as unchecked"
  );
  return al_and(
    a1,
    [&]() -> AlVal {
      return al_and(
        a2,
        [&]() -> AlVal {
          return al_and(
            a3,
            [&]() -> AlVal {
              return al_and(
                a4,
                [&]() -> AlVal {
                  return al_and(
                    a5,
                    [&]() -> AlVal {
                      return al_and(
                        a6,
                        [&]() -> AlVal {
                          return al_and(
                            a7,
                            [&]() -> AlVal {
                              return al_and(
                                a8,
                                [&]() -> AlVal {
                                  return al_and(
                                    a9,
                                    [&]() -> AlVal {
                                      return xao_st_check_prog(
                                        "quasiquote-template-kept",
                                        "(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))",
                                        sexp(
                                          sexp(
                                            al_sym("def"),
                                            al_sym("f"),
                                            sexp(sexp(al_sym("x"), al_sym("i64"))),
                                            sexp(
                                              al_sym("list"),
                                              sexp(
                                                al_sym("quasiquote"),
                                                sexp(
                                                  al_sym("a"),
                                                  sexp(al_sym("unquote"), sexp(al_sym("fx+"), al_sym("x"), int64_t{0})),
                                                  sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
                                                )
                                              ),
                                              al_sym("x")
                                            )
                                          )
                                        ),
                                        laws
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
}

/// Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
// local
[[nodiscard]] bool xao_st_extraction_cost_overflow() {
  const auto max_cost = int64_t{1152921504606846975LL};
  const auto args = sexp(int64_t{0}, int64_t{0});
  const std::vector<int64_t> slots = al_i64_vec_make(int64_t{4}, int64_t{-1}); // !unique
  const std::vector<int64_t> slots_2 = al_put(slots, int64_t{0}, max_cost); // !unique
  const XaoUniqSparseCosts sparse = al_put(AlMap{}, int64_t{0}, al_cons(max_cost, int64_t{0}));
  const auto d = xao_cost_relax_all(
    nullptr,
    nullptr,
    nullptr,
    int64_t{1},
    int64_t{1},
    args,
    int64_t{10},
    AlMap{},
    slots_2,
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr,
    int64_t{1}
  );
  const auto s = xao_cost_relax_sparse(
    nullptr,
    nullptr,
    nullptr,
    int64_t{1},
    int64_t{1},
    args,
    int64_t{10},
    AlMap{},
    sparse,
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr,
    int64_t{1}
  );
  return ((xao_cost_best_nid(d, int64_t{1}) == int64_t{-1}) && (!(al_has(s, int64_t{1}))));
}

/// Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
// effects: !io
[[nodiscard]] AlVal xao_st_test_emit_lean_proof(auto laws) {
  const auto src = al_cat("(def calc ((a i64) (b i64) (c i64)) -> i64\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n", "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def app-id ((x i64)) -> i64 (fx- x x))\n", "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n", "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n");
  const auto pres = xao_parse_lisp(src);
  const auto cond_src = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n";
  const auto pres_cond = xao_parse_lisp(cond_src);
  if (al_is_null(al_head(pres)) || al_is_null(al_head(pres_cond))) {
    return xao_st_report("emit-lean-proof-cert", nullptr, "parse failed");
  } else {
    const auto [_oforms, sv, crecs] = xao_optimize_program_cert(al_tail(pres), laws, int64_t{4}, int64_t{250});
    const auto [oforms_c, sv_c, _crecs_c] = xao_optimize_program_cert(al_tail(pres_cond), laws, int64_t{4}, int64_t{250});
    const auto [_oforms_nc, _dc_nc, rcnt_nc, _vc_nc, _on_nc, _nn_nc] = xao_optimize_program(al_tail(pres_cond), laws, int64_t{4}, int64_t{250});
    const auto rcnt = al_at_c<1>(sv);
    const auto vcnt = al_at_c<2>(sv);
    const auto lean_txt = xao_emit_lean_proof_text(crecs, laws);
    const auto has_imp = xao_str_contains_p(lean_txt, "import alien_opt_rules");
    const auto has_ns = xao_str_contains_p(lean_txt, "namespace AlienOptCert");
    const auto has_man = xao_str_contains_p(lean_txt, "theorem opt_cert_laws_certified");
    const auto has_calc = xao_str_contains_p(lean_txt, "theorem opt_calc_v_sound");
    const auto has_dead = xao_str_contains_p(lean_txt, "theorem opt_dead_br_sound");
    const auto has_app = xao_str_contains_p(lean_txt, "theorem opt_app_id_sound");
    const auto has_slet = al_and(
      xao_str_contains_p(lean_txt, "theorem opt_strict_let_sound (p_x : OptVal)"),
      [&]() -> AlVal {
        return al_and(
          xao_str_contains_p(
            lean_txt,
            "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"
          ),
          [&]() -> AlVal {
            return xao_str_contains_p(
              lean_txt,
              "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))"
            );
          }
        );
      }
    );
    const auto has_hy = xao_str_contains_p(
      lean_txt,
      "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)"
    );
    const auto has_ax = xao_str_contains_p(lean_txt, "#print axioms opt_calc_v_sound");
    const auto no_sorry = ((!(al_truthy(xao_str_contains_p(lean_txt, "sorry")))) &&
      (!(al_truthy(xao_str_contains_p(lean_txt, "admit")))) &&
      (!(al_truthy(xao_str_contains_p(lean_txt, "axiom ")))));
    const auto cond_reverted = (al_equal(oforms_c, al_tail(pres_cond)) &&
      (al_at_c<1>(sv_c) == int64_t{0}) &&
      (al_at_c<2>(sv_c) == int64_t{0}) &&
      (rcnt_nc == int64_t{1}));
    const auto pass = al_and(
      (rcnt == int64_t{5}),
      [&]() -> AlVal {
        return al_and(
          (vcnt == int64_t{5}),
          [&]() -> AlVal {
            return al_and(
              has_imp,
              [&]() -> AlVal {
                return al_and(
                  has_ns,
                  [&]() -> AlVal {
                    return al_and(
                      has_man,
                      [&]() -> AlVal {
                        return al_and(
                          has_calc,
                          [&]() -> AlVal {
                            return al_and(
                              has_dead,
                              [&]() -> AlVal {
                                return al_and(
                                  has_app,
                                  [&]() -> AlVal {
                                    return al_and(
                                      has_slet,
                                      [&]() -> AlVal {
                                        return al_and(
                                          has_hy,
                                          [&]() -> AlVal {
                                            return al_and(
                                              has_ax,
                                              [&]() -> AlVal {
                                                return al_and(
                                                  no_sorry,
                                                  [&]() -> AlVal {
                                                    return al_and(cond_reverted, [&]() -> AlVal { return xao_st_extraction_cost_overflow(); });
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
          }
        );
      }
    );
    return xao_st_report(
      "emit-lean-proof-cert",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, ", al_str(al_len(lean_txt)), " B)"); }, [&]() { return "FAILED Lean 4 certificate generation checks"; })
    );
  }
}

/// Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
// effects: !io
[[nodiscard]] AlVal xao_st_test_sprint234(auto laws) {
  const auto vec_ops_ok = al_and(
    xao_proper_list_all_p(
      sexp(
        al_sym("f32-vec-make"),
        al_sym("f32-vec-from-list"),
        al_sym("f32-vecp"),
        al_sym("f32-vec-len"),
        al_sym("f32-vec-ref"),
        al_sym("f32-vec-set"),
        al_sym("f32-vec-dot"),
        al_sym("f32-vec-add"),
        al_sym("f32-vec-scale"),
        al_sym("f32-vec-sum"),
        al_sym("i32-vec-make"),
        al_sym("i32-vec-from-list"),
        al_sym("i32-vecp"),
        al_sym("i32-vec-len"),
        al_sym("i32-vec-ref"),
        al_sym("i32-vec-set"),
        al_sym("i32-vec-add"),
        al_sym("i32-vec-dot"),
        al_sym("i32-vec-sum"),
        al_sym("u8-vec-make"),
        al_sym("u8-vec-from-list"),
        al_sym("u8-vecp"),
        al_sym("u8-vec-len"),
        al_sym("u8-vec-ref"),
        al_sym("u8-vec-set"),
        al_sym("u8-vec-find"),
        al_sym("u8-vec-sum")
      ),
      [=](auto op) -> AlVal {
        return xao_pure_op_p(op);
      }
    ),
    [&]() -> AlVal {
      return al_and(
        xao_pure_expr_p(sexp(al_sym("f32-vec-dot"), al_sym("a"), al_sym("b"))),
        [&]() -> AlVal {
          return al_and(
            xao_pure_expr_p(sexp(al_sym("i32-vec-sum"), al_sym("v"))),
            [&]() -> AlVal {
              return al_and(
                xao_pure_expr_p(sexp(al_sym("u8-vec-find"), al_sym("buf"), int64_t{65}, int64_t{0})),
                [&]() -> AlVal {
                  return al_and(
                    xao_pure_expr_p(sexp(al_sym("with-arena"), sexp(al_sym("+"), al_sym("x"), int64_t{0}))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(xao_pure_expr_p(sexp(al_sym("with-arena"), sexp(al_sym("print"), int64_t{1})))),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(xao_pure_expr_p(sexp(al_sym("recv-match"), sexp(al_sym("_"), int64_t{1})))),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(xao_pure_expr_p(sexp(al_sym("module"), al_sym("m")))),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(xao_pure_expr_p(sexp(al_sym("import"), al_sym("m")))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_is_null(xao_pure_expr_p(sexp(al_sym("defvar"), al_sym("g"), int64_t{1}))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_null(xao_pure_expr_p(sexp(al_sym("setq"), al_sym("x"), int64_t{1}))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_is_null(xao_pure_expr_p(sexp(al_sym("while"), nullptr, int64_t{1}))),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xao_valid_cap_spec_p(al_sym("!dyn")),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xao_valid_cap_spec_p(sexp(al_sym("!io"), al_sym("!dyn"))),
                                                        [&]() -> AlVal {
                                                          return (al_is_null(xao_valid_cap_spec_p(al_sym("!pure"))) &&
                                                            al_is_null(xao_valid_cap_spec_p(sexp(al_sym("!pure"), al_sym("!io")))));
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
                }
              );
            }
          );
        }
      );
    }
  );
  const auto t1 = xao_st_report(
    "sp234-27vecs-and-purity",
    vec_ops_ok,
    "27 packed vecs + with-arena/recv-match/module/cap purity checks ok"
  );
  const auto t2 = xao_st_check_opt(
    "sp234-pred-if-same",
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("c"), int64_t{1})),
      sexp(
        al_sym("if"),
        al_sym("c"),
        sexp(al_sym("f32-vecp"), al_sym("x")),
        sexp(al_sym("f32-vecp"), al_sym("x"))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("c"), int64_t{1})),
      sexp(al_sym("f32-vecp"), al_sym("x"))
    ),
    laws
  );
  const auto t3 = al_and(
    xao_st_check_opt(
      "sp234-partial-vec-cond-guarded",
      sexp(
        al_sym("if"),
        sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0}),
        int64_t{1},
        int64_t{1}
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0}),
        int64_t{1},
        int64_t{1}
      ),
      laws
    ),
    [&]() -> AlVal {
      return al_and(
        xao_st_check_opt(
          "sp234-partial-vec-carcons-guarded",
          sexp(
            al_sym("car"),
            sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0}))
          ),
          sexp(
            al_sym("car"),
            sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0}))
          ),
          laws
        ),
        [&]() -> AlVal {
          return xao_st_check_opt(
            "sp234-partial-vec-ifsame-opt",
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("c"), int64_t{1})),
              sexp(
                al_sym("if"),
                al_sym("c"),
                sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0}),
                sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0})
              )
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("c"), int64_t{1})),
              sexp(al_sym("f32-vec-ref"), al_sym("v"), int64_t{0})
            ),
            laws
          );
        }
      );
    }
  );
  const auto t4 = xao_st_check_opt(
    "sp234-arena-recv-zero-guarded",
    sexp(
      al_sym("list"),
      sexp(
        al_sym("*"),
        sexp(al_sym("with-arena"), sexp(al_sym("print"), int64_t{1})),
        int64_t{0}
      ),
      sexp(
        al_sym("*"),
        sexp(al_sym("recv-match"), sexp(al_sym("x"), al_sym("x"))),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("list"),
      sexp(
        al_sym("*"),
        sexp(al_sym("with-arena"), sexp(al_sym("print"), int64_t{1})),
        int64_t{0}
      ),
      sexp(
        al_sym("*"),
        sexp(al_sym("recv-match"), sexp(al_sym("x"), al_sym("x"))),
        int64_t{0}
      )
    ),
    laws
  );
  const auto prog_src = al_cat("(data (Option a) (None) (Some (val a)))\n", "(struct (Box a) (val a))\n", "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (with-arena\n", "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n", "      (fx+ x 0))))\n", "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n", "  (match o\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((Some v) (fx+ v 0))\n", "    (None 0)))\n", "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n", "  (funcall f (fx+ x 0)))\n", "(def recv-opt ((k i64)) -> i64 !actors\n", "  (recv-match\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((:after (fx+ 10 5)) (fx+ k 0))))\n", "(module Geo\n", "  (export norm2 Box make-box)\n", "  (import Extra :only (helper) :as ex)\n", "  (struct (Box a) (val a))\n", "  (def norm2 ((x i64)) -> i64\n", "    (fx+ x 0)))\n");
  const auto exp_forms = sexp(
    sexp(
      al_sym("data"),
      sexp(al_sym("option"), al_sym("a")),
      sexp(al_sym("none")),
      sexp(al_sym("some"), sexp(al_sym("val"), al_sym("a")))
    ),
    sexp(
      al_sym("struct"),
      sexp(al_sym("box"), al_sym("a")),
      sexp(al_sym("val"), al_sym("a"))
    ),
    sexp(
      al_sym("def"),
      al_sym("ref-caps"),
      sexp(
        sexp(al_sym("x"), al_sym("i64"), sexp(al_sym(">"), al_sym("x"), int64_t{0})),
        sexp(al_sym("v"), al_sym("!f32-vec"))
      ),
      al_sym("->"),
      sexp(al_sym("i64"), sexp(al_sym(">="), al_sym("result"), int64_t{0})),
      sexp(al_sym("!io"), al_sym("!fs-ro")),
      sexp(
        al_sym("with-arena"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              sexp(al_sym("tmp"), al_sym("!i32-vec")),
              sexp(al_sym("i32-vec-make"), int64_t{2}, int64_t{0})
            )
          ),
          al_sym("x")
        )
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("match-when-opt"),
      sexp(
        sexp(al_sym("o"), sexp(al_sym("option"), al_sym("i64"))),
        sexp(al_sym("k"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("match"),
        al_sym("o"),
        sexp(
          sexp(al_sym("some"), al_sym("v")),
          al_sym(":when"),
          sexp(al_sym(">"), al_sym("k"), int64_t{0}),
          al_sym("k")
        ),
        sexp(sexp(al_sym("some"), al_sym("v")), sexp(al_sym("fx+"), al_sym("v"), int64_t{0})),
        sexp(al_sym("none"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("dyn-call"),
      sexp(
        sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"))),
        sexp(al_sym("x"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("!io"), al_sym("!dyn")),
      sexp(al_sym("funcall"), al_sym("f"), al_sym("x"))
    ),
    sexp(
      al_sym("def"),
      al_sym("recv-opt"),
      sexp(sexp(al_sym("k"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("!actors"),
      sexp(
        al_sym("recv-match"),
        sexp(
          sexp(al_sym("some"), al_sym("v")),
          al_sym(":when"),
          sexp(al_sym(">"), al_sym("k"), int64_t{0}),
          al_sym("k")
        ),
        sexp(sexp(al_sym(":after"), int64_t{15}), al_sym("k"))
      )
    ),
    sexp(
      al_sym("module"),
      al_sym("geo"),
      sexp(al_sym("export"), al_sym("norm2"), al_sym("box"), al_sym("make-box")),
      sexp(
        al_sym("import"),
        al_sym("extra"),
        al_sym(":only"),
        sexp(al_sym("helper")),
        al_sym(":as"),
        al_sym("ex")
      ),
      sexp(
        al_sym("struct"),
        sexp(al_sym("box"), al_sym("a")),
        sexp(al_sym("val"), al_sym("a"))
      ),
      sexp(
        al_sym("def"),
        al_sym("norm2"),
        sexp(sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        al_sym("i64"),
        al_sym("x")
      )
    )
  );
  const auto t5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", prog_src, exp_forms, laws);
  const auto mod_sh_src = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))";
  const auto mod_sh_exp = sexp(
    sexp(
      al_sym("module"),
      al_sym("m"),
      sexp(al_sym("export"), al_sym("f"), al_sym("car")),
      sexp(al_sym("def"), al_sym("car"), sexp(al_sym("p")), al_sym("p")),
      sexp(
        al_sym("def"),
        al_sym("f"),
        sexp(al_sym("a")),
        sexp(al_sym("car"), sexp(al_sym("cons"), al_sym("a"), int64_t{1}))
      )
    )
  );
  const auto t6 = xao_st_check_prog("sp234-module-local-shadow", mod_sh_src, mod_sh_exp, laws);
  const auto imp_sh_src = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))";
  const auto imp_sh_exp = sexp(
    sexp(
      al_sym("module"),
      al_sym("m"),
      sexp(al_sym("export"), al_sym("car")),
      sexp(al_sym("def"), al_sym("car"), sexp(al_sym("p")), al_sym("p"))
    ),
    sexp(al_sym("import"), al_sym("m")),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(al_sym("a")),
      sexp(al_sym("car"), sexp(al_sym("cons"), al_sym("a"), int64_t{1}))
    )
  );
  const auto t6b = xao_st_check_prog("sp234-import-shadow", imp_sh_src, imp_sh_exp, laws);
  const auto sh_gen = xao_collect_top_shadow(
    sexp(
      sexp(
        al_sym("struct"),
        sexp(al_sym("box"), al_sym("a")),
        sexp(al_sym("val"), al_sym("a"))
      ),
      sexp(
        al_sym("data"),
        sexp(al_sym("opt"), al_sym("a")),
        sexp(al_sym("n")),
        sexp(al_sym("s"), sexp(al_sym("v"), al_sym("a")))
      ),
      sexp(
        al_sym("module"),
        al_sym("q"),
        sexp(al_sym("def"), al_sym("h"), sexp(al_sym("x")), al_sym("x"))
      )
    ),
    AlMap{}
  );
  const auto sh_ok = (al_has(sh_gen, al_sym("box")) &&
    al_has(sh_gen, al_sym("make-box")) &&
    al_has(sh_gen, al_sym("box-val")) &&
    al_has(sh_gen, al_sym("opt")) &&
    al_has(sh_gen, al_sym("opt-p")) &&
    al_has(sh_gen, al_sym("s-v")) &&
    al_has(sh_gen, al_sym("q/h")));
  const auto t7 = xao_st_report(
    "sp234-generic-and-mod-shadow",
    sh_ok,
    "generic Box/Opt and module shadows collected"
  );
  const auto else_src = al_cat("(data Wrapper (WrapElse (item any)))\n", "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n");
  const auto else_exp = sexp(
    sexp(
      al_sym("data"),
      al_sym("wrapper"),
      sexp(al_sym("wrapelse"), sexp(al_sym("item"), al_sym("any")))
    ),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(sexp(al_sym("else"), al_sym("i64"))),
      sexp(
        al_sym("match"),
        sexp(al_sym("wrapelse"), "s"),
        sexp(
          sexp(al_sym("wrapelse"), al_sym("else")),
          sexp(al_sym("fx*"), al_sym("else"), int64_t{0})
        ),
        sexp(al_sym("else"), al_sym("else"))
      )
    )
  );
  const auto t8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", else_src, else_exp, laws);
  return al_and(
    t1,
    [&]() -> AlVal {
      return al_and(
        t2,
        [&]() -> AlVal {
          return al_and(
            t3,
            [&]() -> AlVal {
              return al_and(
                t4,
                [&]() -> AlVal {
                  return al_and(
                    t5,
                    [&]() -> AlVal {
                      return al_and(
                        t6,
                        [&]() -> AlVal {
                          return al_and(t6b, [&]() -> AlVal { return al_and(t7, [&]() -> AlVal { return t8; }); });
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

/// Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
// effects: !io
[[nodiscard]] AlVal xao_st_test_parallel_parity(auto laws) {
  const auto top_src = al_cat("(struct (Pair2 a) (fst a) (snd a))\n", "(def p0 ((x i64)) -> i64 (fx+ x 0))\n", "(def- p1 ((x i64)) -> i64 (fx* x 1))\n", "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def p3 ((x i64)) -> i64 (fx* x 8))\n", "(def p4 ((x i64)) -> i64 (fx- x x))\n", "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n", "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n", "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n", "(module SubMod\n", "  (export m0 m1)\n", "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def m1 ((x i64)) -> i64 (fx* x 4))\n", "  (def m2 ((x i64)) -> i64 (fx- x x))\n", "  (def m3 ((x i64)) -> i64 (fx* x 0))\n", "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n", "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n", "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n", "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n", "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n");
  const auto mod_src = al_cat("(module BigMod\n", "  (export b0 b1)\n", "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def b1 ((x i64)) -> i64 (fx* x 1))\n", "  (def b2 ((x i64)) -> i64 (fx* x 8))\n", "  (def b3 ((x i64)) -> i64 (fx- x x))\n", "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n", "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n", "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n", "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n");
  const auto pres1 = xao_parse_lisp(top_src);
  const auto pres2 = xao_parse_lisp(mod_src);
  if (al_is_null(al_head(pres1)) || al_is_null(al_head(pres2))) {
    return xao_st_report("parallel-pmap-vec-parity", nullptr, "parse failed");
  } else {
    const auto f1 = al_tail(pres1);
    const auto f2 = al_tail(pres2);
    const auto imp1 = xao_find_impure_defuns(f1);
    const auto sh1 = xao_collect_top_shadow(f1, AlMap{});
    const auto imp2 = xao_find_impure_defuns(f2);
    const auto sh2 = xao_collect_top_shadow(f2, AlMap{});
    const auto bmap = xao_builtin_law_names_map();
    const auto [par_of1, par_sv1, par_cr1] = xao_optimize_program_cert(f1, laws, int64_t{4}, int64_t{250});
    const auto [seq_of1, seq_cnt1, seq_cr1] = xao_opt_program_seq_loop(
      f1,
      laws,
      int64_t{4},
      int64_t{250},
      imp1,
      sh1,
      true,
      bmap,
      nullptr,
      nullptr,
      nullptr,
      int64_t{0},
      int64_t{0},
      int64_t{0}
    );
    const auto [par_of2, par_sv2, par_cr2] = xao_optimize_program_cert(f2, laws, int64_t{4}, int64_t{250});
    const auto [seq_of2, seq_cnt2, seq_cr2] = xao_opt_program_seq_loop(
      f2,
      laws,
      int64_t{4},
      int64_t{250},
      imp2,
      sh2,
      true,
      bmap,
      nullptr,
      nullptr,
      nullptr,
      int64_t{0},
      int64_t{0},
      int64_t{0}
    );
    const auto [par_of3, _dc3, rc3, vc3, on3, nn3] = xao_optimize_program(f1, laws, int64_t{4}, int64_t{250});
    const auto lean_p1 = xao_emit_lean_proof_text(par_cr1, laws);
    const auto lean_s1 = xao_emit_lean_proof_text(seq_cr1, laws);
    const auto lean_p2 = xao_emit_lean_proof_text(par_cr2, laws);
    const auto lean_s2 = xao_emit_lean_proof_text(seq_cr2, laws);
    const auto task0 = xao_opt_one_form_task(
      sexp(
        al_sym("def"),
        al_sym("t0"),
        sexp(sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
      ),
      laws,
      int64_t{4},
      int64_t{250},
      nullptr,
      AlMap{},
      true,
      bmap
    );
    const auto pass = (al_equal(par_of1, seq_of1) &&
      (al_at_c<0>(par_sv1) == al_at_c<0>(seq_cnt1)) &&
      (al_at_c<1>(par_sv1) == al_at_c<1>(seq_cnt1)) &&
      (al_at_c<2>(par_sv1) == al_at_c<2>(seq_cnt1)) &&
      al_equal(lean_p1, lean_s1) &&
      al_equal(par_of2, seq_of2) &&
      (al_at_c<0>(par_sv2) == al_at_c<0>(seq_cnt2)) &&
      (al_at_c<1>(par_sv2) == al_at_c<1>(seq_cnt2)) &&
      (al_at_c<2>(par_sv2) == al_at_c<2>(seq_cnt2)) &&
      al_equal(lean_p2, lean_s2) &&
      (al_at_c<0>(par_sv1) == int64_t{17}) &&
      (al_at_c<1>(par_sv1) == int64_t{15}) &&
      (rc3 == int64_t{16}) &&
      (vc3 == int64_t{16}) &&
      (nn3 < on3) &&
      (!(al_equal(par_of3, par_of1))) &&
      (al_at_c<1>(task0) == int64_t{1}) &&
      (al_at_c<2>(task0) == int64_t{1}));
    return xao_st_report(
      "parallel-pmap-vec-parity",
      pass,
      (al_truthy(pass) ? "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity" : "FAILED parallel pmap-vec parity")
    );
  }
}

/// Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
/// vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xao_st_test_encoding(auto laws) {
  const auto e1 = xao_st_check_text(
    "enc-user-f64-form-quoted",
    "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)",
    "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n",
    laws
  );
  const auto e2 = xao_st_check_text(
    "enc-dotted-float-tail",
    "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)",
    "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n",
    laws
  );
  const auto e3 = xao_st_check_text(
    "enc-vector-and-escapes",
    "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)",
    "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n",
    laws
  );
  const auto e4 = xao_st_check_text(
    "enc-string-mentions-sentinel",
    "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)",
    "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n",
    laws
  );
  const auto e5 = xao_st_check_text(
    "inf-literals-print-back",
    "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))",
    "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n",
    laws
  );
  const auto e6 = xao_st_check_text(
    "bar-escaped-bar-sentinel-text",
    "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)",
    "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n",
    laws
  );
  const auto e7 = xao_st_check_text(
    "bar-escaped-bar-tilde-text",
    "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)",
    "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n",
    laws
  );
  const auto e8 = xao_st_check_text(
    "bar-backslash-and-string-escapes",
    "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)",
    "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n",
    laws
  );
  const auto q1 = xao_parse_program("(def f (x) (quote . b))");
  const auto q2 = xao_parse_program("(def f (x) '(quote . b))");
  const auto q3 = xao_st_report(
    "quote-improper-clean-error",
    al_and(
      al_is_null(al_head(q1)),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_tail(q1), "malformed quote: improper argument list"),
          [&]() -> AlVal {
            return al_head(q2);
          }
        );
      }
    ),
    al_if(al_is_null(al_head(q1)), [&]() { return al_tail(q1); }, [&]() { return "malformed quote accepted"; })
  );
  const auto g1 = xao_st_report(
    "self-test-in-dir-guard",
    (al_is_null(xao_self_test_dir_ok_p("/tmp")) &&
      al_is_null(xao_self_test_dir_ok_p("/nonexistent-xyz-dir")) &&
      al_is_null(xao_self_test_dir_ok_p(""))),
    "world-writable, missing and empty dirs refused"
  );
  const auto r1 = xao_parse_program("(def f (x) (a . b))");
  const auto r2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))");
  const auto r3 = xao_parse_program("(def f (x) (a . 1.5))");
  const auto p1 = al_and(
    al_is_null(al_head(r1)),
    [&]() -> AlVal {
      return al_and(al_head(r2), [&]() -> AlVal { return al_is_null(al_head(r3)); });
    }
  );
  const auto u1 = xao_st_report(
    "dotted-code-clean-error",
    p1,
    al_if(al_is_null(al_head(r1)), [&]() { return al_tail(r1); }, [&]() { return "dotted code accepted"; })
  );
  return al_and(
    e1,
    [&]() -> AlVal {
      return al_and(
        e2,
        [&]() -> AlVal {
          return al_and(
            e3,
            [&]() -> AlVal {
              return al_and(
                e4,
                [&]() -> AlVal {
                  return al_and(
                    e5,
                    [&]() -> AlVal {
                      return al_and(
                        e6,
                        [&]() -> AlVal {
                          return al_and(
                            e7,
                            [&]() -> AlVal {
                              return al_and(
                                e8,
                                [&]() -> AlVal {
                                  return al_and(q3, [&]() -> AlVal { return al_and(g1, [&]() -> AlVal { return u1; }); });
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

/// Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
/// print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
[[nodiscard]] AlVal xao_rc_snippets() {
  return al_list(
    "(def f (x) (+ x 1) '|;| (+ x 1000))",
    "(def zz () '|nil)|) (def y () 1)",
    "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
    "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
    "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
    "(a",
    "\"abc",
    "(a |b)",
    ")",
    "#(a . b)",
    "'",
    "(a '(",
    "|"
  );
}

/// Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
[[nodiscard]] AlVal xao_rc_same(auto a, auto b) {
  return (al_equal(a, b) && al_equal(format_program(a), format_program(b)));
}

/// Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
// effects: !try
[[nodiscard]] AlVal xao_rc_check(auto txt) {
  const auto b = al_try([=]() -> AlVal {
    return al_parse_lisp(txt);
  });
  const auto m = xao_parse_lisp(txt);
  if (al_eq(al_at_c<0>(b), al_sym("ok"))) {
    if (al_is_null(al_head(m))) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xao_rc_same(al_at_c<1>(b), xao_fl_dec(al_tail(m))))) {
      return nullptr;
    } else if (!(al_truthy(xao_rc_same(al_at_c<1>(b), xao_fl_dec(al_tail(m)))))) {
      return "AST differs from the compiler's reader";
    } else {
      return nullptr;
    }
  } else if (al_truthy(al_head(m))) {
    return "tool accepts input the compiler rejects";
  } else {
    return nullptr;
  }
}

/// Run reader-parity checks across every snippet in the built-in edge-case corpus.
// effects: !try
[[nodiscard]] AlVal xao_rc_check_all(auto items, auto i) {
  if (al_is_null(items)) {
    return nullptr;
  } else {
    const auto e = xao_rc_check(al_head(items));
    if (al_is_null(e)) {
      return xao_rc_check_all(al_tail(items), al_fx_add(i, int64_t{1}));
    } else {
      return al_cat("snippet ", al_str(i), ": ", e);
    }
  }
}

/// Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
// effects: !fs-ro
[[nodiscard]] AlVal xao_rc_corpus_path() {
  if (!al_is_null(al_sys_stat("tests/reader_corpus.aln"))) {
    return "tests/reader_corpus.aln";
  } else if (!al_is_null(al_sys_stat("../tests/reader_corpus.aln"))) {
    return "../tests/reader_corpus.aln";
  } else {
    return nullptr;
  }
}

/// Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
// effects: (!io !fs-ro !try)
[[nodiscard]] AlVal xao_st_test_reader_parity(auto laws) {
  const auto e1 = xao_rc_check_all(xao_rc_snippets(), int64_t{0});
  const auto cp = xao_rc_corpus_path();
  const auto e2 = al_if(al_is_null(cp), [&]() { return nullptr; }, [&]() { return xao_rc_check(al_read_file(cp)); });
  const auto r1 = xao_st_check_text(
    "bar-symbols-kept-in-print-back",
    "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))",
    "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n",
    laws
  );
  const auto r2 = xao_st_check_text(
    "bar-symbols-and-floats-with-opt",
    "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))",
    "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n",
    laws
  );
  const auto ok = (al_is_null(e1) && al_is_null(e2));
  if (al_is_null(cp)) {
    (void)(al_print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)"));
  } else {
    (void)(al_print(al_cat((al_is_null(e2) ? "[PASS] " : "[FAIL] "), "reader-corpus ", cp, al_if(al_is_null(e2), [&]() { return ""; }, [&]() { return al_cat(": ", e2); }))));
  }
  (void)(al_print(al_cat((al_is_null(e1) ? "[PASS] " : "[FAIL] "), "reader-snippets", al_if(al_is_null(e1), [&]() { return ""; }, [&]() { return al_cat(": ", e1); }))));
  return al_and(ok, [&]() -> AlVal { return al_and(r1, [&]() -> AlVal { return r2; }); });
}

/// Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_r5_r4_soundness(auto laws, auto tmp_dir) {
  const auto mv_src = al_cat("(def ret2 () (values 10 20))\n", "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n", "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n", "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n", "(def f-tail () (append nil (ret2)))\n", "(def mv-vals () (append nil (values 1 2)))\n", "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n");
  const auto mv_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("ret2"),
      nullptr,
      sexp(al_sym("values"), int64_t{10}, int64_t{20})
    ),
    sexp(
      al_sym("def"),
      al_sym("mv-append"),
      nullptr,
      sexp(
        al_sym("bind"),
        sexp(al_sym("a"), al_sym("b")),
        sexp(al_sym("append"), nullptr, sexp(al_sym("ret2"))),
        sexp(al_sym("list"), al_sym("a"), al_sym("b"))
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("mv-car-cons"),
      nullptr,
      sexp(
        al_sym("bind"),
        sexp(al_sym("a"), al_sym("b")),
        sexp(al_sym("car"), sexp(al_sym("cons"), sexp(al_sym("ret2")), int64_t{1})),
        sexp(al_sym("list"), al_sym("a"), al_sym("b"))
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("mv-cdr-cons"),
      nullptr,
      sexp(
        al_sym("bind"),
        sexp(al_sym("a"), al_sym("b")),
        sexp(al_sym("cdr"), sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("ret2")))),
        sexp(al_sym("list"), al_sym("a"), al_sym("b"))
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("f-tail"),
      nullptr,
      sexp(al_sym("append"), nullptr, sexp(al_sym("ret2")))
    ),
    sexp(
      al_sym("def"),
      al_sym("mv-vals"),
      nullptr,
      sexp(al_sym("append"), nullptr, sexp(al_sym("values"), int64_t{1}, int64_t{2}))
    ),
    sexp(
      al_sym("def"),
      al_sym("sv-ok"),
      sexp(al_sym("xs")),
      sexp(
        al_sym("car"),
        sexp(al_sym("cons"), sexp(al_sym("append"), nullptr, al_sym("xs")), int64_t{1})
      )
    )
  );
  const auto r5_5 = xao_st_check_prog("r5-5-mv-truncation-safe", mv_src, mv_exp, laws);
  const auto mac_src = al_cat("(module mymac\n", "  (export quote-it)\n", "  (defmacro quote-it (e) (list 'quote e)))\n", "(import mymac :as m)\n", "(def f () (m/quote-it (fx+ 1 2)))\n", "(def g () (mymac/quote-it (fx+ 1 2)))\n", "(def h ((x i64)) -> i64 (fx+ x 0))\n");
  const auto pmac = xao_parse_program(mac_src);
  const auto r5_6_ok = [&]() -> AlVal {
    if (al_truthy(al_head(pmac))) {
      const auto [of, _sv, _cr] = xao_optimize_program_guarded(
        al_tail(pmac),
        laws,
        int64_t{4},
        int64_t{250},
        nullptr,
        tmp_dir
      );
      return al_equal(of, sexp(
        sexp(
          al_sym("module"),
          al_sym("mymac"),
          sexp(al_sym("export"), al_sym("quote-it")),
          sexp(
            al_sym("defmacro"),
            al_sym("quote-it"),
            sexp(al_sym("e")),
            sexp(al_sym("list"), sexp(al_sym("quote"), al_sym("quote")), al_sym("e"))
          )
        ),
        sexp(al_sym("import"), al_sym("mymac"), al_sym(":as"), al_sym("m")),
        sexp(
          al_sym("def"),
          al_sym("f"),
          nullptr,
          sexp(al_sym("m/quote-it"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2}))
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          nullptr,
          sexp(al_sym("mymac/quote-it"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2}))
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          al_sym("x")
        )
      ));
    } else {
      return nullptr;
    }
  }();
  const auto r5_6 = xao_st_report(
    "r5-6-inline-mod-macro-guard",
    r5_6_ok,
    (al_truthy(r5_6_ok) ? "inline module defmacro via m/quote-it and mymac/quote-it protected" : "inline module macro call was rewritten")
  );
  [[maybe_unused]] const auto _w1 = al_write_file(xao_path_join(tmp_dir, "r5extmod.aln"), "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n");
  [[maybe_unused]] const auto _w2 = al_write_file(xao_path_join(tmp_dir, "r5midmod.aln"), "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n");
  [[maybe_unused]] const auto _w3 = al_write_file(xao_path_join(tmp_dir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n");
  [[maybe_unused]] const auto _w4 = al_write_file(xao_path_join(tmp_dir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n");
  const auto ext_src = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const auto mid_src = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const auto cyc_src = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
  const auto pext = xao_parse_program(ext_src);
  const auto pmid = xao_parse_program(mid_src);
  const auto pcyc = xao_parse_program(cyc_src);
  const auto r5_7_ok = al_and(
    al_head(pext),
    [&]() -> AlVal {
      return al_and(
        al_head(pmid),
        [&]() -> AlVal {
          return al_and(
            al_head(pcyc),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto [of1, _sv1, _cr1] = xao_optimize_program_guarded(
                  al_tail(pext),
                  laws,
                  int64_t{4},
                  int64_t{250},
                  nullptr,
                  tmp_dir
                );
                const auto [of2, _sv2, _cr2] = xao_optimize_program_guarded(
                  al_tail(pmid),
                  laws,
                  int64_t{4},
                  int64_t{250},
                  nullptr,
                  tmp_dir
                );
                const auto [of3, _sv3, _cr3] = xao_optimize_program_guarded(
                  al_tail(pcyc),
                  laws,
                  int64_t{4},
                  int64_t{250},
                  nullptr,
                  tmp_dir
                );
                return (al_equal(of1, sexp(
                    sexp(al_sym("import"), al_sym("r5extmod")),
                    sexp(
                      al_sym("def"),
                      al_sym("f"),
                      nullptr,
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("x"), sexp(al_sym("char-code"), "a"))),
                        sexp(al_sym("fx*"), al_sym("x"), int64_t{0})
                      )
                    )
                  )) &&
                  al_equal(of2, sexp(
                    sexp(al_sym("import"), al_sym("r5midmod")),
                    sexp(
                      al_sym("def"),
                      al_sym("g"),
                      nullptr,
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("x"), sexp(al_sym("char-code"), "a"))),
                        sexp(al_sym("fx*"), al_sym("x"), int64_t{0})
                      )
                    )
                  )) &&
                  al_equal(of3, sexp(
                    sexp(al_sym("import"), al_sym("r5cyca")),
                    sexp(
                      al_sym("def"),
                      al_sym("h"),
                      nullptr,
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("x"), sexp(al_sym("char-code"), "a"))),
                        sexp(al_sym("fx*"), al_sym("x"), int64_t{0})
                      )
                    )
                  )));
              }();
            }
          );
        }
      );
    }
  );
  const auto r5_7 = xao_st_report(
    "r5-7-external-import-shadow",
    r5_7_ok,
    (al_truthy(r5_7_ok) ? "direct, transitive, and cyclic bare external import exports shadow builtin tables" : "external import export failed to shadow char-code")
  );
  const auto c1 = al_cat("(def main () !io (print (str '|a", al_bytes_byte(int64_t{1}), "%f64pinf|)) (print (str '|a", al_bytes_byte(int64_t{12}), "%f64~x|)) (print (str '|", al_bytes_byte(int64_t{31}), "%f64ninf|)))");
  const auto pc1 = xao_parse_program(c1);
  const auto r4_5_ok = [&]() -> AlVal {
    if (al_truthy(al_head(pc1))) {
      const auto [of, _sv, _cr] = xao_optimize_program_guarded(
        al_tail(pc1),
        laws,
        int64_t{4},
        int64_t{250},
        nullptr,
        tmp_dir
      );
      const auto out = xao_format_out(of);
      const auto re = xao_parse_program(out);
      return al_and(
        al_head(re),
        [&]() -> AlVal {
          return (al_equal(al_tail(re), al_tail(pc1)) && (!(al_truthy(xao_str_contains_p(out, "1e999")))));
        }
      );
    } else {
      return nullptr;
    }
  }();
  const auto r4_5 = xao_st_report(
    "r4-5-ctrl-byte-f64-symbol",
    r4_5_ok,
    (al_truthy(r4_5_ok) ? "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact" : "control byte symbol was corrupted")
  );
  const auto t_bad = (al_is_null(al_head(xao_parse_program("(def f () (->>))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (->> x (and t)))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (->> x nil))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (->> x 1.5))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (->> x 42))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (->> x (nil 1)))"))) &&
    al_is_null(al_head(xao_parse_program("(def f () (|-\\>\\>|))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) (|-\\>\\>| x if))"))) &&
    al_is_null(al_head(xao_parse_program("(def f () `#(,(->>)))"))) &&
    al_is_null(al_head(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))"))) &&
    al_is_null(al_head(xao_parse_program("(def f () ``(a ,,(->>)))"))) &&
    al_is_null(al_head(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))"))));
  const auto t_good = al_and(
    al_head(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))")),
    [&]() -> AlVal {
      return al_and(
        al_head(xao_parse_program("(def f (x) (->> x))")),
        [&]() -> AlVal {
          return al_and(
            al_head(xao_parse_program("(def f (t) (->> 1 t))")),
            [&]() -> AlVal {
              return al_and(
                al_head(xao_parse_program("(def g (t) (->> 1 (t 2)))")),
                [&]() -> AlVal {
                  return al_and(
                    al_head(xao_parse_program("(def f () '(->>))")),
                    [&]() -> AlVal {
                      return al_and(
                        al_head(xao_parse_program("(def f () '(->> x t))")),
                        [&]() -> AlVal {
                          return al_and(
                            al_head(xao_parse_program("(def f () #((->>)))")),
                            [&]() -> AlVal {
                              return al_and(
                                al_head(xao_parse_program("(def f () ``(a ,(->>)))")),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_head(xao_parse_program("(def f () `#((->>)))")),
                                    [&]() -> AlVal {
                                      return al_head(xao_parse_program("(def f () ``#(,(->>)))"));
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
  const auto r4_13 = xao_st_report(
    "r4-13-thread-shape-parity",
    al_and(t_bad, [&]() -> AlVal { return t_good; }),
    al_if((al_truthy(t_bad) && al_truthy(t_good)), [&]() { return "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"; }, [&]() { return al_cat("t-bad=", (al_truthy(t_bad) ? "ok" : "FAIL"), " t-good=", (al_truthy(t_good) ? "ok" : "FAIL")); })
  );
  return al_and(
    r5_5,
    [&]() -> AlVal {
      return al_and(
        r5_6,
        [&]() -> AlVal {
          return al_and(r5_7, [&]() -> AlVal { return al_and(r4_5, [&]() -> AlVal { return r4_13; }); });
        }
      );
    }
  );
}

/// Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_w2c(auto laws, auto tmp_dir) {
  const auto r1 = xao_st_w2c_type_decls(laws, tmp_dir);
  const auto r2 = xao_st_w2c_gen_headers(laws, tmp_dir);
  const auto r3 = xao_st_w2c_containers(laws, tmp_dir);
  const auto r4 = xao_st_w2c_stdlib_helpers(laws, tmp_dir);
  return al_and(
    r1,
    [&]() -> AlVal {
      return al_and(r2, [&]() -> AlVal { return al_and(r3, [&]() -> AlVal { return r4; }); });
    }
  );
}

/// w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_w2c_type_decls(auto laws, auto tmp_dir) {
  const auto type_src = al_cat("(type IntVec (vec i64))\n", "(type (PairOf a b) (pair a b))\n", "(def use-type ((x i64)) -> i64 (fx+ x 0))\n", "(module TM\n", "  (type LocalPV (pvec i64))\n", "  (type (Res ok err) (pair ok err))\n", "  (def inner ((n i64)) -> i64 (fx* n 1)))\n");
  const auto type_exp = sexp(
    sexp(al_sym("type"), al_sym("intvec"), sexp(al_sym("vec"), al_sym("i64"))),
    sexp(
      al_sym("type"),
      sexp(al_sym("pairof"), al_sym("a"), al_sym("b")),
      sexp(al_sym("pair"), al_sym("a"), al_sym("b"))
    ),
    sexp(
      al_sym("def"),
      al_sym("use-type"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("x")
    ),
    sexp(
      al_sym("module"),
      al_sym("tm"),
      sexp(al_sym("type"), al_sym("localpv"), sexp(al_sym("pvec"), al_sym("i64"))),
      sexp(
        al_sym("type"),
        sexp(al_sym("res"), al_sym("ok"), al_sym("err")),
        sexp(al_sym("pair"), al_sym("ok"), al_sym("err"))
      ),
      sexp(
        al_sym("def"),
        al_sym("inner"),
        sexp(sexp(al_sym("n"), al_sym("i64"))),
        al_sym("->"),
        al_sym("i64"),
        al_sym("n")
      )
    )
  );
  const auto pt = xao_parse_program(type_src);
  const auto t_type_ok = al_and(
    al_head(pt),
    [&]() -> AlVal {
      return al_and(
        [&]() -> AlVal {
          const auto [of, _sv, _cr] = xao_optimize_program_guarded(
            al_tail(pt),
            laws,
            int64_t{4},
            int64_t{250},
            nullptr,
            tmp_dir
          );
          return al_equal(of, type_exp);
        }(),
        [&]() -> AlVal {
          return (!(al_is_null(al_head(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")))));
        }
      );
    }
  );
  const auto r1 = xao_st_report(
    "w2c-type-decls-passthrough",
    t_type_ok,
    (al_truthy(t_type_ok) ? "top-level and module (type ...) passed through without strict-mode fallback" : "type decl passthrough or strict-mode check failed")
  );
  return r1;
}

/// w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_w2c_gen_headers(auto laws, auto tmp_dir) {
  const auto gen_src = al_cat("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n", "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n", "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n", "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n", "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n", "(module GM\n", "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n");
  const auto gen_exp = sexp(
    sexp(
      al_sym("def"),
      sexp(al_sym("swap"), al_sym("a"), al_sym("b")),
      sexp(sexp(al_sym("x"), al_sym("a")), sexp(al_sym("y"), al_sym("b"))),
      al_sym("->"),
      sexp(al_sym("pair"), al_sym("b"), al_sym("a")),
      sexp(al_sym("cons"), al_sym("y"), sexp(al_sym("if"), true, al_sym("x"), al_sym("y")))
    ),
    sexp(
      al_sym("def-"),
      sexp(al_sym("id"), al_sym("a")),
      sexp(sexp(al_sym("x"), al_sym("a"))),
      al_sym("->"),
      sexp(al_sym("a"), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))),
      al_sym("x")
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("keep-big"), al_sym("a")),
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("x"), al_sym("a"))),
      al_sym("->"),
      al_sym("a"),
      sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("opt-i64"), al_sym("a")),
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("x"), al_sym("a"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("n")
    ),
    sexp(
      al_sym("defun-local"),
      sexp(al_sym("loc-id"), al_sym("a")),
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("x"), al_sym("a"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("n")
    ),
    sexp(
      al_sym("module"),
      al_sym("gm"),
      sexp(
        al_sym("def"),
        sexp(al_sym("m-opt"), al_sym("a")),
        sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("x"), al_sym("a"))),
        al_sym("->"),
        al_sym("i64"),
        al_sym("n")
      )
    )
  );
  const auto pg = xao_parse_program(gen_src);
  const auto gen_opt_ok = al_and(
    al_head(pg),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, _sv, _cr] = xao_optimize_program_guarded(
          al_tail(pg),
          laws,
          int64_t{4},
          int64_t{250},
          nullptr,
          tmp_dir
        );
        return al_equal(of, gen_exp);
      }();
    }
  );
  const auto gen_sh_src = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n";
  const auto gen_sh_ok = xao_st_check_prog(
    "w2c-gen-fn-shadow",
    gen_sh_src,
    sexp(
      sexp(
        al_sym("def"),
        sexp(al_sym("car"), al_sym("a")),
        sexp(sexp(al_sym("x"), al_sym("a"))),
        al_sym("->"),
        al_sym("a"),
        al_sym("x")
      ),
      sexp(
        al_sym("def"),
        al_sym("f"),
        sexp(al_sym("x")),
        sexp(al_sym("car"), sexp(al_sym("cons"), al_sym("x"), int64_t{1}))
      )
    ),
    laws
  );
  const auto gen_imp_forms = al_tail(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"));
  const auto gen_imp_map = xao_find_impure_defuns(gen_imp_forms);
  const auto gen_imp_ok = (al_has(gen_imp_map, al_sym("imp")) && (!(al_has(gen_imp_map, al_sym("ok")))));
  const auto gen_mac_src = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n";
  const auto gen_mac_p = xao_parse_program(gen_mac_src);
  const auto gen_mac_ok = al_and(
    al_head(gen_mac_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, _sv, _cr] = xao_optimize_program_guarded(
          al_tail(gen_mac_p),
          laws,
          int64_t{4},
          int64_t{250},
          nullptr,
          tmp_dir
        );
        return al_equal(of, sexp(
          sexp(al_sym("defmacro"), al_sym("mym"), sexp(al_sym("x")), al_sym("x")),
          sexp(
            al_sym("def"),
            sexp(al_sym("use-m"), al_sym("a")),
            sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("x"), al_sym("a"))),
            al_sym("->"),
            al_sym("i64"),
            sexp(al_sym("mym"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0}))
          )
        ));
      }();
    }
  );
  const auto gen_cert_p = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))");
  const auto gen_cert_ok = al_and(
    al_head(gen_cert_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, _sv, cr] = xao_optimize_program_cert_ex(al_tail(gen_cert_p), laws, int64_t{4}, int64_t{250}, true);
        return al_and(
          al_equal(of, sexp(
            sexp(
              al_sym("def"),
              sexp(al_sym("id-lean"), al_sym("a")),
              sexp(sexp(al_sym("x"), al_sym("i64")), sexp(al_sym("y"), al_sym("a"))),
              al_sym("->"),
              al_sym("i64"),
              al_sym("x")
            )
          )),
          [&]() -> AlVal {
            return xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_id_lean_sound");
          }
        );
      }();
    }
  );
  const auto gen_bad_p = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n");
  const auto gen_bad_ok = al_and(
    al_head(gen_bad_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, _sv, _cr] = xao_optimize_program_guarded(
          al_tail(gen_bad_p),
          laws,
          int64_t{4},
          int64_t{250},
          nullptr,
          tmp_dir
        );
        return al_equal(of, sexp(
          sexp(
            al_sym("def"),
            sexp(al_sym("bad")),
            sexp(al_sym("x")),
            sexp(al_sym("+"), al_sym("x"), int64_t{0})
          ),
          sexp(
            al_sym("def"),
            sexp(al_sym("bad2"), int64_t{1}),
            sexp(al_sym("x")),
            sexp(al_sym("+"), al_sym("x"), int64_t{0})
          )
        ));
      }();
    }
  );
  const auto gen_thr_ok = (al_is_null(al_head(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)"))) &&
    (!(al_is_null(al_head(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)"))))));
  const auto r2 = xao_st_report(
    "w2c-gen-fn-headers",
    al_and(
      gen_opt_ok,
      [&]() -> AlVal {
        return al_and(
          gen_sh_ok,
          [&]() -> AlVal {
            return al_and(
              gen_imp_ok,
              [&]() -> AlVal {
                return al_and(
                  gen_mac_ok,
                  [&]() -> AlVal {
                    return al_and(
                      gen_cert_ok,
                      [&]() -> AlVal {
                        return al_and(gen_bad_ok, [&]() -> AlVal { return gen_thr_ok; });
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }
    ),
    "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked"
  );
  return r2;
}

/// w2c part 3: parameterized and unique containers, nested types and refined returns.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_w2c_containers(auto laws, [[maybe_unused]] auto tmp_dir) {
  const auto tp_a = al_put(AlMap{}, "a", true);
  const auto ctors_ok = al_and(
    xao_builtin_type_ctor_p("pvec"),
    [&]() -> AlVal {
      return al_and(
        xao_builtin_type_ctor_p("!vec"),
        [&]() -> AlVal {
          return al_and(
            xao_builtin_type_ctor_p("!map"),
            [&]() -> AlVal {
              return al_and(
                xao_builtin_type_ctor_p("fn"),
                [&]() -> AlVal {
                  return al_and(
                    xao_known_field_type_p(al_sym("pvec")),
                    [&]() -> AlVal {
                      return al_and(
                        xao_known_field_type_p(al_sym("fn")),
                        [&]() -> AlVal {
                          return al_and(
                            xao_known_field_type_p(sexp(al_sym("!vec"), al_sym("i64"))),
                            [&]() -> AlVal {
                              return al_and(
                                xao_known_field_type_p(sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64")))),
                                [&]() -> AlVal {
                                  return al_and(
                                    xao_known_field_type_p(sexp(al_sym("!map"), al_sym("str"), sexp(al_sym("pvec"), al_sym("i64")))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xao_known_field_type_p(sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xao_type_expr_p_with(sexp(al_sym("pvec"), al_sym("i64")), nullptr, nullptr),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xao_type_expr_p_with(sexp(al_sym("!vec"), al_sym("i64")), nullptr, nullptr),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xao_type_expr_p_with(
                                                      sexp(al_sym("!map"), al_sym("str"), al_sym("i64")),
                                                      nullptr,
                                                      nullptr
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xao_type_expr_p_with(
                                                          sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64"))),
                                                          nullptr,
                                                          nullptr
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xao_type_expr_p_with(
                                                              sexp(al_sym("!vec"), sexp(al_sym("list"), al_sym("i64"))),
                                                              nullptr,
                                                              nullptr
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xao_type_expr_p_with(
                                                                  sexp(al_sym("!map"), al_sym("str"), sexp(al_sym("pvec"), al_sym("i64"))),
                                                                  nullptr,
                                                                  nullptr
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xao_type_expr_p_with(
                                                                      sexp(
                                                                        al_sym("fn"),
                                                                        sexp(sexp(al_sym("pvec"), al_sym("a")), al_sym("i64")),
                                                                        sexp(al_sym("pair"), al_sym("a"), al_sym("bool"))
                                                                      ),
                                                                      tp_a,
                                                                      nullptr
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        al_is_null(xao_type_expr_p_with(
                                                                          sexp(al_sym("vec"), sexp(al_sym("!vec"), al_sym("i64"))),
                                                                          nullptr,
                                                                          nullptr
                                                                        )),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            al_is_null(xao_type_expr_p_with(
                                                                              sexp(al_sym("!vec"), al_sym("i64"), al_sym("str")),
                                                                              nullptr,
                                                                              nullptr
                                                                            )),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                al_equal(xao_split_ret_base_type(sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64")))), sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64")))),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    al_equal(xao_split_ret_base_type(sexp(al_sym("!vec"), sexp(al_sym("list"), al_sym("i64")))), sexp(al_sym("!vec"), sexp(al_sym("list"), al_sym("i64")))),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        al_equal(xao_split_ret_base_type(sexp(al_sym("!map"), al_sym("str"), sexp(al_sym("pvec"), al_sym("i64")))), sexp(al_sym("!map"), al_sym("str"), sexp(al_sym("pvec"), al_sym("i64")))),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            al_equal(xao_split_ret_base_type(
                                                                                              sexp(
                                                                                                sexp(al_sym("!vec"), al_sym("i64")),
                                                                                                sexp(al_sym(">"), sexp(al_sym("vec-len"), al_sym("result")), int64_t{0})
                                                                                              )
                                                                                            ), sexp(al_sym("!vec"), al_sym("i64"))),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                al_equal(xao_split_ret_base_type(
                                                                                                  sexp(
                                                                                                    sexp(al_sym("pvec"), al_sym("i64")),
                                                                                                    sexp(al_sym(">"), sexp(al_sym("pvec-len"), al_sym("result")), int64_t{0})
                                                                                                  )
                                                                                                ), sexp(al_sym("pvec"), al_sym("i64"))),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    al_equal(xao_split_ret_base_type(
                                                                                                      sexp(
                                                                                                        sexp(al_sym("!map"), al_sym("str"), al_sym("i64")),
                                                                                                        sexp(al_sym(">"), sexp(al_sym("map-len"), al_sym("result")), int64_t{0})
                                                                                                      )
                                                                                                    ), sexp(al_sym("!map"), al_sym("str"), al_sym("i64"))),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        al_equal(xao_split_ret_base_type(
                                                                                                          sexp(
                                                                                                            sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64")),
                                                                                                            sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                                                                                                          )
                                                                                                        ), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"))),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            al_equal(xao_split_ret_base_type(
                                                                                                              sexp(
                                                                                                                al_sym("pvec"),
                                                                                                                sexp(al_sym(">"), sexp(al_sym("pvec-len"), al_sym("result")), int64_t{0})
                                                                                                              )
                                                                                                            ), al_sym("pvec")),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                al_equal(xao_split_ret_base_type(
                                                                                                                  sexp(
                                                                                                                    al_sym("!vec"),
                                                                                                                    sexp(al_sym(">"), sexp(al_sym("vec-len"), al_sym("result")), int64_t{0})
                                                                                                                  )
                                                                                                                ), al_sym("!vec")),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    al_equal(xao_split_ret_base_type_with(
                                                                                                                      sexp(al_sym("a"), sexp(al_sym(">"), al_sym("result"), int64_t{0})),
                                                                                                                      tp_a
                                                                                                                    ), al_sym("a")),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        al_equal(xao_split_ret_refinement_with(
                                                                                                                          sexp(al_sym("option"), sexp(al_sym("box"), al_sym("i64"))),
                                                                                                                          nullptr
                                                                                                                        ), al_cons(sexp(al_sym("option"), sexp(al_sym("box"), al_sym("i64"))), nullptr)),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            al_equal(xao_split_ret_refinement_with(
                                                                                                                              sexp(al_sym("option"), sexp(al_sym("pairof"), al_sym("i64"), al_sym("str"))),
                                                                                                                              nullptr
                                                                                                                            ), al_cons(sexp(al_sym("option"), sexp(al_sym("pairof"), al_sym("i64"), al_sym("str"))), nullptr)),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                al_equal(xao_split_ret_refinement_with(
                                                                                                                                  sexp(al_sym("option"), sexp(al_sym(">"), al_sym("result"), int64_t{0})),
                                                                                                                                  nullptr
                                                                                                                                ), al_cons(al_sym("option"), sexp(al_sym(">"), al_sym("result"), int64_t{0}))),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    al_equal(xao_split_ret_refinement_with(
                                                                                                                                      sexp(al_sym("mybox"), sexp(al_sym("!vec"), al_sym("i64"))),
                                                                                                                                      nullptr
                                                                                                                                    ), al_cons(al_sym("mybox"), sexp(al_sym("!vec"), al_sym("i64")))),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_and(
                                                                                                                                        al_is_null(xao_type_expr_loop(
                                                                                                                                          al_list(al_cons(sexp(al_sym("!vec"), al_sym("i64")), true)),
                                                                                                                                          nullptr,
                                                                                                                                          true
                                                                                                                                        )),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_and(
                                                                                                                                            al_is_null(xao_type_expr_p_with(al_sym("!"), nullptr, true)),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_and(
                                                                                                                                                al_is_null(xao_user_struct_ret_p(sexp(al_sym("pvec"), al_sym("i64")))),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_and(
                                                                                                                                                    al_is_null(xao_user_struct_ret_p(sexp(al_sym("!vec"), al_sym("i64")))),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return al_and(
                                                                                                                                                        al_is_null(xao_user_struct_ret_p(sexp(al_sym("!map"), al_sym("str"), al_sym("i64")))),
                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                          return al_and(
                                                                                                                                                            al_is_null(xao_user_struct_ret_p(sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64")))),
                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                              return al_and(
                                                                                                                                                                al_is_null(xao_user_struct_ret_p(sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64"))))),
                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                  return al_and(
                                                                                                                                                                    al_is_null(xao_user_struct_ret_p(sexp(al_sym("!vec"), sexp(al_sym("list"), al_sym("i64"))))),
                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                      return al_and(
                                                                                                                                                                        al_is_null(xao_user_struct_ret_p(
                                                                                                                                                                          sexp(
                                                                                                                                                                            sexp(al_sym("!vec"), al_sym("i64")),
                                                                                                                                                                            sexp(al_sym(">"), sexp(al_sym("vec-len"), al_sym("result")), int64_t{0})
                                                                                                                                                                          )
                                                                                                                                                                        )),
                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                          return al_and(
                                                                                                                                                                            al_is_null(xao_user_struct_ret_p(
                                                                                                                                                                              sexp(
                                                                                                                                                                                sexp(al_sym("pvec"), al_sym("i64")),
                                                                                                                                                                                sexp(al_sym(">"), sexp(al_sym("pvec-len"), al_sym("result")), int64_t{0})
                                                                                                                                                                              )
                                                                                                                                                                            )),
                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                              return al_and(
                                                                                                                                                                                al_is_null(xao_user_struct_ret_p(
                                                                                                                                                                                  sexp(
                                                                                                                                                                                    sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64")),
                                                                                                                                                                                    sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                                                                                                                                                                                  )
                                                                                                                                                                                )),
                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                  return al_and(
                                                                                                                                                                                    xao_user_struct_ret_p_with(al_sym("a"), tp_a),
                                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                                      return al_and(
                                                                                                                                                                                        xao_user_struct_ret_p(sexp(al_sym("option"), al_sym("i64"))),
                                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                                          return al_and(
                                                                                                                                                                                            xao_user_struct_ret_p(sexp(al_sym("struct"), al_sym("foo"))),
                                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                                              return (al_is_null(al_head(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)"))) &&
                                                                                                                                                                                                (!(al_is_null(al_head(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))"))))));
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
  const auto cont_src = al_cat("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n", "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n", "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n", "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n", "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n", "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n");
  const auto cont_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("c1"),
      sexp(
        sexp(al_sym("v"), sexp(al_sym("!vec"), al_sym("i64"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(
        sexp(al_sym("!vec"), al_sym("i64")),
        sexp(al_sym(">"), sexp(al_sym("vec-len"), al_sym("result")), int64_t{0})
      ),
      sexp(al_sym("vec-set"), al_sym("v"), int64_t{0}, al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("c2"),
      sexp(
        sexp(al_sym("pv"), sexp(al_sym("pvec"), al_sym("i64"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(
        sexp(al_sym("pvec"), al_sym("i64")),
        sexp(al_sym(">"), sexp(al_sym("pvec-len"), al_sym("result")), int64_t{0})
      ),
      sexp(al_sym("pvec-push"), al_sym("pv"), al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("c3"),
      sexp(
        sexp(al_sym("m"), sexp(al_sym("!map"), al_sym("str"), al_sym("i64"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("!map"), al_sym("str"), al_sym("i64")),
      sexp(al_sym("map-put"), al_sym("m"), "k", al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("c4"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(
        sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64")),
        sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
      ),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("y"), al_sym("i64"))),
        sexp(al_sym("+"), al_sym("y"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("c5"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("pvec"), sexp(al_sym("vec"), al_sym("i64"))),
      sexp(al_sym("pvec-push"), sexp(al_sym("pvec-empty")), sexp(al_sym("vec"), al_sym("n")))
    ),
    sexp(
      al_sym("def"),
      al_sym("c6"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("!vec"), sexp(al_sym("list"), al_sym("i64"))),
      sexp(al_sym("vec"), sexp(al_sym("list"), al_sym("n")))
    )
  );
  const auto cont_prog_ok = xao_st_check_prog("w2c-containers-prog", cont_src, cont_exp, laws);
  const auto r3 = xao_st_report(
    "w2c-param-unique-containers",
    al_and(ctors_ok, [&]() -> AlVal { return cont_prog_ok; }),
    "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled"
  );
  return r3;
}

/// w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_w2c_stdlib_helpers(auto laws, auto tmp_dir) {
  const auto helpers_pure_ok = al_and(
    xao_pure_op_p(al_sym("map-get-or")),
    [&]() -> AlVal {
      return al_and(
        xao_pure_op_p(al_sym("get-or")),
        [&]() -> AlVal {
          return al_and(
            xao_pure_op_p(al_sym("vec-get-or")),
            [&]() -> AlVal {
              return al_and(
                xao_pure_op_p(al_sym("pvec-get-or")),
                [&]() -> AlVal {
                  return al_and(
                    xao_pure_op_p(al_sym("list-head-or")),
                    [&]() -> AlVal {
                      return al_and(
                        xao_pure_op_p(al_sym("try-parse-lisp")),
                        [&]() -> AlVal {
                          return al_and(
                            xao_pure_expr_p(sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0})),
                            [&]() -> AlVal {
                              return al_and(
                                xao_pure_expr_p(sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0})),
                                [&]() -> AlVal {
                                  return al_and(
                                    xao_pure_expr_p(sexp(al_sym("vec-get-or"), al_sym("v"), int64_t{0}, int64_t{0})),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xao_pure_expr_p(sexp(al_sym("pvec-get-or"), al_sym("pv"), int64_t{0}, int64_t{0})),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xao_pure_expr_p(sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0})),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xao_pure_expr_p(sexp(al_sym("try-parse-lisp"), al_sym("s"))),
                                                [&]() -> AlVal {
                                                  return (al_is_null(xao_total_expr_p(
                                                      sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
                                                      AlMap{},
                                                      AlMap{}
                                                    )) &&
                                                    al_is_null(xao_total_expr_p(
                                                      sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
                                                      AlMap{},
                                                      AlMap{}
                                                    )) &&
                                                    al_is_null(xao_total_expr_p(
                                                      sexp(al_sym("vec-get-or"), al_sym("v"), int64_t{0}, int64_t{0}),
                                                      AlMap{},
                                                      AlMap{}
                                                    )) &&
                                                    al_is_null(xao_total_expr_p(
                                                      sexp(al_sym("pvec-get-or"), al_sym("pv"), int64_t{0}, int64_t{0}),
                                                      AlMap{},
                                                      AlMap{}
                                                    )) &&
                                                    al_is_null(xao_total_expr_p(
                                                      sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0}),
                                                      AlMap{},
                                                      AlMap{}
                                                    )) &&
                                                    al_is_null(xao_total_expr_p(sexp(al_sym("try-parse-lisp"), al_sym("s")), AlMap{}, AlMap{})));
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
        }
      );
    }
  );
  const auto helpers_sound_ok = al_and(
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("w2c-map-get-or-cond-kept", sexp(
          al_sym("if"),
          sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
          int64_t{1},
          int64_t{1}
        )),
        al_cons("w2c-get-or-carcons-kept", sexp(
          al_sym("car"),
          sexp(
            al_sym("cons"),
            int64_t{1},
            sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0})
          )
        )),
        al_cons("w2c-vec-get-or-cdrcons-kept", sexp(
          al_sym("cdr"),
          sexp(
            al_sym("cons"),
            sexp(al_sym("vec-get-or"), al_sym("v"), int64_t{0}, int64_t{0}),
            int64_t{1}
          )
        )),
        al_cons("w2c-pvec-get-or-mul0-kept", sexp(
          al_sym("*"),
          sexp(al_sym("pvec-get-or"), al_sym("pv"), int64_t{0}, int64_t{0}),
          int64_t{0}
        )),
        al_cons("w2c-list-head-or-cond-kept", sexp(
          al_sym("if"),
          sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0}),
          int64_t{1},
          int64_t{1}
        )),
        al_cons("w2c-try-parse-lisp-cond-kept", sexp(al_sym("if"), sexp(al_sym("try-parse-lisp"), al_sym("s")), int64_t{1}, int64_t{1})),
        al_cons("w2c-try-parse-lisp-carcons-kept", sexp(
          al_sym("car"),
          sexp(al_sym("cons"), int64_t{1}, sexp(al_sym("try-parse-lisp"), al_sym("s")))
        )),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    [&]() -> AlVal {
      return al_and(
        xao_st_opt_list(
          std::vector<std::vector<AlVal>>{
            al_list(
              "w2c-map-get-or-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
                  sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0})
              )
            ),
            al_list(
              "w2c-get-or-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
                  sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("get-or"), al_sym("m"), al_sym("k"), int64_t{0})
              )
            ),
            al_list(
              "w2c-vec-get-or-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("vec-get-or"), al_sym("v"), al_sym("i"), int64_t{0}),
                  sexp(al_sym("vec-get-or"), al_sym("v"), al_sym("i"), int64_t{0})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("vec-get-or"), al_sym("v"), al_sym("i"), int64_t{0})
              )
            ),
            al_list(
              "w2c-pvec-get-or-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("pvec-get-or"), al_sym("pv"), al_sym("i"), int64_t{0}),
                  sexp(al_sym("pvec-get-or"), al_sym("pv"), al_sym("i"), int64_t{0})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("pvec-get-or"), al_sym("pv"), al_sym("i"), int64_t{0})
              )
            ),
            al_list(
              "w2c-list-head-or-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0}),
                  sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("list-head-or"), al_sym("xs"), int64_t{0})
              )
            ),
            al_list(
              "w2c-try-parse-lisp-ifsame",
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(
                  al_sym("if"),
                  al_sym("c"),
                  sexp(al_sym("try-parse-lisp"), al_sym("s")),
                  sexp(al_sym("try-parse-lisp"), al_sym("s"))
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("c"), int64_t{1})),
                sexp(al_sym("try-parse-lisp"), al_sym("s"))
              )
            ),
          },
          al_narrow<std::vector<std::vector<AlVal>>>(laws)
        ),
        [&]() -> AlVal {
          return al_and(
            xao_st_kept(
              "w2c-map-get-or-impure-arg",
              sexp(
                al_sym("if"),
                al_sym("c"),
                sexp(al_sym("map-get-or"), sexp(al_sym("print"), int64_t{1}), al_sym("k"), int64_t{0}),
                sexp(al_sym("map-get-or"), sexp(al_sym("print"), int64_t{1}), al_sym("k"), int64_t{0})
              ),
              laws
            ),
            [&]() -> AlVal {
              return xao_st_check_prog(
                "w2c-shadow-map-get-or",
                "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))",
                sexp(
                  sexp(
                    al_sym("def"),
                    al_sym("map-get-or"),
                    sexp(al_sym("m"), al_sym("k"), al_sym("d")),
                    al_sym("!io"),
                    sexp(al_sym("print"), al_sym("k")),
                    al_sym("d")
                  ),
                  sexp(
                    al_sym("def"),
                    al_sym("f"),
                    sexp(al_sym("c"), al_sym("m"), al_sym("k")),
                    sexp(
                      al_sym("if"),
                      al_sym("c"),
                      sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0}),
                      sexp(al_sym("map-get-or"), al_sym("m"), al_sym("k"), int64_t{0})
                    )
                  )
                ),
                laws
              );
            }
          );
        }
      );
    }
  );
  const auto helpers_imp_forms = al_tail(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"));
  const auto helpers_imp_map = xao_find_impure_defuns(helpers_imp_forms);
  const auto helpers_imp_ok = ((!(al_has(helpers_imp_map, al_sym("lk")))) && (!(al_has(helpers_imp_map, al_sym("tp")))));
  const auto drop_lres = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("drop-snd"),
        sexp(al_sym("x"), al_sym("y")),
        sexp(al_sym("keep-first"), al_sym("x"), al_sym("y")),
        al_sym("x")
      )
    )
  );
  const auto drop_laws = al_if(al_truthy(al_head(drop_lres)), [&]() { return xao_append_fast(laws, al_tail(drop_lres)); }, [&]() { return laws; });
  const auto m1_add_p = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))");
  const auto m1_add_ok = al_and(
    al_head(m1_add_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, sv, _cr] = xao_optimize_program_guarded(
          al_tail(m1_add_p),
          drop_laws,
          int64_t{4},
          int64_t{250},
          nullptr,
          tmp_dir
        );
        return (al_equal(of, sexp(
            sexp(
              al_sym("def"),
              al_sym("f"),
              sexp(sexp(al_sym("a"), al_sym("i64")), sexp(al_sym("x"), al_sym("any"))),
              al_sym("x")
            )
          )) &&
          (al_at_c<1>(sv) == int64_t{1}) &&
          (al_at_c<2>(sv) == int64_t{0}) &&
          (al_at_c<5>(sv) == int64_t{1}));
      }();
    }
  );
  const auto m1_custom_ok = al_and(
    al_head(drop_lres),
    [&]() -> AlVal {
      return al_and(
        xao_st_kept(
          "w2c-m1-custom-drop-map-get-or-kept",
          sexp(
            al_sym("keep-first"),
            al_sym("x"),
            sexp(al_sym("map-get-or"), al_sym("m"), "k", int64_t{0})
          ),
          drop_laws
        ),
        [&]() -> AlVal {
          return al_and(
            xao_st_kept(
              "w2c-m1-custom-drop-try-parse-kept",
              sexp(al_sym("keep-first"), al_sym("x"), sexp(al_sym("try-parse-lisp"), al_sym("s"))),
              drop_laws
            ),
            [&]() -> AlVal {
              return al_and(
                xao_st_check_opt(
                  "w2c-m1-custom-drop-lit-ok",
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("x"), int64_t{1})),
                    sexp(al_sym("keep-first"), al_sym("x"), int64_t{42})
                  ),
                  sexp(al_sym("let"), sexp(sexp(al_sym("x"), int64_t{1})), al_sym("x")),
                  drop_laws
                ),
                [&]() -> AlVal {
                  return xao_st_report(
                    "w2c-m1-custom-drop-total-add-ok",
                    m1_add_ok,
                    "custom dropping law drops provably total (+ a 1) on i64 param"
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  const auto r4 = xao_st_report(
    "w2c-pure-stdlib-helpers",
    al_and(
      helpers_pure_ok,
      [&]() -> AlVal {
        return al_and(
          helpers_sound_ok,
          [&]() -> AlVal {
            return al_and(helpers_imp_ok, [&]() -> AlVal { return m1_custom_ok; });
          }
        );
      }
    ),
    "6 pure stdlib helpers pure/non-total classification and soundness guards verified"
  );
  return r4;
}

/// Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
/// each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
// effects: (!io !fs !try)
[[nodiscard]] bool xao_st_test_r16_import_cache(std::string tmp_dir) {
  const auto root = xao_path_join(tmp_dir, "r16dia");
  [[maybe_unused]] const auto _m = al_sys_mkdir(root);
  [[maybe_unused]] const auto _d = al_write_file(xao_path_join(root, "dmod.aln"), "(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n");
  [[maybe_unused]] const auto _b = al_write_file(xao_path_join(root, "bmod.aln"), "(module bmod (import dmod) (export bval) (def bval () 1))\n");
  [[maybe_unused]] const auto _c = al_write_file(xao_path_join(root, "cmod.aln"), "(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n");
  const auto pp = xao_parse_program("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))");
  const auto forms = al_if(al_truthy(al_head(pp)), [&]() { return al_tail(pp); }, [&]() { return nullptr; });
  const auto [m, unres, _me, _et, _es, vis, _mt, pc] = xao_mg_import_loop_t(
    xao_mg_imports(forms, nullptr),
    forms,
    al_list(root),
    AlMap{},
    nullptr,
    AlMap{},
    AlMap{},
    nullptr,
    AlMap{},
    AlMap{},
    AlMap{}
  );
  return al_truthy(xao_st_report(
    "r16-import-diamond-parse-once",
    al_and(
      al_head(pp),
      [&]() -> AlVal {
        return ((!al_truthy(unres)) &&
          (al_len(pc) == int64_t{3}) &&
          (al_len(vis) == int64_t{3}) &&
          al_has(m, al_sym("dmac")) &&
          al_has(m, al_sym("dmod/dmac")) &&
          al_has(m, al_sym("dd/dmac")) &&
          al_has(m, al_sym("d2/dmac")));
      }
    ),
    "diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias"
  ));
}

/// Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_n07_import_soundness(auto laws, auto tmp_dir) {
  const auto rel_root = xao_path_join(tmp_dir, "n07rel");
  const auto rel_sub = xao_path_join(rel_root, "sub");
  const auto lib1 = xao_path_join(tmp_dir, "n07lib1");
  const auto lib1_sub = xao_path_join(lib1, "sub");
  const auto lib2 = xao_path_join(tmp_dir, "n07lib2");
  const auto lib2_sub = xao_path_join(lib2, "sub");
  const auto empty_dir = xao_path_join(tmp_dir, "n07empty");
  [[maybe_unused]] const auto _m1 = al_sys_mkdir(rel_root);
  [[maybe_unused]] const auto _m2 = al_sys_mkdir(rel_sub);
  [[maybe_unused]] const auto _m3 = al_sys_mkdir(lib1);
  [[maybe_unused]] const auto _m4 = al_sys_mkdir(lib1_sub);
  [[maybe_unused]] const auto _m5 = al_sys_mkdir(lib2);
  [[maybe_unused]] const auto _m6 = al_sys_mkdir(lib2_sub);
  [[maybe_unused]] const auto _m7 = al_sys_mkdir(empty_dir);
  const auto evil_src = al_cat("(module sub.evil\n", "  (export fx+ fx-)\n", "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "  (def fx- (a b) 777))\n");
  const auto sneaky_src = al_cat("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "(module sub.sneaky\n", "  (export foo)\n", "  (def foo () 42))\n");
  const auto badmid_src = al_cat("(module sub.badmid\n", "  (import sub.doesnotexist)\n", "  (export ok)\n", "  (def ok () 1))\n");
  [[maybe_unused]] const auto _w1 = al_write_file(xao_path_join(rel_sub, "evil.aln"), evil_src);
  [[maybe_unused]] const auto _w2 = al_write_file(xao_path_join(rel_sub, "sneaky.aln"), sneaky_src);
  [[maybe_unused]] const auto _w3 = al_write_file(xao_path_join(rel_sub, "badmid.aln"), badmid_src);
  [[maybe_unused]] const auto _w4 = al_write_file(xao_path_join(lib1_sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n");
  [[maybe_unused]] const auto _w5 = al_write_file(xao_path_join(lib2_sub, "evil.aln"), evil_src);
  const auto body_src = al_cat("(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n");
  const auto r1 = xao_st_n07_unresolved(laws, tmp_dir, rel_root, empty_dir, body_src);
  const auto r2 = xao_st_n07_dotted(laws, tmp_dir, rel_root, lib1, lib2, empty_dir, body_src);
  const auto r3 = xao_st_n07_as_only(laws, tmp_dir, rel_root, empty_dir, body_src);
  const auto r4 = xao_st_n07_cli_lib_dir(laws, tmp_dir, lib1, lib2);
  return al_and(
    r1,
    [&]() -> AlVal {
      return al_and(r2, [&]() -> AlVal { return al_and(r3, [&]() -> AlVal { return r4; }); });
    }
  );
}

/// n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_n07_unresolved(auto laws, [[maybe_unused]] auto tmp_dir, auto rel_root, auto empty_dir, auto body_src) {
  const auto p_bare = xao_parse_program(al_cat("(import nonexistent)\n", body_src));
  const auto p_dot = xao_parse_program(al_cat("(import sub.nonexistent)\n", body_src));
  const auto p_trav = xao_parse_program(al_cat("(import |../evil|)\n", body_src));
  const auto p_badopt = xao_parse_program(al_cat("(import sub.evil :hiding (+))\n", body_src));
  const auto p_trans = xao_parse_program(al_cat("(import sub.badmid)\n", body_src));
  const auto unres_ok = al_and(
    al_head(p_bare),
    [&]() -> AlVal {
      return al_and(
        al_head(p_dot),
        [&]() -> AlVal {
          return al_and(
            al_head(p_trav),
            [&]() -> AlVal {
              return al_and(
                al_head(p_badopt),
                [&]() -> AlVal {
                  return al_and(
                    al_head(p_trans),
                    [&]() -> AlVal {
                      return al_and(
                        [&]() -> AlVal {
                          const auto [of1, sv1, cr1] = xao_optimize_program_guarded_ex(
                            al_tail(p_bare),
                            laws,
                            int64_t{4},
                            int64_t{250},
                            true,
                            empty_dir,
                            nullptr
                          );
                          const auto lean1 = xao_emit_lean_proof_text(cr1, laws);
                          return al_and(
                            al_equal(of1, al_tail(p_bare)),
                            [&]() -> AlVal {
                              return al_and(
                                (al_at_c<0>(sv1) == int64_t{4}),
                                [&]() -> AlVal {
                                  return al_and(
                                    (al_at_c<1>(sv1) == int64_t{0}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        (al_at_c<2>(sv1) == int64_t{0}),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_null(cr1),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xao_str_contains_p(lean1, "def usedLaws : List String :=\n  []"),
                                                [&]() -> AlVal {
                                                  return ((!(al_truthy(xao_str_contains_p(lean1, "theorem opt_f_sound")))) &&
                                                    (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_g_sound")))) &&
                                                    (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_h_sound")))) &&
                                                    (!(al_truthy(xao_str_contains_p(lean1, "theorem opt_k_sound")))));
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
                        }(),
                        [&]() -> AlVal {
                          return al_and(
                            [&]() -> AlVal {
                              const auto [of2, sv2, cr2] = xao_optimize_program_guarded_ex(
                                al_tail(p_dot),
                                laws,
                                int64_t{4},
                                int64_t{250},
                                true,
                                empty_dir,
                                nullptr
                              );
                              return (al_equal(of2, al_tail(p_dot)) &&
                                (al_at_c<1>(sv2) == int64_t{0}) &&
                                (al_at_c<2>(sv2) == int64_t{0}) &&
                                al_is_null(cr2));
                            }(),
                            [&]() -> AlVal {
                              return al_and(
                                [&]() -> AlVal {
                                  const auto [of3, sv3, cr3] = xao_optimize_program_guarded_ex(
                                    al_tail(p_trav),
                                    laws,
                                    int64_t{4},
                                    int64_t{250},
                                    true,
                                    rel_root,
                                    nullptr
                                  );
                                  return (al_equal(of3, al_tail(p_trav)) && (al_at_c<1>(sv3) == int64_t{0}) && al_is_null(cr3));
                                }(),
                                [&]() -> AlVal {
                                  return al_and(
                                    [&]() -> AlVal {
                                      const auto [of4, sv4, cr4] = xao_optimize_program_guarded_ex(
                                        al_tail(p_badopt),
                                        laws,
                                        int64_t{4},
                                        int64_t{250},
                                        true,
                                        rel_root,
                                        nullptr
                                      );
                                      return (al_equal(of4, al_tail(p_badopt)) && (al_at_c<1>(sv4) == int64_t{0}) && al_is_null(cr4));
                                    }(),
                                    [&]() -> AlVal {
                                      return [&]() -> AlVal {
                                        const auto [of5, sv5, cr5] = xao_optimize_program_guarded_ex(
                                          al_tail(p_trans),
                                          laws,
                                          int64_t{4},
                                          int64_t{250},
                                          true,
                                          rel_root,
                                          nullptr
                                        );
                                        return (al_equal(of5, al_tail(p_trans)) && (al_at_c<1>(sv5) == int64_t{0}) && al_is_null(cr5));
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
  const auto r1 = xao_st_report(
    "n07-unresolved-imports-fail-closed",
    unres_ok,
    "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0"
  );
  return r1;
}

/// n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_n07_dotted(auto laws, [[maybe_unused]] auto tmp_dir, auto rel_root, auto lib1, auto lib2, auto empty_dir, auto body_src) {
  const auto p_evil = xao_parse_program(al_cat("(import sub.evil)\n", body_src));
  const auto exp_evil = sexp(
    sexp(al_sym("import"), al_sym("sub.evil")),
    sexp(
      al_sym("def"),
      al_sym("f"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
    ),
    sexp(
      al_sym("def"),
      al_sym("g"),
      nullptr,
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx+"), int64_t{10}, int64_t{3})
    ),
    sexp(
      al_sym("def"),
      al_sym("h"),
      nullptr,
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx-"), int64_t{5}, int64_t{5})
    ),
    sexp(
      al_sym("def"),
      al_sym("k"),
      sexp(sexp(al_sym("y"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("y")
    )
  );
  const auto res_rel_ok = al_and(
    al_head(p_evil),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, sv, cr] = xao_optimize_program_guarded_ex(
          al_tail(p_evil),
          laws,
          int64_t{4},
          int64_t{250},
          true,
          rel_root,
          nullptr
        );
        const auto lean_txt = xao_emit_lean_proof_text(cr, laws);
        return al_and(
          al_equal(of, exp_evil),
          [&]() -> AlVal {
            return al_and(
              (al_at_c<1>(sv) == int64_t{1}),
              [&]() -> AlVal {
                return al_and(
                  (al_at_c<2>(sv) == int64_t{1}),
                  [&]() -> AlVal {
                    return al_and(
                      xao_str_contains_p(lean_txt, "theorem opt_k_sound"),
                      [&]() -> AlVal {
                        return ((!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_f_sound")))) &&
                          (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_g_sound")))) &&
                          (!(al_truthy(xao_str_contains_p(lean_txt, "theorem opt_h_sound")))));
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
  const auto res_libdir_ok = al_and(
    al_head(p_evil),
    [&]() -> AlVal {
      return al_and(
        [&]() -> AlVal {
          const auto [of0, sv0, cr0] = xao_optimize_program_guarded_ex(
            al_tail(p_evil),
            laws,
            int64_t{4},
            int64_t{250},
            true,
            empty_dir,
            nullptr
          );
          return (al_equal(of0, al_tail(p_evil)) &&
            (al_at_c<1>(sv0) == int64_t{0}) &&
            (al_at_c<2>(sv0) == int64_t{0}) &&
            al_is_null(cr0));
        }(),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto [of1, sv1, cr1] = xao_optimize_program_guarded_ex(
              al_tail(p_evil),
              laws,
              int64_t{4},
              int64_t{250},
              true,
              empty_dir,
              al_list(lib1, lib2)
            );
            return (al_equal(of1, exp_evil) &&
              (al_at_c<1>(sv1) == int64_t{1}) &&
              (al_at_c<2>(sv1) == int64_t{1}) &&
              (!al_is_null(cr1)));
          }();
        }
      );
    }
  );
  const auto r2 = xao_st_report(
    "n07-dotted-import-rel-and-libdir",
    al_and(res_rel_ok, [&]() -> AlVal { return res_libdir_ok; }),
    "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)"
  );
  return r2;
}

/// n07 part 3: qualified :as and selective :only import shadowing semantics.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_n07_as_only(auto laws, [[maybe_unused]] auto tmp_dir, auto rel_root, auto empty_dir, auto body_src) {
  const auto p_as_miss = xao_parse_program(al_cat("(import sub.missing :as m)\n", body_src));
  const auto p_as_res = xao_parse_program(al_cat("(import sub.evil :as e)\n", "(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (e/fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n"));
  const auto p_as_sneak = xao_parse_program(al_cat("(import sub.sneaky :as s)\n", "(def g () -> i64 (fx+ 10 3))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n"));
  const auto p_only_plus = xao_parse_program(al_cat("(import sub.evil :only (fx+))\n", body_src));
  const auto p_only_empty = xao_parse_program(al_cat("(import sub.evil :only ())\n", body_src));
  const auto as_only_ok = al_and(
    al_head(p_as_miss),
    [&]() -> AlVal {
      return al_and(
        al_head(p_as_res),
        [&]() -> AlVal {
          return al_and(
            al_head(p_as_sneak),
            [&]() -> AlVal {
              return al_and(
                al_head(p_only_plus),
                [&]() -> AlVal {
                  return al_and(
                    al_head(p_only_empty),
                    [&]() -> AlVal {
                      return al_and(
                        [&]() -> AlVal {
                          const auto [ofm, svm, crm] = xao_optimize_program_guarded_ex(
                            al_tail(p_as_miss),
                            laws,
                            int64_t{4},
                            int64_t{250},
                            true,
                            empty_dir,
                            nullptr
                          );
                          return (al_equal(ofm, al_tail(p_as_miss)) &&
                            (al_at_c<1>(svm) == int64_t{0}) &&
                            (al_at_c<2>(svm) == int64_t{0}) &&
                            al_is_null(crm));
                        }(),
                        [&]() -> AlVal {
                          return al_and(
                            [&]() -> AlVal {
                              const auto [ofr, svr, _crr] = xao_optimize_program_guarded_ex(
                                al_tail(p_as_res),
                                laws,
                                int64_t{4},
                                int64_t{250},
                                nullptr,
                                rel_root,
                                nullptr
                              );
                              return (al_equal(ofr, sexp(
                                  sexp(al_sym("import"), al_sym("sub.evil"), al_sym(":as"), al_sym("e")),
                                  sexp(
                                    al_sym("def"),
                                    al_sym("f"),
                                    sexp(sexp(al_sym("x"), al_sym("i64"))),
                                    al_sym("->"),
                                    al_sym("i64"),
                                    al_sym("x")
                                  ),
                                  sexp(
                                    al_sym("def"),
                                    al_sym("g"),
                                    nullptr,
                                    al_sym("->"),
                                    al_sym("i64"),
                                    sexp(al_sym("e/fx+"), int64_t{10}, int64_t{3})
                                  ),
                                  sexp(al_sym("def"), al_sym("h"), nullptr, al_sym("->"), al_sym("i64"), int64_t{0})
                                )) &&
                                (al_at_c<1>(svr) == int64_t{2}));
                            }(),
                            [&]() -> AlVal {
                              return al_and(
                                [&]() -> AlVal {
                                  const auto [ofs, svs, _crs] = xao_optimize_program_guarded_ex(
                                    al_tail(p_as_sneak),
                                    laws,
                                    int64_t{4},
                                    int64_t{250},
                                    nullptr,
                                    rel_root,
                                    nullptr
                                  );
                                  return (al_equal(ofs, sexp(
                                      sexp(al_sym("import"), al_sym("sub.sneaky"), al_sym(":as"), al_sym("s")),
                                      sexp(
                                        al_sym("def"),
                                        al_sym("g"),
                                        nullptr,
                                        al_sym("->"),
                                        al_sym("i64"),
                                        sexp(al_sym("fx+"), int64_t{10}, int64_t{3})
                                      ),
                                      sexp(
                                        al_sym("def"),
                                        al_sym("k"),
                                        sexp(sexp(al_sym("y"), al_sym("i64"))),
                                        al_sym("->"),
                                        al_sym("i64"),
                                        al_sym("y")
                                      )
                                    )) &&
                                    (al_at_c<1>(svs) == int64_t{1}));
                                }(),
                                [&]() -> AlVal {
                                  return al_and(
                                    [&]() -> AlVal {
                                      const auto [ofo, svo, _cro] = xao_optimize_program_guarded_ex(
                                        al_tail(p_only_plus),
                                        laws,
                                        int64_t{4},
                                        int64_t{250},
                                        nullptr,
                                        rel_root,
                                        nullptr
                                      );
                                      return (al_equal(ofo, sexp(
                                          sexp(al_sym("import"), al_sym("sub.evil"), al_sym(":only"), sexp(al_sym("fx+"))),
                                          sexp(
                                            al_sym("def"),
                                            al_sym("f"),
                                            sexp(sexp(al_sym("x"), al_sym("i64"))),
                                            al_sym("->"),
                                            al_sym("i64"),
                                            sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
                                          ),
                                          sexp(
                                            al_sym("def"),
                                            al_sym("g"),
                                            nullptr,
                                            al_sym("->"),
                                            al_sym("i64"),
                                            sexp(al_sym("fx+"), int64_t{10}, int64_t{3})
                                          ),
                                          sexp(al_sym("def"), al_sym("h"), nullptr, al_sym("->"), al_sym("i64"), int64_t{0}),
                                          sexp(
                                            al_sym("def"),
                                            al_sym("k"),
                                            sexp(sexp(al_sym("y"), al_sym("i64"))),
                                            al_sym("->"),
                                            al_sym("i64"),
                                            al_sym("y")
                                          )
                                        )) &&
                                        (al_at_c<1>(svo) == int64_t{2}));
                                    }(),
                                    [&]() -> AlVal {
                                      return [&]() -> AlVal {
                                        const auto [ofe, sve, _cre] = xao_optimize_program_guarded_ex(
                                          al_tail(p_only_empty),
                                          laws,
                                          int64_t{4},
                                          int64_t{250},
                                          nullptr,
                                          rel_root,
                                          nullptr
                                        );
                                        return (al_equal(ofe, sexp(
                                            sexp(al_sym("import"), al_sym("sub.evil"), al_sym(":only"), nullptr),
                                            sexp(
                                              al_sym("def"),
                                              al_sym("f"),
                                              sexp(sexp(al_sym("x"), al_sym("i64"))),
                                              al_sym("->"),
                                              al_sym("i64"),
                                              al_sym("x")
                                            ),
                                            sexp(al_sym("def"), al_sym("g"), nullptr, al_sym("->"), al_sym("i64"), int64_t{13}),
                                            sexp(al_sym("def"), al_sym("h"), nullptr, al_sym("->"), al_sym("i64"), int64_t{0}),
                                            sexp(
                                              al_sym("def"),
                                              al_sym("k"),
                                              sexp(sexp(al_sym("y"), al_sym("i64"))),
                                              al_sym("->"),
                                              al_sym("i64"),
                                              al_sym("y")
                                            )
                                          )) &&
                                          (al_at_c<1>(sve) == int64_t{4}));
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
  const auto r3 = xao_st_report(
    "n07-import-as-and-only-semantics",
    as_only_ok,
    "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics"
  );
  return r3;
}

/// n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_n07_cli_lib_dir([[maybe_unused]] auto laws, auto tmp_dir, auto lib1, auto lib2) {
  const auto cli_res = xao_parse_args_loop(
    al_list("--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"),
    xao_default_opts()
  );
  const auto cli_miss = xao_parse_args_loop(al_list("--lib-dir"), xao_default_opts());
  const auto cli_ovf = xao_parse_args_loop(al_list("--iters", "2305843009213693954"), xao_default_opts());
  const auto cli_ok = al_and(
    al_head(cli_res),
    [&]() -> AlVal {
      return (al_equal(al_reverse(al_get(al_tail(cli_res), "lib-dirs")), al_list(lib1, lib2)) &&
        al_is_null(xao_validate_lib_dirs(al_list(lib1, lib2))) &&
        (!(al_is_null(xao_validate_lib_dirs(al_list(xao_path_join(tmp_dir, "no-such-dir")))))) &&
        al_is_null(al_head(cli_miss)) &&
        al_is_null(al_head(cli_ovf)) &&
        al_equal(xao_parse_uint("000100"), int64_t{100}) &&
        al_equal(xao_parse_uint("1152921504606846975"), int64_t{1152921504606846975LL}) &&
        al_is_null(xao_parse_uint("1152921504606846976")));
    }
  );
  const auto r4 = xao_st_report(
    "n07-cli-lib-dir-flag",
    cli_ok,
    "repeatable --lib-dir preserves order and validates existing directories"
  );
  return r4;
}

/// Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_t7(auto laws, auto tmp_dir) {
  const auto tp_a = al_put(AlMap{}, "a", true);
  const auto ep_e = al_put(AlMap{}, "!e", true);
  const auto lmap = xao_build_law_map(laws);
  const auto iv_n = al_put(AlMap{}, al_sym("n"), al_sym("fix"));
  const auto r1 = xao_st_t7_values_bind(laws, tmp_dir, lmap, iv_n);
  const auto r2 = xao_st_t7_nullable(laws, tmp_dir, tp_a);
  const auto r3 = xao_st_t7_typed_lambda(laws, tmp_dir, ep_e, lmap, iv_n);
  const auto r4 = xao_st_t7_effect_headers(laws, tmp_dir, tp_a, ep_e);
  const auto r5 = xao_st_t7_future_tuple(laws, tmp_dir);
  const auto r6 = xao_st_t7_audit_regressions(laws, tmp_dir, ep_e);
  return al_and(
    r1,
    [&]() -> AlVal {
      return al_and(
        r2,
        [&]() -> AlVal {
          return al_and(
            r3,
            [&]() -> AlVal {
              return al_and(r4, [&]() -> AlVal { return al_and(r5, [&]() -> AlVal { return r6; }); });
            }
          );
        }
      );
    }
  );
}

/// t7 part 1: (values T1 ...) types and typed bind/mv-let binders.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_values_bind(auto laws, [[maybe_unused]] auto tmp_dir, auto lmap, auto iv_n) {
  const auto val_types_ok = al_and(
    xao_type_expr_p_with(sexp(al_sym("values"), al_sym("i64")), nullptr, nullptr),
    [&]() -> AlVal {
      return al_and(
        xao_type_expr_p_with(
          sexp(al_sym("values"), al_sym("i64"), al_sym("str")),
          nullptr,
          nullptr
        ),
        [&]() -> AlVal {
          return al_and(
            xao_type_expr_p_with(
              sexp(
                al_sym("values"),
                sexp(al_sym("?"), al_sym("i64")),
                sexp(al_sym("tuple"), al_sym("i64"), al_sym("str"))
              ),
              nullptr,
              nullptr
            ),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xao_type_expr_p_with(al_sym("values"), nullptr, true)),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(xao_type_expr_p_with(sexp(al_sym("values")), nullptr, true)),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(xao_type_expr_p_with(sexp(al_sym("values"), al_sym("!vec")), nullptr, true)),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(xao_type_expr_p_with(
                              sexp(al_sym("values"), al_sym("i64"), sexp(al_sym("!vec"), al_sym("i64"))),
                              nullptr,
                              true
                            )),
                            [&]() -> AlVal {
                              return al_and(
                                al_equal(xao_split_ret_refinement_with(
                                  sexp(al_sym("values"), sexp(al_sym("list"), al_sym("i64"))),
                                  nullptr
                                ), al_cons(sexp(al_sym("values"), sexp(al_sym("list"), al_sym("i64"))), nullptr)),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(xao_user_struct_ret_p(sexp(al_sym("values"), al_sym("i64"), al_sym("str")))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xao_valid_typed_binders_p(
                                          sexp(
                                            al_sym("a"),
                                            sexp(al_sym("b"), al_sym("i64")),
                                            sexp(al_sym("c"), sexp(al_sym("?"), al_sym("str")))
                                          )
                                        ),
                                        [&]() -> AlVal {
                                          return (al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), al_sym("!vec")), al_sym("b")))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), sexp(al_sym("!vec"), al_sym("i64"))), al_sym("b")))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), al_sym("!map"))))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), sexp(al_sym("!map"), al_sym("str"), al_sym("i64")))))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), al_sym("!i64-vec"))))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), sexp(al_sym("?"), al_sym("!vec")))))) &&
                                            al_is_null(xao_valid_typed_binders_p(sexp(sexp(al_sym("a"), al_sym("i64"), sexp(al_sym(">"), al_sym("a"), int64_t{0}))))));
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
  const auto bind_src = al_cat("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n", "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n", "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n", "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n", "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n", "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n");
  const auto bind_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("b1"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("values"), al_sym("i64"), al_sym("str")),
      sexp(al_sym("values"), al_sym("n"), "ok")
    ),
    sexp(
      al_sym("def"),
      al_sym("b2"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("bind"),
        sexp(
          sexp(al_sym("a"), al_sym("i64")),
          al_sym("b"),
          sexp(al_sym("c"), sexp(al_sym("?"), al_sym("str")))
        ),
        sexp(al_sym("values"), al_sym("n"), int64_t{2}, nullptr),
        al_sym("n")
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("b3"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("mv-let"),
        sexp(sexp(al_sym("a"), al_sym("i64")), sexp(al_sym("b"), al_sym("str"))),
        sexp(al_sym("values"), al_sym("n"), "s"),
        al_sym("n")
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("b4"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("b"), al_sym("str"))),
        sexp(al_sym("values"), "bad", "s"),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("b5"),
      nullptr,
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("fx+"), al_sym("i64")), al_sym("b")),
        sexp(al_sym("values"), int64_t{1}, int64_t{2}),
        sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("b6"),
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("v"), al_sym("vec"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("a"), al_sym("!vec")), sexp(al_sym("b"), al_sym("i64"))),
        sexp(al_sym("values"), al_sym("v"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0})),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    )
  );
  const auto bind_prog_ok = xao_st_check_prog("t7-typed-bind-prog", bind_src, bind_exp, laws);
  const auto bind_ver_ok = al_and(
    xao_verify_one_step_ctx(
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("a"), al_sym("i64")), al_sym("b")),
        sexp(al_sym("values"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0}), int64_t{1}),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      ),
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("a"), al_sym("i64")), al_sym("b")),
        sexp(al_sym("values"), al_sym("n"), int64_t{1}),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      ),
      al_sym("fxadd-zero-r"),
      al_sym("fwd"),
      lmap,
      nullptr,
      AlMap{},
      iv_n
    ),
    [&]() -> AlVal {
      return al_and(
        xao_verify_one_step_ctx(
          sexp(
            al_sym("mv-let"),
            sexp(sexp(al_sym("a"), al_sym("i64")), al_sym("b")),
            sexp(al_sym("values"), int64_t{1}, int64_t{2}),
            sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
          ),
          sexp(
            al_sym("mv-let"),
            sexp(sexp(al_sym("a"), al_sym("i64")), al_sym("b")),
            sexp(al_sym("values"), int64_t{1}, int64_t{2}),
            al_sym("n")
          ),
          al_sym("fxadd-zero-r"),
          al_sym("fwd"),
          lmap,
          nullptr,
          AlMap{},
          iv_n
        ),
        [&]() -> AlVal {
          return (al_is_null(xao_verify_one_step_ctx(
              sexp(
                al_sym("bind"),
                sexp(sexp(al_sym("a"), al_sym("!vec")), al_sym("b")),
                sexp(al_sym("values"), al_sym("v"), int64_t{1}),
                sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
              ),
              sexp(
                al_sym("bind"),
                sexp(sexp(al_sym("a"), al_sym("!vec")), al_sym("b")),
                sexp(al_sym("values"), al_sym("v"), int64_t{1}),
                al_sym("n")
              ),
              al_sym("fxadd-zero-r"),
              al_sym("fwd"),
              lmap,
              nullptr,
              AlMap{},
              iv_n
            )) &&
            al_is_null(xao_verify_one_step_ctx(
              sexp(
                al_sym("bind"),
                sexp(sexp(al_sym("a"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0})), al_sym("b")),
                sexp(al_sym("values"), int64_t{1}, int64_t{2}),
                al_sym("a")
              ),
              sexp(
                al_sym("bind"),
                sexp(sexp(al_sym("a"), al_sym("n")), al_sym("b")),
                sexp(al_sym("values"), int64_t{1}, int64_t{2}),
                al_sym("a")
              ),
              al_sym("fxadd-zero-r"),
              al_sym("fwd"),
              lmap,
              nullptr,
              AlMap{},
              iv_n
            )));
        }
      );
    }
  );
  const auto r1 = xao_st_report(
    "t7-values-and-typed-bind",
    al_and(
      val_types_ok,
      [&]() -> AlVal {
        return al_and(bind_prog_ok, [&]() -> AlVal { return bind_ver_ok; });
      }
    ),
    al_if((al_truthy(val_types_ok) && al_truthy(bind_prog_ok) && al_truthy(bind_ver_ok)), [&]() { return "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"; }, [&]() { return al_cat("val=", al_str(val_types_ok), " prog=", al_str(bind_prog_ok), " ver=", al_str(bind_ver_ok)); })
  );
  return r1;
}

/// t7 part 2: (? T) nullable types.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_nullable(auto laws, [[maybe_unused]] auto tmp_dir, auto tp_a) {
  const auto opt_types_ok = al_and(
    xao_builtin_type_ctor_p("?"),
    [&]() -> AlVal {
      return al_and(
        xao_type_expr_p_with(sexp(al_sym("?"), al_sym("i64")), nullptr, nullptr),
        [&]() -> AlVal {
          return al_and(
            xao_type_expr_p_with(
              sexp(al_sym("?"), sexp(al_sym("list"), al_sym("i64"))),
              nullptr,
              nullptr
            ),
            [&]() -> AlVal {
              return al_and(
                xao_type_expr_p_with(
                  sexp(al_sym("?"), sexp(al_sym("?"), al_sym("i64"))),
                  nullptr,
                  nullptr
                ),
                [&]() -> AlVal {
                  return al_and(
                    xao_type_expr_p_with(sexp(al_sym("?"), al_sym("a")), tp_a, nullptr),
                    [&]() -> AlVal {
                      return (al_is_null(xao_type_expr_p_with(al_sym("?"), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(sexp(al_sym("?")), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(sexp(al_sym("?"), al_sym("i64"), al_sym("str")), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(sexp(al_sym("?"), al_sym("!vec")), nullptr, true)) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(al_sym("?"), sexp(al_sym("!vec"), al_sym("i64"))),
                          nullptr,
                          true
                        )) &&
                        al_is_null(xao_type_expr_p_with(
                          sexp(al_sym("?"), sexp(al_sym("?"), al_sym("!vec"))),
                          nullptr,
                          true
                        )) &&
                        al_equal(xao_split_ret_refinement_with(
                          sexp(al_sym("?"), sexp(al_sym("list"), al_sym("i64"))),
                          nullptr
                        ), al_cons(sexp(al_sym("?"), sexp(al_sym("list"), al_sym("i64"))), nullptr)) &&
                        al_equal(xao_split_ret_refinement_with(
                          sexp(al_sym("?"), sexp(al_sym("?"), al_sym("i64"))),
                          nullptr
                        ), al_cons(sexp(al_sym("?"), sexp(al_sym("?"), al_sym("i64"))), nullptr)) &&
                        al_equal(xao_split_ret_refinement_with(
                          sexp(
                            sexp(al_sym("?"), al_sym("i64")),
                            sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                          ),
                          nullptr
                        ), al_cons(sexp(al_sym("?"), al_sym("i64")), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result"))))) &&
                        al_equal(xao_split_ret_refinement_with(
                          sexp(al_sym("option"), sexp(al_sym("?"), al_sym("i64"))),
                          nullptr
                        ), al_cons(sexp(al_sym("option"), sexp(al_sym("?"), al_sym("i64"))), nullptr)) &&
                        al_is_null(xao_user_struct_ret_p(sexp(al_sym("?"), al_sym("i64")))) &&
                        al_is_null(xao_user_struct_ret_p(
                          sexp(
                            sexp(al_sym("?"), al_sym("i64")),
                            sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                          )
                        )));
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
  const auto opt_src = al_cat("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n", "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n", "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n", "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n");
  const auto opt_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("q1"),
      sexp(
        sexp(al_sym("x"), sexp(al_sym("?"), al_sym("i64"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("?"), al_sym("i64")),
      sexp(al_sym("if"), sexp(al_sym("null"), al_sym("x")), nullptr, al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("q2"),
      sexp(sexp(al_sym("x"), sexp(al_sym("?"), al_sym("i64")))),
      al_sym("->"),
      sexp(al_sym("?"), al_sym("i64")),
      sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
    ),
    sexp(
      al_sym("def"),
      al_sym("q3"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(
        sexp(al_sym("?"), al_sym("i64")),
        sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
      ),
      al_sym("n")
    ),
    sexp(
      al_sym("def"),
      al_sym("q4"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("?"), sexp(al_sym("?"), al_sym("i64"))),
      al_sym("n")
    )
  );
  const auto opt_prog_ok = xao_st_check_prog("t7-nullable-prog", opt_src, opt_exp, laws);
  const auto r2 = xao_st_report(
    "t7-nullable-type",
    al_and(opt_types_ok, [&]() -> AlVal { return opt_prog_ok; }),
    "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected"
  );
  return r2;
}

/// t7 part 3: optionally typed lambda params and return annotations.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_typed_lambda(auto laws, [[maybe_unused]] auto tmp_dir, auto ep_e, auto lmap, auto iv_n) {
  const auto lam_val_ok = al_and(
    xao_valid_lambda_form_p(
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
        sexp(al_sym("+"), al_sym("x"), al_sym("y"))
      )
    ),
    [&]() -> AlVal {
      return al_and(
        xao_valid_lambda_form_p(
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
            al_sym("->"),
            al_sym("i64"),
            sexp(al_sym("+"), al_sym("x"), al_sym("y"))
          )
        ),
        [&]() -> AlVal {
          return al_and(
            xao_valid_lambda_form_p(sexp(al_sym("lambda"), nullptr, al_sym("->"), sexp(al_sym("?"), al_sym("i64")), nullptr)),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xao_valid_lambda_form_p(
                  sexp(
                    al_sym("lambda"),
                    sexp(sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")))),
                    al_sym("->"),
                    al_sym("i64"),
                    sexp(al_sym("funcall"), al_sym("f"), int64_t{1})
                  )
                )),
                [&]() -> AlVal {
                  return al_and(
                    xao_valid_lambda_form_with_p(
                      sexp(
                        al_sym("lambda"),
                        sexp(sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")))),
                        al_sym("->"),
                        al_sym("i64"),
                        sexp(al_sym("funcall"), al_sym("f"), int64_t{1})
                      ),
                      ep_e
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(xao_valid_lambda_form_p(sexp(al_sym("lambda"), sexp(sexp(al_sym("x"), al_sym("!vec"))), al_sym("x")))),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(xao_valid_lambda_form_p(
                              sexp(
                                al_sym("lambda"),
                                sexp(sexp(al_sym("x"), sexp(al_sym("!vec"), al_sym("i64")))),
                                al_sym("x")
                              )
                            )),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(xao_valid_lambda_form_p(sexp(al_sym("lambda"), sexp(sexp(al_sym("x"), al_sym("!i64-vec"))), al_sym("x")))),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(xao_valid_lambda_form_p(sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("->"), al_sym("!vec"), al_sym("x")))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_is_null(xao_valid_lambda_form_p(
                                          sexp(
                                            al_sym("lambda"),
                                            sexp(al_sym("x")),
                                            al_sym("->"),
                                            sexp(al_sym("!vec"), al_sym("i64")),
                                            al_sym("x")
                                          )
                                        )),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_null(xao_valid_lambda_form_p(sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("->"), al_sym("!i64-vec"), al_sym("x")))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_is_null(xao_valid_lambda_form_p(
                                                  sexp(
                                                    al_sym("lambda"),
                                                    sexp(sexp(al_sym("x"), al_sym("i64"))),
                                                    al_sym("->"),
                                                    al_sym("i64")
                                                  )
                                                )),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    al_is_null(xao_valid_lambda_form_p(
                                                      sexp(
                                                        al_sym("lambda"),
                                                        sexp(sexp(al_sym("x"), al_sym("i64"))),
                                                        al_sym("->"),
                                                        al_sym("?"),
                                                        al_sym("x")
                                                      )
                                                    )),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_is_null(xao_valid_lambda_form_p(
                                                          sexp(
                                                            al_sym("lambda"),
                                                            sexp(sexp(al_sym("x"), al_sym("i64"))),
                                                            al_sym("->"),
                                                            sexp(al_sym("tuple")),
                                                            al_sym("x")
                                                          )
                                                        )),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xao_pure_expr_p(
                                                              sexp(
                                                                al_sym("lambda"),
                                                                sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
                                                                al_sym("->"),
                                                                al_sym("i64"),
                                                                sexp(al_sym("+"), al_sym("x"), al_sym("y"))
                                                              )
                                                            ),
                                                            [&]() -> AlVal {
                                                              return (al_is_null(xao_pure_expr_p(sexp(al_sym("lambda"), sexp(sexp(al_sym("x"), al_sym("!vec"))), al_sym("x")))) &&
                                                                al_is_null(xao_pure_expr_p(sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("->"), al_sym("!vec"), al_sym("x")))) &&
                                                                al_is_null(xao_total_expr_p(
                                                                  sexp(al_sym("lambda"), sexp(sexp(al_sym("x"), al_sym("!vec"))), al_sym("x")),
                                                                  AlMap{},
                                                                  AlMap{}
                                                                )) &&
                                                                al_is_null(xao_total_expr_p(
                                                                  sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("->"), al_sym("!vec"), al_sym("x")),
                                                                  AlMap{},
                                                                  AlMap{}
                                                                )));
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
  const auto lam_src = al_cat("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n", "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n", "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n", "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n", "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n", "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n");
  const auto lam_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("l1"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("fn"), sexp(al_sym("i64"), al_sym("any")), al_sym("i64")),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
        al_sym("->"),
        al_sym("i64"),
        al_sym("n")
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("l2"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(
        al_sym("fn"),
        sexp(al_sym("i64")),
        sexp(al_sym("tuple"), al_sym("i64"), al_sym("str"))
      ),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")),
        sexp(al_sym("vec"), al_sym("n"), "a")
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("l3"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("fx+"), al_sym("x"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("l4"),
      nullptr,
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("fx+"), al_sym("i64")), al_sym("y")),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("fx+"), int64_t{1}, int64_t{2})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("l5"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("!vec"))),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("l6"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      sexp(
        al_sym("lambda"),
        sexp(al_sym("x")),
        al_sym("->"),
        al_sym("!vec"),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    )
  );
  const auto lam_prog_ok = xao_st_check_prog("t7-typed-lambda-prog", lam_src, lam_exp, laws);
  const auto lam_ver_ok = al_and(
    xao_verify_one_step_ctx(
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      ),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("y")),
        al_sym("->"),
        al_sym("i64"),
        al_sym("n")
      ),
      al_sym("fxadd-zero-r"),
      al_sym("fwd"),
      lmap,
      nullptr,
      AlMap{},
      iv_n
    ),
    [&]() -> AlVal {
      return (al_is_null(xao_verify_one_step_ctx(
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64"))),
            al_sym("->"),
            sexp(al_sym("tuple"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0}), al_sym("str")),
            al_sym("x")
          ),
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64"))),
            al_sym("->"),
            sexp(al_sym("tuple"), al_sym("n"), al_sym("str")),
            al_sym("x")
          ),
          al_sym("fxadd-zero-r"),
          al_sym("fwd"),
          lmap,
          nullptr,
          AlMap{},
          iv_n
        )) &&
        al_is_null(xao_verify_one_step_ctx(
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("!vec"))),
            al_sym("->"),
            al_sym("i64"),
            sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
          ),
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("!vec"))),
            al_sym("->"),
            al_sym("i64"),
            al_sym("n")
          ),
          al_sym("fxadd-zero-r"),
          al_sym("fwd"),
          lmap,
          nullptr,
          AlMap{},
          iv_n
        )) &&
        al_is_null(xao_verify_one_step_ctx(
          sexp(
            al_sym("lambda"),
            sexp(al_sym("x")),
            al_sym("->"),
            al_sym("!vec"),
            sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
          ),
          sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("->"), al_sym("!vec"), al_sym("n")),
          al_sym("fxadd-zero-r"),
          al_sym("fwd"),
          lmap,
          nullptr,
          AlMap{},
          iv_n
        )) &&
        (!(al_is_null(al_head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))"))))) &&
        al_is_null(al_head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))"))));
    }
  );
  const auto r3 = xao_st_report(
    "t7-typed-lambda",
    al_and(
      lam_val_ok,
      [&]() -> AlVal {
        return al_and(lam_prog_ok, [&]() -> AlVal { return lam_ver_ok; });
      }
    ),
    "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected"
  );
  return r3;
}

/// t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_effect_headers(auto laws, [[maybe_unused]] auto tmp_dir, auto tp_a, auto ep_e) {
  const auto eff_hdr_ok = al_and(
    xao_eparam_sym_p(al_sym("!e")),
    [&]() -> AlVal {
      return al_and(
        xao_eparam_sym_p(al_sym("!eff1")),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xao_eparam_sym_p(al_sym("!"))),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xao_eparam_sym_p(al_sym("!io"))),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(xao_eparam_sym_p(al_sym("!fs-ro"))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(xao_eparam_sym_p(al_sym("!pure"))),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(xao_eparam_sym_p(al_sym("!dyn"))),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(xao_eparam_sym_p(al_sym("!vec"))),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(xao_eparam_sym_p(al_sym("!map"))),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_is_null(xao_eparam_sym_p(al_sym("!i64-vec"))),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_null(xao_eparam_sym_p(al_sym("!u8-vec"))),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_is_null(xao_eparam_sym_p(al_sym("e"))),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!e"))),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_equal(xao_fn_hdr_name(sexp(al_sym("f"), al_sym("!e"))), al_sym("f")),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            al_is_null(xao_fn_hdr_tparams(sexp(al_sym("f"), al_sym("!e")))),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                al_equal(xao_fn_hdr_eparams(sexp(al_sym("f"), al_sym("!e"))), sexp(al_sym("!e"))),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("a"), al_sym("b"), al_sym("!e1"), al_sym("!e2"))),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        al_equal(xao_fn_hdr_tparams(sexp(al_sym("f"), al_sym("a"), al_sym("b"), al_sym("!e1"), al_sym("!e2"))), sexp(al_sym("a"), al_sym("b"))),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            al_equal(xao_fn_hdr_eparams(sexp(al_sym("f"), al_sym("a"), al_sym("b"), al_sym("!e1"), al_sym("!e2"))), sexp(al_sym("!e1"), al_sym("!e2"))),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("a"), al_sym("a")))),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("a"), al_sym("a")))),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!e"), al_sym("!e")))),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!e"), al_sym("!e")))),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!io")))),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!pure")))),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!vec")))),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            al_is_null(xao_fn_hdr_valid_p(sexp(al_sym("f"), al_sym("!")))),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xao_type_hdr_valid_p(al_sym("box")),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return al_and(
                                                                                                                    xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("a"))),
                                                                                                                    [&]() -> AlVal {
                                                                                                                      return al_and(
                                                                                                                        xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("!e"))),
                                                                                                                        [&]() -> AlVal {
                                                                                                                          return al_and(
                                                                                                                            xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("a"), al_sym("!e"))),
                                                                                                                            [&]() -> AlVal {
                                                                                                                              return al_and(
                                                                                                                                al_is_null(xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("!io")))),
                                                                                                                                [&]() -> AlVal {
                                                                                                                                  return al_and(
                                                                                                                                    al_is_null(xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("!vec")))),
                                                                                                                                    [&]() -> AlVal {
                                                                                                                                      return al_and(
                                                                                                                                        al_is_null(xao_type_hdr_valid_p(sexp(al_sym("box"), al_sym("a"), al_sym("a")))),
                                                                                                                                        [&]() -> AlVal {
                                                                                                                                          return al_and(
                                                                                                                                            al_is_null(xao_type_hdr_valid_p(sexp(al_sym("box")))),
                                                                                                                                            [&]() -> AlVal {
                                                                                                                                              return al_and(
                                                                                                                                                xao_type_expr_p_with_eff(
                                                                                                                                                  sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), nullptr),
                                                                                                                                                  nullptr,
                                                                                                                                                  nullptr,
                                                                                                                                                  nullptr
                                                                                                                                                ),
                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                  return al_and(
                                                                                                                                                    xao_type_expr_p_with_eff(
                                                                                                                                                      sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!pure")),
                                                                                                                                                      nullptr,
                                                                                                                                                      nullptr,
                                                                                                                                                      nullptr
                                                                                                                                                    ),
                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                      return al_and(
                                                                                                                                                        xao_type_expr_p_with_eff(
                                                                                                                                                          sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!io")),
                                                                                                                                                          nullptr,
                                                                                                                                                          nullptr,
                                                                                                                                                          nullptr
                                                                                                                                                        ),
                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                          return al_and(
                                                                                                                                                            xao_type_expr_p_with_eff(
                                                                                                                                                              sexp(
                                                                                                                                                                al_sym("fn"),
                                                                                                                                                                sexp(al_sym("i64")),
                                                                                                                                                                al_sym("i64"),
                                                                                                                                                                sexp(al_sym("!io"), al_sym("!fs-ro"))
                                                                                                                                                              ),
                                                                                                                                                              nullptr,
                                                                                                                                                              nullptr,
                                                                                                                                                              nullptr
                                                                                                                                                            ),
                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                              return al_and(
                                                                                                                                                                xao_type_expr_p_with_eff(
                                                                                                                                                                  sexp(al_sym("fn"), sexp(al_sym("a")), al_sym("a"), al_sym("!e")),
                                                                                                                                                                  tp_a,
                                                                                                                                                                  ep_e,
                                                                                                                                                                  nullptr
                                                                                                                                                                ),
                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                  return al_and(
                                                                                                                                                                    xao_type_expr_p_with_eff(
                                                                                                                                                                      sexp(al_sym("fn"), sexp(al_sym("a")), al_sym("a"), sexp(al_sym("!io"), al_sym("!e"))),
                                                                                                                                                                      tp_a,
                                                                                                                                                                      ep_e,
                                                                                                                                                                      nullptr
                                                                                                                                                                    ),
                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                      return al_and(
                                                                                                                                                                        al_is_null(xao_type_expr_p_with_eff(
                                                                                                                                                                          sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")),
                                                                                                                                                                          nullptr,
                                                                                                                                                                          nullptr,
                                                                                                                                                                          true
                                                                                                                                                                        )),
                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                          return al_and(
                                                                                                                                                                            al_is_null(xao_type_expr_p_with_eff(
                                                                                                                                                                              sexp(
                                                                                                                                                                                al_sym("fn"),
                                                                                                                                                                                sexp(al_sym("i64")),
                                                                                                                                                                                al_sym("i64"),
                                                                                                                                                                                sexp(al_sym("!io"), al_sym("!e"))
                                                                                                                                                                              ),
                                                                                                                                                                              nullptr,
                                                                                                                                                                              nullptr,
                                                                                                                                                                              true
                                                                                                                                                                            )),
                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                              return al_and(
                                                                                                                                                                                al_is_null(xao_type_expr_p_with_eff(
                                                                                                                                                                                  sexp(
                                                                                                                                                                                    al_sym("fn"),
                                                                                                                                                                                    sexp(al_sym("i64")),
                                                                                                                                                                                    al_sym("i64"),
                                                                                                                                                                                    sexp(al_sym("!pure"), al_sym("!io"))
                                                                                                                                                                                  ),
                                                                                                                                                                                  nullptr,
                                                                                                                                                                                  ep_e,
                                                                                                                                                                                  true
                                                                                                                                                                                )),
                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                  return al_and(
                                                                                                                                                                                    al_is_null(xao_type_expr_p_with_eff(
                                                                                                                                                                                      sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!vec")),
                                                                                                                                                                                      nullptr,
                                                                                                                                                                                      ep_e,
                                                                                                                                                                                      true
                                                                                                                                                                                    )),
                                                                                                                                                                                    [&]() -> AlVal {
                                                                                                                                                                                      return al_and(
                                                                                                                                                                                        al_is_null(xao_type_expr_p_with_eff(
                                                                                                                                                                                          sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("foo")),
                                                                                                                                                                                          nullptr,
                                                                                                                                                                                          ep_e,
                                                                                                                                                                                          true
                                                                                                                                                                                        )),
                                                                                                                                                                                        [&]() -> AlVal {
                                                                                                                                                                                          return al_and(
                                                                                                                                                                                            xao_valid_cap_spec_with_p(al_sym("!e"), ep_e),
                                                                                                                                                                                            [&]() -> AlVal {
                                                                                                                                                                                              return al_and(
                                                                                                                                                                                                xao_valid_cap_spec_with_p(sexp(al_sym("!io"), al_sym("!e")), ep_e),
                                                                                                                                                                                                [&]() -> AlVal {
                                                                                                                                                                                                  return (al_is_null(xao_valid_cap_spec_with_p(al_sym("!e"), nullptr)) &&
                                                                                                                                                                                                    al_equal(xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                      sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")),
                                                                                                                                                                                                      nullptr,
                                                                                                                                                                                                      ep_e
                                                                                                                                                                                                    ), al_cons(sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")), nullptr)) &&
                                                                                                                                                                                                    al_equal(xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                      sexp(
                                                                                                                                                                                                        sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")),
                                                                                                                                                                                                        sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                                                                                                                                                                                                      ),
                                                                                                                                                                                                      nullptr,
                                                                                                                                                                                                      ep_e
                                                                                                                                                                                                    ), al_cons(sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result"))))) &&
                                                                                                                                                                                                    al_equal(xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                      sexp(
                                                                                                                                                                                                        al_sym("option"),
                                                                                                                                                                                                        sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e"))
                                                                                                                                                                                                      ),
                                                                                                                                                                                                      nullptr,
                                                                                                                                                                                                      ep_e
                                                                                                                                                                                                    ), al_cons(sexp(
                                                                                                                                                                                                      al_sym("option"),
                                                                                                                                                                                                      sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e"))
                                                                                                                                                                                                    ), nullptr)));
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
  const auto eff_src = al_cat("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n", "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n", "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n", "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n");
  const auto eff_exp = sexp(
    sexp(
      al_sym("def"),
      sexp(al_sym("apply1"), al_sym("!e")),
      sexp(
        sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("i64"),
      al_sym("!e"),
      sexp(al_sym("funcall"), al_sym("f"), al_sym("n"))
    ),
    sexp(
      al_sym("def-"),
      sexp(al_sym("apply2"), al_sym("a"), al_sym("!e")),
      sexp(
        sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("a")), al_sym("a"), al_sym("!e"))),
        sexp(al_sym("x"), al_sym("a")),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("a"),
      sexp(al_sym("!io"), al_sym("!e")),
      sexp(al_sym("print"), sexp(al_sym("fx+"), al_sym("n"), int64_t{0})),
      sexp(al_sym("funcall"), al_sym("f"), al_sym("x"))
    ),
    sexp(
      al_sym("defun"),
      sexp(al_sym("make-fn"), al_sym("!e")),
      sexp(
        sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e"))),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("funcall"), al_sym("f"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("bad-cap"), al_sym("!io")),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("bad-dup"), al_sym("!e"), al_sym("!e")),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
    )
  );
  const auto eff_prog_ok = xao_st_check_prog("t7-effect-poly-prog", eff_src, eff_exp, laws);
  const auto eff_imp_forms = al_tail(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"));
  const auto eff_imp_map = xao_find_impure_defuns(eff_imp_forms);
  const auto eff_cert_p = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))");
  const auto eff_extra_ok = al_and(
    al_has(eff_imp_map, al_sym("poly-e")),
    [&]() -> AlVal {
      return al_and(
        (!(al_has(eff_imp_map, al_sym("pure-a")))),
        [&]() -> AlVal {
          return al_and(
            al_head(eff_cert_p),
            [&]() -> AlVal {
              return al_and(
                [&]() -> AlVal {
                  const auto [of, _sv, cr] = xao_optimize_program_cert_ex(al_tail(eff_cert_p), laws, int64_t{4}, int64_t{250}, true);
                  return al_and(
                    al_equal(of, sexp(
                      sexp(
                        al_sym("def"),
                        sexp(al_sym("poly-lean"), al_sym("!e")),
                        sexp(sexp(al_sym("n"), al_sym("i64"))),
                        al_sym("->"),
                        al_sym("i64"),
                        al_sym("!e"),
                        al_sym("n")
                      )
                    )),
                    [&]() -> AlVal {
                      return xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_poly_lean_sound");
                    }
                  );
                }(),
                [&]() -> AlVal {
                  return ((!(al_is_null(al_head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))"))))) &&
                    al_is_null(al_head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))"))));
                }
              );
            }
          );
        }
      );
    }
  );
  const auto r4 = xao_st_report(
    "t7-effect-fn-and-poly-headers",
    al_and(
      eff_hdr_ok,
      [&]() -> AlVal {
        return al_and(eff_prog_ok, [&]() -> AlVal { return eff_extra_ok; });
      }
    ),
    "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified"
  );
  return r4;
}

/// t7 part 5: future / (future T) and (tuple T1 ...) types.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_future_tuple(auto laws, [[maybe_unused]] auto tmp_dir) {
  const auto ft_types_ok = al_and(
    xao_builtin_type_ctor_p("future"),
    [&]() -> AlVal {
      return al_and(
        xao_builtin_type_ctor_p("tuple"),
        [&]() -> AlVal {
          return al_and(
            xao_known_field_type_p(al_sym("future")),
            [&]() -> AlVal {
              return al_and(
                xao_type_expr_p_with(al_sym("future"), nullptr, nullptr),
                [&]() -> AlVal {
                  return al_and(
                    xao_type_expr_p_with(sexp(al_sym("future"), al_sym("i64")), nullptr, nullptr),
                    [&]() -> AlVal {
                      return al_and(
                        xao_type_expr_p_with(
                          sexp(al_sym("future"), sexp(al_sym("list"), al_sym("i64"))),
                          nullptr,
                          nullptr
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(xao_type_expr_p_with(sexp(al_sym("future")), nullptr, true)),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(xao_type_expr_p_with(
                                  sexp(al_sym("future"), al_sym("i64"), al_sym("str")),
                                  nullptr,
                                  true
                                )),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_null(xao_type_expr_p_with(sexp(al_sym("future"), al_sym("!vec")), nullptr, true)),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_is_null(xao_type_expr_p_with(
                                          sexp(al_sym("future"), sexp(al_sym("!vec"), al_sym("i64"))),
                                          nullptr,
                                          true
                                        )),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xao_type_expr_p_with(sexp(al_sym("tuple"), al_sym("i64")), nullptr, nullptr),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xao_type_expr_p_with(
                                                  sexp(al_sym("tuple"), al_sym("i64"), al_sym("str"), al_sym("bool")),
                                                  nullptr,
                                                  nullptr
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xao_type_expr_p_with(
                                                      sexp(
                                                        al_sym("tuple"),
                                                        sexp(al_sym("?"), al_sym("i64")),
                                                        sexp(al_sym("future"), al_sym("str"))
                                                      ),
                                                      nullptr,
                                                      nullptr
                                                    ),
                                                    [&]() -> AlVal {
                                                      return (al_is_null(xao_type_expr_p_with(al_sym("tuple"), nullptr, true)) &&
                                                        al_is_null(xao_type_expr_p_with(sexp(al_sym("tuple")), nullptr, true)) &&
                                                        al_is_null(xao_type_expr_p_with(sexp(al_sym("tuple"), al_sym("!vec")), nullptr, true)) &&
                                                        al_is_null(xao_type_expr_p_with(
                                                          sexp(al_sym("tuple"), al_sym("i64"), sexp(al_sym("!vec"), al_sym("i64"))),
                                                          nullptr,
                                                          true
                                                        )) &&
                                                        al_equal(xao_split_ret_refinement_with(
                                                          sexp(al_sym("future"), sexp(al_sym("list"), al_sym("i64"))),
                                                          nullptr
                                                        ), al_cons(sexp(al_sym("future"), sexp(al_sym("list"), al_sym("i64"))), nullptr)) &&
                                                        al_equal(xao_split_ret_refinement_with(
                                                          sexp(al_sym("future"), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))),
                                                          nullptr
                                                        ), al_cons(al_sym("future"), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result"))))) &&
                                                        al_equal(xao_split_ret_refinement_with(
                                                          sexp(
                                                            sexp(al_sym("future"), al_sym("i64")),
                                                            sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                                                          ),
                                                          nullptr
                                                        ), al_cons(sexp(al_sym("future"), al_sym("i64")), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result"))))) &&
                                                        al_equal(xao_split_ret_refinement_with(
                                                          sexp(al_sym("tuple"), sexp(al_sym("list"), al_sym("i64"))),
                                                          nullptr
                                                        ), al_cons(sexp(al_sym("tuple"), sexp(al_sym("list"), al_sym("i64"))), nullptr)) &&
                                                        al_equal(xao_split_ret_refinement_with(
                                                          sexp(
                                                            sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")),
                                                            sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
                                                          ),
                                                          nullptr
                                                        ), al_cons(sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")), sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result"))))) &&
                                                        al_is_null(xao_user_struct_ret_p(al_sym("future"))) &&
                                                        al_is_null(xao_user_struct_ret_p(sexp(al_sym("future"), al_sym("i64")))) &&
                                                        al_is_null(xao_user_struct_ret_p(sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")))) &&
                                                        al_is_null(xao_pure_expr_p(sexp(al_sym("future"), sexp(al_sym("+"), int64_t{1}, int64_t{2})))) &&
                                                        al_is_null(xao_pure_expr_p(sexp(al_sym("spawn-future"), sexp(al_sym("+"), int64_t{1}, int64_t{2})))) &&
                                                        al_is_null(xao_pure_expr_p(sexp(al_sym("force"), al_sym("f")))));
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
            }
          );
        }
      );
    }
  );
  const auto ft_src = al_cat("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n", "(def f2 ((n i64)) -> future (future (fx* n 1)))\n", "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n", "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n");
  const auto ft_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("f1"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("future"), al_sym("i64")),
      sexp(al_sym("future"), al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("f2"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("future"),
      sexp(al_sym("future"), al_sym("n"))
    ),
    sexp(
      al_sym("def"),
      al_sym("f3"),
      sexp(
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("t1"), sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")))
      ),
      al_sym("->"),
      sexp(al_sym("tuple"), al_sym("i64"), al_sym("str")),
      sexp(al_sym("vec"), al_sym("n"), "x")
    ),
    sexp(
      al_sym("def"),
      al_sym("f4"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(
        sexp(al_sym("tuple"), al_sym("i64"), al_sym("i64")),
        sexp(al_sym("not"), sexp(al_sym("null"), al_sym("result")))
      ),
      sexp(al_sym("vec"), al_sym("n"), al_sym("n"))
    )
  );
  const auto ft_prog_ok = xao_st_check_prog("t7-future-tuple-prog", ft_src, ft_exp, laws);
  const auto r5 = xao_st_report(
    "t7-future-and-tuple-types",
    al_and(ft_types_ok, [&]() -> AlVal { return ft_prog_ok; }),
    "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized"
  );
  return r5;
}

/// t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
/// ((struct !vec/!e/||)).
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_t7_audit_regressions(auto laws, auto tmp_dir, auto ep_e) {
  const auto empty_sym = al_sym("");
  const auto h1_ok = al_and(
    al_is_null(xao_fn_hdr_valid_p(al_list(al_sym("f"), empty_sym))),
    [&]() -> AlVal {
      return al_and(
        al_is_null(xao_fn_hdr_valid_p(empty_sym)),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xao_fn_hdr_valid_p(al_list(empty_sym, al_sym("a")))),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xao_type_hdr_valid_p(empty_sym)),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(xao_type_hdr_valid_p(al_list(al_sym("box"), empty_sym))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(xao_type_hdr_valid_p(al_list(empty_sym, al_sym("a")))),
                        [&]() -> AlVal {
                          return [&]() -> AlVal {
                            const auto p_emp = xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n");
                            return al_and(
                              al_head(p_emp),
                              [&]() -> AlVal {
                                return [&]() -> AlVal {
                                  const auto [of, _sv, _cr] = xao_optimize_program_guarded(
                                    al_tail(p_emp),
                                    laws,
                                    int64_t{4},
                                    int64_t{250},
                                    nullptr,
                                    tmp_dir
                                  );
                                  return al_equal(of, al_tail(p_emp));
                                }();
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
  const auto m1_src = al_cat("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n", "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n", "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n", "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n", "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n");
  const auto m1_exp = sexp(
    sexp(
      al_sym("def"),
      al_sym("f1"),
      nullptr,
      sexp(
        al_sym("car"),
        sexp(
          al_sym("cons"),
          int64_t{42},
          sexp(
            al_sym("lambda"),
            sexp(
              sexp(
                al_sym("g"),
                sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared"))
              )
            ),
            al_sym("->"),
            al_sym("i64"),
            int64_t{1}
          )
        )
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("f2"),
      nullptr,
      sexp(
        al_sym("car"),
        sexp(
          al_sym("cons"),
          int64_t{42},
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64"))),
            al_sym("->"),
            sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared")),
            al_sym("x")
          )
        )
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("f3"),
      nullptr,
      sexp(
        al_sym("if"),
        sexp(
          al_sym("lambda"),
          sexp(
            sexp(
              al_sym("g"),
              sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared"))
            )
          ),
          al_sym("->"),
          al_sym("i64"),
          int64_t{1}
        ),
        int64_t{42},
        int64_t{42}
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("f4"),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("bind"),
        sexp(
          sexp(
            al_sym("g"),
            sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared"))
          )
        ),
        sexp(al_sym("values"), int64_t{1}),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("f5"), al_sym("!e")),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("!e"),
      sexp(
        al_sym("bind"),
        sexp(
          sexp(
            al_sym("g"),
            sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared"))
          )
        ),
        sexp(al_sym("values"), int64_t{1}),
        sexp(al_sym("fx+"), al_sym("n"), int64_t{0})
      )
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("g-poly"), al_sym("!e")),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("!e"),
      sexp(
        al_sym("bind"),
        sexp(sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")))),
        sexp(
          al_sym("values"),
          sexp(
            al_sym("lambda"),
            sexp(sexp(al_sym("x"), al_sym("i64"))),
            al_sym("->"),
            al_sym("i64"),
            sexp(al_sym("+"), al_sym("x"), int64_t{1})
          )
        ),
        al_sym("n")
      )
    ),
    sexp(
      al_sym("def"),
      sexp(al_sym("h-poly"), al_sym("!e")),
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(
        al_sym("fn"),
        sexp(sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e"))),
        al_sym("i64"),
        al_sym("!e")
      ),
      sexp(
        al_sym("lambda"),
        sexp(sexp(al_sym("f"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")))),
        al_sym("->"),
        al_sym("i64"),
        sexp(al_sym("funcall"), al_sym("f"), al_sym("n"))
      )
    )
  );
  const auto m1_ok = al_and(
    al_is_null(xao_valid_typed_binders_p(
      sexp(
        sexp(
          al_sym("g"),
          sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared"))
        )
      )
    )),
    [&]() -> AlVal {
      return al_and(
        xao_valid_typed_binders_with_p(
          sexp(sexp(al_sym("g"), sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")))),
          ep_e
        ),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xao_valid_lambda_form_p(
              sexp(
                al_sym("lambda"),
                sexp(sexp(al_sym("x"), al_sym("i64"))),
                al_sym("->"),
                sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!undeclared")),
                al_sym("x")
              )
            )),
            [&]() -> AlVal {
              return al_and(
                xao_valid_lambda_form_with_p(
                  sexp(
                    al_sym("lambda"),
                    sexp(sexp(al_sym("x"), al_sym("i64"))),
                    al_sym("->"),
                    sexp(al_sym("fn"), sexp(al_sym("i64")), al_sym("i64"), al_sym("!e")),
                    al_sym("x")
                  ),
                  ep_e
                ),
                [&]() -> AlVal {
                  return xao_st_check_prog("t7-m1-undeclared-eff-prog", m1_src, m1_exp, laws);
                }
              );
            }
          );
        }
      );
    }
  );
  const auto l1_ok = al_and(
    xao_type_expr_p_with(sexp(al_sym("struct"), al_sym("foo")), nullptr, nullptr),
    [&]() -> AlVal {
      return (al_is_null(xao_type_expr_p_with(sexp(al_sym("struct"), al_sym("!vec")), nullptr, true)) &&
        al_is_null(xao_type_expr_p_with(sexp(al_sym("struct"), al_sym("!e")), nullptr, true)) &&
        al_is_null(xao_type_expr_p_with_eff(sexp(al_sym("struct"), al_sym("!e")), nullptr, ep_e, true)) &&
        al_is_null(xao_type_expr_p_with(al_list(al_sym("struct"), empty_sym), nullptr, true)));
    }
  );
  const auto r6 = xao_st_report(
    "t7-audit-regressions-h1-m1-l1",
    al_and(h1_ok, [&]() -> AlVal { return al_and(m1_ok, [&]() -> AlVal { return l1_ok; }); }),
    al_if((al_truthy(h1_ok) && al_truthy(m1_ok) && al_truthy(l1_ok)), [&]() { return "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"; }, [&]() { return al_cat("h1=", al_str(h1_ok), " m1=", al_str(m1_ok), " l1=", al_str(l1_ok)); })
  );
  return r6;
}

/// Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
/// rewritten == verified == rcnt.
// effects: (!io !fs-ro !try)
[[nodiscard]] AlVal xao_st_check_guarded(auto name, auto src, auto expected_forms, int64_t rcnt, auto dir, auto laws) {
  const auto pres = xao_parse_program(src);
  if (al_is_null(al_head(pres))) {
    return xao_st_report(name, nullptr, al_tail(pres));
  } else {
    const auto [oforms, sv, _cr] = xao_optimize_program_guarded(
      al_tail(pres),
      laws,
      int64_t{4},
      int64_t{250},
      nullptr,
      dir
    );
    return xao_st_report(
      name,
      (al_equal(oforms, expected_forms) && (al_at_c<1>(sv) == rcnt) && (al_at_c<2>(sv) == rcnt)),
      al_cat(format_program(xao_fl_dec(oforms)), " rewritten=", al_str(al_at_c<1>(sv)), " verified=", al_str(al_at_c<2>(sv)))
    );
  }
}

/// Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
/// rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
// effects: (!io !fs-ro !try)
[[nodiscard]] AlVal xao_st_kept_guarded(auto name, auto src, auto dir, auto laws) {
  const auto pres = xao_parse_program(src);
  if (al_is_null(al_head(pres))) {
    return xao_st_report(name, nullptr, al_tail(pres));
  } else {
    const auto [of1, sv1, _c1] = xao_optimize_program_guarded(
      al_tail(pres),
      laws,
      int64_t{4},
      int64_t{250},
      nullptr,
      dir
    );
    const auto [of2, sv2, cr2] = xao_optimize_program_guarded(al_tail(pres), laws, int64_t{4}, int64_t{250}, true, dir);
    return xao_st_report(
      name,
      (al_equal(of1, al_tail(pres)) &&
        al_equal(of2, al_tail(pres)) &&
        (al_at_c<1>(sv1) == int64_t{0}) &&
        (al_at_c<2>(sv1) == int64_t{0}) &&
        (al_at_c<1>(sv2) == int64_t{0}) &&
        al_is_null(cr2)),
      al_cat(format_program(xao_fl_dec(of1)), " rewritten=", al_str(al_at_c<1>(sv1)))
    );
  }
}

/// Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
/// def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
// effects: (!io !fs-ro !try)
[[nodiscard]] AlVal xao_st_test_syntax_slots(auto laws, auto tmp_dir) {
  return xao_all_pass(
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))"),
        al_cons("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))"),
        al_cons("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))"),
        al_cons("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))"),
        al_cons("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))"),
        al_cons("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))"),
        al_cons("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))"),
        al_cons("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))"),
        al_cons("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))"),
        al_cons("opt1-dyn-head-literals", "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))"),
        al_cons("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))"),
        al_cons("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))"),
        al_cons("opt1-dyn-head-verbatim", "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))"),
        al_cons("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "opt1-dyn-head-args-opt",
      "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("and"), sexp(al_sym("y"), al_sym("i64"))),
          sexp(sexp(al_sym("if"), true, al_sym("and"), al_sym("and")), al_sym("y"), int64_t{20})
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt2-hdr-requires", "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)"),
        al_cons("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)"),
        al_cons("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)"),
        al_cons("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)"),
        al_cons("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)"),
        al_cons("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)"),
        al_cons("opt2-hdr-after-ret-and-cap", "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)"),
        al_cons("opt2-hdr-after-contract", "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "opt2-hdr-rest-still-opt",
      "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("requires"),
          sexp(al_sym("s")),
          al_sym("!io"),
          sexp(al_sym("print"), al_sym("s")),
          nullptr
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("!io"),
          sexp(al_sym("if"), true, sexp(al_sym("requires"), "S"), sexp(al_sym("requires"), "S")),
          al_sym("x")
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
        al_cons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
        al_cons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
        al_cons("opt3-recv-match-when", "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "opt3-match-rest-still-opt",
      "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym(":when"), sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("match"),
            int64_t{1},
            sexp(
              al_sym("_"),
              sexp(al_sym("if"), true, al_sym(":when"), al_sym(":when")),
              al_sym("x"),
              int64_t{42}
            )
          )
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_check_guarded(
      "opt3-guarded-body-free",
      "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym(":when"), sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("match"),
            int64_t{1},
            sexp(al_sym("_"), al_sym(":when"), true, al_sym(":when"), al_sym("x"))
          )
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
        al_cons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "opt3-cond-test-still-opt",
      "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("cond"),
            sexp(sexp(al_sym(">"), al_sym("x"), int64_t{0}), int64_t{1}),
            sexp(true, int64_t{2})
          )
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    )
  );
}

/// Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
/// clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_macro_guard_2(auto laws, auto tmp_dir) {
  const auto libd = xao_path_join(tmp_dir, "o4lib");
  [[maybe_unused]] const auto _m1 = al_sys_mkdir(libd);
  [[maybe_unused]] const auto _w1 = al_write_file(xao_path_join(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n");
  [[maybe_unused]] const auto _w2 = al_write_file(xao_path_join(tmp_dir, "genmod.aln"), "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n");
  [[maybe_unused]] const auto _w3 = al_write_file(xao_path_join(tmp_dir, "o5gen.aln"), "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n");
  [[maybe_unused]] const auto _w4 = al_write_file(xao_path_join(tmp_dir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n");
  [[maybe_unused]] const auto _w5 = al_write_file(xao_path_join(tmp_dir, "o5mm.aln"), "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n");
  [[maybe_unused]] const auto _w6 = al_write_file(xao_path_join(tmp_dir, "o9mq.aln"), "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n");
  const auto o9_path = xao_path_join(tmp_dir, "o9main.aln");
  [[maybe_unused]] const auto _w7 = al_write_file(o9_path, "(import o9mq)\n(def main () (qi (->>)))\n");
  const auto o9b_path = xao_path_join(tmp_dir, "o9miss.aln");
  [[maybe_unused]] const auto _w8 = al_write_file(o9b_path, "(import o9nosuch)\n(def main () (foo (->>)))\n");
  const auto o4_src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))";
  const auto o4_p = xao_parse_program(o4_src);
  const auto o4_lean_ok = al_and(
    al_head(o4_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [_of, sv, cr] = xao_optimize_program_guarded(
          al_tail(o4_p),
          laws,
          int64_t{4},
          int64_t{250},
          true,
          tmp_dir
        );
        const auto lean = xao_emit_lean_proof_text(cr, laws);
        return ((al_at_c<0>(sv) == int64_t{2}) &&
          (al_at_c<1>(sv) == int64_t{0}) &&
          (al_at_c<2>(sv) == int64_t{0}) &&
          al_is_null(cr) &&
          (!(al_truthy(xao_str_contains_p(lean, "theorem opt_f_sound")))));
      }();
    }
  );
  const auto o4_lib_p = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))");
  const auto o4_lib_ok = al_and(
    al_head(o4_lib_p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto [of, sv, _cr] = xao_optimize_program_guarded_ex(
          al_tail(o4_lib_p),
          laws,
          int64_t{4},
          int64_t{250},
          nullptr,
          tmp_dir,
          al_list(libd)
        );
        return (al_equal(of, sexp(
            sexp(al_sym("import"), al_sym("o4ext")),
            sexp(
              al_sym("def"),
              al_sym("f"),
              sexp(sexp(al_sym("x"), al_sym("i64"))),
              al_sym("->"),
              al_sym("i64"),
              sexp(al_sym("fx*"), al_sym("x"), int64_t{8})
            ),
            sexp(
              al_sym("def"),
              al_sym("g"),
              sexp(sexp(al_sym("y"), al_sym("i64"))),
              al_sym("->"),
              al_sym("i64"),
              al_sym("y")
            )
          )) &&
          (al_at_c<1>(sv) == int64_t{1}));
      }();
    }
  );
  const auto o9_file = xao_parse_program_file(o9_path, nullptr);
  const auto o9_miss = xao_parse_program_file(o9b_path, nullptr);
  const auto big_src = al_cat("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))", " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))");
  return xao_all_pass(
    xao_st_report(
      "opt4-strict-lean-honest",
      o4_lean_ok,
      "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"
    ),
    xao_st_kept_guarded("opt4-strict-car", o4_src, tmp_dir, laws),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt4-strict-plus", "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))"),
        al_cons("opt4-strict-fxmul", "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))"),
        al_cons("opt4-strict-in-module", "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))"),
        al_cons("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))"),
        al_cons("opt4-unresolved-import", "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_report(
      "opt4-lib-dir-import-shadows",
      o4_lib_ok,
      "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt5-ext-module-macro-call", "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
        al_cons("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))"),
        al_cons("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))"),
        al_cons("opt6-case-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))"),
        al_cons("opt6-cond-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))"),
        al_cons("opt6-let-quote-binding", "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "opt6-other-defs-still-opt",
      "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))",
      sexp(
        sexp(
          al_sym("defmacro"),
          al_sym("mym"),
          sexp(al_sym("x")),
          sexp(al_sym("list"), sexp(al_sym("quote"), al_sym("quote")), al_sym("x"))
        ),
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("k")),
          sexp(
            al_sym("case"),
            al_sym("k"),
            sexp(al_sym("quote"), sexp(al_sym("mym"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2}))),
            sexp(al_sym("else"), int64_t{0})
          )
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("y"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          al_sym("y")
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "opt7-kept-sentinel-swap",
      "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", big_src, tmp_dir, laws),
    xao_st_check_guarded(
      "opt7-positional-restore",
      "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))",
      sexp(
        sexp(al_sym("defmacro"), al_sym("idm"), sexp(al_sym("x")), al_sym("x")),
        sexp(
          al_sym("module"),
          al_sym("a"),
          sexp(al_sym("export"), al_sym("f"), al_sym("g")),
          sexp(
            al_sym("def"),
            al_sym("f"),
            sexp(al_sym("x")),
            sexp(al_sym("idm"), sexp(al_sym("+"), al_sym("x"), int64_t{1}))
          ),
          sexp(
            al_sym("def"),
            al_sym("g"),
            sexp(sexp(al_sym("y"), al_sym("i64"))),
            al_sym("->"),
            al_sym("i64"),
            al_sym("y")
          )
        ),
        sexp(
          al_sym("module"),
          al_sym("b"),
          sexp(al_sym("export"), al_sym("f")),
          sexp(al_sym("def"), al_sym("f"), sexp(al_sym("x")), sexp(al_sym("idm"), al_sym("x"))),
          sexp(
            al_sym("def"),
            al_sym("h"),
            sexp(sexp(al_sym("z"), al_sym("i64"))),
            al_sym("->"),
            al_sym("i64"),
            al_sym("z")
          )
        )
      ),
      int64_t{2},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("opt8-dotted-qq", "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))"),
        al_cons("opt8-nested-dotted-qq", "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))"),
        al_cons("opt8-defmacro-dotted-rest", "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_report(
      "opt8-improper-still-rejected",
      (al_is_null(al_head(xao_parse_program("(def f (x) `(a ,(b . c)))"))) &&
        al_is_null(al_head(xao_parse_program("(def f () (quote a . 1.5))"))) &&
        al_is_null(al_head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))) &&
        al_is_null(al_head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))) &&
        al_is_null(al_head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))) &&
        al_is_null(al_head(xao_parse_program("(def f (x) `(a ,@(list . x)))"))) &&
        al_is_null(al_head(xao_parse_program("(defmacro m (a . 5) a)"))) &&
        al_is_null(al_head(xao_parse_program("(def f (a . rest) a)"))) &&
        al_is_null(al_head(xao_parse_program("(def f (x) `(a (unquote . x)))"))) &&
        al_is_null(al_head(xao_parse_program("(def f (x) (quasiquote . x))"))) &&
        al_is_null(al_head(xao_parse_program("quote (a . b)"))) &&
        al_is_null(al_head(xao_parse_program("quasiquote (def f (x) (a . b))")))),
      "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"
    ),
    xao_st_kept_guarded(
      "opt9-thread-in-macro-arg",
      "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "opt9-thread-macro-in-step-args",
      "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))",
      tmp_dir,
      laws
    ),
    xao_st_report(
      "opt9-thread-macro-step-head-is-code",
      al_is_null(al_head(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))"))),
      "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"
    ),
    xao_st_kept_guarded(
      "opt9-thread-in-module-macro",
      "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))",
      tmp_dir,
      laws
    ),
    xao_st_report(
      "opt9-thread-outside-macro-rejected",
      (al_is_null(al_head(xao_parse_program("(def g (x) x) (def f () (g (->>)))"))) &&
        al_is_null(al_head(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")))),
      "malformed ->> in ordinary code still rejected"
    ),
    xao_st_report(
      "opt9-cli-imported-macro-and-fail-closed",
      al_and(
        al_head(o9_file),
        [&]() -> AlVal {
          return al_and(
            al_head(o9_miss),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto [of, _sv, _cr] = xao_optimize_program_guarded_res(
                  al_at_c<0>(al_tail(o9_miss)),
                  laws,
                  int64_t{4},
                  int64_t{250},
                  nullptr,
                  al_at_c<1>(al_tail(o9_miss))
                );
                return al_equal(of, al_at_c<0>(al_tail(o9_miss)));
              }();
            }
          );
        }
      ),
      "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"
    ),
    xao_st_report(
      "opt9-fail-closed-still-checks-code",
      al_and(
        al_is_null(al_head(xao_parse_program("(import o9nosuch) (def f () (->>))"))),
        [&]() -> AlVal {
          return al_and(
            al_is_null(al_head(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))"))),
            [&]() -> AlVal {
              return al_head(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"));
            }
          );
        }
      ),
      "under fail-closed guards ->> is still validated outside possible macro calls"
    )
  );
}

/// Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
/// contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
/// reverted custom-law rewrites keep honest stats.
// effects: (!io !fs !try)
[[nodiscard]] AlVal xao_st_test_redteam_fixes(auto laws, auto tmp_dir) {
  [[maybe_unused]] const auto _w1 = al_write_file(xao_path_join(tmp_dir, "o10typ.aln"), al_cat("(module o10typ (export helper) (def helper () 1))\n", "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n"));
  [[maybe_unused]] const auto _w2 = al_write_file(xao_path_join(tmp_dir, "o11mq.aln"), "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n");
  const auto o11_path = xao_path_join(tmp_dir, "o11main.aln");
  [[maybe_unused]] const auto _w3 = al_write_file(o11_path, "(import o11mq)\n(def main () (cp (1 . 2)))\n");
  const auto o11 = xao_parse_program_file(o11_path, nullptr);
  const auto cl = xao_parse_law_forms(
    sexp(
      sexp(
        al_sym("law"),
        al_sym("to-else"),
        sexp(al_sym("x")),
        sexp(al_sym("cons"), al_sym("x"), int64_t{1}),
        al_sym("else")
      ),
      sexp(
        al_sym("law"),
        al_sym("to-when"),
        sexp(al_sym("x")),
        sexp(al_sym("cons"), al_sym("x"), int64_t{2}),
        al_sym(":when")
      )
    )
  );
  const auto claws = al_if(al_truthy(al_head(cl)), [&]() { return xao_append_fast(laws, al_tail(cl)); }, [&]() { return laws; });
  const auto cs_p = xao_parse_program(al_cat("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n", "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"));
  const auto cs_ok = al_and(
    al_head(cl),
    [&]() -> AlVal {
      return al_and(
        al_head(cs_p),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto [of, sv, _cr] = xao_optimize_program_guarded(
              al_tail(cs_p),
              claws,
              int64_t{4},
              int64_t{250},
              nullptr,
              tmp_dir
            );
            return (al_equal(of, sexp(
                sexp(
                  al_sym("def"),
                  al_sym("f"),
                  sexp(sexp(al_sym("x"), al_sym("i64"))),
                  al_sym("->"),
                  al_sym("i64"),
                  sexp(
                    al_sym("cond"),
                    sexp(sexp(al_sym("cons"), int64_t{0}, int64_t{1}), al_sym("x")),
                    sexp(true, int64_t{2})
                  )
                ),
                sexp(
                  al_sym("def"),
                  al_sym("g"),
                  sexp(sexp(al_sym("x"), al_sym("i64"))),
                  al_sym("->"),
                  al_sym("i64"),
                  sexp(
                    al_sym("match"),
                    int64_t{1},
                    sexp(
                      al_sym("_"),
                      sexp(al_sym("cons"), int64_t{0}, int64_t{2}),
                      al_sym("x"),
                      int64_t{42}
                    ),
                    sexp(al_sym("_"), int64_t{99})
                  )
                )
              )) &&
              (al_at_c<1>(sv) == int64_t{2}) &&
              (al_at_c<2>(sv) == int64_t{2}) &&
              (al_at_c<5>(sv) == int64_t{0}));
          }();
        }
      );
    }
  );
  return xao_all_pass(
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("rev1-type-macro-local", "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
        al_cons("rev1-type-macro-imported", "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_kept_guarded(
      "rev1-type-macro-generates-macro",
      "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "rev2-single-form-contract-in-module",
      "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "rev2-single-form-requires-decreases",
      "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("rev3-lambda-typed-let", "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))"),
        al_cons("rev3-lambda-ho-arg", "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_kept_guarded(
      "rev3-lambda-pmap-xa-try",
      "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))",
      tmp_dir,
      laws
    ),
    xao_st_check_guarded(
      "rev3-lambda-unmoved-still-opt",
      "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("y"), al_sym("i64"))),
          sexp(
            al_sym("list"),
            sexp(al_sym("lambda"), sexp(al_sym("x")), al_sym("x")),
            al_sym("y")
          )
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("rev4-dotted-macro-arg", "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))"),
        al_cons("rev4-dotted-toplevel-macro-arg", "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_kept_guarded(
      "rev4-dotted-case-key-and-pattern",
      "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))",
      tmp_dir,
      laws
    ),
    xao_st_report(
      "rev4-dotted-code-still-rejected",
      (al_is_null(al_head(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))"))) &&
        al_is_null(al_head(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))"))) &&
        al_is_null(al_head(xao_parse_program("(def f (x) (match x (_ (a . b))))"))) &&
        al_is_null(al_head(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))"))) &&
        al_is_null(al_head(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))"))) &&
        al_is_null(al_head(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))")))),
      "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"
    ),
    xao_st_report(
      "rev4-cli-imported-macro-dotted-arg",
      al_head(o11),
      "a resolved imported macro may take dotted data"
    ),
    xao_st_report(
      "rev6-reverted-custom-law-stats",
      cs_ok,
      "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0"
    )
  );
}

/// Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
/// macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
// effects: (!io !fs !exec !try)
[[nodiscard]] AlVal xao_st_test_r2_fixes(auto laws, auto tmp_dir) {
  [[maybe_unused]] const auto _w1 = al_write_file(xao_path_join(tmp_dir, "o12vmm.aln"), "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n");
  const auto secret = xao_path_join(tmp_dir, "o12secret.aln");
  [[maybe_unused]] const auto _w2 = al_write_file(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n");
  [[maybe_unused]] const auto _c1 = al_sys_exec(al_list("/bin/chmod", "000", secret), "");
  const auto rd_ok = al_eq(al_at_c<0>(al_try([=]() -> AlVal {
    return al_read_file(secret);
  })), al_sym("ok"));
  const auto pf = xao_parse_program_file(secret, nullptr);
  const auto lf = xao_load_laws_file(secret);
  const auto f7_ok = al_or(
    rd_ok,
    [&]() -> AlVal {
      return (al_is_null(al_head(pf)) &&
        al_equal(al_tail(pf), al_cat("cannot read file: ", secret)) &&
        al_is_null(al_head(lf)) &&
        al_equal(al_tail(lf), al_cat("cannot read file: ", secret)));
    }
  );
  [[maybe_unused]] const auto _c2 = al_sys_exec(al_list("/bin/chmod", "600", secret), "");
  const auto par_src = al_cat("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n", "(def a2 ((x i64)) -> i64 (fx* x 8))\n", "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n", "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n", "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n");
  const auto par_exp = sexp(
    sexp(al_sym("defmacro"), al_sym("idm"), sexp(al_sym("x")), al_sym("x")),
    sexp(
      al_sym("def"),
      al_sym("a1"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("x")
    ),
    sexp(
      al_sym("def"),
      al_sym("p1"),
      sexp(al_sym("x")),
      sexp(al_sym("idm"), sexp(al_sym("fx+"), int64_t{1}, int64_t{2}))
    ),
    sexp(
      al_sym("def"),
      al_sym("a2"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fxshl"), al_sym("x"), int64_t{3})
    ),
    sexp(
      al_sym("module"),
      al_sym("m"),
      sexp(al_sym("export"), al_sym("p2"), al_sym("a3")),
      sexp(al_sym("def"), al_sym("p2"), sexp(al_sym("x")), sexp(al_sym("idm"), al_sym("x"))),
      sexp(
        al_sym("def"),
        al_sym("a3"),
        sexp(sexp(al_sym("y"), al_sym("i64"))),
        al_sym("->"),
        al_sym("i64"),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("def"),
      al_sym("a4"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("x")
    ),
    sexp(al_sym("def"), al_sym("p3"), nullptr, sexp(al_sym("idm"), int64_t{7})),
    sexp(
      al_sym("def"),
      al_sym("a5"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("fx+"), al_sym("x"), int64_t{1})
    ),
    sexp(
      al_sym("def"),
      al_sym("a6"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("x")
    ),
    sexp(
      al_sym("def"),
      al_sym("p4"),
      sexp(al_sym("x")),
      sexp(al_sym("idm"), sexp(al_sym("fx*"), al_sym("x"), int64_t{4}))
    )
  );
  const auto par_p = xao_parse_program(par_src);
  const auto par_ok = al_and(
    al_head(par_p),
    [&]() -> AlVal {
      return al_and(
        (al_len(al_tail(par_p)) >= int64_t{8}),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto [of, sv, _cr] = xao_optimize_program_guarded(
              al_tail(par_p),
              laws,
              int64_t{4},
              int64_t{250},
              nullptr,
              tmp_dir
            );
            return (al_equal(of, par_exp) && (al_at_c<1>(sv) == int64_t{6}) && (al_at_c<2>(sv) == int64_t{6}));
          }();
        }
      );
    }
  );
  const auto mm_forms = sexp(
    sexp(al_sym("defmacro"), al_sym("m"), sexp(al_sym("x")), al_sym("x")),
    sexp(al_sym("def"), al_sym("f"), nullptr, sexp(al_sym("m"), int64_t{1})),
    sexp(
      al_sym("module"),
      al_sym("m"),
      sexp(al_sym("def"), al_sym("g"), nullptr, sexp(al_sym("m"), int64_t{2})),
      sexp(al_sym("def"), al_sym("h"), nullptr, int64_t{3})
    )
  );
  const auto mm_macros = al_put(AlMap{}, al_sym("m"), true);
  const auto mm_ok = [&]() -> AlVal {
    const auto [pforms, _n] = xao_mg_protect_loop(mm_forms, mm_macros, nullptr, int64_t{0});
    return al_and(
      al_head(xao_mg_restore_loop(mm_forms, pforms, mm_macros, nullptr)),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_tail(xao_mg_restore_loop(mm_forms, pforms, mm_macros, nullptr)), mm_forms),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_head(xao_mg_restore_loop(mm_forms, al_tail(pforms), mm_macros, nullptr))),
              [&]() -> AlVal {
                return al_and(
                  al_is_null(al_head(xao_mg_restore_loop(
                    mm_forms,
                    al_list(
                      al_head(pforms),
                      al_nth(int64_t{1}, pforms),
                      sexp(
                        al_sym("module"),
                        al_sym("m"),
                        sexp(al_sym("def"), al_sym("g"), nullptr, int64_t{1})
                      )
                    ),
                    mm_macros,
                    nullptr
                  ))),
                  [&]() -> AlVal {
                    return al_and(
                      al_is_null(al_head(xao_mg_restore_loop(
                        mm_forms,
                        al_list(
                          al_head(pforms),
                          al_nth(int64_t{1}, pforms),
                          sexp(
                            al_sym("module"),
                            al_sym("n"),
                            sexp(al_sym("def"), al_sym("g"), nullptr, int64_t{1}),
                            sexp(al_sym("def"), al_sym("h"), nullptr, int64_t{3})
                          )
                        ),
                        mm_macros,
                        nullptr
                      ))),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_null(al_head(xao_mg_restore_loop(
                            mm_forms,
                            xao_append_fast(pforms, sexp(sexp(al_sym("def"), al_sym("extra"), nullptr, int64_t{1}))),
                            mm_macros,
                            nullptr
                          ))),
                          [&]() -> AlVal {
                            return [&]() -> AlVal {
                              const auto [kf, ksv, kcr] = xao_guard_keep_all(mm_forms);
                              return (al_equal(kf, mm_forms) &&
                                (al_at_c<1>(ksv) == int64_t{0}) &&
                                (al_at_c<2>(ksv) == int64_t{0}) &&
                                al_is_null(kcr));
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
  }();
  return xao_all_pass(
    xao_st_kept_guarded(
      "r2-f1-vec-pvec-tag",
      "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "r2-f1-vec-struct-tag",
      "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "r2-f1-vec-adt-tag-const-fold",
      "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded_list(
      std::vector<std::pair<std::string, std::string>>{
        al_cons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
        al_cons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
        al_cons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))"),
      },
      al_narrow<std::string>(tmp_dir),
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_guarded(
      "r2-f1-vec-other-slots-still-opt",
      "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("y"), al_sym("i64"))),
          sexp(
            al_sym("list"),
            sexp(
              al_sym("vec"),
              sexp(al_sym("quote"), al_sym("__pvec")),
              al_sym("y"),
              int64_t{2},
              int64_t{3},
              int64_t{4}
            ),
            sexp(al_sym("vec"), al_sym("y"), sexp(al_sym("fxshl"), al_sym("y"), int64_t{1}))
          )
        )
      ),
      int64_t{1},
      tmp_dir,
      laws
    ),
    xao_st_kept_list(
      std::vector<std::pair<std::string, AlVal>>{
        al_cons("r2-f2-and-true-kept", sexp(al_sym("and"), true, al_sym("x"))),
        al_cons("r2-f2-or-false-kept", sexp(al_sym("or"), nullptr, al_sym("x"))),
        al_cons("r2-f2-and-false-kept", sexp(al_sym("and"), nullptr, al_sym("x"))),
        al_cons("r2-f2-or-true-kept", sexp(al_sym("or"), true, al_sym("x"))),
        al_cons("r2-f2-car-cons-kept", sexp(al_sym("car"), sexp(al_sym("cons"), "bad", int64_t{0}))),
        al_cons("r2-f2-cdr-cons-kept", sexp(al_sym("cdr"), sexp(al_sym("cons"), int64_t{0}, "bad"))),
        al_cons("r2-f2-append-nil-kept", sexp(al_sym("append"), nullptr, sexp(al_sym("list"), int64_t{1}))),
        al_cons("r2-f2-generic-fold-kept", sexp(
          al_sym("list"),
          sexp(al_sym("+"), int64_t{1}, int64_t{2}),
          sexp(al_sym("-"), int64_t{0}, int64_t{5}),
          sexp(al_sym("*"), int64_t{62}, int64_t{65536})
        )),
        al_cons("r2-f2-if-mixed-kept", sexp(
          al_sym("list"),
          sexp(al_sym("if"), true, "s", int64_t{0}),
          sexp(al_sym("if"), true, true, int64_t{0}),
          sexp(al_sym("if"), nullptr, int64_t{0}, al_sym("two")),
          sexp(al_sym("if"), true, al_big_int("99999999999999999999"), int64_t{1})
        )),
      },
      al_narrow<std::vector<std::vector<AlVal>>>(laws)
    ),
    xao_st_check_opt(
      "r2-f2-if-same-class-int",
      sexp(al_sym("if"), true, int64_t{1}, int64_t{2}),
      int64_t{1},
      laws
    ),
    xao_st_check_opt(
      "r2-f2-if-same-class-str",
      sexp(al_sym("if"), nullptr, "a", "b"),
      "b",
      laws
    ),
    xao_st_check_prog(
      "r2-f2-typed-arith-kept",
      "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(al_sym("c"), sexp(al_sym("y"), al_sym("i64"))),
          sexp(
            al_sym("if"),
            al_sym("c"),
            sexp(
              al_sym("list"),
              sexp(al_sym("string-length"), sexp(al_sym("+"), al_sym("y"), int64_t{0})),
              sexp(al_sym("string-length"), sexp(al_sym("*"), al_sym("y"), int64_t{1})),
              sexp(al_sym("string-length"), sexp(al_sym("-"), al_sym("y"), al_sym("y"))),
              sexp(
                al_sym("string-length"),
                sexp(al_sym("-"), sexp(al_sym("+"), al_sym("y"), int64_t{1}), int64_t{1})
              )
            ),
            int64_t{7}
          )
        )
      ),
      laws
    ),
    xao_st_check_prog(
      "r2-f2-if-fix-vars",
      "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))",
      sexp(
        sexp(
          al_sym("def"),
          al_sym("f"),
          sexp(sexp(al_sym("x"), al_sym("i64")), sexp(al_sym("y"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          al_sym("x")
        ),
        sexp(
          al_sym("def"),
          al_sym("g"),
          sexp(sexp(al_sym("x"), al_sym("i64"))),
          al_sym("->"),
          al_sym("i64"),
          sexp(al_sym("len"), "ab")
        ),
        sexp(
          al_sym("def"),
          al_sym("h"),
          sexp(sexp(al_sym("x"), al_sym("i64")), al_sym("z")),
          sexp(al_sym("if"), true, al_sym("x"), al_sym("z"))
        )
      ),
      laws
    ),
    xao_st_report(
      "r2-f2-verifier-rejects-narrowing",
      al_and(
        al_is_null(xao_verify_rewrite(
          sexp(al_sym("car"), sexp(al_sym("cons"), int64_t{1}, int64_t{2})),
          int64_t{1},
          al_list(
            al_list(
              sexp(al_sym("car"), sexp(al_sym("cons"), int64_t{1}, int64_t{2})),
              int64_t{1},
              al_sym("car-cons"),
              al_sym("fwd")
            )
          ),
          laws
        )),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xao_verify_rewrite(
              sexp(al_sym("+"), int64_t{1}, int64_t{2}),
              int64_t{3},
              al_list(
                al_list(
                  sexp(al_sym("+"), int64_t{1}, int64_t{2}),
                  int64_t{3},
                  al_sym("const-fold"),
                  al_sym("fwd")
                )
              ),
              laws
            )),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xao_verify_rewrite(
                  sexp(al_sym("if"), true, "s", int64_t{0}),
                  "s",
                  al_list(
                    al_list(
                      sexp(al_sym("if"), true, "s", int64_t{0}),
                      "s",
                      al_sym("if-true"),
                      al_sym("fwd")
                    )
                  ),
                  laws
                )),
                [&]() -> AlVal {
                  return al_and(
                    xao_verify_rewrite(
                      sexp(al_sym("if"), true, int64_t{1}, int64_t{2}),
                      int64_t{1},
                      al_list(
                        al_list(
                          sexp(al_sym("if"), true, int64_t{1}, int64_t{2}),
                          int64_t{1},
                          al_sym("if-true"),
                          al_sym("fwd")
                        )
                      ),
                      laws
                    ),
                    [&]() -> AlVal {
                      return xao_verify_rewrite(
                        sexp(al_sym("fx+"), int64_t{1}, int64_t{2}),
                        int64_t{3},
                        al_list(
                          al_list(
                            sexp(al_sym("fx+"), int64_t{1}, int64_t{2}),
                            int64_t{3},
                            al_sym("const-fold"),
                            al_sym("fwd")
                          )
                        ),
                        laws
                      );
                    }
                  );
                }
              );
            }
          );
        }
      ),
      "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"
    ),
    xao_st_report(
      "r2-f3-vector-macro-args",
      al_and(
        al_head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")),
        [&]() -> AlVal {
          return al_and(
            al_head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")),
            [&]() -> AlVal {
              return al_and(
                al_head(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))")),
                [&]() -> AlVal {
                  return al_is_null(al_head(xao_parse_program("(def f () `#(,(foo (->>))))")));
                }
              );
            }
          );
        }
      ),
      "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"
    ),
    xao_st_report(
      "r2-f4-dotted-float-tails",
      al_and(
        al_is_null(al_head(xao_parse_program("(def f () (quote a . 1.5))"))),
        [&]() -> AlVal {
          return al_and(
            al_is_null(al_head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))),
            [&]() -> AlVal {
              return al_and(
                al_is_null(al_head(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))"))),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(al_head(xao_parse_program("(def f () (quasiquote a . 1.5))"))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(al_head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(al_head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))),
                            [&]() -> AlVal {
                              return al_and(
                                al_head(xao_parse_program("(def f () (quote (a . 1.5)))")),
                                [&]() -> AlVal {
                                  return al_head(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"));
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
      ),
      "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"
    ),
    xao_st_kept_guarded(
      "r2-f5-ext-vector-macro-generator",
      "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))",
      tmp_dir,
      laws
    ),
    xao_st_kept_guarded(
      "r2-f5-local-vector-macro-generator",
      "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))",
      tmp_dir,
      laws
    ),
    xao_st_report(
      "r2-f6-single-cap-slot",
      al_and(
        al_is_null(al_head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)"))),
        [&]() -> AlVal {
          return al_and(
            al_is_null(al_head(xao_parse_program("(def f () -> i64 !io (->>) 42)"))),
            [&]() -> AlVal {
              return al_and(
                al_head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)")),
                [&]() -> AlVal {
                  return al_and(
                    al_head(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))")),
                    [&]() -> AlVal {
                      return al_head(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"));
                    }
                  );
                }
              );
            }
          );
        }
      ),
      "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"
    ),
    xao_st_report(
      "r2-f7-unreadable-inputs",
      f7_ok,
      (al_truthy(rd_ok) ? "running as a user who can read mode-000 files; clean-error path not exercised" : "unreadable --file and --laws inputs give a clean cannot-read error")
    ),
    xao_st_report(
      "r2-f8-parallel-lockstep-restore",
      par_ok,
      "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"
    ),
    xao_st_report(
      "r2-f8-restore-mismatch-fails-closed",
      mm_ok,
      "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms"
    )
  );
}

