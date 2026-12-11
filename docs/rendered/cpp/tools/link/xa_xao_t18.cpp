// [Alien pure view (cpp) | 71 fns, 0 structs | 1 effectful]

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
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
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
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }

/// True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header).
[[nodiscard]] bool xal_t18c_xao8_p(std::string raw) {
  return ((al_len(raw) >= int64_t{100}) && al_string_eq_at(raw, int64_t{0}, "XAO8"));
}

/// XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections.
[[nodiscard]] std::vector<std::string> xal_t18c_xao8_sec_names() {
  return sexp(
    "obj_id",
    "init_sym",
    "text",
    "gdata",
    "mdata",
    "cdata",
    "text_defs",
    "gdata_defs",
    "mdata_defs",
    "cdata_defs",
    "text_rel32",
    "cdata_rel64",
    "rel_syms",
    "exports",
    "xclo_defs",
    "uexp",
    "uchk",
    "cexp",
    "cchk",
    "btbl",
    "bexp",
    "bchk"
  );
}

/// Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector.
[[nodiscard]] std::string xal_t18c_obj_bexp(std::vector<AlVal> obj) {
  if (al_len(obj) > int64_t{25}) {
    return al_at_c<25>(obj);
  } else {
    return "";
  }
}

/// Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector.
[[nodiscard]] std::string xal_t18c_obj_bchk(std::vector<AlVal> obj) {
  if (al_len(obj) > int64_t{26}) {
    return al_at_c<26>(obj);
  } else {
    return "";
  }
}

/// True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits.
[[nodiscard]] bool xal_t18c_bor_bin_ok_p(std::string bin, int64_t pos, int64_t end) {
  if (pos >= end) {
    return (pos == end);
  } else if (al_fx_add(pos, int64_t{4}) > end) {
    return false;
  } else {
    const auto slen = al_bytes_u32_at(bin, pos);
    if ((slen > int64_t{268435456}) || (slen > al_fx_sub(end, al_fx_add(pos, int64_t{4})))) {
      return false;
    } else {
      const auto vpos = al_fx_add(al_fx_add(pos, int64_t{4}), slen);
      const auto npos = al_fx_add(vpos, int64_t{8});
      return ((npos <= end) &&
        (al_bytes_u32_at(bin, al_fx_add(vpos, int64_t{4})) < int64_t{268435456}) &&
        xal_t18c_bor_bin_ok_p(bin, npos, end));
    }
  }
}

/// Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder.
[[nodiscard]] bool xal_t18c_bor_secs_ok(std::string raw, std::vector<AlVal> pv) {
  return (xal_t18c_bor_bin_ok_p(raw, al_at_c<20>(pv), al_at_c<21>(pv)) &&
    xal_t18c_bor_bin_ok_p(raw, al_at_c<21>(pv), al_at_c<22>(pv)));
}

/// Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary.
[[nodiscard]] std::string xal_t18c_sum_bor(std::vector<AlVal> sum) {
  if (al_len(sum) > int64_t{11}) {
    return al_at_c<11>(sum);
  } else {
    return "";
  }
}

/// Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
/// space, so the key never collides with a capability entry).
[[nodiscard]] std::string xal_t18c_bor_key(std::string nm) {
  return al_cat(" ?b ", nm);
}

/// Folds one unit's packed borrow masks into the capability map under the reserved borrow keys.
[[nodiscard]] XalIntmap xal_t18c_merge_bor_loop(std::string bin, int64_t pos, int64_t n, XalIntmap cmap) {
  if (pos >= n) {
    return cmap;
  } else {
    const auto [nm, p1] = xal_read_str_at(bin, pos);
    return xal_t18c_merge_bor_loop(
      bin,
      al_fx_add(p1, int64_t{8}),
      n,
      al_put(cmap, xal_t18c_bor_key(nm), xal_read_u64_at(bin, p1))
    );
  }
}

/// Folds a unit's packed borrow masks into the extern channel's capability map.
[[nodiscard]] XalIntmap xal_t18c_merge_bor(std::string bin, XalIntmap cmap) {
  if (al_len(bin) == int64_t{0}) {
    return cmap;
  } else {
    return xal_t18c_merge_bor_loop(bin, int64_t{0}, al_len(bin), cmap);
  }
}

/// Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion).
[[nodiscard]] XalIntmap xal_t18c_del_bor(XalIntmap cmap, std::string nm) {
  const auto k = xal_t18c_bor_key(nm);
  if (al_has(cmap, k)) {
    return al_del(cmap, k);
  } else {
    return cmap;
  }
}

/// Borrow mask the extern channel publishes for `sym`, or 0.
[[nodiscard]] int64_t xal_t18c_bor_of(XalIntmap cmap, std::string sym) {
  const auto b = al_map_get_or(cmap, xal_t18c_bor_key(sym), int64_t{0});
  if (b > int64_t{0}) {
    return b;
  } else {
    return int64_t{0};
  }
}

/// True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker.
[[nodiscard]] bool xal_t18c_bor_tok_p(std::string tok) {
  return (al_equal(tok, "&vec") ||
    al_equal(tok, "&map") ||
    al_equal(tok, "&record") ||
    al_equal(tok, "&strbuf") ||
    al_equal(tok, "&i64-vec") ||
    al_equal(tok, "&f64-vec") ||
    al_equal(tok, "&f32-vec") ||
    al_equal(tok, "&i32-vec") ||
    al_equal(tok, "&u8-vec"));
}

/// Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
/// state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
/// `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
[[nodiscard]] int64_t xal_t18c_scan_bor_bit(std::vector<AlVal> mst, int64_t rdepth, int64_t pc, bool is_sym, std::string tok) {
  const auto bm0 = al_at_c<14>(mst);
  const auto k = al_fx_sub(pc, int64_t{1});
  const auto ptok = al_at_c<8>(mst);
  const auto hit = al_and(
    is_sym,
    [&]() -> AlVal {
      return ((k >= int64_t{0}) &&
        (k < int64_t{60}) &&
        xal_t18c_bor_tok_p(tok) &&
        (((rdepth == int64_t{3}) && (ptok == int64_t{1})) ||
          ((rdepth == int64_t{4}) && (ptok == int64_t{2}))));
    }
  );
  if (al_truthy(hit) && ((bm0 & al_shl(int64_t{1}, k)) == int64_t{0})) {
    return (bm0 | al_shl(int64_t{1}, k));
  } else {
    return bm0;
  }
}

/// Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
/// unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
[[nodiscard]] XalIntmap xal_t18c_mod_bor(std::string cur_mod, XalStrset mexp, std::vector<AlVal> mdefs, XalIntmap bmap) {
  if (al_list_empty(mdefs)) {
    return bmap;
  } else {
    const auto ent = al_head(mdefs);
    const auto raw = al_at_c<1>(ent);
    const auto bm = al_if((al_len(ent) > int64_t{5}), [&]() { return al_at_c<5>(ent); }, [&]() { return int64_t{0}; });
    const auto is_exp = (al_has(mexp, raw) || al_has(mexp, "*") || al_has(mexp, ":all"));
    return xal_t18c_mod_bor(
      cur_mod,
      mexp,
      al_tail(mdefs),
      al_if(((al_at_c<0>(ent) == int64_t{1}) && al_truthy(is_exp) && (bm > int64_t{0})), [&]() { return al_put(bmap, al_cat(cur_mod, "/", raw), bm); }, [&]() { return bmap; })
    );
  }
}

/// Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`.
[[nodiscard]] bool xal_t18c_comdat_bor_agree_p(std::string fn, std::vector<AlVal> a, std::vector<AlVal> b) {
  return al_equal(al_get(xal_unpack_u64_map(xal_t18c_obj_bexp(a)), fn), al_get(xal_unpack_u64_map(xal_t18c_obj_bexp(b)), fn));
}

/// Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`).
[[nodiscard]] XalIntmap xal_t18c_all_bexp(std::vector<XalIdxobjpair> iobjs, XalIntmap mp) {
  if (al_list_empty(iobjs)) {
    return mp;
  } else {
    const auto be = xal_t18c_obj_bexp(al_tail(al_head(iobjs)));
    return xal_t18c_all_bexp(
      al_tail(iobjs),
      al_if((al_len(be) == int64_t{0}), [&]() { return mp; }, [&]() { return xal_unpack_u64_map_loop(be, int64_t{0}, al_len(be), mp); })
    );
  }
}

/// Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
/// the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
/// caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
/// cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
[[nodiscard]] AlVal xal_t18c_chk_bchk(std::vector<std::string> ks, XalIntmap bchk, XalIntmap all_bexp, XalIntmap refs) {
  if (al_list_empty(ks)) {
    return nullptr;
  } else {
    const auto fn = al_head(ks);
    const auto want = al_get(bchk, fn);
    const auto have = al_map_get_or(all_bexp, fn, int64_t{0});
    if ((want > int64_t{0}) && al_has(refs, fn) && (!((want & have) == want))) {
      return al_cat("Link error: cross-unit &borrow contract mismatch for ", fn);
    } else {
      return xal_t18c_chk_bchk(al_tail(ks), bchk, all_bexp, refs);
    }
  }
}

/// Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
/// unchecked-entry suffix), read from its packed rel-syms table.
[[nodiscard]] XalIntmap xal_t18c_rel_fns(std::string rbin, int64_t pos, int64_t n, XalIntmap acc) {
  if (pos >= n) {
    return acc;
  } else {
    const auto [sym, npos] = xal_read_str_at(rbin, pos);
    const auto pr = xal_parse_rel_sym(sym);
    return xal_t18c_rel_fns(
      rbin,
      npos,
      n,
      [&]() -> AlVal {
        if (al_truthy(pr) && al_eq(al_at_c<0>(pr), al_sym("fn"))) {
          const auto a1 = al_put(acc, al_at_c<1>(pr), int64_t{1});
          if (al_truthy(al_at_c<2>(pr))) {
            return al_put(a1, al_at_c<2>(pr), int64_t{1});
          } else {
            return a1;
          }
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks.
[[nodiscard]] AlVal xal_t18c_verify_bor_loop(std::vector<XalIdxobjpair> iobjs, XalIntmap all_bexp) {
  if (al_list_empty(iobjs)) {
    return nullptr;
  } else {
    const auto obj = al_tail(al_head(iobjs));
    const auto bchk = xal_unpack_u64_map(xal_t18c_obj_bchk(obj));
    const auto err = [&]() -> AlVal {
      if (al_len(bchk) == int64_t{0}) {
        return nullptr;
      } else {
        return xal_t18c_chk_bchk(
          al_map_keys(bchk),
          bchk,
          all_bexp,
          xal_t18c_rel_fns(al_at_c<13>(obj), int64_t{0}, al_len(al_at_c<13>(obj)), AlMap{})
        );
      }
    }();
    if (al_truthy(err)) {
      return err;
    } else {
      return xal_t18c_verify_bor_loop(al_tail(iobjs), all_bexp);
    }
  }
}

/// Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
/// unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
[[nodiscard]] AlVal xal_verify_borrow_links(std::vector<XalIdxobjpair> iobjs) {
  return xal_t18c_verify_bor_loop(iobjs, xal_t18c_all_bexp(iobjs, AlMap{}));
}

/// XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
/// metadata `meta` lines before END.
[[nodiscard]] std::string xal_t18c_st_obj(std::string id, std::string fn, std::string callee, std::string meta) {
  return al_bytes_concat(al_list(
    "XAO1 ",
    id,
    "\nINIT NONE\n",
    ((al_len(callee) == int64_t{0}) ? "TEXT_LEN 1\nTEXT_HEX c3\n" : "TEXT_LEN 5\nTEXT_HEX e800000000\n"),
    "TEXT_DEF xfn:",
    fn,
    " 0\n",
    al_if((al_len(callee) == int64_t{0}), [&]() { return ""; }, [&]() { return al_cat("TEXT_REL32 1 xfn:", callee, "\n"); }),
    "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
    meta,
    "END\n"
  ));
}

/// Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string.
[[nodiscard]] AlVal xal_t18c_st_wire(std::string text) {
  const auto [o, e] = xal_parse_xao1(text);
  if (al_truthy(e)) {
    return al_cat("Self-test failed: t18c XAO1 parse: ", e);
  } else {
    const auto w = xal_encode_xao2(o);
    const auto [o2, e2] = xal_decode_xao2(w);
    if (al_truthy(e2)) {
      return al_cat("Self-test failed: t18c XAO decode: ", e2);
    } else {
      return std::vector<AlVal>{o2, w};
    }
  }
}

/// Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
/// XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
[[nodiscard]] AlVal xal_st_t18c_obj_checks() {
  const auto rc = xal_t18c_st_wire(xal_t18c_st_obj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n"));
  const auto rn = xal_t18c_st_wire(xal_t18c_st_obj("o_b2_", "rd", "", ""));
  const auto rk = xal_t18c_st_wire(xal_t18c_st_obj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n"));
  const auto rd1 = xal_t18c_st_wire(
    xal_t18c_st_obj(
      "o_d1_",
      "__xat_f",
      "",
      "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n"
    )
  );
  const auto rd2 = xal_t18c_st_wire(xal_t18c_st_obj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n"));
  if (al_is_str(rc)) {
    return rc;
  } else if (al_is_str(rn)) {
    return rn;
  } else if (al_is_str(rk)) {
    return rk;
  } else if (al_is_str(rd1)) {
    return rd1;
  } else if (al_is_str(rd2)) {
    return rd2;
  } else if (!(al_string_eq_at(al_at_c<1>(rc), int64_t{0}, "XAO8"))) {
    return "Self-test failed: t18c borrowing object not encoded as XAO8";
  } else if (!(al_string_eq_at(al_at_c<1>(rn), int64_t{0}, "XAO7"))) {
    return "Self-test failed: t18c borrow-free object not encoded as XAO7";
  } else if (!(al_equal(xal_t18c_obj_bexp(al_at_c<0>(rn)), "") &&
    al_equal(xal_t18c_obj_bchk(al_at_c<0>(rn)), ""))) {
    return "Self-test failed: t18c XAO7 object did not decode with empty borrow slots";
  } else if (!(al_equal(al_get(xal_unpack_u64_map(xal_t18c_obj_bexp(al_at_c<0>(rc))), "rd"), int64_t{1}))) {
    return "Self-test failed: t18c XAO8 bexp slot lost";
  } else if (al_string_find(xal_serialize_xao1(al_at_c<0>(rk)), "UNIQ_BORROW_CHECKED rd 1\n", int64_t{0}) < int64_t{0}) {
    return "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization";
  } else if (al_truthy(xal_verify_borrow_links(xal_idx_list(al_list(al_at_c<0>(rc), al_at_c<0>(rk)), int64_t{0}, nullptr)))) {
    return "Self-test failed: t18c valid borrow link rejected";
  } else if (!(al_equal(xal_verify_borrow_links(xal_idx_list(al_list(al_at_c<0>(rn), al_at_c<0>(rk)), int64_t{0}, nullptr)), "Link error: cross-unit &borrow contract mismatch for rd"))) {
    return "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)";
  } else if (al_is_null(xal_check_dup_syms(xal_idx_list(al_list(al_at_c<0>(rd1), al_at_c<0>(rd2)), int64_t{0}, nullptr)))) {
    return "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded";
  } else if (al_truthy(xal_check_dup_syms(xal_idx_list(al_list(al_at_c<0>(rd1), al_at_c<0>(rd1)), int64_t{0}, nullptr)))) {
    return "Self-test failed: t18c identical COMDAT borrow masks rejected";
  } else {
    return nullptr;
  }
}

/// Source with a 61-parameter function whose only borrow is parameter 60 (never published).
[[nodiscard]] std::string xal_t18c_st_p60_src(int64_t i, std::string acc) {
  if (i >= int64_t{60}) {
    return al_cat("(def wide (", acc, " (z &strbuf)) -> i64 0)\n");
  } else {
    return xal_t18c_st_p60_src(al_fx_add(i, int64_t{1}), al_cat(acc, " (p", al_str(i), " i64)"));
  }
}

/// Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
/// module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
/// `(arity umask cmask . bmask)`.
[[nodiscard]] AlVal xal_st_t18c_sig_checks() {
  const auto h = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
  const auto src = "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n";
  const auto sum = xal_scan_summary(src, al_len(src), int64_t{1}, h);
  const auto bm = xal_unpack_u64_map(xal_t18c_sum_bor(sum));
  const auto um = xal_unpack_u64_map(al_at_c<8>(sum));
  const auto msrc = "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n";
  const auto mbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(msrc, al_len(msrc), int64_t{1}, h)));
  const auto wsrc = xal_t18c_st_p60_src(int64_t{0}, "");
  const auto wbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(wsrc, al_len(wsrc), int64_t{1}, h)));
  const auto blob = xal_enc_sig_entries(
    al_list("u.aln"),
    al_put(AlMap{}, "u.aln", sum),
    al_list(al_bytes_u32(int64_t{1}), "XSG8")
  );
  const auto warm = al_get(xal_dec_sig_entries(blob, int64_t{8}, al_len(blob), int64_t{1}, AlMap{}), "u.aln");
  const auto cm = xal_t18c_merge_bor(xal_t18c_sum_bor(sum), AlMap{});
  const auto ev = xal_ext_sig_val("rd", int64_t{4}, um, cm);
  if (!(al_equal(al_get(bm, "rd"), int64_t{6}))) {
    return al_cat("Self-test failed: t18c scanner borrow mask for rd: ", al_str(al_get(bm, "rd")));
  } else if (al_has(bm, "plain")) {
    return "Self-test failed: t18c scanner took &rest for a borrow";
  } else if (!(al_equal(al_get(um, "rd"), int64_t{8}))) {
    return "Self-test failed: t18c scanner unique mask changed by borrows";
  } else if (!(al_equal(al_get(mbm, "mb/rd"), int64_t{1}) && (!(al_has(mbm, "mb/hid"))))) {
    return "Self-test failed: t18c module borrow masks";
  } else if (al_has(wbm, "wide")) {
    return "Self-test failed: t18c borrow at parameter index 60 was published";
  } else if (!(al_equal(xal_t18c_sum_bor(warm), xal_t18c_sum_bor(sum)))) {
    return "Self-test failed: t18c warm sig cache lost bor-bin";
  } else if (!(al_equal(ev, al_cons(int64_t{4}, al_cons(int64_t{8}, al_cons(int64_t{0}, int64_t{6})))))) {
    return al_cat("Self-test failed: t18c extern value ", al_str(ev));
  } else if (!(al_equal(xal_format_externs(al_list(al_cons("rd", ev))), "((\"rd\" 4 8 0 . 6))\n"))) {
    return al_cat("Self-test failed: t18c extern format ", xal_format_externs(al_list(al_cons("rd", ev))));
  } else {
    return nullptr;
  }
}

/// Every Wave-T18 borrow-mask linker self-test.
[[nodiscard]] AlVal xal_st_t18c_borrow_checks() {
  return al_or(xal_st_t18c_obj_checks(), [&]() -> AlVal { return xal_st_t18c_sig_checks(); });
}

/// Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
/// `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
/// the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xal_st_t18c_xif(std::string comp) {
  return al_or(
    xal_st_xif_build(
      comp,
      "cross-unit &borrow lend",
      al_list(
        "(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
        "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))"
      ),
      "49",
      nullptr
    ),
    [&]() -> AlVal {
      return al_or(
        xal_st_xif_build(
          comp,
          "cross-unit &borrow sibling update",
          al_list(
            "(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
            "(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))"
          ),
          "cannot consume borrowed unique variable v in sibling argument",
          true
        ),
        [&]() -> AlVal {
          return al_or(
            xal_st_xif_build(
              comp,
              "cross-unit &borrow constrained generic",
              al_list(
                "(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
                "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))"
              ),
              "47",
              nullptr
            ),
            [&]() -> AlVal {
              return xal_st_xif_build(
                comp,
                "cross-unit &borrow escape",
                al_list(
                  "(def keep ((v (&vec i64))) -> (vec i64) v)",
                  "(def main () -> i64 (len (keep (vec 1))))"
                ),
                "Borrow error: borrowed parameter v of keep cannot be returned",
                true
              );
            }
          );
        }
      );
    }
  );
}

/// True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21.
[[nodiscard]] bool xal_t18_feat_marker_p(std::string m) {
  return (al_equal(m, "(__xa_xif_feat \"t15\")") ||
    al_equal(m, "(__xa_xif_feat \"t18\")") ||
    al_equal(m, "(__xa_xif_feat \"t21\")"));
}

/// Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln.
[[nodiscard]] bool xal_t18_cap_base_p(std::string low) {
  return (al_equal(low, "io") ||
    al_equal(low, "fs-ro") ||
    al_equal(low, "fs-rw") ||
    al_equal(low, "fs") ||
    al_equal(low, "net") ||
    al_equal(low, "exec") ||
    al_equal(low, "actors") ||
    al_equal(low, "jit") ||
    al_equal(low, "try") ||
    al_equal(low, "dyn") ||
    al_equal(low, "ffi"));
}

/// FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln.
[[nodiscard]] bool xal_t18_fbip_base_p(std::string low) {
  return (al_equal(low, "strbuf") ||
    al_equal(low, "vec") ||
    al_equal(low, "map") ||
    al_equal(low, "i64-vec") ||
    al_equal(low, "f64-vec") ||
    al_equal(low, "f32-vec") ||
    al_equal(low, "i32-vec") ||
    al_equal(low, "u8-vec"));
}

/// True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables).
[[nodiscard]] bool xal_t18_cap_str_p(auto x) {
  return (al_is_str(x) &&
    (al_len(x) >= int64_t{2}) &&
    (al_at_c<0>(x) == int64_t{33}) &&
    al_equal(x, al_string_downcase(x)) &&
    xal_t18_cap_base_p(al_sub(x, int64_t{1}, al_len(x))));
}

/// True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base).
[[nodiscard]] bool xal_t18_eff_var_str_p(auto x) {
  return (al_is_str(x) &&
    (al_len(x) >= int64_t{2}) &&
    (al_at_c<0>(x) == int64_t{33}) &&
    al_equal(x, al_string_downcase(x)) &&
    (al_string_find(x, "/", int64_t{0}) < int64_t{0}) &&
    (al_string_find(x, " ", int64_t{0}) < int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto low = al_sub(x, int64_t{1}, al_len(x));
      return ((!(al_equal(low, "pure"))) &&
        (!(al_equal(low, "unique"))) &&
        (!xal_t18_cap_base_p(low)) &&
        (!xal_t18_fbip_base_p(low)));
    }()));
}

/// True for a proper list of valid effect variable strings.
[[nodiscard]] bool xal_t18_eff_vars_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t18_eff_var_str_p(al_head(xs))) {
    return xal_t18_eff_vars_p(al_tail(xs));
  } else {
    return false;
  }
}

/// True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`).
[[nodiscard]] bool xal_t18_variance_p(auto x) {
  return (al_is_str(x) && (al_equal(x, "co") || al_equal(x, "contra") || al_equal(x, "inv")));
}

/// True for a proper list of valid variance strings.
[[nodiscard]] bool xal_t18_variances_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t18_variance_p(al_head(xs))) {
    return xal_t18_variances_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Byte-order strict less-than comparison helper on two strings starting at index `i`.
[[nodiscard]] bool xal_t18_str_lt_at(std::string a, std::string b, int64_t i, int64_t na, int64_t nb) {
  if ((i >= na) && (i >= nb)) {
    return false;
  } else if (i >= na) {
    return true;
  } else if (i >= nb) {
    return false;
  } else if (al_at(a, i) < al_at(b, i)) {
    return true;
  } else if (al_at(a, i) > al_at(b, i)) {
    return false;
  } else {
    return xal_t18_str_lt_at(a, b, al_fx_add(i, int64_t{1}), na, nb);
  }
}

/// Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists.
[[nodiscard]] bool xal_t18_str_lt_p(std::string a, std::string b) {
  return xal_t18_str_lt_at(a, b, int64_t{0}, al_len(a), al_len(b));
}

/// True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot.
[[nodiscard]] bool xal_t18_eff_kw_p(auto x) {
  return (al_is_sym(x) && (!al_is_null(x)) && al_equal(al_string_downcase(al_str(x)), ":eff"));
}

/// Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths.
[[nodiscard]] bool xal_t18_trait_eff_p(auto slot) {
  return (al_is_pair(slot) &&
    al_truthy(xal_xif_proper_list_p(slot)) &&
    (xal_list_len(slot) == int64_t{3}) &&
    xal_t18_eff_kw_p(al_nth(int64_t{0}, slot)) &&
    al_is_pair(al_nth(int64_t{1}, slot)) &&
    xal_t18_eff_vars_p(al_nth(int64_t{1}, slot)) &&
    al_truthy(xal_t15_distinct_p(al_nth(int64_t{1}, slot), AlMap{})) &&
    xal_t18_variances_p(al_nth(int64_t{2}, slot)) &&
    (xal_list_len(al_nth(int64_t{1}, slot)) == xal_list_len(al_nth(int64_t{2}, slot))));
}

/// True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter.
[[nodiscard]] bool xal_t18_method_eff_ok_p(auto e, XalStrlist eparams) {
  return (al_is_str(e) &&
    (al_equal(e, "!pure") || xal_t18_cap_str_p(e) || al_truthy(xal_t15_member_p(e, eparams))));
}

/// Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters.
[[nodiscard]] bool xal_t18_method_effs_p(auto es, XalStrlist eparams) {
  if (al_is_null(es)) {
    return true;
  } else if (!al_is_pair(es)) {
    return false;
  } else if (xal_t18_method_eff_ok_p(al_head(es), eparams)) {
    return xal_t18_method_effs_p(al_tail(es), eparams);
  } else {
    return false;
  }
}

/// Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords.
[[nodiscard]] bool xal_t18_ivar_entry_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (al_truthy(xal_t15_str_p(al_head(xs))) &&
    (!(al_at_c<0>(al_head(xs)) == int64_t{33})) &&
    (!(al_at_c<0>(al_head(xs)) == int64_t{58}))) {
    return xal_t18_ivar_entry_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`.
[[nodiscard]] bool xal_t18_eff_norm_list_p(auto xs, XalStrlist eparams, std::optional<std::string> prev) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else {
    const auto s = al_head(xs);
    return (al_is_str(s) &&
      (xal_t18_cap_str_p(s) || al_truthy(xal_t15_member_p(s, eparams))) &&
      (al_is_null(prev) || xal_t18_str_lt_p((*prev), s)) &&
      xal_t18_eff_norm_list_p(al_tail(xs), eparams, s));
  }
}

/// Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string.
[[nodiscard]] bool xal_t18_eff_arg_p(auto e, XalStrlist eparams) {
  if (al_is_str(e)) {
    return al_truthy(xal_t15_member_p(e, eparams));
  } else if (al_is_null(e)) {
    return true;
  } else if (al_is_pair(e) && al_truthy(xal_xif_proper_list_p(e))) {
    return xal_t18_eff_norm_list_p(e, eparams, std::nullopt);
  } else {
    return false;
  }
}

/// Validates a proper list of effect arguments in `impl_meta2` index 6.
[[nodiscard]] bool xal_t18_eff_args_p(auto es, XalStrlist eparams) {
  if (al_is_null(es)) {
    return true;
  } else if (!al_is_pair(es)) {
    return false;
  } else if (xal_t18_eff_arg_p(al_head(es), eparams)) {
    return xal_t18_eff_args_p(al_tail(es), eparams);
  } else {
    return false;
  }
}

/// Records any listed effect parameters appearing in a validated effect argument `e` into `det`.
[[nodiscard]] XalStrset xal_t18_collect_det(auto e, XalStrlist eparams, XalStrset det) {
  if (al_is_null(e)) {
    return det;
  } else if (al_is_str(e)) {
    if (al_truthy(xal_t15_member_p(e, eparams))) {
      return al_put(det, e, true);
    } else {
      return det;
    }
  } else if (al_is_pair(e)) {
    const auto d1 = al_if((al_is_str(al_head(e)) && al_truthy(xal_t15_member_p(al_head(e), eparams))), [&]() { return al_put(det, al_head(e), true); }, [&]() { return det; });
    return xal_t18_collect_det(al_tail(e), eparams, d1);
  } else {
    return det;
  }
}

/// Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params.
[[nodiscard]] AlVal xal_t18_cons_effs_p(auto es, XalStrlist eparams, XalStrset det) {
  if (al_is_null(es)) {
    return al_cons(true, det);
  } else if (!al_is_pair(es)) {
    return nullptr;
  } else if (xal_t18_eff_arg_p(al_head(es), eparams)) {
    return xal_t18_cons_effs_p(
      al_tail(es),
      eparams,
      xal_t18_collect_det(al_head(es), eparams, det)
    );
  } else {
    return nullptr;
  }
}

/// Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6.
[[nodiscard]] AlVal xal_t18_cons_args_p(auto args, XalStrlist ivars, XalStrlist eparams, int64_t ntys, XalStrset det) {
  if (al_is_null(args)) {
    if (ntys > int64_t{0}) {
      return al_cons(true, det);
    } else {
      return nullptr;
    }
  } else if (!al_is_pair(args)) {
    return nullptr;
  } else if (al_is_str(al_head(args)) &&
    (al_len(al_head(args)) > int64_t{0}) &&
    (!(al_at_c<0>(al_head(args)) == int64_t{33}))) {
    if (al_equal(al_head(args), al_string_downcase(al_head(args))) &&
      (al_truthy(xal_t15_member_p(al_head(args), ivars)) ||
        (al_at_c<0>(al_head(args)) == int64_t{40}))) {
      return xal_t18_cons_args_p(al_tail(args), ivars, eparams, al_fx_add(ntys, int64_t{1}), det);
    } else {
      return nullptr;
    }
  } else if (ntys > int64_t{0}) {
    return xal_t18_cons_effs_p(args, eparams, det);
  } else {
    return nullptr;
  }
}

/// Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil.
[[nodiscard]] AlVal xal_t18_cons_list_p(auto cs, XalStrlist ivars, XalStrlist eparams, XalStrset det) {
  if (al_is_null(cs)) {
    return al_cons(true, det);
  } else if (!al_is_pair(cs)) {
    return nullptr;
  } else {
    const auto c = al_head(cs);
    if (al_is_pair(c) &&
      al_truthy(xal_xif_proper_list_p(c)) &&
      al_truthy(xal_t15_name_p(al_head(c))) &&
      al_is_pair(al_tail(c))) {
      const auto r = xal_t18_cons_args_p(al_tail(c), ivars, eparams, int64_t{0}, det);
      if (al_is_null(r)) {
        return nullptr;
      } else {
        return xal_t18_cons_list_p(al_tail(cs), ivars, eparams, al_tail(r));
      }
    } else {
      return nullptr;
    }
  }
}

/// Checks the determination rule: every listed effect parameter appears in `det`.
[[nodiscard]] bool xal_t18_all_det_p(XalStrlist eparams, XalStrset det) {
  if (al_is_null(eparams)) {
    return true;
  } else if (al_has(det, al_head(eparams))) {
    return xal_t18_all_det_p(al_tail(eparams), det);
  } else {
    return false;
  }
}

/// Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`.
[[nodiscard]] bool xal_t18_impl_eff_p(auto slot, XalStrlist ivars) {
  return (al_is_pair(slot) &&
    al_truthy(xal_xif_proper_list_p(slot)) &&
    (xal_list_len(slot) == int64_t{4}) &&
    xal_t18_eff_kw_p(al_nth(int64_t{0}, slot)) &&
    xal_t18_eff_vars_p(al_nth(int64_t{1}, slot)) &&
    al_truthy(xal_t15_distinct_p(al_nth(int64_t{1}, slot), AlMap{})) &&
    (al_is_pair(al_nth(int64_t{1}, slot)) || al_is_pair(al_nth(int64_t{2}, slot))) &&
    xal_t18_eff_args_p(al_nth(int64_t{2}, slot), al_nth(int64_t{1}, slot)) &&
    al_truthy([&]() -> AlVal {
      const auto r = xal_t18_cons_list_p(al_nth(int64_t{3}, slot), ivars, al_nth(int64_t{1}, slot), AlMap{});
      return ((!al_is_null(r)) && xal_t18_all_det_p(al_nth(int64_t{1}, slot), al_tail(r)));
    }()));
}

/// True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`.
[[nodiscard]] bool xal_t18_meta_needs_marker_p(std::string m) {
  const auto h = xal_t15_meta_head(m);
  if (!(al_equal(h, "__xa_trait_meta2") || al_equal(h, "__xa_impl_meta2"))) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_pair(al_head(al_at_c<1>(r))))) {
      return false;
    } else {
      const auto n = xal_list_len(al_head(al_at_c<1>(r)));
      return ((al_equal(h, "__xa_trait_meta2") && (n == int64_t{9})) ||
        (al_equal(h, "__xa_impl_meta2") && (n == int64_t{7})));
    }
  }
}

/// Scans one interface's metadata list to verify whether any record requires the `t18` feature marker.
[[nodiscard]] bool xal_t18_metas_need_marker_p(XalStrlist ms) {
  if (al_is_null(ms)) {
    return false;
  } else if (xal_t18_meta_needs_marker_p(al_head(ms))) {
    return true;
  } else {
    return xal_t18_metas_need_marker_p(al_tail(ms));
  }
}

/// Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`.
[[nodiscard]] bool xal_t18_iface_meta_ok_p(XalStrlist metas) {
  if (al_truthy(xal_t15_member_p("(__xa_xif_feat \"t18\")", metas))) {
    return true;
  } else {
    return (!xal_t18_metas_need_marker_p(metas));
  }
}

/// True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`).
[[nodiscard]] bool xal_t18_eff_list_sym_p(auto x) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    al_truthy([&]() -> AlVal {
      const auto raw = al_str(x);
      return al_and(
        (al_len(raw) >= int64_t{2}),
        [&]() -> AlVal {
          return al_and(
            (al_at_c<0>(raw) == int64_t{33}),
            [&]() -> AlVal {
              return al_and(
                (al_string_find(raw, "/", int64_t{0}) < int64_t{0}),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto low = al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw)));
                    return ((!(al_equal(low, "pure"))) && (!(al_equal(low, "unique"))) && (!xal_t18_fbip_base_p(low)));
                  }();
                }
              );
            }
          );
        }
      );
    }()));
}

/// True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header.
[[nodiscard]] bool xal_t18_hdr_eff_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t18_eff_list_sym_p(al_head(xs))) {
    return xal_t18_hdr_eff_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`.
[[nodiscard]] bool xal_t18_hdr_entry_args_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if ((al_is_sym(al_head(xs)) && (!al_is_null(al_head(xs)))) ||
    (al_is_pair(al_head(xs)) &&
      al_truthy(xal_xif_proper_list_p(al_head(xs))) &&
      xal_t18_hdr_eff_list_p(al_head(xs)))) {
    return xal_t18_hdr_entry_args_p(al_tail(xs));
  } else {
    return false;
  }
}

/// True for the `dyn` type head symbol in an XIF1 signature stub.
[[nodiscard]] bool xal_t18_dyn_head_p(auto h) {
  return (al_is_sym(h) && (!al_is_null(h)) && al_equal(al_string_downcase(al_str(h)), "dyn"));
}

/// True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space).
[[nodiscard]] bool xal_t18_trait_sym_p(auto x) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    (!(al_eq(x, true))) &&
    al_truthy([&]() -> AlVal {
      const auto s = al_str(x);
      return ((al_len(s) > int64_t{0}) &&
        (!(al_at_c<0>(s) == int64_t{58})) &&
        (!(al_at_c<0>(s) == int64_t{33})) &&
        (!(al_at_c<0>(s) == int64_t{32})));
    }()));
}

/// True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists.
[[nodiscard]] bool xal_t18_dyn_eff_sym_p(auto x, bool allow_pure) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    al_truthy([&]() -> AlVal {
      const auto raw = al_str(x);
      return al_and(
        (al_len(raw) >= int64_t{2}),
        [&]() -> AlVal {
          return al_and(
            (al_at_c<0>(raw) == int64_t{33}),
            [&]() -> AlVal {
              return al_and(
                (al_string_find(raw, "/", int64_t{0}) < int64_t{0}),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto low = al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw)));
                    if (al_equal(low, "pure")) {
                      return allow_pure;
                    } else if (al_equal(low, "dyn") || al_equal(low, "unique") || xal_t18_fbip_base_p(low)) {
                      return nullptr;
                    } else {
                      return true;
                    }
                  }();
                }
              );
            }
          );
        }
      );
    }()));
}

/// True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`).
[[nodiscard]] bool xal_t18_dyn_eff_list_p(auto xs, XalStrset seen) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t18_dyn_eff_sym_p(al_head(xs), false)) {
    const auto k = al_string_downcase(al_str(al_head(xs)));
    if (al_has(seen, k)) {
      return false;
    } else {
      return xal_t18_dyn_eff_list_p(al_tail(xs), al_put(seen, k, true));
    }
  } else {
    return false;
  }
}

/// True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`.
[[nodiscard]] bool xal_t18_dyn_eff_arg_p(auto x) {
  return (xal_t18_dyn_eff_sym_p(x, true) ||
    (al_is_pair(x) && al_truthy(xal_xif_proper_list_p(x)) && xal_t18_dyn_eff_list_p(x, AlMap{})));
}

/// True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec.
[[nodiscard]] bool xal_t18_dyn_assoc_p(auto x) {
  return (al_is_pair(x) &&
    al_truthy(xal_xif_proper_list_p(x)) &&
    (xal_list_len(x) == int64_t{3}) &&
    al_is_sym(al_nth(int64_t{0}, x)) &&
    (!(al_is_null(al_nth(int64_t{0}, x)))) &&
    al_equal(al_str(al_nth(int64_t{0}, x)), "=") &&
    al_is_pair(al_nth(int64_t{1}, x)) &&
    al_truthy(xal_xif_proper_list_p(al_nth(int64_t{1}, x))) &&
    (xal_list_len(al_nth(int64_t{1}, x)) == int64_t{1}) &&
    xal_t18_trait_sym_p(al_head(al_nth(int64_t{1}, x))) &&
    (!(al_is_null(al_nth(int64_t{2}, x)))));
}

/// Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types.
[[nodiscard]] bool xal_t18_dyn_items_p(auto xs, bool in_assocs, XalStrset seen) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t18_dyn_assoc_p(al_head(xs))) {
    const auto k = al_string_downcase(al_str(al_head(al_nth(int64_t{1}, al_head(xs)))));
    if (al_has(seen, k)) {
      return false;
    } else {
      return xal_t18_dyn_items_p(al_tail(xs), true, al_put(seen, k, true));
    }
  } else if ((!in_assocs) && xal_t18_dyn_eff_arg_p(al_head(xs))) {
    return xal_t18_dyn_items_p(al_tail(xs), false, seen);
  } else {
    return false;
  }
}

/// Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub.
[[nodiscard]] bool xal_t18_dyn_type_p(auto x) {
  return (al_is_pair(x) &&
    al_truthy(xal_xif_proper_list_p(x)) &&
    (xal_list_len(x) == int64_t{2}) &&
    xal_t18_dyn_head_p(al_head(x)) &&
    al_truthy([&]() -> AlVal {
      const auto spec = al_nth(int64_t{1}, x);
      return al_or(
        xal_t18_trait_sym_p(spec),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(spec),
            [&]() -> AlVal {
              return al_and(
                xal_xif_proper_list_p(spec),
                [&]() -> AlVal {
                  return (xal_t18_trait_sym_p(al_head(spec)) && xal_t18_dyn_items_p(al_tail(spec), false, AlMap{}));
                }
              );
            }
          );
        }
      );
    }()));
}

/// Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking.
[[nodiscard]] AlVal xal_t18_dyn_push_items(auto xs, auto rem) {
  if (!al_is_pair(xs)) {
    return rem;
  } else if (xal_t18_dyn_assoc_p(al_head(xs))) {
    return xal_t18_dyn_push_items(al_tail(xs), al_cons(al_nth(int64_t{2}, al_head(xs)), rem));
  } else {
    return xal_t18_dyn_push_items(al_tail(xs), rem);
  }
}

/// Collects nested type expressions from a validated `(dyn ...)` type onto `rem`.
[[nodiscard]] AlVal xal_t18_dyn_push_types(auto x, auto rem) {
  const auto spec = al_nth(int64_t{1}, x);
  if (al_is_pair(spec)) {
    return xal_t18_dyn_push_items(al_tail(spec), rem);
  } else {
    return rem;
  }
}

/// Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records.
[[nodiscard]] std::optional<std::string> xal_t18_st_meta() {
  const auto tr8c = "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)";
  const auto tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
  const auto im6 = "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)";
  const auto im7c = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
  const auto im7p = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))";
  const auto im7b = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))";
  const auto im7m = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))";
  const auto tgen = "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))";
  const auto bad = al_list(
    "(__xa_xif_feat \"t99\")",
    "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s)) i64 (\"!x\") nil)) nil nil nil)",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"bogus\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\" \"!e\") (\"co\" \"inv\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!x\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!io\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!vec\") (\"co\")))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff () ()))",
    "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\" \"inv\")))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) nil))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"show\" \"s\"))))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\"!e\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\":where\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!io\" \"!fs\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!fs\" \"!fs\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!pure\")) nil))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!x\")) nil))",
    "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"z\" (\"!e\")))))",
    "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil nil nil))"
  );
  if (!(al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t15\")")) &&
    al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t18\")")) &&
    al_is_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t18\")")))) {
    return "Self-test failed: Wave-T18 feature marker validation or dup key";
  } else if (!(al_truthy(xal_xif_valid_meta_p(tr8c)) &&
    al_truthy(xal_xif_valid_meta_p(tr9)) &&
    al_truthy(xal_xif_valid_meta_p(im6)) &&
    al_truthy(xal_xif_valid_meta_p(im7c)) &&
    al_truthy(xal_xif_valid_meta_p(im7p)) &&
    al_truthy(xal_xif_valid_meta_p(im7b)) &&
    al_truthy(xal_xif_valid_meta_p(im7m)) &&
    al_truthy(xal_xif_valid_meta_p(tgen)))) {
    return "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record";
  } else if (al_truthy(xal_st_any_valid_meta_p(bad))) {
    return "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record";
  } else if (!(al_equal(xal_xif_trait_methods_of(al_list(tr9), nullptr), al_list(al_cons("store-get", "store"))))) {
    return "Self-test failed: 9-element trait2 members were not collected";
  } else {
    return std::nullopt;
  }
}

/// Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs.
[[nodiscard]] std::optional<std::string> xal_t18_st_iface() {
  const auto tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
  const auto im6 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)";
  const auto im7 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
  const auto xif_ok = al_bytes_concat(al_list(
    "XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
    tr9,
    "\nM ",
    im7,
    "\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n"
  ));
  const auto xif_no_t18_tr = al_bytes_concat(al_list("XIF1\nM (__xa_xif_feat \"t15\")\nM ", tr9, "\n"));
  const auto xif_no_t18_im = al_bytes_concat(al_list("XIF1\nM (__xa_xif_feat \"t15\")\nM ", im7, "\n"));
  const auto imap = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(im6)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(im7)});
  const auto paths = al_list("u1.xao", "u2.xao");
  if (al_truthy(xal_err_of(xal_xif_parse(xif_ok)))) {
    return "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker";
  } else if (!(al_truthy(xal_err_of(xal_xif_parse(xif_no_t18_tr))) &&
    al_truthy(xal_err_of(xal_xif_parse(xif_no_t18_im))))) {
    return "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker";
  } else if (!(al_truthy(xal_st_has_p(
    xal_t15_overlap_check(int64_t{0}, int64_t{2}, imap, paths, nullptr),
    "overlapping impls of trait store"
  )))) {
    return "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2";
  } else if (!(al_truthy(xal_xif_valid_stub_p(
      "lookup",
      "(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)"
    )) &&
    al_truthy(xal_xif_valid_stub_p(
      "lookup",
      "(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)"
    )) &&
    al_truthy(xal_xif_hdr_tparam_p(al_head(al_at_c<1>(al_try_parse_lisp("(Store a (!io !fs))"))))))) {
    return "Self-test failed: XIF1 rejected :where effect args in generic stub header";
  } else if (!(al_truthy(xal_xif_valid_stub_p(
      "total",
      "(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)"
    )) &&
    al_truthy(xal_xif_valid_stub_p("mk", "(def mk () -> (dyn (source !pure)) nil)")) &&
    al_truthy(xal_xif_valid_stub_p(
      "it",
      "(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)"
    )) &&
    al_truthy(xal_xif_valid_stub_p("bare", "(def bare ((x (dyn show))) -> str nil)")) &&
    al_truthy(xal_xif_valid_stub_p("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)")))) {
    return "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub";
  } else if (al_truthy(xal_xif_valid_stub_p("bad1", "(def bad1 ((x (dyn))) -> i64 nil)")) ||
    al_truthy(xal_xif_valid_stub_p("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)")) ||
    al_truthy(xal_xif_valid_stub_p("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)")) ||
    al_truthy(xal_xif_valid_stub_p(
      "bad4",
      "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)"
    )) ||
    al_truthy(xal_xif_valid_stub_p(
      "bad5",
      "(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)"
    )) ||
    al_truthy(xal_xif_valid_stub_p(
      "bad6",
      "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)"
    ))) {
    return "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub";
  } else {
    return std::nullopt;
  }
}

/// Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil.
[[nodiscard]] std::optional<std::string> xal_run_self_test_t18() {
  return al_or(xal_t18_st_meta(), [&]() -> AlVal { return xal_t18_st_iface(); });
}

