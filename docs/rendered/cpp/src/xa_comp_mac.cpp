// [Alien pure view (cpp) | 194 fns, 0 structs | 0 effectful]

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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

/// List of strings used in compiler-analysis symbol and binding passes.
using XaCompAnaStrList = std::vector<std::string>;

/// Pair of strings used in compiler-analysis rename and alias maps.
using XaCompAnaStrPair = std::pair<std::string, std::string>;

/// Generic list of `(a . b)` pairs for compiler-analysis association tables.
template <typename A = AlVal, typename B = AlVal>
using XaCompAnaPairList = std::vector<std::pair<A, B>>;

[[nodiscard]] AlVal xa_cmod_fncaps(auto mod);
[[nodiscard]] AlVal xa_cmod_ffi(auto mod);
[[nodiscard]] AlVal xa_builtin_info_fd(auto name);
[[nodiscard]] AlVal xa_lookup_tdecl_info(auto nm, auto stbl, auto isstypes);
[[nodiscard]] AlVal xa_norm_type_validate_core(auto stk, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending);
[[nodiscard]] AlVal xa_norm_type_validate_app(auto expr, auto intarg, auto rem, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending);
[[nodiscard]] AlVal xa_norm_type_validate_rec(auto expr, auto intarg, auto rem, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending);
[[nodiscard]] AlVal xa_norm_or_desc_p(auto c);
[[nodiscard]] AlVal xa_norm_or_add_list(auto ms, auto acc);
[[nodiscard]] AlVal xa_norm_type_in(auto typ, auto stbl, auto isstypes, auto tpset, auto allow_alltp);
[[nodiscard]] AlVal xa_norm_sym_type(auto s);
[[nodiscard]] AlVal xa_typ_desc_name(auto typ);
[[nodiscard]] AlVal xa_typ_name_join(auto xs, auto acc);
[[nodiscard]] AlVal xa_typ_is_opt_p(auto tp);
[[nodiscard]] AlVal xa_typ_opt_inner(auto tp);

/// Constructs the 27-field compiler module state (hot/cold code streams, label counter, and 24-slot metadata vector).
[[nodiscard]] AlVal make_xa_cmod(auto xcmcode, auto xcmcold, auto xcmid, auto xcmfuns, auto xcmfunord, auto xcmglobs, auto xcmglobord, auto xcmtops, auto xcmlams, auto xcmsyms, auto xcmsymord, auto xcmstrs, auto xcmstrord, auto xcmbigs, auto xcmbigord, auto xcmquos, auto xcmdata, auto xcminline, auto xcmlocals, auto xcmexports, auto xcmfixparams, auto xcmprof, auto xcmobjpfx, auto xcmpure, auto xcmo2, auto xcmqlbls, auto xcmdbg) {
  return al_cons(xcmcode, al_cons(xcmcold, al_cons(xcmid, std::vector<AlVal>{
    xcmfuns,
    xcmfunord,
    xcmglobs,
    xcmglobord,
    xcmtops,
    xcmlams,
    xcmsyms,
    xcmsymord,
    xcmstrs,
    xcmstrord,
    xcmbigs,
    xcmbigord,
    xcmquos,
    xcmdata,
    xcminline,
    xcmlocals,
    xcmexports,
    xcmfixparams,
    xcmprof,
    xcmobjpfx,
    xcmpure,
    xcmo2,
    xcmqlbls,
    xcmdbg,
  })));
}

/// Functionally replaces the 24-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
[[nodiscard]] AlVal xa_cmod_with_v(auto mod, auto nv) {
  const auto r1 = al_tail(mod);
  const auto r2 = al_tail(r1);
  return al_cons(al_head(mod), al_cons(al_head(r1), al_cons(al_head(r2), nv)));
}

/// Returns the module's hot IR instruction stream (stored in reverse emission order).
[[nodiscard]] AlVal xa_cmod_xcmcode(auto item) {
  return al_head(item);
}

/// Returns the module's cold IR instruction stream for slow paths and runtime error traps.
[[nodiscard]] AlVal xa_cmod_xcmcold(auto item) {
  return al_head(al_tail(item));
}

/// Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data.
[[nodiscard]] AlVal xa_cmod_xcmid(auto item) {
  return al_head(al_tail(al_tail(item)));
}

/// Returns the module's compiled function table mapping function names to metadata.
[[nodiscard]] AlVal xa_cmod_xcmfuns(auto item) {
  return al_at_c<0>(al_tail(al_tail(al_tail(item))));
}

/// Returns the deterministic emission order list of compiled functions in the module.
[[nodiscard]] AlVal xa_cmod_xcmfunord(auto item) {
  return al_at_c<1>(al_tail(al_tail(al_tail(item))));
}

/// Returns the module's global variable table.
[[nodiscard]] AlVal xa_cmod_xcmglobs(auto item) {
  return al_at_c<2>(al_tail(al_tail(al_tail(item))));
}

/// Returns the deterministic declaration order list of module globals.
[[nodiscard]] AlVal xa_cmod_xcmglobord(auto item) {
  return al_at_c<3>(al_tail(al_tail(al_tail(item))));
}

/// Returns the list of top-level initialization expressions to emit into the module entry point.
[[nodiscard]] AlVal xa_cmod_xcmtops(auto item) {
  return al_at_c<4>(al_tail(al_tail(al_tail(item))));
}

/// Returns the table of closure-lifted anonymous lambda definitions in the module.
[[nodiscard]] AlVal xa_cmod_xcmlams(auto item) {
  return al_at_c<5>(al_tail(al_tail(al_tail(item))));
}

/// Returns the interned symbol lookup map (lowercased name -> numeric symbol id).
[[nodiscard]] AlVal xa_cmod_xcmsyms(auto item) {
  return al_at_c<6>(al_tail(al_tail(al_tail(item))));
}

/// Returns the deterministic registration order of interned symbols for static data emission.
[[nodiscard]] AlVal xa_cmod_xcmsymord(auto item) {
  return al_at_c<7>(al_tail(al_tail(al_tail(item))));
}

/// Returns the interned string literal map (string -> numeric string id).
[[nodiscard]] AlVal xa_cmod_xcmstrs(auto item) {
  return al_at_c<8>(al_tail(al_tail(al_tail(item))));
}

/// Returns the deterministic registration order of interned string literals.
[[nodiscard]] AlVal xa_cmod_xcmstrord(auto item) {
  return al_at_c<9>(al_tail(al_tail(al_tail(item))));
}

/// Returns the interned bigint literal map (decimal string -> numeric bigint id).
[[nodiscard]] AlVal xa_cmod_xcmbigs(auto item) {
  return al_at_c<10>(al_tail(al_tail(al_tail(item))));
}

/// Returns the deterministic registration order of interned bigint literals.
[[nodiscard]] AlVal xa_cmod_xcmbigord(auto item) {
  return al_at_c<11>(al_tail(al_tail(al_tail(item))));
}

/// Returns the list of registered quoted-datum constants awaiting static/init construction.
[[nodiscard]] AlVal xa_cmod_xcmquos(auto item) {
  return al_at_c<12>(al_tail(al_tail(al_tail(item))));
}

/// Returns the module's static data segment entries.
[[nodiscard]] AlVal xa_cmod_xcmdata(auto item) {
  return al_at_c<13>(al_tail(al_tail(al_tail(item))));
}

/// Returns the inline-candidate table populated for direct function inlining.
[[nodiscard]] AlVal xa_cmod_xcminline(auto item) {
  return al_at_c<14>(al_tail(al_tail(al_tail(item))));
}

/// Returns the set of module-local (`defun-local`/`def-`) function names.
[[nodiscard]] AlVal xa_cmod_xcmlocals(auto item) {
  return al_at_c<15>(al_tail(al_tail(al_tail(item))));
}

/// Returns the module's explicit export list for cross-module visibility and tree shaking.
[[nodiscard]] AlVal xa_cmod_xcmexports(auto item) {
  return al_at_c<16>(al_tail(al_tail(al_tail(item))));
}

/// Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums.
[[nodiscard]] AlVal xa_cmod_xcmfixparams(auto item) {
  return al_at_c<17>(al_tail(al_tail(al_tail(item))));
}

/// Returns whether compiler profiling instrumentation is enabled for the module.
[[nodiscard]] AlVal xa_cmod_xcmprof(auto item) {
  return al_at_c<18>(al_tail(al_tail(al_tail(item))));
}

/// Returns the symbol/label prefix used when compiling separate `.xao` object files.
[[nodiscard]] AlVal xa_cmod_xcmobjpfx(auto item) {
  return al_at_c<19>(al_tail(al_tail(al_tail(item))));
}

/// Returns whether `--pure` immutability semantics are enforced on the module.
[[nodiscard]] AlVal xa_cmod_xcmpure(auto item) {
  return al_at_c<20>(al_tail(al_tail(al_tail(item))));
}

/// Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`.
[[nodiscard]] AlVal xa_cmod_xcmo2(auto item) {
  return al_at_c<21>(al_tail(al_tail(al_tail(item))));
}

/// Reports whether `-O2` optimization mode is enabled, handling both bare boolean, `'size` (`-Os`), and tuple `xcmo2` forms.
[[nodiscard]] AlVal xa_cmod_o2_p(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2)) {
    return al_head(o2);
  } else {
    return (!al_is_null(o2));
  }
}

/// Reports whether `-Os` size-aware optimization mode (`'size`) is enabled on `mod`.
[[nodiscard]] AlVal xa_cmod_opt_size_p(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  return al_eq(al_if(al_is_pair(o2), [&]() { return al_head(o2); }, [&]() { return o2; }), al_sym("size"));
}

/// Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple.
[[nodiscard]] AlVal xa_cmod_lintbl(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2)) {
    const auto r1 = al_tail(o2);
    if (al_is_pair(r1)) {
      return al_head(r1);
    } else {
      return r1;
    }
  } else {
    return nullptr;
  }
}

/// Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`.
[[nodiscard]] AlVal xa_cmod_typtbl(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2) && al_is_pair(al_tail(o2)) && al_is_pair(al_tail(al_tail(o2)))) {
    return al_nth(int64_t{2}, o2);
  } else {
    return nullptr;
  }
}

/// Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`.
[[nodiscard]] AlVal xa_cmod_cflags(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2) &&
    al_is_pair(al_tail(o2)) &&
    al_is_pair(al_tail(al_tail(o2))) &&
    al_is_pair(al_tail(al_tail(al_tail(o2))))) {
    return al_nth(int64_t{3}, o2);
  } else {
    return nullptr;
  }
}

/// Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active.
[[nodiscard]] AlVal xa_cmod_contracts_p(auto mod) {
  const auto cf = xa_cmod_cflags(mod);
  if (al_is_pair(cf)) {
    return (!al_is_null(al_head(cf)));
  } else {
    return nullptr;
  }
}

/// Extracts the static `--caps` capability allowlist from the module's compiler flags.
[[nodiscard]] AlVal xa_cmod_caps(auto mod) {
  const auto cf = xa_cmod_cflags(mod);
  if (al_is_pair(cf) && al_is_pair(al_tail(cf))) {
    return al_nth(int64_t{1}, cf);
  } else {
    return nullptr;
  }
}

/// Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes).
[[nodiscard]] AlVal xa_cmod_sandbox_p(auto mod) {
  const auto cf = xa_cmod_cflags(mod);
  if (al_is_pair(cf) && al_is_pair(al_tail(cf)) && al_is_pair(al_tail(al_tail(cf)))) {
    return (!(al_is_null(al_nth(int64_t{2}, cf))));
  } else {
    return nullptr;
  }
}

/// Extracts the optional `--trace` target function pattern from the module's compiler flags.
[[nodiscard]] AlVal xa_cmod_trace_fn(auto mod) {
  const auto cf = xa_cmod_cflags(mod);
  if (al_is_pair(cf) &&
    al_is_pair(al_tail(cf)) &&
    al_is_pair(al_tail(al_tail(cf))) &&
    al_is_pair(al_tail(al_tail(al_tail(cf))))) {
    return al_nth(int64_t{3}, cf);
  } else {
    return nullptr;
  }
}

/// Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
/// tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
[[nodiscard]] bool xa_trace_std_helper_p(std::string fname) {
  const auto n = al_len(fname);
  return (((n >= int64_t{7}) && al_equal(al_sub(fname, int64_t{0}, int64_t{7}), "xa-std-")) ||
    ((n >= int64_t{8}) && al_equal(al_sub(fname, int64_t{0}, int64_t{8}), "xa-json-")) ||
    ((n >= int64_t{7}) && al_equal(al_sub(fname, int64_t{0}, int64_t{7}), "xa-u32-")) ||
    ((n >= int64_t{8}) && al_equal(al_sub(fname, int64_t{0}, int64_t{8}), "xa-kcmp-")) ||
    ((n >= int64_t{8}) && al_equal(al_sub(fname, int64_t{0}, int64_t{8}), "xa-pvec-")));
}

/// Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers.
[[nodiscard]] bool xa_trace_matches_p(auto tfn, std::string fname) {
  if (al_is_null(tfn) ||
    al_equal(al_len(tfn), int64_t{0}) ||
    al_equal(al_len(fname), int64_t{0})) {
    return false;
  } else if (al_equal(tfn, "*")) {
    return (!xa_trace_std_helper_p(fname));
  } else {
    return al_equal(tfn, fname);
  }
}

/// Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples.
[[nodiscard]] AlVal xa_nth_safe(int64_t n, auto xs) {
  if (!al_is_pair(xs)) {
    return nullptr;
  } else if (n == int64_t{0}) {
    return al_head(xs);
  } else if (!al_is_pair(al_tail(xs))) {
    return nullptr;
  } else if (n == int64_t{1}) {
    return al_head(al_tail(xs));
  } else {
    return xa_nth_safe(al_fx_sub(n, int64_t{2}), al_tail(al_tail(xs)));
  }
}

/// Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
[[nodiscard]] AlVal xa_check_strict_notc_conflict(auto mod) {
  const auto cf = xa_cmod_cflags(mod);
  if ((!(al_is_null(xa_nth_safe(int64_t{6}, cf)))) &&
    (!(al_is_null(xa_nth_safe(int64_t{8}, cf))))) {
    throw std::runtime_error(al_str("CLI error: --strict-types cannot be combined with --no-typecheck"));
  } else {
    return true;
  }
}

/// Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple.
[[nodiscard]] AlVal xa_cmod_retguard(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2)) {
    return xa_nth_safe(int64_t{4}, o2);
  } else {
    return nullptr;
  }
}

/// Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`.
[[nodiscard]] AlVal xa_cmod_extra(auto mod) {
  const auto o2 = xa_cmod_xcmo2(mod);
  if (al_is_pair(o2)) {
    return xa_nth_safe(int64_t{5}, o2);
  } else {
    return nullptr;
  }
}

/// Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector.
[[nodiscard]] AlVal xa_cmod_set_o2(auto mod, auto o2val) {
  return xa_cmod_with_v(mod, al_put(al_tail(al_tail(al_tail(mod))), int64_t{21}, o2val));
}

/// Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots.
[[nodiscard]] AlVal xa_cmod_set_lintbl(auto mod, auto lintbl) {
  return xa_cmod_set_o2(
    mod,
    al_list(
      xa_cmod_o2_p(mod),
      lintbl,
      xa_cmod_typtbl(mod),
      xa_cmod_cflags(mod),
      xa_cmod_retguard(mod),
      xa_cmod_extra(mod)
    )
  );
}

/// Updates the gradual type table inside `xcmo2` while preserving all sibling slots.
[[nodiscard]] AlVal xa_cmod_set_typtbl(auto mod, auto typtbl) {
  return xa_cmod_set_o2(
    mod,
    al_list(
      xa_cmod_o2_p(mod),
      xa_cmod_lintbl(mod),
      typtbl,
      xa_cmod_cflags(mod),
      xa_cmod_retguard(mod),
      xa_cmod_extra(mod)
    )
  );
}

/// Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots.
[[nodiscard]] AlVal xa_cmod_set_cflags(auto mod, auto cflags) {
  return xa_cmod_set_o2(
    mod,
    al_list(
      xa_cmod_o2_p(mod),
      xa_cmod_lintbl(mod),
      xa_cmod_typtbl(mod),
      cflags,
      xa_cmod_retguard(mod),
      xa_cmod_extra(mod)
    )
  );
}

/// Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`.
[[nodiscard]] AlVal xa_cmod_set_extra(auto mod, auto extra) {
  return xa_cmod_set_o2(
    mod,
    al_list(
      xa_cmod_o2_p(mod),
      xa_cmod_lintbl(mod),
      xa_cmod_typtbl(mod),
      xa_cmod_cflags(mod),
      xa_cmod_retguard(mod),
      extra
    )
  );
}

/// Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload.
[[nodiscard]] AlVal xa_cmod_utbl(auto mod) {
  const auto ex = xa_cmod_extra(mod);
  if (al_is_pair(ex)) {
    return al_head(ex);
  } else {
    return nullptr;
  }
}

/// Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`.
[[nodiscard]] AlVal xa_cmod_set_utbl(auto mod, auto utbl) {
  return xa_cmod_set_extra(mod, al_list(utbl, xa_cmod_fncaps(mod), xa_cmod_ffi(mod)));
}

/// Extracts the per-function capability table from slot 1 of the module's extra payload.
[[nodiscard]] AlVal xa_cmod_fncaps(auto mod) {
  const auto ex = xa_cmod_extra(mod);
  if (al_is_pair(ex) && al_is_pair(al_tail(ex))) {
    return al_head(al_tail(ex));
  } else {
    return nullptr;
  }
}

/// Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`.
[[nodiscard]] AlVal xa_cmod_set_fncaps(auto mod, auto fncaps) {
  return xa_cmod_set_extra(mod, al_list(xa_cmod_utbl(mod), fncaps, xa_cmod_ffi(mod)));
}

/// Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload.
[[nodiscard]] AlVal xa_cmod_ffi(auto mod) {
  const auto ex = xa_cmod_extra(mod);
  if (al_is_pair(ex) && al_is_pair(al_tail(ex)) && al_is_pair(al_tail(al_tail(ex)))) {
    return al_head(al_tail(al_tail(ex)));
  } else {
    return nullptr;
  }
}

/// Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`.
[[nodiscard]] AlVal xa_cmod_set_ffi(auto mod, auto ffi) {
  return xa_cmod_set_extra(mod, al_list(xa_cmod_utbl(mod), xa_cmod_fncaps(mod), ffi));
}

/// Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs.
[[nodiscard]] AlVal make_xa_fnctx(auto xfcfn, auto xfcbodylbl, auto xfcenv, auto xfcparlocs, auto xfcslot, auto xfcmaxslot, auto xfcboxed, auto xfccapt, auto xfcparams, auto xfcmut, auto xfcleaf, auto xfcfreeregs, auto xfcinlinedepth, auto xfcfix) {
  return std::vector<AlVal>{
    xfcfn,
    xfcbodylbl,
    xfcenv,
    xfcparlocs,
    xfcslot,
    xfcmaxslot,
    xfcboxed,
    xfccapt,
    xfcparams,
    xfcmut,
    xfcleaf,
    xfcfreeregs,
    xfcinlinedepth,
    xfcfix,
  };
}

/// Returns the name of the function currently being compiled.
[[nodiscard]] AlVal xa_fnctx_xfcfn(auto item) {
  return al_at_c<0>(item);
}

/// Returns the loop-entry label used by self-tail-call optimization (self-TCO).
[[nodiscard]] AlVal xa_fnctx_xfcbodylbl(auto item) {
  return al_at_c<1>(item);
}

/// Returns the lexical variable-to-location environment for the current function.
[[nodiscard]] AlVal xa_fnctx_xfcenv(auto item) {
  return al_at_c<2>(item);
}

/// Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps.
[[nodiscard]] AlVal xa_fnctx_xfcparlocs(auto item) {
  return al_at_c<3>(item);
}

/// Returns the next available stack-frame spill slot index.
[[nodiscard]] AlVal xa_fnctx_xfcslot(auto item) {
  return al_at_c<4>(item);
}

/// Returns the high-water mark of stack slots allocated in the current function frame.
[[nodiscard]] AlVal xa_fnctx_xfcmaxslot(auto item) {
  return al_at_c<5>(item);
}

/// Returns the set of mutable captured variables allocated in heap boxes.
[[nodiscard]] AlVal xa_fnctx_xfcboxed(auto item) {
  return al_at_c<6>(item);
}

/// Returns the closure capture list for the current lambda or function.
[[nodiscard]] AlVal xa_fnctx_xfccapt(auto item) {
  return al_at_c<7>(item);
}

/// Returns the current function's formal parameter list.
[[nodiscard]] AlVal xa_fnctx_xfcparams(auto item) {
  return al_at_c<8>(item);
}

/// Returns the set of variables mutated via assignment inside the current function.
[[nodiscard]] AlVal xa_fnctx_xfcmut(auto item) {
  return al_at_c<9>(item);
}

/// Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen.
[[nodiscard]] AlVal xa_fnctx_xfcleaf(auto item) {
  return al_at_c<10>(item);
}

/// Returns the list of currently unallocated callee-saved registers available for local bindings.
[[nodiscard]] AlVal xa_fnctx_xfcfreeregs(auto item) {
  return al_at_c<11>(item);
}

/// Returns the current direct-inlining recursion depth to bound code growth.
[[nodiscard]] AlVal xa_fnctx_xfcinlinedepth(auto item) {
  return al_at_c<12>(item);
}

/// Returns the set of variables statically known to hold tagged fixnums in the current function.
[[nodiscard]] AlVal xa_fnctx_xfcfix(auto item) {
  return al_at_c<13>(item);
}

/// Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros.
[[nodiscard]] AlVal xa_upd_assoc_get(auto k, auto al) {
  if (al_is_null(al)) {
    return nullptr;
  } else if (al_equal(k, al_head(al_head(al)))) {
    return al_head(al);
  } else {
    return xa_upd_assoc_get(k, al_tail(al));
  }
}

/// Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates.
[[nodiscard]] AlVal xa_upd_parse_kvs(auto kvs, auto fields, auto seen) {
  if (al_is_null(kvs)) {
    return seen;
  } else if (al_is_null(al_is_pair(al_tail(kvs)))) {
    throw std::runtime_error(al_str("xa-upd: odd number of keyword/value arguments"));
  } else if (al_is_null(al_is_sym(al_head(kvs)))) {
    throw std::runtime_error(al_str("xa-upd: expected keyword symbol"));
  } else {
    const auto kn = al_string_downcase(al_str(al_head(kvs)));
    if (al_is_null(xa_upd_assoc_get(kn, fields))) {
      throw std::runtime_error(al_str(al_cat("xa-upd: unknown field ", kn)));
    } else if (!(al_is_null(xa_upd_assoc_get(kn, seen)))) {
      throw std::runtime_error(al_str(al_cat("xa-upd: duplicate field ", kn)));
    } else {
      return xa_upd_parse_kvs(
        al_tail(al_tail(kvs)),
        fields,
        al_cons(al_cons(kn, al_head(al_tail(kvs))), seen)
      );
    }
  }
}

/// Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters.
[[nodiscard]] AlVal xa_upd_build_args(auto fields, auto mvar, auto kvmap, auto acc) {
  if (al_is_null(fields)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fields);
    const auto hit = xa_upd_assoc_get(al_head(f), kvmap);
    const auto expr = al_if(al_is_null(hit), [&]() { return al_list(al_tail(f), mvar); }, [&]() { return al_tail(hit); });
    return xa_upd_build_args(al_tail(fields), mvar, kvmap, al_cons(expr, acc));
  }
}

/// Canonical ordered keyword-to-accessor table for all 27 `xa-cmod` fields, driving `xa-cmod-upd`.
[[nodiscard]] AlVal xa_cmod_fields_alist() {
  return al_list(
    al_cons(":code", al_sym("xa-cmod-xcmcode")),
    al_cons(":cold", al_sym("xa-cmod-xcmcold")),
    al_cons(":id", al_sym("xa-cmod-xcmid")),
    al_cons(":funs", al_sym("xa-cmod-xcmfuns")),
    al_cons(":funord", al_sym("xa-cmod-xcmfunord")),
    al_cons(":globs", al_sym("xa-cmod-xcmglobs")),
    al_cons(":globord", al_sym("xa-cmod-xcmglobord")),
    al_cons(":tops", al_sym("xa-cmod-xcmtops")),
    al_cons(":lams", al_sym("xa-cmod-xcmlams")),
    al_cons(":syms", al_sym("xa-cmod-xcmsyms")),
    al_cons(":symord", al_sym("xa-cmod-xcmsymord")),
    al_cons(":strs", al_sym("xa-cmod-xcmstrs")),
    al_cons(":strord", al_sym("xa-cmod-xcmstrord")),
    al_cons(":bigs", al_sym("xa-cmod-xcmbigs")),
    al_cons(":bigord", al_sym("xa-cmod-xcmbigord")),
    al_cons(":quos", al_sym("xa-cmod-xcmquos")),
    al_cons(":data", al_sym("xa-cmod-xcmdata")),
    al_cons(":inline", al_sym("xa-cmod-xcminline")),
    al_cons(":locals", al_sym("xa-cmod-xcmlocals")),
    al_cons(":exports", al_sym("xa-cmod-xcmexports")),
    al_cons(":fixparams", al_sym("xa-cmod-xcmfixparams")),
    al_cons(":prof", al_sym("xa-cmod-xcmprof")),
    al_cons(":objpfx", al_sym("xa-cmod-xcmobjpfx")),
    al_cons(":pure", al_sym("xa-cmod-xcmpure")),
    al_cons(":o2", al_sym("xa-cmod-xcmo2")),
    al_cons(":qlbls", al_sym("xa-cmod-xcmqlbls")),
    al_cons(":dbg", al_sym("xa-cmod-xcmdbg"))
  );
}

/// Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`.
[[nodiscard]] AlVal xa_fnctx_fields_alist() {
  return al_list(
    al_cons(":fn", al_sym("xa-fnctx-xfcfn")),
    al_cons(":bodylbl", al_sym("xa-fnctx-xfcbodylbl")),
    al_cons(":env", al_sym("xa-fnctx-xfcenv")),
    al_cons(":parlocs", al_sym("xa-fnctx-xfcparlocs")),
    al_cons(":slot", al_sym("xa-fnctx-xfcslot")),
    al_cons(":maxslot", al_sym("xa-fnctx-xfcmaxslot")),
    al_cons(":boxed", al_sym("xa-fnctx-xfcboxed")),
    al_cons(":capt", al_sym("xa-fnctx-xfccapt")),
    al_cons(":params", al_sym("xa-fnctx-xfcparams")),
    al_cons(":mut", al_sym("xa-fnctx-xfcmut")),
    al_cons(":leaf", al_sym("xa-fnctx-xfcleaf")),
    al_cons(":freeregs", al_sym("xa-fnctx-xfcfreeregs")),
    al_cons(":inlinedepth", al_sym("xa-fnctx-xfcinlinedepth")),
    al_cons(":fix", al_sym("xa-fnctx-xfcfix"))
  );
}

/// Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
[[nodiscard]] AlVal xa_cmod_upd(auto mod, const std::vector<AlVal>& kvs) {
  const auto fields = xa_cmod_fields_alist();
  const auto kvmap = xa_upd_parse_kvs(kvs, fields, nullptr);
  if (al_is_sym(mod)) {
    return al_cons(al_sym("make-xa-cmod"), xa_upd_build_args(fields, mod, kvmap, nullptr));
  } else {
    const auto mv = al_quasiquote(al_sym("m#"));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_unquote(mv), al_unquote(mod))),
      al_unquote(al_cons(al_sym("make-xa-cmod"), xa_upd_build_args(fields, mv, kvmap, nullptr)))
    ));
  }
}

/// Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
[[nodiscard]] AlVal xa_fnctx_upd(auto ctx, const std::vector<AlVal>& kvs) {
  const auto fields = xa_fnctx_fields_alist();
  const auto kvmap = xa_upd_parse_kvs(kvs, fields, nullptr);
  if (al_is_sym(ctx)) {
    return al_cons(al_sym("make-xa-fnctx"), xa_upd_build_args(fields, ctx, kvmap, nullptr));
  } else {
    const auto cv = al_quasiquote(al_sym("c#"));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_unquote(cv), al_unquote(ctx))),
      al_unquote(al_cons(al_sym("make-xa-fnctx"), xa_upd_build_args(fields, cv, kvmap, nullptr)))
    ));
  }
}

/// Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`.
// local
[[nodiscard]] AlVal xa_str_eq_list(auto v, auto ks, auto acc) {
  if (al_is_null(ks)) {
    return al_reverse(acc);
  } else if (al_is_pair(ks) && al_is_str(al_head(ks))) {
    return xa_str_eq_list(v, al_tail(ks), al_cons(al_list(al_sym("equal"), v, al_head(ks)), acc));
  } else {
    throw std::runtime_error(al_str("xa-str-case: invalid key pattern"));
  }
}

/// Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last.
// local
[[nodiscard]] AlVal xa_str_case_clauses(auto v, auto cls, auto acc) {
  if (al_is_null(cls)) {
    return al_reverse(acc);
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl)) || al_is_null(al_tail(cl))) {
      throw std::runtime_error(al_str("xa-str-case: malformed clause"));
    } else {
      const auto pat = al_head(cl);
      const auto body = al_tail(cl);
      if (al_is_sym(pat) && (al_eq(pat, true) || al_equal(al_string_downcase(al_str(pat)), "else"))) {
        if (!al_is_null(al_tail(cls))) {
          throw std::runtime_error(al_str("xa-str-case: else/t clause must be last"));
        } else {
          return xa_str_case_clauses(v, al_tail(cls), al_cons(al_cons(true, body), acc));
        }
      } else if (al_is_str(pat)) {
        return xa_str_case_clauses(
          v,
          al_tail(cls),
          al_cons(al_cons(al_list(al_sym("equal"), v, pat), body), acc)
        );
      } else if (al_is_pair(pat) && al_is_null(al_tail(pat)) && al_is_str(al_head(pat))) {
        return xa_str_case_clauses(
          v,
          al_tail(cls),
          al_cons(al_cons(al_list(al_sym("equal"), v, al_head(pat)), body), acc)
        );
      } else if (al_is_pair(pat)) {
        return xa_str_case_clauses(
          v,
          al_tail(cls),
          al_cons(al_cons(al_cons(al_sym("or"), xa_str_eq_list(v, pat, nullptr)), body), acc)
        );
      } else {
        throw std::runtime_error(al_str("xa-str-case: invalid key pattern"));
      }
    }
  }
}

/// Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once.
// macro
[[nodiscard]] AlVal xa_str_in(auto v, const std::vector<AlVal>& ks) {
  if (al_list_empty(ks)) {
    if (al_is_sym(v) || al_is_str(v) || al_is_int(v)) {
      return nullptr;
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote(v), nullptr));
    }
  } else if (al_list_empty(al_tail(ks))) {
    return al_quasiquote(sexp(al_sym("equal"), al_unquote(v), al_unquote(al_head(ks))));
  } else if (al_is_sym(v) && (!al_is_null(v)) && (!(al_eq(v, true)))) {
    return al_cons(al_sym("or"), xa_str_eq_list(v, ks, nullptr));
  } else {
    const auto sv = al_quasiquote(al_sym("v#"));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_unquote(sv), al_unquote(v))),
      al_unquote(al_cons(al_sym("or"), xa_str_eq_list(sv, ks, nullptr)))
    ));
  }
}

/// Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation.
// macro
[[nodiscard]] AlVal xa_str_case(auto v, const std::vector<AlVal>& clauses) {
  if (al_list_empty(clauses)) {
    if (al_is_sym(v) || al_is_str(v) || al_is_int(v)) {
      return nullptr;
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote(v), nullptr));
    }
  } else if (al_is_sym(v) && (!al_is_null(v)) && (!(al_eq(v, true)))) {
    return al_cons(al_sym("cond"), xa_str_case_clauses(v, clauses, nullptr));
  } else {
    const auto sv = al_quasiquote(al_sym("v#"));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_unquote(sv), al_unquote(v))),
      al_unquote(al_cons(al_sym("cond"), xa_str_case_clauses(sv, clauses, nullptr)))
    ));
  }
}

/// Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables.
[[nodiscard]] AlVal xa_cmod_new() {
  return make_xa_cmod(
    nullptr,
    nullptr,
    int64_t{1},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    "",
    true,
    nullptr,
    nullptr,
    nullptr
  );
}

/// Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector.
[[nodiscard]] AlVal xa_cmod_next_id(auto mod) {
  const auto r1 = al_tail(mod);
  const auto r2 = al_tail(r1);
  const auto nid = al_head(r2);
  [[maybe_unused]] const auto _x_th_1 = al_cons(al_fx_add(nid, int64_t{1}), al_tail(r2));
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_head(r1), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_head(mod), _x_th_2);
  return al_cons(nid, _x_th_3);
}

/// Allocates a fresh numeric code label id on the module.
[[nodiscard]] AlVal xa_cmod_label([[maybe_unused]] auto pfx, auto mod) {
  return xa_cmod_next_id(mod);
}

/// Prepends one IR instruction to the module's hot code stream in O(1).
[[nodiscard]] AlVal xa_cmod_emit(auto ins, auto mod) {
  return al_cons(al_cons(ins, al_head(mod)), al_tail(mod));
}

/// Prepends one static data item to the module's data segment (metadata slot 13).
[[nodiscard]] AlVal xa_cmod_emit_data(auto ins, auto mod) {
  const auto v = al_tail(al_tail(al_tail(mod)));
  return xa_cmod_with_v(mod, al_put(v, int64_t{13}, al_cons(ins, al_at_c<13>(v))));
}

/// Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order.
[[nodiscard]] AlVal xa_cmod_intern_sym(auto sname, auto mod) {
  const auto low = al_string_downcase(sname);
  const auto hit = xa_sb_get_val(low, xa_cmod_xcmsyms(mod));
  if (!al_is_null(hit)) {
    return al_cons(hit, mod);
  } else {
    const auto pair = xa_cmod_next_id(mod);
    const auto sid = al_head(pair);
    const auto mod2 = al_tail(pair);
    const auto v = al_tail(al_tail(al_tail(mod2)));
    const auto ntbl = xa_sb_put(low, sid, al_at_c<6>(v));
    [[maybe_unused]] const auto _x_th_1 = al_cons(al_cons(sid, low), al_at_c<7>(v));
    [[maybe_unused]] const auto _x_th_2 = al_put(al_put(v, int64_t{6}, ntbl), int64_t{7}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_cmod_with_v(mod2, _x_th_2);
    return al_cons(sid, _x_th_3);
  }
}

/// Interns a string literal in the module pool, deduplicating static data while preserving emission order.
[[nodiscard]] AlVal xa_cmod_intern_str(auto sval, auto mod) {
  const auto hit = xa_sb_get_val(sval, xa_cmod_xcmstrs(mod));
  if (!al_is_null(hit)) {
    return al_cons(hit, mod);
  } else {
    const auto pair = xa_cmod_next_id(mod);
    const auto sid = al_head(pair);
    const auto mod2 = al_tail(pair);
    const auto v = al_tail(al_tail(al_tail(mod2)));
    const auto ntbl = xa_sb_put(sval, sid, al_at_c<8>(v));
    [[maybe_unused]] const auto _x_th_1 = al_cons(al_cons(sid, sval), al_at_c<9>(v));
    [[maybe_unused]] const auto _x_th_2 = al_put(al_put(v, int64_t{8}, ntbl), int64_t{9}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_cmod_with_v(mod2, _x_th_2);
    return al_cons(sid, _x_th_3);
  }
}

/// Interns a decimal bigint literal string in the module pool for static initialization.
[[nodiscard]] AlVal xa_cmod_intern_big(auto decstr, auto mod) {
  const auto hit = xa_sb_get_val(decstr, xa_cmod_xcmbigs(mod));
  if (!al_is_null(hit)) {
    return al_cons(hit, mod);
  } else {
    const auto pair = xa_cmod_next_id(mod);
    const auto bid = al_head(pair);
    const auto mod2 = al_tail(pair);
    const auto v = al_tail(al_tail(al_tail(mod2)));
    const auto ntbl = xa_sb_put(decstr, bid, al_at_c<10>(v));
    [[maybe_unused]] const auto _x_th_1 = al_cons(al_cons(bid, decstr), al_at_c<11>(v));
    [[maybe_unused]] const auto _x_th_2 = al_put(al_put(v, int64_t{10}, ntbl), int64_t{11}, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_cmod_with_v(mod2, _x_th_2);
    return al_cons(bid, _x_th_3);
  }
}

/// Registers a quoted datum in the module's quote table under a fresh id.
[[nodiscard]] AlVal xa_cmod_add_quote(auto qval, auto mod) {
  const auto pair = xa_cmod_next_id(mod);
  const auto qid = al_head(pair);
  const auto mod2 = al_tail(pair);
  const auto v = al_tail(al_tail(al_tail(mod2)));
  const auto nq = al_cons(al_cons(qid, qval), al_at_c<12>(v));
  return al_cons(qid, xa_cmod_with_v(mod2, al_put(v, int64_t{12}, nq)));
}

/// Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`.
[[nodiscard]] AlVal xa_fixnum_fits(auto n) {
  return ((!al_is_f64(n)) &&
    (n >= int64_t{-1152921504606846976LL}) &&
    (n <= int64_t{1152921504606846975LL}));
}

/// Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`.
/// Zero-allocation flat-table 1-byte value-code lookup returning the ASCII code right after ` k:`, or 0 if absent.
[[nodiscard]] int64_t xa_kv_code(auto k, auto tbl) {
  if ((!al_is_str(k)) ||
    (al_len(k) == int64_t{0}) ||
    (al_string_find(k, " ", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(k, ":", int64_t{0}) >= int64_t{0})) {
    return int64_t{0};
  } else {
    const auto p0 = xa_tbl_find(tbl, k, al_len(k), int64_t{1});
    if (p0 < int64_t{0}) {
      return int64_t{0};
    } else {
      return al_at(tbl, p0);
    }
  }
}

/// Shared flat-table lookup for `xa-builtin-info-*`: entries are `name:arity`, `name:arity:stem`, or `name:arity:rt:clo`.
// local
[[nodiscard]] AlVal xa_bi_tbl(auto name, auto tbl) {
  if ((!al_is_str(name)) ||
    (al_len(name) == int64_t{0}) ||
    (al_string_find(name, " ", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(name, ":", int64_t{0}) >= int64_t{0})) {
    return nullptr;
  } else {
    const auto p0 = xa_tbl_find(tbl, name, al_len(name), int64_t{1});
    if (p0 < int64_t{0}) {
      return nullptr;
    } else {
      const auto sp = al_string_find(tbl, " ", p0);
      const auto c1 = al_string_find(tbl, ":", p0);
      if ((c1 < int64_t{0}) || (c1 > sp)) {
        const auto ar = xa_bi_parse_int(tbl, p0, sp, int64_t{0}, int64_t{0});
        const auto st = xa_bi_stem_u(name, int64_t{0}, al_len(name), nullptr);
        return al_list(ar, al_cat("rt_b_", st), al_cat("rt_clo_", st));
      } else {
        const auto ar = xa_bi_parse_int(tbl, p0, c1, int64_t{0}, int64_t{0});
        const auto p1 = al_fx_add(c1, int64_t{1});
        const auto c2 = al_string_find(tbl, ":", p1);
        if ((c2 < int64_t{0}) || (c2 > sp)) {
          const auto st = al_sub(tbl, p1, sp);
          return al_list(ar, al_cat("rt_b_", st), al_cat("rt_clo_", st));
        } else {
          return al_list(ar, al_sub(tbl, p1, c2), al_sub(tbl, al_fx_add(c2, int64_t{1}), sp));
        }
      }
    }
  }
}

[[nodiscard]] AlVal xa_builtin_info_a(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " at:2 append:-1 append-file:2 assoc:2 apply:-1 adler32-update:4 adler32-combine:3 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
[[nodiscard]] AlVal xa_builtin_info_b(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " byte:2:char_code_at bytes-byte:1 bytes-u32:1 bytes-u64:1 bytes-concat:1 bytes-patch-u32:3 bytes-write-file:3 bytes-u32-at:2 bytes-u64-at:2 bytes-skip-ws:2 bytes-scan-atom:2 bytes-find-byte:3 bytes-find-non-ascii:2 bytes-find-html-special:2 bytes-find-byte-in:4 bytes-find-json-special:3 bytes-skip-json-ws:3 bytes-span-eq:3:string_eq_at bytes-crc32c:3 bytes-to-i64-vec:3 bytes-to-f64-vec:3 bytes-to-i32-vec:3 bytes-to-f32-vec:3 bytes-from-tvec:3 bytes-i64-at:2 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
[[nodiscard]] AlVal xa_builtin_info_c(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " cat:-1:string_append cons:2 car:1 cdr:1 cadr:1 cddr:1 caar:1 cdar:1 char-code:1 char-code-at:2 cli-args:0 crc32c-u8-vec:4 crc32c-str:4 crc32-ieee-u8-vec:4 crc32-ieee-str:4 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
[[nodiscard]] AlVal xa_builtin_info_e(auto name) {
  return xa_bi_tbl(
    name,
    " eq:2 equal:2 elt:2 error:-1 ext-bytes-p:1:rt_ext_bytes_p:rt_clo_ext_bytes_p ext-bytes-from-str:1:rt_ext_bytes_from_str:rt_clo_ext_bytes_from_str ext-bytes-len:1:rt_ext_bytes_len:rt_clo_ext_bytes_len ext-bytes-u8-at:2:rt_ext_bytes_u8_at:rt_clo_ext_bytes_u8_at ext-bytes-u16-at:2:rt_ext_bytes_u16_at:rt_clo_ext_bytes_u16_at ext-bytes-u32-at:2:rt_ext_bytes_u32_at:rt_clo_ext_bytes_u32_at ext-bytes-i64-at:2:rt_ext_bytes_i64_at:rt_clo_ext_bytes_i64_at ext-bytes-u64-at:2:rt_ext_bytes_u64_at:rt_clo_ext_bytes_u64_at ext-bytes-slice:3:rt_ext_bytes_slice:rt_clo_ext_bytes_slice ext-bytes-to-str:3:rt_ext_bytes_to_str:rt_clo_ext_bytes_to_str ext-bytes-crc32c:4:rt_ext_bytes_crc32c:rt_clo_ext_bytes_crc32c ext-bytes-eq:2:rt_ext_bytes_eq:rt_clo_ext_bytes_eq ext-bytes-eq-str-at:3:rt_ext_bytes_eq_str_at:rt_clo_ext_bytes_eq_str_at ext-bytes-cmp-str-range:4:rt_ext_bytes_cmp_str_range:rt_clo_ext_bytes_cmp_str_range ext-bytes-f32-dot-at:4:rt_ext_bytes_f32_dot_at:rt_clo_ext_bytes_f32_dot_at ext-bytes-f32-l2-at:4:rt_ext_bytes_f32_l2_at:rt_clo_ext_bytes_f32_l2_at ext-bytes-f32-dot-batch:9 ext-bytes-f32-certify-slab:5 ext-bytes-f32-beam-search:4 "
  );
}

/// Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
[[nodiscard]] AlVal xa_builtin_info_fx(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " fx+:2:fx_add fx-:-1:rt_b_fx_sub_v:rt_clo_fx_sub fx*:2:fx_mul fx/:2:fx_div fxmod:2:fx_mod fx<:2:fx_lt fx>:2:fx_gt fx<=:2:fx_le fx>=:2:fx_ge fx=:2:fx_eq fxand:2 fxor:2 fxxor:2 fxshl:2 fxshr:2 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
[[nodiscard]] AlVal xa_builtin_info_f64(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " f64-vec-from-list:1 f64-vec-len:1 f64-vec-ref:2 f64-vec-dot:2 f64-vec-add:2 f64-vec-mul:2 f64-vec-scale:2 f64-vec-sum:1 f64:1 f64->int:1 f64->str:1 f64p:1 f64+:2:f64_add f64-:2:f64_sub f64*:2:f64_mul f64/:2:f64_div f64sqrt:1:f64_sqrt f64-floor:1 f64-ceil:1 f64-trunc:1 f64-fma:3 f64<:2:f64_lt f64>:2:f64_gt f64=:2:f64_eq f64-vec-axpy:3 f64-vec-set:3 f64-vecp:1 f64-vec-filter-sel:5 f64-vec-scatter-add:5 f64-vec-mul-add1:3 f64-vec-scatter-add2:6 f64-vec-dot-sel:3 f64-vec-mask-filter:6 f64-vec-mask-dot:4 f64-beam-reset:4 f64-beam-merge:7 f64-beam-pop:2 f64-beam-sort:3 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`f32*`): binary32 arithmetic and unboxed vector operations.
[[nodiscard]] AlVal xa_builtin_info_f32(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " f32-fma:3 f32-vec-make:2 f32-vec-from-list:1 f32-vecp:1 f32-vec-len:1 f32-vec-ref:2 f32-vec-set:3 f32-vec-dot:2 f32-vec-add:2 f32-vec-scale:2 f32-vec-sum:1 f32-vec-dot-batch:8 f32-vec-dot-rows:7 f32-vec-dot-at:5 f32-beam-step:10 f32-beam-search:10 f32-vec-rng-select:10 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
[[nodiscard]] AlVal xa_builtin_info_ffi(auto name) {
  if ((!al_is_str(name)) ||
    (al_len(name) < int64_t{5}) ||
    (!(al_string_eq_at(name, int64_t{0}, "ffi-"))) ||
    (al_string_find(name, " ", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(name, ":", int64_t{0}) >= int64_t{0})) {
    return nullptr;
  } else {
    const auto tbl = " null-ptr:0 ptr-null?:1 ptr-add:2 read-bytes:2 read-bytes-into!:3 write-bytes:3 crc32c:2 xxh64:3 find-byte:4 read-str:2 read-cstr:2 read-i64:2 read-i64-fx:2 write-i64:3 read-i32:2 read-u32:2 write-i32:3 read-f64:2 write-f64:3 read-f32:2 write-f32:3 read-u32-be:2 write-u32-be:3 read-u64-be:2 write-u64-be:3 alloc-buf:1 free-buf:2 state-get:0 state-set:1 handle-new:1 handle-get:1 handle-set:2 handle-take:1 handle-put:2 handle-poison:1 handle-free:1 handle-valid-p:1 ext-bytes-wrap:1 secret-alloc:1 zeroize!:2 read-u8:2 write-u8:3 memcpy:3 find-json-special:3 skip-json-ws:3 memset:3 span-eq:3 copy-at:5 scan-copy-json-str:6 parse-i64-to:5 parse-f64-to:5 memeq:5 read-leb128-to:5 read-zigzag-to:5 read-zigzag-array:5 write-leb128:4 write-zigzag:4 write-i64-dec:4 write-zigzag-from:5 write-zigzag-array:5 read-f64-vec:2 read-f64-vec-into!:3 write-f64-vec:3 read-i64-vec:2 write-i64-vec:3 read-i32-vec:2 read-i32-vec-into!:3 write-i32-vec:3 f64-dot-ptr:3 f64-dot-norm-ptr:3 ";
    const auto pat = al_cat(" ", al_cat(al_sub(name, int64_t{4}, al_len(name)), ":"));
    const auto pos = al_string_find(tbl, pat, int64_t{0});
    if (pos < int64_t{0}) {
      return nullptr;
    } else {
      const auto ar = al_fx_sub(al_at(tbl, al_fx_add(pos, al_len(pat))), int64_t{48});
      const auto st = xa_bi_stem_u(name, int64_t{4}, al_len(name), nullptr);
      return al_list(ar, al_cat("rt_ffi_", st), al_cat("rt_clo_ffi_", st));
    }
  }
}

/// Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force).
[[nodiscard]] AlVal xa_builtin_info_f(auto name) {
  if (al_len(name) < int64_t{2}) {
    return nullptr;
  } else {
    const auto xar_case_k = al_at_c<1>(name);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{102}:
        {
          return xa_builtin_info_ffi(name);
        }
        case int64_t{120}:
        {
          return xa_builtin_info_fx(name);
        }
        case int64_t{54}:
        {
          return xa_builtin_info_f64(name);
        }
        case int64_t{51}:
        {
          return xa_builtin_info_f32(name);
        }
        case int64_t{49}:
        {
          return xa_word_builtin_info(name);
        }
        case int64_t{117}:
        {
          if (al_equal(name, "functionp")) {
            return al_list(int64_t{1}, "rt_b_functionp", "rt_clo_functionp");
          } else if (al_equal(name, "funcall")) {
            return al_list(int64_t{-1}, "rt_b_funcall", "rt_clo_funcall");
          } else if (al_equal(name, "futurep")) {
            return al_list(int64_t{1}, "rt_b_futurep", "rt_clo_futurep");
          } else {
            return nullptr;
          }
        }
        case int64_t{100}:
        {
          return xa_builtin_info_fd(name);
        }
        case int64_t{105}:
        {
          if (al_equal(name, "fixnump")) {
            return al_list(int64_t{1}, "rt_b_fixnump", "rt_clo_fixnump");
          } else {
            return nullptr;
          }
        }
        case int64_t{111}:
        {
          if (al_equal(name, "format-sexp")) {
            return al_list(int64_t{1}, "rt_b_format_sexp", "rt_clo_format_sexp");
          } else if (al_equal(name, "format-program")) {
            return al_list(int64_t{1}, "rt_b_format_program", "rt_clo_format_program");
          } else if (al_equal(name, "force")) {
            return al_list(int64_t{1}, "rt_b_force", "rt_clo_force");
          } else {
            return nullptr;
          }
        }
        default: break;
      }
    }
    return nullptr;
  }
}

/// Builtin table partition for `fd-*` file descriptor I/O builtins.
[[nodiscard]] AlVal xa_builtin_info_fd(auto name) {
  return xa_bi_tbl(
    name,
    " fd-open:3 fd-close:1 fd-size:1 fd-pread:3 fd-pwrite:3 fd-write-append:2 fd-pread-u8:3 fd-pwrite-u8:5 fd-pwrite-u8-slice:5:rt_b_fd_pwrite_u8:rt_clo_fd_pwrite_u8_slice fd-fdatasync:1 fd-ftruncate:2 fd-fallocate:3 fd-fallocate-keep-size:3 fd-fsync-dir:1 fd-flock:2 fd-mmap-ro:3 fd-munmap:1 fd-mmap-len:1 fd-mmap-read-u8:3 fd-mmap-read-i64:2 fd-mmap-read-i64-vec:3 fd-mmap-read-f64-vec:3 fd-mmap-read-i32-vec:3 fd-mmap-read-f32-vec:3 "
  );
}

/// Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
[[nodiscard]] AlVal xa_builtin_info_m(auto name) {
  return xa_bi_tbl(
    name,
    " mod:2:rt_mod2:rt_clo_mod member:2 make-map:0 map:-1:rt_b_map_new:rt_clo_map make-pid:2 map-get:2 map-put:3 map-has:2 map-del:2 map-len:1 mut-bytes-p:1:rt_mut_bytes_p:rt_clo_mut_bytes_p mut-bytes-len:1:rt_mut_bytes_len:rt_clo_mut_bytes_len mut-bytes-u8-at:2:rt_mut_bytes_u8_at:rt_clo_mut_bytes_u8_at mut-bytes-u16-at:2:rt_mut_bytes_u16_at:rt_clo_mut_bytes_u16_at mut-bytes-u32-at:2:rt_mut_bytes_u32_at:rt_clo_mut_bytes_u32_at mut-bytes-i64-at:2:rt_mut_bytes_i64_at:rt_clo_mut_bytes_i64_at mut-bytes-set-u8!:3:rt_mut_bytes_set_u8:rt_clo_mut_bytes_set_u8 mut-bytes-set-u16!:3:rt_mut_bytes_set_u16:rt_clo_mut_bytes_set_u16 mut-bytes-set-u32!:3:rt_mut_bytes_set_u32:rt_clo_mut_bytes_set_u32 mut-bytes-set-i64!:3:rt_mut_bytes_set_i64:rt_clo_mut_bytes_set_i64 mut-bytes-fill!:4:rt_mut_bytes_fill:rt_clo_mut_bytes_fill mut-bytes-copy-from!:5:rt_mut_bytes_copy_from:rt_clo_mut_bytes_copy_from mut-bytes-swizzle4!:6:rt_mut_bytes_swizzle4:rt_clo_mut_bytes_swizzle4 mut-bytes-color-conv!:9:rt_mut_bytes_color_conv:rt_clo_mut_bytes_color_conv mut-bytes-png-unfilter-row!:9:rt_mut_bytes_png_unfilter:rt_clo_mut_bytes_png_unfilter mut-bytes-yuv420-to-rgba!:9:rt_mut_bytes_yuv420_to_rgba:rt_clo_mut_bytes_yuv420_to_rgba map-keys:1 mapp:1 map-from-pairs:1 map-merge:2 map-fold:3 monitor:1 mmap-file:1 "
  );
}

/// Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
[[nodiscard]] AlVal xa_builtin_info_n(auto name) {
  return xa_bi_tbl(
    name,
    " null:1 not:1 numberp:1 nth:2 number-to-string:1 node-listen:2 node-connect:3 "
  );
}

/// Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
[[nodiscard]] AlVal xa_builtin_info_p(auto name) {
  return xa_bi_tbl(
    name,
    " put:3 pairp:1 print:-1 print-err:-1 pidp:1 pmap:2 pmap-vec:2 pfold:4 parse-lisp:1 proc-spawn:1 proc-write:2 proc-read-line:1 proc-wait:1 "
  );
}

/// Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
[[nodiscard]] AlVal xa_builtin_info_r(auto name) {
  return xa_bi_tbl(name, " reverse:1 read-file:1 read-line:0 recv:0 recv-timeout:1 ");
}

/// Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
[[nodiscard]] AlVal xa_builtin_info_st(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " strbuf-new:1 strbufp:1 strbuf-len:1 strbuf-push-byte!:2 strbuf-push-str!:2 strbuf-push-slice!:4 strbuf-push-backref!:3 strbuf-push-i64!:2 strbuf-to-str:1 strbuf-clear!:1 str:1 stringp:1 string-length:1 string-ref:2 string-append:-1 string-downcase:1 string-to-symbol:1 string-to-number:1 string-eq-at:3 string-find:3 string-join:2 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
[[nodiscard]] AlVal xa_builtin_info_sy(auto name) {
  return xa_bi_tbl(
    name,
    " sym:1 symbolp:1 symbol-to-string:1 sys-argv:0 sys-stat:1 sys-random-bytes:1 sys-lstat:1 sys-readlink:1 sys-getcwd:0 sys-mkdir:1 sys-rename:2 sys-unlink:1 sys-time-ns:0 sys-wall-seconds:0 sys-readdir:1 sys-exec:2 sys-fd-read-ptr:3 sys-fd-read-exact-ptr:3 sys-fd-write-ptr:3 sys-fd-read-bytes:2 sys-fd-write-bytes:4 "
  );
}

/// Builtin table partition (`sl*`): zero-copy string slice primitives.
[[nodiscard]] AlVal xa_builtin_info_sl(auto name) {
  return xa_bi_tbl(
    name,
    " slice:3 slicep:1 slice-len:1 slice-ref:2 slice-to-string:1 slice-to-symbol:1 slice-eq:2 "
  );
}

/// Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`).
[[nodiscard]] AlVal xa_builtin_info_s(auto name) {
  if (al_len(name) < int64_t{2}) {
    return nullptr;
  } else {
    const auto xar_case_k = al_at_c<1>(name);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{116}:
        {
          return xa_builtin_info_st(name);
        }
        case int64_t{104}:
        {
          if (al_equal(name, "sha256")) {
            return al_list(int64_t{1}, "rt_b_sha256", "rt_clo_sha256");
          } else if (al_equal(name, "shm-ring-attach")) {
            return al_list(int64_t{1}, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach");
          } else if (al_equal(name, "shm-ring-call")) {
            return al_list(int64_t{3}, "rt_b_shm_ring_call", "rt_clo_shm_ring_call");
          } else if (al_equal(name, "shm-ring-close")) {
            return al_list(int64_t{1}, "rt_b_shm_ring_close", "rt_clo_shm_ring_close");
          } else {
            return nullptr;
          }
        }
        case int64_t{121}:
        {
          return xa_builtin_info_sy(name);
        }
        case int64_t{108}:
        {
          return xa_builtin_info_sl(name);
        }
        case int64_t{117}:
        {
          if (al_equal(name, "substring") || al_equal(name, "sub")) {
            return al_list(int64_t{3}, "rt_b_substring", "rt_clo_substring");
          } else {
            return nullptr;
          }
        }
        case int64_t{112}:
        {
          if (al_equal(name, "spawn")) {
            return al_list(int64_t{2}, "rt_b_spawn", "rt_clo_spawn");
          } else {
            return nullptr;
          }
        }
        case int64_t{101}:
        {
          if (al_equal(name, "self")) {
            return al_list(int64_t{0}, "rt_b_self", "rt_clo_self");
          } else if (al_equal(name, "send")) {
            return al_list(int64_t{2}, "rt_b_send", "rt_clo_send");
          } else {
            return xa_word_builtin_info(name);
          }
        }
        default: break;
      }
    }
    return nullptr;
  }
}

/// Builtin table partition (`v*`): boxed polymorphic vector primitives and family-polymorphic vector ops.
[[nodiscard]] AlVal xa_builtin_info_v(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " vec:-1 vec-ref:2 vec-set:3 vec-len:1 vecp:1 vec-append:2:vecx_append vec-push:2:vecx_push vec-sub:3:vecx_sub vec-take:2:vecx_take vec-drop:2:vecx_drop vec-tail:1:vecx_tail "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
[[nodiscard]] AlVal xa_builtin_info_i32(auto name) {
  return xa_bi_tbl(
    name,
    " i32-vec-make:2 i32-vec-from-list:1 i32-vecp:1 i32-vec-len:1 i32-vec-ref:2 i32-vec-set:3 i32-vec-add:2 i32-vec-dot:2 i32-vec-sum:1 i32-vec-filter-range:5 i32-vec-hist:4 i32-vec-pack-cond:7 i32-vec-filter-sel:4 i32-vec-mask-range:5 i32-vec-argon2-fill-block:7 i32-vec-vp8l-xform:6 i32-vec-jpeg-idct8x8:5 "
  );
}

/// Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
[[nodiscard]] AlVal xa_builtin_info_i(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " int:1 integerp:1:numberp i64-vec-make:2 i64-vec-from-list:1 i64-vec-len:1 i64-vec-ref:2 i64-vec-set:3 i64-vec-sum:1 i64-vecp:1 i64-vec-radix-part8:4 i64-vec-count-distinct-sel:2 i64-vec-hash-sum:4 i64-vec-ntt:4 i64-vec-pqmul:4 i64-vec-ecc:4 i64-vec-jpeg-fdct8x8:7 i64-popcnt:1 i64-ctz:1 i64-clz:1 "
    ),
    [&]() -> AlVal {
      return xa_builtin_info_i32(name);
    }
  );
}

/// Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, byte and 2D rectangle
/// copies, find, sum, and the compact-code row scans.
[[nodiscard]] AlVal xa_builtin_info_u8(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " u8-vec-make:2 u8-vec-from-list:1 u8-vecp:1 u8-vec-len:1 u8-vec-ref:2 u8-vec-set:3 u8-vec-copy-str:3 u8-vec-copy-str-2d:5 u8-vec-blit-2d:8 u8-vec-u16-at:2 u8-vec-u32-at:2 u8-vec-u56-at:2 u8-vec-set-u16:3 u8-vec-set-u32:3 u8-vec-set-u56:3 u8-vec-copy:5 u8-vec-fill:4 u8-vec-eq-range:5 u8-vec-byte-op:8 u8-vec-lut256:6 u8-vec-swizzle4:6 u8-vec-deinterleave:7 u8-vec-interleave:7 u8-vec-macc-u8:8 u8-vec-resample-h:8 u8-vec-resample-v16:8 u8-vec-png-unfilter-row:9 u8-vec-vp8-lpf:6 u8-vec-find:3 u8-vec-sum:1 u8-vec-hamming-rows:6 u8-vec-adc-rows:6 "
    ),
    [&]() -> AlVal {
      return xa_word_builtin_info(name);
    }
  );
}

/// Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
[[nodiscard]] AlVal xa_builtin_info_u(auto name) {
  return al_or(
    xa_bi_tbl(
      name,
      " unix-listen:1 unix-accept:1 unix-connect:1 unix-read-line:1 unix-read-line-bounded:3 unix-write:2 unix-write-bounded:3 unix-close:1 uring-probe:0 uring-batch-pwrite-sync:4 uring-batch-pread-u8:3 uring-open:1 uring-close:1 uring-ring-pwrite-sync:5 uring-ring-pread-u8:4 "
    ),
    [&]() -> AlVal {
      return xa_builtin_info_u8(name);
    }
  );
}

/// Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
[[nodiscard]] AlVal xa_builtin_info_under(auto name) {
  return xa_bi_tbl(
    name,
    " __xa_recv_stash_take:0:recv_stash_take __xa_recv_stash_put:1:recv_stash_put __xa_recv_deadline:1:recv_deadline __xa_recv_mbox_raw:1:recv_mbox_raw __xa_par_run:1:par_run __xa_par_vec:-1:vec __xa_par_ref:2:vec_ref __xa_future:1:future "
  );
}

/// First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil.
[[nodiscard]] AlVal xa_builtin_info(auto name) {
  if (al_len(name) == int64_t{0}) {
    return nullptr;
  } else {
    const auto xar_case_k = al_at_c<0>(name);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{42}:
        {
          if (al_equal(name, "*")) {
            return al_list(int64_t{-1}, "rt_b_mul", "rt_clo_mul");
          } else {
            return nullptr;
          }
        }
        case int64_t{43}:
        {
          if (al_equal(name, "+")) {
            return al_list(int64_t{-1}, "rt_b_add", "rt_clo_add");
          } else {
            return nullptr;
          }
        }
        case int64_t{45}:
        {
          if (al_equal(name, "-")) {
            return al_list(int64_t{-1}, "rt_b_sub", "rt_clo_sub");
          } else {
            return nullptr;
          }
        }
        case int64_t{47}:
        {
          if (al_equal(name, "/")) {
            return al_list(int64_t{2}, "rt_div2", "rt_clo_div");
          } else {
            return nullptr;
          }
        }
        case int64_t{60}:
        {
          if (al_equal(name, "<")) {
            return al_list(int64_t{2}, "rt_b_lt", "rt_clo_lt");
          } else if (al_equal(name, "<=")) {
            return al_list(int64_t{2}, "rt_b_le", "rt_clo_le");
          } else {
            return nullptr;
          }
        }
        case int64_t{61}:
        {
          if (al_equal(name, "=")) {
            return al_list(int64_t{2}, "rt_b_num_eq", "rt_clo_num_eq");
          } else {
            return nullptr;
          }
        }
        case int64_t{62}:
        {
          if (al_equal(name, ">")) {
            return al_list(int64_t{2}, "rt_b_gt", "rt_clo_gt");
          } else if (al_equal(name, ">=")) {
            return al_list(int64_t{2}, "rt_b_ge", "rt_clo_ge");
          } else {
            return nullptr;
          }
        }
        case int64_t{95}:
        {
          return xa_builtin_info_under(name);
        }
        case int64_t{97}:
        {
          return xa_builtin_info_a(name);
        }
        case int64_t{98}:
        {
          return xa_builtin_info_b(name);
        }
        case int64_t{99}:
        {
          return xa_builtin_info_c(name);
        }
        case int64_t{100}:
        {
          if (al_equal(name, "del")) {
            return al_list(int64_t{2}, "rt_b_map_del", "rt_clo_map_del");
          } else {
            return nullptr;
          }
        }
        case int64_t{101}:
        {
          return xa_builtin_info_e(name);
        }
        case int64_t{102}:
        {
          return xa_builtin_info_f(name);
        }
        case int64_t{103}:
        {
          if (al_equal(name, "get")) {
            return al_list(int64_t{2}, "rt_b_map_get", "rt_clo_map_get");
          } else {
            return nullptr;
          }
        }
        case int64_t{105}:
        {
          return xa_builtin_info_i(name);
        }
        case int64_t{104}:
        {
          if (al_equal(name, "has")) {
            return al_list(int64_t{2}, "rt_b_map_has", "rt_clo_map_has");
          } else if (al_equal(name, "hmac-sha256")) {
            return al_list(int64_t{2}, "rt_b_hmac_sha256", "rt_clo_hmac_sha256");
          } else {
            return nullptr;
          }
        }
        case int64_t{108}:
        {
          if (al_equal(name, "len")) {
            return al_list(int64_t{1}, "rt_b_len", "rt_clo_len");
          } else if (al_equal(name, "list")) {
            return al_list(int64_t{-1}, "rt_b_list", "rt_clo_list");
          } else if (al_equal(name, "length")) {
            return al_list(int64_t{1}, "rt_b_length", "rt_clo_length");
          } else {
            return nullptr;
          }
        }
        case int64_t{109}:
        {
          return xa_builtin_info_m(name);
        }
        case int64_t{110}:
        {
          return xa_builtin_info_n(name);
        }
        case int64_t{112}:
        {
          return xa_builtin_info_p(name);
        }
        case int64_t{114}:
        {
          return xa_builtin_info_r(name);
        }
        case int64_t{115}:
        {
          return xa_builtin_info_s(name);
        }
        case int64_t{117}:
        {
          return xa_builtin_info_u(name);
        }
        case int64_t{118}:
        {
          return xa_builtin_info_v(name);
        }
        case int64_t{119}:
        {
          if (al_equal(name, "write-file")) {
            return al_list(int64_t{2}, "rt_b_write_file", "rt_clo_write_file");
          } else if (al_equal(name, "write-stdout")) {
            return al_list(int64_t{1}, "rt_b_write_stdout", "rt_clo_write_stdout");
          } else {
            return nullptr;
          }
        }
        case int64_t{120}:
        {
          if (al_equal(name, "xa-jit-call")) {
            return al_list(int64_t{3}, "rt_b_xa_jit_call", "rt_clo_xa_jit_call");
          } else if (al_equal(name, "xa-jit-sandbox")) {
            return al_list(int64_t{-1}, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox");
          } else if (al_equal(name, "xa-jit-sandbox-stats")) {
            return al_list(int64_t{-1}, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats");
          } else if (al_equal(name, "xa-jit-sandbox-isolated")) {
            return al_list(int64_t{-1}, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated");
          } else if (al_equal(name, "xa-write-elf-raw")) {
            return al_list(int64_t{2}, "rt_b_write_elf_raw", "rt_clo_write_elf_raw");
          } else if (al_equal(name, "xa-try")) {
            return al_list(int64_t{1}, "rt_b_xa_try", "rt_clo_xa_try");
          } else {
            return nullptr;
          }
        }
        default: break;
      }
    }
    return nullptr;
  }
}

/// Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
/// their table arity; the variadic (-1) entries are listed here from their runtime implementations.
[[nodiscard]] AlVal xa_builtin_arity_range(auto name, auto arity) {
  if (arity >= int64_t{0}) {
    return al_cons(arity, arity);
  } else if (al_equal(name, "-")) {
    return al_cons(int64_t{1}, int64_t{-1});
  } else if (al_equal(name, "apply")) {
    return al_cons(int64_t{2}, int64_t{-1});
  } else if (al_equal(name, "funcall")) {
    return al_cons(int64_t{1}, int64_t{-1});
  } else if (al_equal(name, "fx-")) {
    return al_cons(int64_t{1}, int64_t{2});
  } else if (al_equal(name, "xa-jit-sandbox") || al_equal(name, "xa-jit-sandbox-stats")) {
    return al_cons(int64_t{6}, int64_t{6});
  } else if (al_equal(name, "xa-jit-sandbox-isolated")) {
    return al_cons(int64_t{6}, int64_t{7});
  } else {
    return al_cons(int64_t{0}, int64_t{-1});
  }
}

/// Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count.
[[nodiscard]] AlVal xa_arity_error(auto name, auto rng, auto argc) {
  throw std::runtime_error(al_str(al_cat("Arity mismatch: ", al_cat(name, al_cat(" expects ", al_cat([&]() -> AlVal {
  if (al_equal(al_head(rng), al_tail(rng))) {
    return al_cat(al_str(al_head(rng)), (al_equal(al_head(rng), int64_t{1}) ? " argument" : " arguments"));
  } else if (al_tail(rng) < int64_t{0}) {
    return al_cat("at least ", al_cat(al_str(al_head(rng)), (al_equal(al_head(rng), int64_t{1}) ? " argument" : " arguments")));
  } else {
    return al_cat(al_str(al_head(rng)), al_cat(" to ", al_cat(al_str(al_tail(rng)), " arguments")));
  }
}(), al_cat(", got ", al_str(argc))))))));
}

/// Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch.
[[nodiscard]] AlVal xa_arity_check(auto name, auto rng, auto argc) {
  if ((argc >= al_head(rng)) && ((al_tail(rng) < int64_t{0}) || (argc <= al_tail(rng)))) {
    return true;
  } else {
    return xa_arity_error(name, rng, argc);
  }
}

/// Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates.
[[nodiscard]] AlVal xa_type_fbip_base_p(auto s) {
  return (al_equal(s, "strbuf") ||
    al_equal(s, "vec") ||
    al_equal(s, "map") ||
    al_equal(s, "i64-vec") ||
    al_equal(s, "f64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec"));
}

/// Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
[[nodiscard]] AlVal xa_type_is_unique_p(auto typ) {
  if (al_truthy(xa_nt_ntu_p(typ))) {
    return true;
  } else if (al_is_sym(typ) || al_is_str(typ)) {
    const auto s = al_if(al_is_str(typ), [&]() { return typ; }, [&]() { return al_str(typ); });
    return ((al_len(s) > int64_t{0}) && al_equal(al_at_c<0>(s), int64_t{33}));
  } else if (al_is_pair(typ) && al_is_sym(al_head(typ))) {
    const auto s = al_str(al_head(typ));
    return ((al_len(s) > int64_t{0}) && al_equal(al_at_c<0>(s), int64_t{33}));
  } else {
    return nullptr;
  }
}

/// Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
[[nodiscard]] AlVal xa_type_unique_base(auto typ) {
  if (al_truthy(xa_nt_ntu_p(typ))) {
    return xa_type_unique_base(al_nth(int64_t{2}, typ));
  } else if (al_is_sym(typ) || al_is_str(typ)) {
    const auto s = al_if(al_is_str(typ), [&]() { return typ; }, [&]() { return al_str(typ); });
    const auto base = al_if((al_len(s) > int64_t{1}), [&]() { return al_string_downcase(al_sub(s, int64_t{1}, al_len(s))); }, [&]() { return ""; });
    if (al_truthy(xa_type_fbip_base_p(base))) {
      return base;
    } else {
      throw std::runtime_error(al_str("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec"));
    }
  } else if (al_is_pair(typ) && al_is_sym(al_head(typ))) {
    if (al_is_null(xa_asm_proper_list_p(typ))) {
      throw std::runtime_error(al_str(al_cat("Type error: invalid unique parameterized type ", al_str(typ))));
    } else {
      const auto s = al_str(al_head(typ));
      const auto base = al_if((al_len(s) > int64_t{1}), [&]() { return al_string_downcase(al_sub(s, int64_t{1}, al_len(s))); }, [&]() { return ""; });
      const auto argc = xa_list_len(al_tail(typ));
      if (al_equal(base, "record")) {
        return "map";
      } else if (al_equal(base, "vec")) {
        if (al_equal(argc, int64_t{1})) {
          return "vec";
        } else if (al_equal(argc, int64_t{2}) && (!al_is_null(xa_vecn_parse(typ)))) {
          return "vec";
        } else {
          throw std::runtime_error(al_str(al_cat("Type error: Type !vec expects 1 type argument, got ", al_str(argc))));
        }
      } else if (al_equal(base, "map")) {
        if (al_equal(argc, int64_t{2})) {
          return "map";
        } else {
          throw std::runtime_error(al_str(al_cat("Type error: Type !map expects 2 type arguments, got ", al_str(argc))));
        }
      } else if (al_truthy(xa_vecn_packed_kind_p(base)) &&
        al_equal(argc, int64_t{1}) &&
        (!al_is_null(xa_vecn_parse(typ)))) {
        return base;
      } else {
        throw std::runtime_error(al_str(al_cat("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got ", s)));
      }
    }
  } else {
    throw std::runtime_error(al_str("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec"));
  }
}

/// Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`).
[[nodiscard]] AlVal xa_builtin_type_ctor_p(auto s) {
  return (al_equal(s, "vec") ||
    al_equal(s, "list") ||
    al_equal(s, "pvec") ||
    al_equal(s, "map") ||
    al_equal(s, "pair") ||
    al_equal(s, "values") ||
    al_equal(s, "fn") ||
    al_equal(s, "struct") ||
    al_equal(s, "?") ||
    al_equal(s, "tuple") ||
    al_equal(s, "future") ||
    al_equal(s, "pid") ||
    al_equal(s, "or"));
}

/// Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
/// declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
/// they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
[[nodiscard]] AlVal xa_numeric_type_name_p(auto s) {
  return (al_equal(s, "num") || al_equal(s, "number"));
}

/// Recognizes reserved built-in type names so generic declarations reject them as type parameter names.
[[nodiscard]] AlVal xa_builtin_type_name_p(auto s) {
  return xa_str_in(
    s,
    "any",
    "t",
    "nil",
    "_",
    "i64",
    "int",
    "fixnum",
    "f64",
    "float",
    "bool",
    "boolean",
    "str",
    "string",
    "sym",
    "symbol",
    "slice",
    "strbuf",
    "ext-bytes",
    "mut-bytes",
    "f64-vec",
    "i64-vec",
    "f32-vec",
    "i32-vec",
    "u8-vec",
    "vec",
    "vector",
    "pvec",
    "map",
    "pid",
    "pair",
    "list",
    "fn",
    "function",
    "values",
    "struct",
    "data",
    "type",
    "module",
    "import",
    "?",
    "tuple",
    "future",
    "or",
    "record",
    "dyn"
  );
}

/// True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
/// user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
/// of `xa-builtin-type-name-p`, which is what guards declaration names.
[[nodiscard]] AlVal xa_num_prim_name_p(auto s) {
  return (al_equal(s, "num") || al_equal(s, "number"));
}

/// True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
/// `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
/// `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
/// `alien-verify` refuse them.
[[nodiscard]] AlVal xa_prim_type_name_p(auto s) {
  return al_or(xa_builtin_type_name_p(s), [&]() -> AlVal { return xa_num_prim_name_p(s); });
}

/// True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
/// of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
/// ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
/// question asked, so both shapes are consulted rather than threading a flag through every caller.
[[nodiscard]] AlVal xa_tdecl_any_p(auto s, auto stbl) {
  return ((!al_is_null(stbl)) &&
    ((!(al_is_null(xa_avl_get(al_cat("__typ_decl:", s), stbl)))) ||
      (!(al_is_null(xa_sb_get_val(al_cat(" ?typmeta:", s), stbl)))) ||
      (!(al_is_null(xa_sb_has_p(al_cat("data:", s), stbl)))) ||
      (!(al_is_null(xa_sb_has_p(al_cat("struct:", s), stbl))))));
}

/// True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
/// program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
/// this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
[[nodiscard]] AlVal xa_prim_type_name_in_p(auto s, auto stbl, auto isstypes) {
  return al_or(
    xa_builtin_type_name_p(s),
    [&]() -> AlVal {
      return al_and(
        xa_num_prim_name_p(s),
        [&]() -> AlVal {
          return (al_is_null(xa_lookup_tdecl_info(s, stbl, isstypes)) && al_is_null(xa_tdecl_any_p(s, stbl)));
        }
      );
    }
  );
}

/// Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name.
[[nodiscard]] XaCompAnaStrPair xa_split_mod_prefix_loop(std::string s, int64_t i, int64_t last) {
  if (i >= al_len(s)) {
    if (last < int64_t{0}) {
      return XaCompAnaStrPair{"", s};
    } else {
      return XaCompAnaStrPair{al_sub(s, int64_t{0}, (last + int64_t{1})), al_sub(s, (last + int64_t{1}), al_len(s))};
    }
  } else {
    return xa_split_mod_prefix_loop(
      s,
      (i + int64_t{1}),
      (al_equal(al_at(s, i), int64_t{47}) ? i : last)
    );
  }
}

/// Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope.
[[nodiscard]] XaCompAnaStrPair xa_split_mod_prefix(std::string s) {
  return xa_split_mod_prefix_loop(s, int64_t{0}, int64_t{-1});
}

/// Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups.
[[nodiscard]] AlVal xa_str_list_to_avl(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_str_list_to_avl(al_tail(xs), xa_avl_put(al_head(xs), true, acc));
  }
}

/// Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
/// parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
/// builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
[[nodiscard]] AlVal xa_parse_tparams_ord_loop(auto ps, auto nstr, auto seen_tp, auto seen_eff, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    if (al_is_null(al_is_sym(p))) {
      throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(al_str(p), al_cat(" in ", nstr)))));
    } else {
      const auto raw = al_str(p);
      const auto low = al_string_downcase(raw);
      if (al_equal(al_len(raw), int64_t{0}) ||
        (al_string_find(raw, "/", int64_t{0}) >= int64_t{0}) ||
        al_equal(al_at_c<0>(raw), int64_t{32})) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(raw, al_cat(" in ", nstr)))));
      } else if (al_equal(al_at_c<0>(raw), int64_t{58})) {
        throw std::runtime_error(al_str(al_cat("Type error: keyword ", al_cat(raw, " is not a type parameter"))));
      } else if (al_equal(al_at_c<0>(raw), int64_t{33})) {
        const auto ename = al_if((al_len(low) > int64_t{1}), [&]() { return al_sub(low, int64_t{1}, al_len(low)); }, [&]() { return ""; });
        if (al_equal(al_len(ename), int64_t{0}) ||
          al_equal(ename, "pure") ||
          al_equal(ename, "unique") ||
          al_truthy(xa_cap_name_valid_p(ename)) ||
          al_truthy(xa_type_fbip_base_p(ename))) {
          throw std::runtime_error(al_str(al_cat("Type error: invalid effect parameter ", al_cat(raw, al_cat(" in ", nstr)))));
        } else if (!(al_is_null(xa_sb_has_p(ename, seen_eff)))) {
          throw std::runtime_error(al_str(al_cat("Type error: duplicate effect parameter ", al_cat(raw, al_cat(" in ", nstr)))));
        } else {
          return xa_parse_tparams_ord_loop(
            al_tail(ps),
            nstr,
            seen_tp,
            xa_avl_put(ename, true, seen_eff),
            al_cons(low, acc)
          );
        }
      } else if (al_truthy(xa_prim_type_name_p(low))) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(raw, al_cat(" in ", nstr)))));
      } else if (!(al_is_null(xa_sb_has_p(low, seen_tp)))) {
        throw std::runtime_error(al_str(al_cat("Type error: duplicate type parameter ", al_cat(low, al_cat(" in ", nstr)))));
      } else {
        return xa_parse_tparams_ord_loop(
          al_tail(ps),
          nstr,
          xa_avl_put(low, true, seen_tp),
          seen_eff,
          al_cons(low, acc)
        );
      }
    }
  }
}

/// Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix.
[[nodiscard]] AlVal xa_hdr_effparams_only(auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else if (al_equal(al_at_c<0>(al_head(ps)), int64_t{33})) {
    return xa_hdr_effparams_only(
      al_tail(ps),
      al_cons(al_sub(al_head(ps), int64_t{1}, al_len(al_head(ps))), acc)
    );
  } else {
    return xa_hdr_effparams_only(al_tail(ps), acc);
  }
}

/// Wave-T15 hardening of a declared type, trait or associated type name: a keyword (`:foo`) or a name starting
/// with a space (spellable only as `| x|`) is rejected, so no declaration can collide with a keyword marker or with
/// the reserved space-led encodings of the checker.
[[nodiscard]] AlVal xa_decl_name_bad_p(auto x) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    (al_len(al_str(x)) > int64_t{0}) &&
    (al_equal(al_at_c<0>(al_str(x)), int64_t{58}) ||
      al_equal(al_at_c<0>(al_str(x)), int64_t{32})));
}

/// Parses a plain or generic `(Name T1 ... !e ...)` type header (a space-led name fails with the reserved-name
/// diagnostic of `xa-rec-chk-decl-name`, a keyword name as an invalid type name) into
/// `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
/// marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
[[nodiscard]] AlVal xa_parse_type_hdr(auto hdr, auto errpfx) {
  if (al_truthy(xa_decl_name_bad_p(al_if(al_is_pair(hdr), [&]() { return al_head(hdr); }, [&]() { return hdr; })))) {
    [[maybe_unused]] const auto _sp = xa_rec_chk_decl_name(al_str(al_if(al_is_pair(hdr), [&]() { return al_head(hdr); }, [&]() { return hdr; })));
    throw std::runtime_error(al_str(al_cat("Type error: invalid type name ", al_str(al_if(al_is_pair(hdr), [&]() { return al_head(hdr); }, [&]() { return hdr; })))));
  } else if (al_is_sym(hdr)) {
    return al_list(al_string_downcase(al_str(hdr)), int64_t{0}, nullptr, nullptr);
  } else if (al_is_pair(hdr) && al_truthy(xa_asm_proper_list_p(hdr)) && al_is_sym(al_head(hdr))) {
    const auto nstr = al_string_downcase(al_str(al_head(hdr)));
    if (al_is_null(al_is_pair(al_tail(hdr)))) {
      throw std::runtime_error(al_str(al_cat("Type error: generic ", al_cat(nstr, " expects at least 1 type parameter"))));
    } else {
      const auto tps = xa_parse_tparams_ord_loop(al_tail(hdr), nstr, nullptr, nullptr, nullptr);
      return al_list(nstr, xa_list_len(tps), tps, xa_hdr_effparams_only(tps, nullptr));
    }
  } else {
    throw std::runtime_error(al_str(al_cat(errpfx, ": expected type name")));
  }
}

/// Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols.
[[nodiscard]] AlVal xa_tr_cnames_ok_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_null(al_is_pair(xs))) {
    return nullptr;
  } else if (al_is_sym(al_head(xs)) &&
    al_is_null(al_is_null(al_head(xs))) &&
    al_is_null(xa_sym_bang_p(al_head(xs)))) {
    return xa_tr_cnames_ok_p(al_tail(xs));
  } else {
    return nullptr;
  }
}

/// Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
/// existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
[[nodiscard]] AlVal xa_tr_hdr_param_sym(auto p, auto nstr) {
  if (al_is_null(al_is_pair(p))) {
    return p;
  } else if (al_truthy(xa_asm_proper_list_p(p)) &&
    al_is_sym(al_head(p)) &&
    al_is_null(al_is_null(al_head(p))) &&
    al_is_null(xa_sym_bang_p(al_head(p))) &&
    al_is_pair(al_tail(p)) &&
    al_truthy(xa_tr_cnames_ok_p(al_tail(p)))) {
    return al_head(p);
  } else {
    throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(al_format_sexp(p), al_cat(" in ", nstr)))));
  }
}

/// Wave-T15 keyword hardening of one header element: nil for an ordinary element, `'where` for the `:where` marker
/// that starts a non-empty constraint tail, and an error for an empty `:where` or any other keyword, which is never a
/// type parameter (zero uses in the repository).
[[nodiscard]] AlVal xa_hdr_kw_class(auto ps) {
  const auto p = al_head(ps);
  if (al_is_null((al_is_sym(p) &&
    (!al_is_null(p)) &&
    (al_len(al_str(p)) > int64_t{0}) &&
    al_equal(al_at_c<0>(al_str(p)), int64_t{58})))) {
    return nullptr;
  } else if (al_is_null(al_equal(al_string_downcase(al_str(p)), ":where"))) {
    throw std::runtime_error(al_str(al_cat("Type error: keyword ", al_cat(al_str(p), " is not a type parameter"))));
  } else if (al_is_null(al_is_pair(al_tail(ps)))) {
    throw std::runtime_error(al_str("Type error: :where needs at least one constraint"));
  } else {
    return al_sym("where");
  }
}

/// Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
/// A Wave-T15 `:where` tail ends the parameter list; its constraints are read by the trait passes.
[[nodiscard]] AlVal xa_parse_fn_tparams_loop(auto ps, auto nstr, auto seen_tp, auto seen_eff, auto tp_acc, auto eff_acc) {
  if (al_is_null(ps) || (al_is_pair(ps) && al_truthy(xa_hdr_kw_class(ps)))) {
    return al_list(al_reverse(tp_acc), al_reverse(eff_acc));
  } else {
    const auto p = xa_tr_hdr_param_sym(al_head(ps), nstr);
    if (al_is_null(al_is_sym(p))) {
      throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(al_str(p), al_cat(" in ", nstr)))));
    } else {
      const auto raw = al_str(p);
      const auto low = al_string_downcase(raw);
      if (al_equal(al_len(raw), int64_t{0}) ||
        (al_string_find(raw, "/", int64_t{0}) >= int64_t{0}) ||
        al_equal(al_at_c<0>(raw), int64_t{32})) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(raw, al_cat(" in ", nstr)))));
      } else if (al_equal(al_at_c<0>(raw), int64_t{33})) {
        const auto ename = al_if((al_len(low) > int64_t{1}), [&]() { return al_sub(low, int64_t{1}, al_len(low)); }, [&]() { return ""; });
        if (al_equal(al_len(ename), int64_t{0}) ||
          al_equal(ename, "pure") ||
          al_equal(ename, "unique") ||
          al_truthy(xa_cap_name_valid_p(ename)) ||
          al_truthy(xa_type_fbip_base_p(ename))) {
          throw std::runtime_error(al_str(al_cat("Type error: invalid effect parameter ", al_cat(raw, al_cat(" in ", nstr)))));
        } else if (!(al_is_null(xa_sb_has_p(ename, seen_eff)))) {
          throw std::runtime_error(al_str(al_cat("Type error: duplicate effect parameter ", al_cat(raw, al_cat(" in ", nstr)))));
        } else {
          return xa_parse_fn_tparams_loop(
            al_tail(ps),
            nstr,
            seen_tp,
            xa_avl_put(ename, true, seen_eff),
            tp_acc,
            al_cons(ename, eff_acc)
          );
        }
      } else if (al_truthy(xa_prim_type_name_p(low))) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type parameter ", al_cat(raw, al_cat(" in ", nstr)))));
      } else if (!(al_is_null(xa_sb_has_p(low, seen_tp)))) {
        throw std::runtime_error(al_str(al_cat("Type error: duplicate type parameter ", al_cat(low, al_cat(" in ", nstr)))));
      } else {
        return xa_parse_fn_tparams_loop(
          al_tail(ps),
          nstr,
          xa_avl_put(low, true, seen_tp),
          seen_eff,
          al_cons(low, tp_acc),
          eff_acc
        );
      }
    }
  }
}

/// Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`.
[[nodiscard]] AlVal xa_parse_fn_hdr(auto hdr, auto errpfx) {
  if (al_is_sym(hdr)) {
    return al_list(al_string_downcase(al_str(hdr)), int64_t{0}, nullptr, nullptr);
  } else if (al_is_pair(hdr) && al_truthy(xa_asm_proper_list_p(hdr)) && al_is_sym(al_head(hdr))) {
    const auto nstr = al_string_downcase(al_str(al_head(hdr)));
    if (al_is_null(al_is_pair(al_tail(hdr)))) {
      throw std::runtime_error(al_str(al_cat("Type error: generic ", al_cat(nstr, " expects at least 1 type parameter"))));
    } else {
      const auto res = xa_parse_fn_tparams_loop(al_tail(hdr), nstr, nullptr, nullptr, nullptr, nullptr);
      const auto tps = al_nth(int64_t{0}, res);
      const auto eps = al_nth(int64_t{1}, res);
      return al_list(nstr, xa_list_len(tps), tps, eps);
    }
  } else {
    throw std::runtime_error(al_str(al_cat(errpfx, ": expected function name")));
  }
}

/// Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var.
[[nodiscard]] AlVal xa_fn_eff_list_syntax_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_null(al_is_pair(xs))) {
    return nullptr;
  } else if (al_is_sym(al_head(xs))) {
    const auto raw = al_str(al_head(xs));
    const auto low = al_if((al_len(raw) > int64_t{1}), [&]() { return al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw))); }, [&]() { return ""; });
    if ((al_len(raw) > int64_t{1}) &&
      al_equal(al_at_c<0>(raw), int64_t{33}) &&
      (al_string_find(raw, "/", int64_t{0}) < int64_t{0}) &&
      (!(al_equal(low, "pure"))) &&
      (al_truthy(xa_cap_name_valid_p(low)) || al_is_null(xa_type_fbip_base_p(low)))) {
      return xa_fn_eff_list_syntax_p(al_tail(xs));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
/// the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
/// `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
[[nodiscard]] AlVal xa_eff_token_name(auto x) {
  if (al_is_null(al_is_sym(x))) {
    return nullptr;
  } else {
    const auto raw = al_str(x);
    if ((al_len(raw) < int64_t{2}) ||
      al_is_null(al_equal(al_at_c<0>(raw), int64_t{33})) ||
      (al_string_find(raw, "/", int64_t{0}) >= int64_t{0})) {
      return nullptr;
    } else {
      const auto low = al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw)));
      if (al_equal(low, "pure")) {
        return al_sym("cap");
      } else if (al_truthy(xa_cap_name_valid_p(low))) {
        return al_sym("cap");
      } else if (al_truthy(xa_type_fbip_base_p(low))) {
        return nullptr;
      } else {
        return low;
      }
    }
  }
}

/// Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`).
[[nodiscard]] AlVal xa_fn_eff_syntax_p(auto eff) {
  if (al_is_null(eff)) {
    return true;
  } else if (al_is_sym(eff)) {
    const auto raw = al_str(eff);
    const auto low = al_if((al_len(raw) > int64_t{1}), [&]() { return al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw))); }, [&]() { return ""; });
    return al_and(
      (al_len(raw) > int64_t{1}),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_at_c<0>(raw), int64_t{33}),
          [&]() -> AlVal {
            return al_and(
              (al_string_find(raw, "/", int64_t{0}) < int64_t{0}),
              [&]() -> AlVal {
                return al_or(
                  al_equal(low, "pure"),
                  [&]() -> AlVal {
                    return al_or(
                      xa_cap_name_valid_p(low),
                      [&]() -> AlVal {
                        return al_is_null(xa_type_fbip_base_p(low));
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
  } else if (al_is_pair(eff) && al_truthy(xa_asm_proper_list_p(eff))) {
    return xa_fn_eff_list_syntax_p(eff);
  } else {
    return nullptr;
  }
}

/// Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`.
[[nodiscard]] AlVal xa_parse_fn_type_eff_list(auto xs, auto effset, auto check_scope, auto mask, auto seen, auto evs) {
  if (al_is_null(xs)) {
    return al_list("eff", mask, al_reverse(evs));
  } else {
    const auto it = al_head(xs);
    if (al_is_null(al_is_sym(it))) {
      throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", al_str(it))));
    } else {
      const auto raw = al_str(it);
      if ((al_len(raw) < int64_t{2}) ||
        (!(al_equal(al_at_c<0>(raw), int64_t{33}))) ||
        (al_string_find(raw, "/", int64_t{0}) >= int64_t{0})) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", raw)));
      } else {
        const auto low = al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw)));
        if (al_equal(low, "pure")) {
          throw std::runtime_error(al_str("Type error: !pure cannot be combined inside an effect list"));
        } else if (al_truthy(xa_cap_name_valid_p(low))) {
          return xa_parse_fn_type_eff_list(
            al_tail(xs),
            effset,
            check_scope,
            (mask | xa_cap_one_mask(low)),
            seen,
            evs
          );
        } else if (al_truthy(xa_type_fbip_base_p(low))) {
          throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", raw)));
        } else if (al_truthy(check_scope) && (al_is_null(effset) || al_is_null(xa_sb_has_p(low, effset)))) {
          throw std::runtime_error(al_str(al_cat("Capability error: undeclared effect variable ", raw)));
        } else if (al_truthy(xa_sb_has_p(low, seen))) {
          return xa_parse_fn_type_eff_list(al_tail(xs), effset, check_scope, mask, seen, evs);
        } else {
          return xa_parse_fn_type_eff_list(
            al_tail(xs),
            effset,
            check_scope,
            mask,
            xa_avl_put(low, true, seen),
            al_cons(low, evs)
          );
        }
      }
    }
  }
}

/// Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`.
[[nodiscard]] AlVal xa_parse_fn_type_eff(auto eff, auto effset, auto check_scope) {
  if (al_is_null(eff)) {
    return al_list("eff", int64_t{0}, nullptr);
  } else if (al_is_sym(eff)) {
    const auto raw = al_str(eff);
    if ((al_len(raw) < int64_t{2}) ||
      (!(al_equal(al_at_c<0>(raw), int64_t{33}))) ||
      (al_string_find(raw, "/", int64_t{0}) >= int64_t{0})) {
      throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", raw)));
    } else {
      const auto low = al_string_downcase(al_sub(raw, int64_t{1}, al_len(raw)));
      if (al_equal(low, "pure")) {
        return al_list("eff", int64_t{0}, nullptr);
      } else if (al_truthy(xa_cap_name_valid_p(low))) {
        return al_list("eff", xa_cap_one_mask(low), nullptr);
      } else if (al_truthy(xa_type_fbip_base_p(low))) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", raw)));
      } else if (al_truthy(check_scope) && (al_is_null(effset) || al_is_null(xa_sb_has_p(low, effset)))) {
        throw std::runtime_error(al_str(al_cat("Capability error: undeclared effect variable ", raw)));
      } else {
        return al_list("eff", int64_t{0}, al_list(low));
      }
    }
  } else if (al_is_pair(eff) && al_truthy(xa_asm_proper_list_p(eff))) {
    return xa_parse_fn_type_eff_list(eff, effset, check_scope, int64_t{0}, nullptr, nullptr);
  } else {
    throw std::runtime_error(al_str(al_cat("Type error: invalid fn effect specifier ", al_str(eff))));
  }
}

/// Trait arity of an associated type name `hs` in macro-expansion `stbl` (before Pass B), or nil.
/// Always nil when `isstypes` is true so post-Pass-B typechecking never defers unnormalized projections.
[[nodiscard]] AlVal xa_mac_assoc_arity(auto hs, auto stbl, auto isstypes) {
  if (al_truthy(isstypes) || al_is_null(stbl)) {
    return nullptr;
  } else {
    const auto at = xa_avl_get("__assoc_types", stbl);
    if (al_is_null(at)) {
      return nullptr;
    } else {
      const auto h = xa_avl_get(hs, al_tail(at));
      if (al_is_null(h)) {
        return nullptr;
      } else {
        return al_tail(h);
      }
    }
  }
}

/// Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table.
[[nodiscard]] AlVal xa_lookup_tdecl_info(auto nm, auto stbl, auto isstypes) {
  if (al_is_null(stbl)) {
    return nullptr;
  } else if (al_truthy(isstypes)) {
    const auto tm = xa_sb_get_val(al_cat(" ?typmeta:", nm), stbl);
    if (!al_is_null(tm)) {
      return al_list(true, al_head(tm));
    } else if (al_truthy(xa_sb_has_p(al_cat("data:", nm), stbl))) {
      return al_list(true, int64_t{0});
    } else if (al_truthy(xa_sb_has_p(al_cat("struct:", nm), stbl))) {
      return al_list(true, int64_t{0});
    } else {
      return nullptr;
    }
  } else {
    const auto th = xa_avl_get(al_cat("__typ_decl:", nm), stbl);
    if (al_is_null(al_is_null(th))) {
      return al_list(true, al_nth(int64_t{1}, al_tail(th)));
    } else {
      return nullptr;
    }
  }
}

/// Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
/// `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
[[nodiscard]] AlVal xa_or_nonnil_args(auto xs, auto acc) {
  if (al_is_null(al_is_pair(xs))) {
    return al_reverse(acc);
  } else if (al_is_null(al_head(xs))) {
    return xa_or_nonnil_args(al_tail(xs), acc);
  } else {
    return xa_or_nonnil_args(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
/// the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
[[nodiscard]] AlVal xa_or_nil_members_as_type(auto xs, auto acc) {
  if (al_is_null(al_is_pair(xs))) {
    return al_reverse(acc);
  } else if (al_is_null(al_head(xs))) {
    return xa_or_nil_members_as_type(al_tail(xs), al_cons("nil", acc));
  } else {
    return xa_or_nil_members_as_type(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Checks whether a name appears in the module-wide set of declared generic type parameter names.
[[nodiscard]] AlVal xa_all_tparams_has_p(auto low, auto stbl, auto isstypes) {
  if (al_is_null(stbl)) {
    return nullptr;
  } else if (al_truthy(isstypes)) {
    const auto hit = xa_sb_get(" ?all_tparams", stbl);
    if (al_is_null(hit)) {
      return nullptr;
    } else {
      return (!(al_is_null(xa_sb_has_p(low, al_tail(hit)))));
    }
  } else {
    const auto hit = xa_avl_get("__all_tparams", stbl);
    if (al_is_null(hit)) {
      return nullptr;
    } else {
      return (!(al_is_null(xa_sb_has_p(low, al_tail(hit)))));
    }
  }
}

/// Tests whether a lowercase name is a struct, ADT or newtype the unit declares with no type parameters, so a bare
/// mention of it in a type position is that declared type.
[[nodiscard]] AlVal xa_tparam_shadowed_p(auto low, auto stbl, auto isstypes) {
  const auto td = xa_lookup_tdecl_info(low, stbl, isstypes);
  return ((!al_is_null(td)) && al_equal(al_nth(int64_t{1}, td), int64_t{0}));
}

/// `xa-all-tparams-has-p` for a type-name position: a generic declaration's header parameter is implicitly in scope
/// outside its own header, but never over a declared nullary type of the same name (`(struct Foo ...)` next to
/// `(struct (Box foo) ...)` keeps `Foo` meaning the struct); callers consult the enclosing header's own scope first.
[[nodiscard]] AlVal xa_all_tparams_type_p(auto low, auto stbl, auto isstypes) {
  return al_and(
    xa_all_tparams_has_p(low, stbl, isstypes),
    [&]() -> AlVal {
      return al_is_null(xa_tparam_shadowed_p(low, stbl, isstypes));
    }
  );
}

/// Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
[[nodiscard]] AlVal xa_ret_mentions_result_loop(auto stk) {
  if (al_is_null(stk)) {
    return nullptr;
  } else {
    const auto expr = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(expr)) {
      if (al_equal(al_string_downcase(al_str(expr)), "result")) {
        return true;
      } else {
        return xa_ret_mentions_result_loop(rem);
      }
    } else if (al_is_pair(expr)) {
      const auto hd = al_head(expr);
      if (al_is_sym(hd) &&
        (al_equal(al_string_downcase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit"))) {
        return xa_ret_mentions_result_loop(rem);
      } else {
        return xa_ret_mentions_result_loop(al_cons(al_head(expr), al_cons(al_tail(expr), rem)));
      }
    } else {
      return xa_ret_mentions_result_loop(rem);
    }
  }
}

/// Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args.
[[nodiscard]] AlVal xa_ret_mentions_result_p(auto expr) {
  return xa_ret_mentions_result_loop(al_list(expr));
}

/// Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
/// ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
/// annotation because its head is an FBIP base, not a capability or effect variable.
[[nodiscard]] AlVal xa_eff_list_targ_p(auto expr) {
  return al_and(
    al_is_pair(expr),
    [&]() -> AlVal {
      return al_and(
        xa_asm_proper_list_p(expr),
        [&]() -> AlVal {
          return al_and(al_is_sym(al_head(expr)), [&]() -> AlVal { return xa_fn_eff_list_syntax_p(expr); });
        }
      );
    }
  );
}

/// Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression.
[[nodiscard]] AlVal xa_is_type_expr_loop(auto stk, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto strict) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto expr = al_head(al_head(stk));
    const auto intarg = al_tail(al_head(stk));
    const auto rem = al_tail(stk);
    if (al_is_null(intarg) && (al_truthy(xa_nt_ntu_p(expr)) || al_truthy(xa_nt_marker_p(expr)))) {
      return xa_is_type_expr_loop(
        al_cons(al_cons(al_nth(int64_t{1}, expr), nullptr), rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        strict
      );
    } else if (al_is_null(intarg) && al_truthy(xa_bor_type_p(expr))) {
      return xa_is_type_expr_loop(
        al_cons(al_cons(xa_bor_erase(expr), nullptr), rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        strict
      );
    } else if (al_is_sym(expr)) {
      const auto s = al_string_downcase(al_str(expr));
      if ((al_len(s) > int64_t{1}) && al_equal(al_at_c<0>(s), int64_t{33})) {
        if (!al_is_null(xa_eff_token_name(expr))) {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        } else if (al_is_null(intarg) && al_truthy(xa_type_fbip_base_p(al_sub(s, int64_t{1}, al_len(s))))) {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        } else {
          return nullptr;
        }
      } else if (al_truthy(xa_prim_type_name_in_p(s, stbl, isstypes))) {
        if (al_equal(s, "values") ||
          al_equal(s, "struct") ||
          al_equal(s, "data") ||
          al_equal(s, "type") ||
          al_equal(s, "module") ||
          al_equal(s, "import") ||
          al_equal(s, "t") ||
          al_equal(s, "nil") ||
          al_equal(s, "_") ||
          al_equal(s, "?") ||
          al_equal(s, "or") ||
          al_equal(s, "tuple")) {
          return nullptr;
        } else {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      } else if ((!al_is_null(tpset)) && (!(al_is_null(xa_sb_has_p(s, tpset))))) {
        return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else if (al_truthy(allow_alltp) && al_truthy(xa_all_tparams_type_p(s, stbl, isstypes))) {
        return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else {
        const auto td = xa_lookup_tdecl_info(s, stbl, isstypes);
        if (al_is_null(td)) {
          if (al_truthy(strict) || al_truthy(intarg)) {
            return nullptr;
          } else {
            return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
          }
        } else if (al_nth(int64_t{1}, td) > int64_t{0}) {
          return nullptr;
        } else {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      }
    } else if (al_is_pair(expr) && al_truthy(xa_asm_proper_list_p(expr)) && al_is_sym(al_head(expr))) {
      const auto s = al_string_downcase(al_str(al_head(expr)));
      const auto args = al_tail(expr);
      const auto argc = xa_list_len(args);
      const auto td = xa_lookup_tdecl_info(s, stbl, isstypes);
      if (al_truthy(xa_rec_type_p(expr))) {
        if ((!al_is_null(intarg)) && al_truthy(xa_rec_unique_p(expr))) {
          return nullptr;
        } else {
          return xa_is_type_expr_loop(
            xa_air_opt_kd_add_ref_aliases(al_reverse(xa_rec_raw_field_types(expr)), true, rem),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        }
      } else if (al_truthy(xa_sym_type_quote_p(expr))) {
        if (al_is_null(xa_sym_quote_expr_name(expr))) {
          return nullptr;
        } else {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      } else if ((!al_is_null(intarg)) && al_truthy(xa_eff_list_targ_p(expr))) {
        return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
      } else if ((!al_is_null(td)) && (al_nth(int64_t{1}, td) > int64_t{0})) {
        if (al_equal(al_nth(int64_t{1}, td), argc)) {
          return xa_is_type_expr_loop(
            xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        } else {
          return nullptr;
        }
      } else if (!al_is_null(xa_vecn_parse(expr))) {
        const auto pr = xa_vecn_parse(expr);
        if (al_is_null(xa_vecn_len_arg_ok_p(al_nth(int64_t{2}, pr), stbl, isstypes, tpset, allow_alltp))) {
          return nullptr;
        } else if (al_equal(al_at_c<0>(s), int64_t{33}) && (!al_is_null(intarg))) {
          return nullptr;
        } else if (al_equal(al_nth(int64_t{0}, pr), "vec")) {
          return xa_is_type_expr_loop(
            al_cons(al_cons(al_nth(int64_t{1}, pr), true), rem),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        } else {
          return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
        }
      } else if (al_equal(s, "!vec")) {
        if (al_is_null(intarg) && al_equal(argc, int64_t{1})) {
          return xa_is_type_expr_loop(
            xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        } else {
          return nullptr;
        }
      } else if (al_equal(s, "!map")) {
        if (al_is_null(intarg) && al_equal(argc, int64_t{2})) {
          return xa_is_type_expr_loop(
            xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        } else {
          return nullptr;
        }
      } else if (al_truthy(xa_builtin_type_ctor_p(s))) {
        if (al_equal(s, "struct")) {
          if (al_equal(argc, int64_t{1}) && al_is_sym(al_head(args))) {
            return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict);
          } else {
            return nullptr;
          }
        } else if (al_equal(s, "vec") ||
          al_equal(s, "list") ||
          al_equal(s, "pvec") ||
          al_equal(s, "?") ||
          al_equal(s, "future") ||
          al_equal(s, "pid")) {
          if (al_equal(argc, int64_t{1})) {
            return xa_is_type_expr_loop(
              xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
              stbl,
              isstypes,
              tpset,
              allow_alltp,
              strict
            );
          } else {
            return nullptr;
          }
        } else if (al_equal(s, "or")) {
          const auto nn = xa_or_nonnil_args(args, nullptr);
          if ((argc >= int64_t{2}) && al_is_pair(nn)) {
            return xa_is_type_expr_loop(
              xa_air_opt_kd_add_ref_aliases(al_reverse(nn), true, rem),
              stbl,
              isstypes,
              tpset,
              allow_alltp,
              strict
            );
          } else {
            return nullptr;
          }
        } else if (al_equal(s, "map") || al_equal(s, "pair")) {
          if (al_equal(argc, int64_t{2})) {
            return xa_is_type_expr_loop(
              xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
              stbl,
              isstypes,
              tpset,
              allow_alltp,
              strict
            );
          } else {
            return nullptr;
          }
        } else if (al_equal(s, "values") || al_equal(s, "tuple")) {
          if (argc >= int64_t{1}) {
            return xa_is_type_expr_loop(
              xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
              stbl,
              isstypes,
              tpset,
              allow_alltp,
              strict
            );
          } else {
            return nullptr;
          }
        } else if ((al_equal(argc, int64_t{2}) ||
            (al_equal(argc, int64_t{3}) && al_truthy(xa_fn_eff_syntax_p(al_nth(int64_t{2}, args))))) &&
          al_truthy(xa_asm_proper_list_p(al_head(args)))) {
          return xa_is_type_expr_loop(
            xa_air_opt_kd_add_ref_aliases(
              al_reverse(al_head(args)),
              true,
              al_cons(al_cons(al_nth(int64_t{1}, args), true), rem)
            ),
            stbl,
            isstypes,
            tpset,
            allow_alltp,
            strict
          );
        } else {
          return nullptr;
        }
      } else if (al_truthy([&]() -> AlVal {
        const auto aar = xa_mac_assoc_arity(s, stbl, isstypes);
        return al_and(aar, [&]() -> AlVal { return al_equal(aar, argc); });
      }())) {
        return xa_is_type_expr_loop(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          strict
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Validates a type expression, leaving a field provisional only in isolated XIF discovery.
[[nodiscard]] AlVal xa_norm_type_validate_loop(auto stk, auto stbl, auto isstypes, auto tpset, auto allow_alltp) {
  return xa_norm_type_validate_core(
    stk,
    stbl,
    isstypes,
    tpset,
    allow_alltp,
    (al_is_null(isstypes) && (!(al_is_null(xa_avl_get("__xif_partial_fields", stbl))))),
    nullptr
  );
}

/// Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
/// `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
[[nodiscard]] AlVal xa_norm_type_validate_core(auto stk, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending) {
  if (al_is_null(stk)) {
    return al_is_null(pending);
  } else {
    const auto expr = al_head(al_head(stk));
    const auto intarg = al_tail(al_head(stk));
    const auto rem = al_tail(stk);
    if (al_is_null(expr) || al_equal(expr, int64_t{0}) || al_equal(expr, int64_t{1})) {
      if (al_truthy(intarg)) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type argument ", al_str(expr))));
      } else {
        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      }
    } else if (al_is_str(expr)) {
      if (al_truthy(intarg)) {
        throw std::runtime_error(al_str(al_cat("Type error: invalid type argument ", expr)));
      } else {
        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      }
    } else if (al_is_sym(expr)) {
      const auto s = al_string_downcase(al_str(expr));
      if (al_truthy(xa_bor_head_p(s))) {
        [[maybe_unused]] const auto _bb = [&]() -> AlVal {
          if (al_truthy(intarg)) {
            throw std::runtime_error(al_str(xa_bor_pos_msg()));
          } else {
            return xa_bor_base(expr);
          }
        }();
        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      } else if ((al_len(s) > int64_t{0}) && al_equal(al_at_c<0>(s), int64_t{33})) {
        if (!al_is_null(xa_eff_token_name(expr))) {
          return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else if (al_truthy(intarg)) {
          throw std::runtime_error(al_str("Type error: uniqueness annotation ! is only allowed at top level"));
        } else {
          [[maybe_unused]] const auto _ub = xa_type_unique_base(s);
          return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (al_truthy(xa_prim_type_name_in_p(s, stbl, isstypes))) {
        if (al_equal(s, "?")) {
          throw std::runtime_error(al_str("Type error: Type ? expects 1 type argument, got 0"));
        } else if (al_equal(s, "or")) {
          throw std::runtime_error(al_str("Type error: Type or expects at least 2 type arguments, got 0"));
        } else if (al_equal(s, "tuple")) {
          throw std::runtime_error(al_str("Type error: tuple expects at least 1 type argument"));
        } else if (al_is_null(intarg) && al_equal(s, "values")) {
          throw std::runtime_error(al_str("Type error: invalid type expression values"));
        } else if (al_equal(s, "values") ||
          al_equal(s, "struct") ||
          al_equal(s, "data") ||
          al_equal(s, "type") ||
          al_equal(s, "module") ||
          al_equal(s, "import") ||
          al_equal(s, "_")) {
          throw std::runtime_error(al_str(al_cat((al_truthy(intarg) ? "Type error: invalid type argument " : "Type error: invalid type "), s)));
        } else if (al_truthy(intarg) && (al_equal(s, "t") || al_equal(s, "nil"))) {
          throw std::runtime_error(al_str(al_cat("Type error: invalid type argument ", s)));
        } else {
          return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      } else if (((!al_is_null(tpset)) && (!(al_is_null(xa_sb_has_p(s, tpset))))) ||
        (al_truthy(allow_alltp) && al_truthy(xa_all_tparams_type_p(s, stbl, isstypes)))) {
        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      } else {
        const auto td = xa_lookup_tdecl_info(s, stbl, isstypes);
        if ((!al_is_null(td)) && (al_nth(int64_t{1}, td) > int64_t{0})) {
          throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(s, al_cat(" expects ", al_cat(al_str(al_nth(int64_t{1}, td)), al_cat((al_equal(al_nth(int64_t{1}, td), int64_t{1}) ? " type argument" : " type arguments"), ", got 0")))))));
        } else if (al_is_null(td) && al_truthy(intarg) && al_truthy(xa_numeric_type_name_p(s))) {
          return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        } else if (al_is_null(td) && al_truthy(intarg)) {
          if (al_truthy(partial)) {
            return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, true);
          } else {
            throw std::runtime_error(al_str(al_cat("Type error: unknown type argument ", s)));
          }
        } else {
          return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
        }
      }
    } else if (al_is_pair(expr) && al_truthy(xa_asm_proper_list_p(expr)) && al_is_sym(al_head(expr))) {
      return xa_norm_type_validate_app(
        expr,
        intarg,
        rem,
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        pending
      );
    } else {
      throw std::runtime_error(al_str(al_cat("Type error: invalid type expression ", al_str(expr))));
    }
  }
}

/// Pair arm of `xa-norm-type-validate-core`: validates one parameterized application `(head args ...)` (records,
/// singleton quotes, length-indexed vectors, unique containers, declared generics and builtin constructors) and
/// continues the worklist. Split out so the core walker stays under the function size cap.
[[nodiscard]] AlVal xa_norm_type_validate_app(auto expr, auto intarg, auto rem, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending) {
  const auto hs = al_string_downcase(al_str(al_head(expr)));
  const auto args = al_tail(expr);
  const auto td = xa_lookup_tdecl_info(hs, stbl, isstypes);
  const auto got = xa_list_len(args);
  if (al_equal(hs, "__xa_ntbase")) {
    return xa_norm_type_validate_core(
      al_cons(al_cons(al_head(args), nullptr), rem),
      stbl,
      isstypes,
      tpset,
      allow_alltp,
      partial,
      pending
    );
  } else if (al_truthy(intarg) && al_truthy(xa_str_in(hs, "__xa_ntu", "__xa_ntb"))) {
    throw std::runtime_error(al_str(al_if(al_equal(hs, "__xa_ntb"), [&]() { return xa_bor_pos_msg(); }, [&]() { return "Type error: uniqueness annotation ! is only allowed at top level"; })));
  } else if (al_truthy(xa_str_in(hs, "__xa_ntu", "__xa_ntb"))) {
    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
  } else if (al_truthy(xa_bor_type_p(expr))) {
    [[maybe_unused]] const auto _bb = [&]() -> AlVal {
      if (al_truthy(intarg)) {
        throw std::runtime_error(al_str(xa_bor_pos_msg()));
      } else {
        return xa_bor_base(expr);
      }
    }();
    return xa_norm_type_validate_core(
      al_cons(al_cons(xa_bor_erase(expr), nullptr), rem),
      stbl,
      isstypes,
      tpset,
      allow_alltp,
      partial,
      pending
    );
  } else if (al_truthy(xa_rec_type_p(expr))) {
    return xa_norm_type_validate_rec(
      expr,
      intarg,
      rem,
      stbl,
      isstypes,
      tpset,
      allow_alltp,
      partial,
      pending
    );
  } else if (al_truthy(xa_sym_type_quote_p(expr))) {
    [[maybe_unused]] const auto _qn = xa_sym_type_quote_name(expr);
    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
  } else if (!al_is_null(xa_vecn_parse(expr))) {
    const auto pr = xa_vecn_parse(expr);
    [[maybe_unused]] const auto _n = xa_vecn_norm_len(pr, expr, stbl, isstypes, tpset, allow_alltp);
    if (al_equal(al_at_c<0>(hs), int64_t{33}) && (!al_is_null(intarg))) {
      throw std::runtime_error(al_str("Type error: uniqueness annotation ! is only allowed at top level"));
    } else if (al_equal(al_nth(int64_t{0}, pr), "vec")) {
      return xa_norm_type_validate_core(
        al_cons(al_cons(al_nth(int64_t{1}, pr), true), rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        pending
      );
    } else {
      return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
    }
  } else if ((al_len(hs) > int64_t{0}) && al_equal(al_at_c<0>(hs), int64_t{33})) {
    if ((!al_is_null(intarg)) && al_truthy(xa_eff_list_targ_p(expr))) {
      return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
    } else if (al_truthy(intarg)) {
      throw std::runtime_error(al_str("Type error: uniqueness annotation ! is only allowed at top level"));
    } else {
      [[maybe_unused]] const auto _ub = xa_type_unique_base(expr);
      return xa_norm_type_validate_core(
        xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        pending
      );
    }
  } else if ((!al_is_null(td)) && (al_nth(int64_t{1}, td) > int64_t{0})) {
    const auto want = al_nth(int64_t{1}, td);
    if (!(al_equal(want, got))) {
      throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(hs, al_cat(" expects ", al_cat(al_str(want), al_cat((al_equal(want, int64_t{1}) ? " type argument, got " : " type arguments, got "), al_str(got))))))));
    } else {
      return xa_norm_type_validate_core(
        xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        pending
      );
    }
  } else if (al_truthy(xa_builtin_type_ctor_p(hs))) {
    if (al_equal(hs, "struct")) {
      if ((!(al_equal(got, int64_t{1}))) || al_is_null(al_is_sym(al_head(args)))) {
        throw std::runtime_error(al_str("Type error: invalid struct type specifier"));
      } else {
        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending);
      }
    } else if (al_equal(hs, "vec") ||
      al_equal(hs, "list") ||
      al_equal(hs, "pvec") ||
      al_equal(hs, "?") ||
      al_equal(hs, "future") ||
      al_equal(hs, "pid")) {
      if (!(al_equal(got, int64_t{1}))) {
        throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(hs, al_cat(" expects 1 type argument, got ", al_str(got))))));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_equal(hs, "or")) {
      const auto nn = xa_or_nonnil_args(args, nullptr);
      if (got < int64_t{2}) {
        throw std::runtime_error(al_str(al_cat("Type error: Type or expects at least 2 type arguments, got ", al_str(got))));
      } else if (al_is_null(nn)) {
        throw std::runtime_error(al_str("Type error: union type or cannot contain only nil"));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(nn), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_equal(hs, "map") || al_equal(hs, "pair")) {
      if (!(al_equal(got, int64_t{2}))) {
        throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(hs, al_cat(" expects 2 type arguments, got ", al_str(got))))));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_equal(hs, "values")) {
      if (got < int64_t{1}) {
        throw std::runtime_error(al_str("Type error: Type values expects at least 1 type argument, got 0"));
      } else if (al_truthy(intarg) && (!(al_eq(intarg, al_sym("fnret"))))) {
        throw std::runtime_error(al_str(al_cat("Type error: (values ...) is only allowed as a return type, got ", al_format_sexp(expr))));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_equal(hs, "tuple")) {
      if (got < int64_t{1}) {
        throw std::runtime_error(al_str("Type error: tuple expects at least 1 type argument"));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_equal(hs, "fn")) {
      if (((!(al_equal(got, int64_t{2}))) && (!(al_equal(got, int64_t{3})))) ||
        al_is_null(xa_asm_proper_list_p(al_head(args)))) {
        throw std::runtime_error(al_str("Type error: invalid fn type specifier"));
      } else {
        [[maybe_unused]] const auto _eff = al_if(al_equal(got, int64_t{3}), [&]() { return xa_parse_fn_type_eff(al_nth(int64_t{2}, args), nullptr, nullptr); }, [&]() { return nullptr; });
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(
            al_reverse(al_head(args)),
            true,
            al_cons(al_cons(al_nth(int64_t{1}, args), al_sym("fnret")), rem)
          ),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else {
      throw std::runtime_error(al_str(al_cat("Type error: invalid type expression ", al_str(expr))));
    }
  } else if (al_is_null(td)) {
    const auto aar = xa_mac_assoc_arity(hs, stbl, isstypes);
    if (!al_is_null(aar)) {
      if (!(al_equal(aar, got))) {
        throw std::runtime_error(al_str(al_cat("Type error: associated type ", al_cat(hs, al_cat(" expects ", al_cat(al_str(aar), al_cat((al_equal(aar, int64_t{1}) ? " type argument, got " : " type arguments, got "), al_str(got))))))));
      } else {
        return xa_norm_type_validate_core(
          xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
          stbl,
          isstypes,
          tpset,
          allow_alltp,
          partial,
          pending
        );
      }
    } else if (al_truthy(xa_prim_type_name_p(hs))) {
      throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(hs, al_cat(" expects 0 type arguments, got ", al_str(got))))));
    } else if (al_truthy(partial)) {
      return xa_norm_type_validate_core(
        xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        true
      );
    } else {
      throw std::runtime_error(al_str(al_cat("Type error: unknown parameterized type ", hs)));
    }
  } else {
    const auto want = al_nth(int64_t{1}, td);
    if (!(al_equal(want, got))) {
      throw std::runtime_error(al_str(al_cat("Type error: Type ", al_cat(hs, al_cat(" expects ", al_cat(al_str(want), al_cat((al_equal(want, int64_t{1}) ? " type argument, got " : " type arguments, got "), al_str(got))))))));
    } else {
      return xa_norm_type_validate_core(
        xa_air_opt_kd_add_ref_aliases(al_reverse(args), true, rem),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        partial,
        pending
      );
    }
  }
}

/// Record arm of `xa-norm-type-validate-app`: parses the field grammar (keys, duplicates, `&open` placement),
/// rejects `!record` below the top level and an undeclared row variable, and queues every field type as a type
/// argument.
[[nodiscard]] AlVal xa_norm_type_validate_rec(auto expr, auto intarg, auto rem, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto partial, auto pending) {
  const auto pr = xa_rec_parse(expr);
  const auto rv = xa_rec_p_row(pr);
  [[maybe_unused]] const auto _l = xa_vlin_check_record_fields(xa_rec_raw_field_types(expr));
  if ((!al_is_null(intarg)) && al_truthy(xa_rec_unique_p(expr))) {
    throw std::runtime_error(al_str("Type error: uniqueness annotation ! is only allowed at top level"));
  } else if ((!al_is_null(rv)) &&
    (!al_is_null(stbl)) &&
    al_is_null(al_and((!al_is_null(tpset)), [&]() -> AlVal { return xa_sb_has_p(rv, tpset); })) &&
    al_is_null(al_and(allow_alltp, [&]() -> AlVal { return xa_all_tparams_has_p(rv, stbl, isstypes); }))) {
    throw std::runtime_error(al_str(al_cat("Type error: row variable ", al_cat(rv, " is not declared in the header"))));
  } else {
    return xa_norm_type_validate_core(
      xa_air_opt_kd_add_ref_aliases(al_reverse(xa_rec_raw_field_types(expr)), true, rem),
      stbl,
      isstypes,
      tpset,
      allow_alltp,
      partial,
      pending
    );
  }
}

/// Validates a surface type expression against declared types and normalizes it to internal gradual-type form.
[[nodiscard]] AlVal xa_norm_type_val_in(auto typ, auto stbl, auto isstypes, auto tpset, auto allow_alltp) {
  [[maybe_unused]] const auto _v = xa_norm_type_validate_loop(
    al_list(al_cons(typ, nullptr)),
    stbl,
    isstypes,
    tpset,
    allow_alltp
  );
  return xa_norm_type_in(typ, stbl, isstypes, tpset, allow_alltp);
}

/// Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code.
[[nodiscard]] AlVal xa_norm_opt_type_in(auto inner, auto stbl, auto isstypes, auto tpset, auto allow_alltp) {
  if (al_is_pair(inner) &&
    al_is_sym(al_head(inner)) &&
    al_equal(al_string_downcase(al_str(al_head(inner))), "?") &&
    al_is_pair(al_tail(inner))) {
    return xa_norm_opt_type_in(al_nth(int64_t{1}, inner), stbl, isstypes, tpset, allow_alltp);
  } else {
    const auto c = xa_norm_type_in(inner, stbl, isstypes, tpset, allow_alltp);
    if (al_equal(c, int64_t{0}) || al_equal(c, "bool") || al_equal(c, "list")) {
      return c;
    } else if (al_equal(c, int64_t{1})) {
      return "opt:i64";
    } else if (al_is_str(c) &&
      (al_len(c) >= int64_t{4}) &&
      al_equal(al_sub(c, int64_t{0}, int64_t{4}), "opt:")) {
      return c;
    } else if (al_is_str(c)) {
      return al_cat("opt:", c);
    } else if (al_is_pair(c) && al_eq(al_head(c), al_sym("opt"))) {
      return c;
    } else if (al_truthy(xa_norm_or_desc_p(c))) {
      return al_cons(al_sym("opt"), c);
    } else {
      return int64_t{0};
    }
  }
}

/// Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`
/// (or the flow-narrowed `(or-inf m1 m2 ...)` variant the mono pass builds on false branches).
[[nodiscard]] AlVal xa_norm_or_desc_p(auto c) {
  return (al_is_pair(c) && (al_eq(al_head(c), al_sym("or")) || al_eq(al_head(c), al_sym("or-inf"))));
}

/// Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
/// union containing it degrades to the unguarded `0` descriptor.
[[nodiscard]] AlVal xa_norm_or_trivial_p(auto c) {
  return (al_equal(c, int64_t{0}) || al_equal(c, "any") || al_equal(c, "bool"));
}

/// Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
/// nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
[[nodiscard]] AlVal xa_norm_or_add(auto c, auto acc) {
  if (al_truthy(xa_norm_or_desc_p(c))) {
    return xa_norm_or_add_list(al_tail(c), acc);
  } else if (al_is_pair(c) && al_eq(al_head(c), al_sym("opt"))) {
    return xa_norm_or_add(al_tail(c), al_cons(al_head(acc), true));
  } else if (al_is_str(c) && al_truthy(xa_typ_is_opt_p(c))) {
    return xa_norm_or_add(xa_typ_opt_inner(c), al_cons(al_head(acc), true));
  } else if (al_truthy(xa_air_h2l_bce_mem_p(c, al_head(acc)))) {
    return acc;
  } else {
    return al_cons(al_cons(c, al_head(acc)), al_tail(acc));
  }
}

/// Folds a member list into a deduplicated union accumulator.
[[nodiscard]] AlVal xa_norm_or_add_list(auto ms, auto acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    return xa_norm_or_add_list(al_tail(ms), xa_norm_or_add(al_head(ms), acc));
  }
}

/// Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
/// form for a single nullable member so existing guard emitters stay unchanged.
[[nodiscard]] AlVal xa_norm_or_fin(auto rs, auto optp) {
  if (al_is_null(rs)) {
    return int64_t{0};
  } else if (al_is_null(al_tail(rs)) && al_is_null(optp)) {
    return al_head(rs);
  } else if (al_is_null(al_tail(rs))) {
    const auto m = al_head(rs);
    if (al_equal(m, int64_t{1})) {
      return "opt:i64";
    } else if (al_is_str(m)) {
      return al_cat("opt:", m);
    } else {
      return al_cons(al_sym("opt"), m);
    }
  } else if (al_truthy(optp)) {
    return al_cons(al_sym("opt"), al_cons(al_sym("or"), rs));
  } else {
    return al_cons(al_sym("or"), rs);
  }
}

/// Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
/// otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
/// only marks the union nullable).
[[nodiscard]] AlVal xa_norm_or_members(auto ms, auto stbl, auto isstypes, auto tpset, auto allow_alltp, auto acc) {
  if (al_is_null(ms)) {
    return xa_norm_or_fin(al_reverse(al_head(acc)), al_tail(acc));
  } else if (al_is_null(al_head(ms))) {
    return xa_norm_or_members(
      al_tail(ms),
      stbl,
      isstypes,
      tpset,
      allow_alltp,
      al_cons(al_head(acc), true)
    );
  } else {
    const auto c = xa_norm_type_in(al_head(ms), stbl, isstypes, tpset, allow_alltp);
    if (al_truthy(xa_norm_or_trivial_p(c))) {
      return int64_t{0};
    } else {
      return xa_norm_or_members(
        al_tail(ms),
        stbl,
        isstypes,
        tpset,
        allow_alltp,
        xa_norm_or_add(c, acc)
      );
    }
  }
}

/// Normalizes a closed union type expression's member list to one runtime descriptor, rejecting a repeated
/// singleton symbol member first so an unreachable arm never reaches `case` exhaustiveness.
[[nodiscard]] AlVal xa_norm_or_type_in(auto ms, auto stbl, auto isstypes, auto tpset, auto allow_alltp) {
  [[maybe_unused]] const auto _d = xa_sym_chk_union_dups(ms);
  return xa_norm_or_members(ms, stbl, isstypes, tpset, allow_alltp, al_cons(nullptr, nullptr));
}

/// Tests whether a raw type is a bare symbol naming one of the enclosing header's own type parameters, which a
/// same-named newtype must not capture inside that header's scope.
[[nodiscard]] AlVal xa_norm_own_tparam_p(auto typ, auto tpset) {
  return (al_is_sym(typ) &&
    (!al_is_null(typ)) &&
    (!al_is_null(tpset)) &&
    (!(al_is_null(xa_sb_has_p(al_string_downcase(al_str(typ)), tpset)))));
}

/// Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars.
[[nodiscard]] AlVal xa_norm_type_in(auto typ, auto stbl, auto isstypes, auto tpset, auto allow_alltp) {
  const auto resolved = al_or(
    al_is_null(stbl),
    [&]() -> AlVal {
      return xa_norm_type_validate_loop(
        al_list(al_cons(typ, nullptr)),
        stbl,
        isstypes,
        tpset,
        allow_alltp
      );
    }
  );
  if (al_is_null(resolved) || al_is_null(typ)) {
    return int64_t{0};
  } else if (al_equal(typ, int64_t{0}) || al_equal(typ, int64_t{1})) {
    return typ;
  } else if (al_truthy(xa_nt_marker_p(typ))) {
    return xa_norm_type_in(al_nth(int64_t{1}, typ), stbl, isstypes, tpset, allow_alltp);
  } else if (al_truthy(xa_nt_ntu_p(typ)) || al_truthy(xa_nt_ntb_p(typ))) {
    return xa_norm_type_in(al_nth(int64_t{1}, typ), stbl, isstypes, tpset, allow_alltp);
  } else if ((!(al_is_null(xa_nt_code_of_raw(typ, stbl)))) &&
    al_is_null(xa_norm_own_tparam_p(typ, tpset))) {
    return xa_nt_norm_code(typ, stbl);
  } else if (al_truthy(xa_bor_type_p(typ))) {
    return xa_norm_type_in(xa_bor_erase(typ), stbl, isstypes, tpset, allow_alltp);
  } else if (!al_is_null(xa_vecn_parse(typ))) {
    const auto pr = xa_vecn_parse(typ);
    return xa_vecn_desc(
      al_nth(int64_t{0}, pr),
      xa_vecn_norm_len(pr, typ, stbl, isstypes, tpset, allow_alltp)
    );
  } else if (al_truthy(xa_rec_type_p(typ))) {
    [[maybe_unused]] const auto _l = xa_vlin_check_record_fields(xa_rec_raw_field_types(typ));
    return xa_rec_code(typ, al_list(stbl, isstypes, tpset, allow_alltp));
  } else if (al_truthy(xa_type_is_unique_p(typ))) {
    return xa_type_unique_base(typ);
  } else if (al_is_str(typ)) {
    if (al_equal(typ, "any")) {
      return int64_t{0};
    } else if (al_equal(typ, "i64") || al_equal(typ, "fixnum")) {
      return int64_t{1};
    } else if (al_equal(typ, "int")) {
      return "int";
    } else if (al_equal(typ, "num") || al_equal(typ, "number")) {
      return "num";
    } else {
      return typ;
    }
  } else if (al_is_sym(typ)) {
    const auto s = al_string_downcase(al_str(typ));
    if (((!al_is_null(tpset)) && (!(al_is_null(xa_sb_has_p(s, tpset))))) ||
      (al_truthy(allow_alltp) && al_truthy(xa_all_tparams_type_p(s, stbl, isstypes)))) {
      return int64_t{0};
    } else if (al_truthy(xa_num_prim_name_p(s)) &&
      ((!(al_is_null(xa_lookup_tdecl_info(s, stbl, isstypes)))) ||
        al_truthy(xa_tdecl_any_p(s, stbl)))) {
      return al_cat("struct:", s);
    } else {
      return xa_norm_sym_type(s);
    }
  } else if (al_is_pair(typ) && al_is_sym(al_head(typ))) {
    const auto hs = al_string_downcase(al_str(al_head(typ)));
    const auto td = xa_lookup_tdecl_info(hs, stbl, isstypes);
    if (al_truthy(xa_sym_type_quote_p(typ))) {
      return xa_sym_type_quote_norm(typ);
    } else if ((!al_is_null(td)) && (al_nth(int64_t{1}, td) > int64_t{0})) {
      return al_cat("struct:", hs);
    } else if (al_equal(hs, "vec")) {
      return "vec";
    } else if (al_equal(hs, "list")) {
      return "list";
    } else if (al_equal(hs, "pvec")) {
      return "pvec";
    } else if (al_equal(hs, "map")) {
      return "map";
    } else if (al_equal(hs, "pair")) {
      return "pair";
    } else if (al_equal(hs, "values")) {
      return int64_t{0};
    } else if (al_equal(hs, "fn")) {
      return "fn";
    } else if (al_equal(hs, "future")) {
      return "future";
    } else if (al_equal(hs, "pid")) {
      return "pid";
    } else if (al_equal(hs, "or")) {
      return xa_norm_or_type_in(al_tail(typ), stbl, isstypes, tpset, allow_alltp);
    } else if (al_equal(hs, "tuple")) {
      return al_cat("tup:", al_str(xa_list_len(al_tail(typ))));
    } else if (al_equal(hs, "?")) {
      return xa_norm_opt_type_in(al_nth(int64_t{1}, typ), stbl, isstypes, tpset, allow_alltp);
    } else if (al_equal(hs, "struct") && al_is_pair(al_tail(typ)) && al_is_sym(al_nth(int64_t{1}, typ))) {
      return al_cat("struct:", al_string_downcase(al_str(al_nth(int64_t{1}, typ))));
    } else {
      return al_cat("struct:", hs);
    }
  } else {
    return int64_t{0};
  }
}

/// Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`.
[[nodiscard]] AlVal xa_norm_sym_type(auto s) {
  if (al_equal(s, "any") || al_equal(s, "t") || al_equal(s, "nil")) {
    return int64_t{0};
  } else if (al_equal(s, "i64") || al_equal(s, "fixnum")) {
    return int64_t{1};
  } else if (al_equal(s, "int")) {
    return "int";
  } else if (al_equal(s, "num") || al_equal(s, "number")) {
    return "num";
  } else if (al_equal(s, "f64") || al_equal(s, "float")) {
    return "f64";
  } else if (al_equal(s, "bool") || al_equal(s, "boolean")) {
    return "bool";
  } else if (al_equal(s, "str") || al_equal(s, "string")) {
    return "str";
  } else if (al_equal(s, "sym") || al_equal(s, "symbol")) {
    return "sym";
  } else if (al_equal(s, "slice")) {
    return "slice";
  } else if (al_equal(s, "strbuf")) {
    return "strbuf";
  } else if (al_equal(s, "ext-bytes")) {
    return "ext-bytes";
  } else if (al_equal(s, "mut-bytes")) {
    return "mut-bytes";
  } else if (al_equal(s, "f64-vec") ||
    al_equal(s, "i64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec")) {
    return s;
  } else if (al_equal(s, "vec") || al_equal(s, "vector")) {
    return "vec";
  } else if (al_equal(s, "pvec")) {
    return "pvec";
  } else if (al_equal(s, "map")) {
    return "map";
  } else if (al_equal(s, "pid")) {
    return "pid";
  } else if (al_equal(s, "pair")) {
    return "pair";
  } else if (al_equal(s, "list")) {
    return "list";
  } else if (al_equal(s, "fn") || al_equal(s, "function")) {
    return "fn";
  } else if (al_equal(s, "future")) {
    return "future";
  } else {
    return al_cat("struct:", s);
  }
}

/// Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages.
[[nodiscard]] AlVal xa_typ_name(auto typ) {
  if (al_equal(typ, int64_t{0})) {
    return "any";
  } else if (al_equal(typ, int64_t{1})) {
    return "i64";
  } else if (al_equal(typ, "i64b")) {
    return "int";
  } else if (al_truthy(xa_nt_code_p(typ))) {
    return xa_nt_code_name(typ);
  } else if (al_is_str(typ)) {
    if (al_truthy(xa_sym_lit_p(typ))) {
      return xa_sym_disp(typ);
    } else {
      return typ;
    }
  } else if (al_is_pair(typ)) {
    return xa_typ_desc_name(typ);
  } else {
    return "any";
  }
}

/// Formats a compound runtime type descriptor (`(or m ...)`, `(or-inf m ...)`, `(opt . inner)`) for diagnostics.
[[nodiscard]] AlVal xa_typ_desc_name(auto typ) {
  if (al_eq(al_head(typ), al_sym("or")) || al_eq(al_head(typ), al_sym("or-inf"))) {
    return al_cat("(or", al_cat(xa_typ_name_join(al_tail(typ), ""), ")"));
  } else if (al_eq(al_head(typ), al_sym("opt"))) {
    return al_cat("(? ", al_cat(xa_typ_name(al_tail(typ)), ")"));
  } else {
    return "any";
  }
}

/// Appends space-separated displayable names of every union member onto `acc`.
[[nodiscard]] AlVal xa_typ_name_join(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xa_typ_name_join(al_tail(xs), al_cat(acc, al_cat(" ", xa_typ_name(al_head(xs)))));
  }
}

/// Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`).
[[nodiscard]] AlVal xa_typ_is_struct_p(auto tp) {
  return (al_is_str(tp) &&
    (al_len(tp) >= int64_t{7}) &&
    al_equal(al_sub(tp, int64_t{0}, int64_t{7}), "struct:"));
}

/// Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`).
[[nodiscard]] AlVal xa_typ_is_opt_p(auto tp) {
  return (al_is_str(tp) &&
    (al_len(tp) >= int64_t{4}) &&
    al_equal(al_sub(tp, int64_t{0}, int64_t{4}), "opt:"));
}

/// Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`).
[[nodiscard]] AlVal xa_typ_opt_inner(auto tp) {
  const auto s = al_sub(tp, int64_t{4}, al_len(tp));
  if (al_equal(s, "i64")) {
    return int64_t{1};
  } else {
    return s;
  }
}

/// Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`).
[[nodiscard]] AlVal xa_typ_is_tup_p(auto tp) {
  return (al_is_str(tp) &&
    (al_len(tp) >= int64_t{4}) &&
    al_equal(al_sub(tp, int64_t{0}, int64_t{4}), "tup:"));
}

/// Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
/// hold one way only; signed 62..64-bit integer literals (`"i64b"`) widen to `i64`, `int`, and `num` (matching
/// the `allowbig` codegen path) without matching non-numeric types or nominal newtypes.
[[nodiscard]] AlVal xa_typ_num_widen_ok_p(auto t1, auto t2) {
  if (al_equal(t2, "num")) {
    return (al_equal(t1, int64_t{1}) ||
      al_equal(t1, "i64b") ||
      al_equal(t1, "int") ||
      al_equal(t1, "f64") ||
      al_equal(t1, "num"));
  } else if (al_equal(t2, "int")) {
    return (al_equal(t1, int64_t{1}) || al_equal(t1, "i64b") || al_equal(t1, "int"));
  } else if (al_equal(t2, int64_t{1})) {
    return al_equal(t1, "i64b");
  } else {
    return nullptr;
  }
}

/// Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate.
[[nodiscard]] AlVal xa_typ_compat_core_p(auto t1, auto t2) {
  if (al_equal(t1, int64_t{0}) || al_equal(t2, int64_t{0})) {
    return true;
  } else if (al_equal(t1, t2)) {
    return true;
  } else if (al_truthy(xa_typ_num_widen_ok_p(t1, t2))) {
    return true;
  } else if (al_truthy(xa_sym_widen_ok_p(t1, t2))) {
    return true;
  } else if (al_truthy(xa_typ_rec_code_p(t1)) || al_truthy(xa_typ_rec_code_p(t2))) {
    return al_and(xa_typ_map_like_p(t1), [&]() -> AlVal { return xa_typ_map_like_p(t2); });
  } else if (al_truthy(xa_typ_is_vecn_p(t1)) || al_truthy(xa_typ_is_vecn_p(t2))) {
    return xa_typ_vecn_compat_p(t1, t2);
  } else if (al_truthy(xa_typ_is_struct_p(t1)) && al_equal(t2, "vec")) {
    return true;
  } else if (al_truthy(xa_typ_is_tup_p(t1)) && al_equal(t2, "vec")) {
    return true;
  } else if (al_equal(t1, "vec") && al_truthy(xa_typ_is_tup_p(t2))) {
    return true;
  } else {
    return ((al_equal(t1, "list") && al_equal(t2, "pair")) ||
      (al_equal(t1, "pair") && al_equal(t2, "list")));
  }
}

/// Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
/// types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
/// descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
[[nodiscard]] AlVal xa_typ_compat_p(auto t1, auto t2) {
  if (al_equal(t1, int64_t{0}) || al_equal(t2, int64_t{0})) {
    return true;
  } else if (al_equal(t1, "nil") && al_truthy(xa_norm_or_desc_p(t2))) {
    return xa_typ_nil_ok_some_p(al_tail(t2));
  } else if (al_truthy(xa_norm_or_desc_p(t2))) {
    return xa_typ_compat_into_some_p(al_tail(t2), t1);
  } else if (al_truthy(xa_norm_or_desc_p(t1))) {
    return xa_typ_compat_some_p(al_tail(t1), t2);
  } else if (al_is_pair(t2) && al_eq(al_head(t2), al_sym("opt"))) {
    return al_or(al_equal(t1, "nil"), [&]() -> AlVal { return xa_typ_compat_p(t1, al_tail(t2)); });
  } else if (al_is_pair(t1) && al_eq(al_head(t1), al_sym("opt"))) {
    return xa_typ_compat_p(al_tail(t1), t2);
  } else if (al_equal(t1, "nil")) {
    return al_or(
      al_equal(t2, "nil"),
      [&]() -> AlVal {
        return al_or(
          al_equal(t2, "bool"),
          [&]() -> AlVal {
            return al_or(al_equal(t2, "list"), [&]() -> AlVal { return xa_typ_is_opt_p(t2); });
          }
        );
      }
    );
  } else if (al_equal(t2, "nil")) {
    return nullptr;
  } else if (al_equal(t1, t2)) {
    return true;
  } else if (al_truthy(xa_typ_is_opt_p(t1)) || al_truthy(xa_typ_is_opt_p(t2))) {
    return xa_typ_compat_core_p(
      al_if(al_truthy(xa_typ_is_opt_p(t1)), [&]() { return xa_typ_opt_inner(t1); }, [&]() { return t1; }),
      al_if(al_truthy(xa_typ_is_opt_p(t2)), [&]() { return xa_typ_opt_inner(t2); }, [&]() { return t2; })
    );
  } else {
    return xa_typ_compat_core_p(t1, t2);
  }
}

/// Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare.
[[nodiscard]] AlVal xa_typ_struct_rec(auto sname, auto mod) {
  const auto tt = xa_cmod_typtbl(mod);
  if (al_is_null(tt)) {
    return nullptr;
  } else {
    const auto st = al_head(al_tail(tt));
    if (al_is_null(st)) {
      return nullptr;
    } else {
      const auto hit = xa_sb_get_val(sname, st);
      if (!al_is_null(hit)) {
        return hit;
      } else if ((al_len(sname) >= int64_t{7}) &&
        al_equal(al_sub(sname, int64_t{0}, int64_t{7}), "struct:")) {
        return nullptr;
      } else {
        return xa_sb_get_val(al_cat("struct:", al_string_downcase(sname)), st);
      }
    }
  }
}

/// Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`.
[[nodiscard]] AlVal xa_typ_data_rec(auto dname, auto mod) {
  const auto tt = xa_cmod_typtbl(mod);
  if (al_is_null(tt)) {
    return nullptr;
  } else {
    const auto st = al_head(al_tail(tt));
    if (al_is_null(st)) {
      return nullptr;
    } else {
      const auto low = al_string_downcase(dname);
      const auto key = [&]() -> AlVal {
        if ((al_len(low) >= int64_t{5}) && al_equal(al_sub(low, int64_t{0}, int64_t{5}), "data:")) {
          return low;
        } else if ((al_len(low) >= int64_t{7}) && al_equal(al_sub(low, int64_t{0}, int64_t{7}), "struct:")) {
          return al_cat("data:", al_sub(low, int64_t{7}, al_len(low)));
        } else {
          return al_cat("data:", low);
        }
      }();
      return xa_sb_get_val(key, st);
    }
  }
}

/// Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records.
[[nodiscard]] AlVal xa_typ_struct_nf(auto sname, auto mod) {
  const auto rec = xa_typ_struct_rec(sname, mod);
  if (al_is_null(rec)) {
    return nullptr;
  } else if (al_head(rec) < int64_t{0}) {
    return nullptr;
  } else {
    return al_head(rec);
  }
}

/// Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout.
[[nodiscard]] AlVal xa_typ_all_f64_fields_loop(auto ftypes, auto cnt) {
  if (al_is_null(ftypes)) {
    return ((cnt > int64_t{0}) && (cnt <= int64_t{6}));
  } else if (al_equal(al_head(ftypes), "f64") ||
    (al_truthy(xa_nt_code_p(al_head(ftypes))) && al_equal(xa_nt_code_cls(al_head(ftypes)), "f"))) {
    if (cnt >= int64_t{6}) {
      return nullptr;
    } else {
      return xa_typ_all_f64_fields_loop(al_tail(ftypes), (cnt + int64_t{1}));
    }
  } else {
    return nullptr;
  }
}

/// Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields).
[[nodiscard]] AlVal xa_typ_all_f64_fields_p(auto ftypes) {
  return xa_typ_all_f64_fields_loop(ftypes, int64_t{0});
}

/// Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed).
[[nodiscard]] AlVal xa_typ_stypes_generic_p(auto sname, auto stypes) {
  if (al_is_null(al_is_str(sname)) || al_is_null(stypes)) {
    return nullptr;
  } else {
    const auto base = [&]() -> AlVal {
      if ((al_len(sname) >= int64_t{7}) &&
        al_equal(al_sub(sname, int64_t{0}, int64_t{7}), "struct:")) {
        return al_sub(sname, int64_t{7}, al_len(sname));
      } else {
        return al_string_downcase(sname);
      }
    }();
    const auto hit = xa_sb_get_val(al_cat(" ?typmeta:", base), stypes);
    return ((!al_is_null(hit)) && (al_head(hit) > int64_t{0}));
  }
}

/// Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering.
[[nodiscard]] AlVal xa_typ_struct_generic_p(auto sname, auto mod) {
  const auto tt = xa_cmod_typtbl(mod);
  if (al_is_null(tt)) {
    return nullptr;
  } else {
    return xa_typ_stypes_generic_p(sname, al_head(al_tail(tt)));
  }
}

/// Reports whether a non-generic struct uses the unboxed raw-f64 struct representation.
[[nodiscard]] AlVal xa_typ_struct_all_f64_p(auto st, auto mod) {
  if (al_is_null(al_is_str(st)) || al_truthy(xa_typ_struct_generic_p(st, mod))) {
    return nullptr;
  } else {
    const auto rec = xa_typ_struct_rec(st, mod);
    if (al_is_null(rec)) {
      return nullptr;
    } else if (al_head(rec) < int64_t{0}) {
      return nullptr;
    } else {
      return xa_typ_all_f64_fields_p(al_tail(rec));
    }
  }
}

/// Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout.
[[nodiscard]] AlVal xa_typ_all_i64_fields_loop(auto ftypes, auto cnt) {
  if (al_is_null(ftypes)) {
    return ((cnt > int64_t{0}) && (cnt <= int64_t{6}));
  } else if (al_equal(al_head(ftypes), int64_t{1}) ||
    al_equal(al_head(ftypes), "i64") ||
    (al_truthy(xa_nt_code_p(al_head(ftypes))) && al_equal(xa_nt_code_cls(al_head(ftypes)), "i"))) {
    if (cnt >= int64_t{6}) {
      return nullptr;
    } else {
      return xa_typ_all_i64_fields_loop(al_tail(ftypes), (cnt + int64_t{1}));
    }
  } else {
    return nullptr;
  }
}

/// Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields).
[[nodiscard]] AlVal xa_typ_all_i64_fields_p(auto ftypes) {
  return xa_typ_all_i64_fields_loop(ftypes, int64_t{0});
}

/// Reports whether a non-generic struct uses the unboxed raw-i64 struct representation.
[[nodiscard]] AlVal xa_typ_struct_all_i64_p(auto st, auto mod) {
  if (al_is_null(al_is_str(st)) || al_truthy(xa_typ_struct_generic_p(st, mod))) {
    return nullptr;
  } else {
    const auto rec = xa_typ_struct_rec(st, mod);
    if (al_is_null(rec)) {
      return nullptr;
    } else if (al_head(rec) < int64_t{0}) {
      return nullptr;
    } else {
      return xa_typ_all_i64_fields_p(al_tail(rec));
    }
  }
}

/// Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity.
[[nodiscard]] AlVal xa_typ_builtin_ret_fix(auto hname, auto argc) {
  if (al_equal(argc, int64_t{0})) {
    if (al_equal(hname, "ffi-null-ptr") || al_equal(hname, "sys-wall-seconds")) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{1})) {
    if (al_truthy(xa_str_in(
      hname,
      "fx-",
      "string-length",
      "char-code",
      "length",
      "vec-len",
      "len",
      "map-len",
      "pvec-len",
      "slice-len",
      "f64-vec-len",
      "i64-vec-len",
      "f32-vec-len",
      "i32-vec-len",
      "u8-vec-len",
      "u8-vec-sum",
      "strbuf-len",
      "ffi-alloc-buf",
      "ffi-secret-alloc",
      "ffi-handle-new",
      "ffi-handle-poison",
      "ffi-handle-free",
      "ffi-handle-valid-p",
      "ext-bytes-len",
      "mut-bytes-len",
      "i64-popcnt",
      "i64-ctz",
      "i64-clz"
    ))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{2})) {
    if (al_truthy(xa_word_pure2_p(hname)) ||
      al_truthy(xa_str_in(
        hname,
        "fx-",
        "fx+",
        "fx*",
        "fx/",
        "fxmod",
        "fxand",
        "fxor",
        "fxxor",
        "fxshl",
        "fxshr",
        "char-code-at",
        "byte",
        "bytes-skip-ws",
        "bytes-scan-atom",
        "bytes-find-html-special",
        "slice-ref",
        "i32-vec-ref",
        "u8-vec-ref",
        "i64-vec-count-distinct-sel",
        "ffi-ptr-add",
        "ffi-read-i64",
        "ffi-read-i64-fx",
        "ffi-read-i32",
        "ffi-read-u32",
        "ffi-read-u32-be",
        "ffi-read-u8",
        "ffi-crc32c",
        "ffi-zeroize!",
        "ffi-handle-set",
        "ffi-handle-put",
        "ext-bytes-u8-at",
        "ext-bytes-u16-at",
        "ext-bytes-u32-at",
        "mut-bytes-u8-at",
        "mut-bytes-u16-at",
        "mut-bytes-u32-at"
      ))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{3})) {
    if (al_truthy(xa_str_in(
      hname,
      "string-find",
      "bytes-find-byte",
      "bytes-crc32c",
      "u8-vec-find",
      "ffi-write-bytes",
      "adler32-combine",
      "bytes-find-json-special",
      "bytes-skip-json-ws",
      "ffi-find-json-special",
      "ffi-skip-json-ws",
      "sys-fd-read-ptr",
      "sys-fd-read-exact-ptr",
      "sys-fd-write-ptr",
      "ffi-memcpy",
      "ffi-memset",
      "ffi-write-f64-vec",
      "ffi-write-i64-vec",
      "ffi-write-i32-vec"
    ))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{4})) {
    if (al_truthy(xa_str_in(
      hname,
      "bytes-find-byte-in",
      "sys-fd-write-bytes",
      "crc32c-u8-vec",
      "crc32c-str",
      "crc32-ieee-u8-vec",
      "crc32-ieee-str",
      "adler32-update",
      "ffi-write-leb128",
      "ffi-write-zigzag",
      "ffi-write-i64-dec",
      "ffi-find-byte",
      "ext-bytes-crc32c",
      "ext-bytes-cmp-str-range"
    ))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{5}) &&
    al_truthy(xa_str_in(
      hname,
      "ffi-copy-at",
      "ffi-parse-i64-to",
      "ffi-parse-f64-to",
      "ffi-read-leb128-to",
      "ffi-read-zigzag-to",
      "ffi-read-zigzag-array",
      "ffi-write-zigzag-from",
      "ffi-write-zigzag-array"
    ))) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{6}) && al_equal(hname, "ffi-scan-copy-json-str")) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
[[nodiscard]] AlVal xa_typ_builtin_ret_bool(auto hname, auto argc) {
  if (al_equal(argc, int64_t{3}) &&
    al_truthy(xa_str_in(hname, "bytes-span-eq", "ffi-span-eq", "ext-bytes-eq-str-at"))) {
    return "bool";
  } else if (al_equal(argc, int64_t{5}) &&
    al_truthy(xa_str_in(hname, "ffi-memeq", "ext-bytes-f32-certify-slab"))) {
    return "bool";
  } else if (al_equal(argc, int64_t{1})) {
    if (al_truthy(xa_str_in(
      hname,
      "null",
      "not",
      "pairp",
      "numberp",
      "integerp",
      "fixnump",
      "stringp",
      "symbolp",
      "vecp",
      "pvecp",
      "mapp",
      "pidp",
      "slicep",
      "f64p",
      "i64-vecp",
      "f64-vecp",
      "f32-vecp",
      "i32-vecp",
      "u8-vecp",
      "strbufp",
      "ext-bytes-p",
      "mut-bytes-p",
      "functionp",
      "futurep",
      "unix-close",
      "ffi-ptr-null?",
      "shm-ring-close",
      "secret-slot-live-p"
    ))) {
      return "bool";
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{2})) {
    if (al_truthy(xa_str_in(
      hname,
      "eq",
      "equal",
      "map-has",
      "has",
      "slice-eq",
      "ext-bytes-eq",
      "unix-write",
      "fx<",
      "fx>",
      "fx<=",
      "fx>=",
      "fx=",
      "f64<",
      "f64>",
      "f64=",
      "<",
      ">",
      "<=",
      ">=",
      "="
    ))) {
      return "bool";
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{5}) && al_equal(hname, "u8-vec-eq-range")) {
    return "bool";
  } else {
    return int64_t{0};
  }
}

/// Builtin gradual-type return table partition for string (`"str"`) primitives by arity.
[[nodiscard]] AlVal xa_typ_builtin_ret_str(auto hname, auto argc) {
  if (al_truthy(xa_str_in(hname, "string-append", "cat"))) {
    return "str";
  } else if (al_equal(argc, int64_t{1})) {
    if (al_truthy(xa_str_in(
      hname,
      "string-downcase",
      "number-to-string",
      "sha256",
      "symbol-to-string",
      "slice-to-string",
      "f64->str",
      "bytes-concat",
      "str",
      "mmap-file",
      "strbuf-to-str"
    ))) {
      return "str";
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{2})) {
    if (al_truthy(xa_str_in(hname, "hmac-sha256", "string-ref", "ffi-read-str"))) {
      return "str";
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{3})) {
    if (al_truthy(xa_str_in(hname, "substring", "sub", "bytes-from-tvec", "ext-bytes-to-str"))) {
      return "str";
    } else {
      return int64_t{0};
    }
  } else {
    return int64_t{0};
  }
}

/// Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops.
[[nodiscard]] AlVal xa_typ_builtin_ret(auto hname, auto argc) {
  const auto fx = xa_typ_builtin_ret_fix(hname, argc);
  if (!(al_equal(fx, int64_t{0}))) {
    return fx;
  } else {
    const auto bl = xa_typ_builtin_ret_bool(hname, argc);
    if (!(al_equal(bl, int64_t{0}))) {
      return bl;
    } else {
      const auto sr = xa_typ_builtin_ret_str(hname, argc);
      if (!(al_equal(sr, int64_t{0}))) {
        return sr;
      } else if ((al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(
            hname,
            "ffi-read-u64-be",
            "ext-bytes-i64-at",
            "ext-bytes-u64-at",
            "mut-bytes-i64-at"
          ))) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "ffi-xxh64"))) {
        return "int";
      } else if ((al_equal(argc, int64_t{1}) &&
          al_truthy(xa_str_in(hname, "ext-bytes-from-str", "ffi-ext-bytes-wrap"))) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "ext-bytes-slice"))) {
        return "ext-bytes";
      } else if ((al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(
            hname,
            "mut-bytes-set-u8!",
            "mut-bytes-set-u16!",
            "mut-bytes-set-u32!",
            "mut-bytes-set-i64!"
          ))) ||
        (al_equal(argc, int64_t{4}) && al_equal(hname, "mut-bytes-fill!")) ||
        (al_equal(argc, int64_t{5}) && al_equal(hname, "mut-bytes-copy-from!")) ||
        (al_equal(argc, int64_t{6}) && al_equal(hname, "mut-bytes-swizzle4!")) ||
        (al_equal(argc, int64_t{9}) &&
          al_truthy(xa_str_in(
            hname,
            "mut-bytes-color-conv!",
            "mut-bytes-png-unfilter-row!",
            "mut-bytes-yuv420-to-rgba!"
          )))) {
        return "mut-bytes";
      } else if ((al_equal(argc, int64_t{1}) && al_truthy(xa_str_in(hname, "strbuf-new", "strbuf-clear!"))) ||
        al_truthy(xa_strbuf_update_p(hname, argc))) {
        return "strbuf";
      } else if ((al_equal(argc, int64_t{1}) &&
          al_truthy(xa_str_in(
            hname,
            "f64",
            "f64sqrt",
            "f64-floor",
            "f64-ceil",
            "f64-trunc",
            "f64-vec-sum",
            "f32-vec-sum"
          ))) ||
        (al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(
            hname,
            "f64+",
            "f64-",
            "f64*",
            "f64/",
            "f64-vec-ref",
            "f64-vec-dot",
            "f32-vec-ref",
            "f32-vec-dot",
            "ffi-read-f64",
            "ffi-read-f32"
          ))) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(hname, "ffi-f64-dot-ptr", "f64-vec-dot-sel"))) ||
        (al_equal(argc, int64_t{4}) &&
          al_truthy(xa_str_in(hname, "f64-vec-mask-dot", "ext-bytes-f32-dot-at", "ext-bytes-f32-l2-at"))) ||
        (al_equal(argc, int64_t{5}) && al_equal(hname, "f32-vec-dot-at"))) {
        return "f64";
      } else if ((al_equal(argc, int64_t{1}) && al_equal(hname, "f64-vec-from-list")) ||
        (al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) ||
        (al_equal(argc, int64_t{2}) && al_equal(hname, "ffi-read-f64-vec")) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(
            hname,
            "f64-vec-axpy",
            "f64-vec-set",
            "f64-vec-mul-add1",
            "ffi-read-f64-vec-into!",
            "fd-mmap-read-f64-vec",
            "bytes-to-f64-vec"
          ))) ||
        (al_equal(argc, int64_t{5}) && al_equal(hname, "f64-vec-scatter-add")) ||
        (al_equal(argc, int64_t{8}) && al_equal(hname, "f32-vec-dot-batch")) ||
        (al_equal(argc, int64_t{9}) && al_equal(hname, "ext-bytes-f32-dot-batch")) ||
        (al_equal(argc, int64_t{7}) &&
          al_truthy(xa_str_in(hname, "f32-vec-dot-rows", "f64-beam-merge"))) ||
        (al_equal(argc, int64_t{10}) &&
          al_truthy(xa_str_in(hname, "f32-beam-step", "f32-beam-search"))) ||
        (al_equal(argc, int64_t{6}) &&
          al_truthy(xa_str_in(hname, "u8-vec-hamming-rows", "u8-vec-adc-rows"))) ||
        (al_equal(argc, int64_t{4}) &&
          al_truthy(xa_str_in(hname, "f64-beam-reset", "ext-bytes-f32-beam-search"))) ||
        (al_equal(argc, int64_t{2}) && al_equal(hname, "f64-beam-pop")) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "f64-beam-sort"))) {
        return "f64-vec";
      } else if ((al_equal(argc, int64_t{1}) && al_equal(hname, "f32-vec-from-list")) ||
        (al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale"))) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(hname, "f32-vec-set", "fd-mmap-read-f32-vec", "bytes-to-f32-vec")))) {
        return "f32-vec";
      } else if ((al_equal(argc, int64_t{2}) && al_equal(hname, "i64-vec-make")) ||
        (al_equal(argc, int64_t{1}) && al_equal(hname, "i64-vec-from-list")) ||
        (al_equal(argc, int64_t{2}) && al_equal(hname, "ffi-read-i64-vec")) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(hname, "i64-vec-set", "fd-mmap-read-i64-vec", "bytes-to-i64-vec"))) ||
        (al_equal(argc, int64_t{4}) &&
          al_truthy(xa_str_in(hname, "i32-vec-hist", "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"))) ||
        (al_equal(argc, int64_t{7}) && al_equal(hname, "i64-vec-jpeg-fdct8x8"))) {
        return "i64-vec";
      } else if ((al_equal(argc, int64_t{1}) && al_equal(hname, "i32-vec-from-list")) ||
        (al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(hname, "i32-vec-make", "i32-vec-add", "ffi-read-i32-vec"))) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(
            hname,
            "i32-vec-set",
            "ffi-read-i32-vec-into!",
            "fd-mmap-read-i32-vec",
            "bytes-to-i32-vec"
          ))) ||
        (al_equal(argc, int64_t{4}) && al_equal(hname, "i32-vec-filter-sel")) ||
        (al_equal(argc, int64_t{5}) &&
          al_truthy(xa_str_in(hname, "i32-vec-filter-range", "f64-vec-filter-sel", "i32-vec-jpeg-idct8x8"))) ||
        (al_equal(argc, int64_t{6}) && al_equal(hname, "i32-vec-vp8l-xform")) ||
        (al_equal(argc, int64_t{7}) &&
          al_truthy(xa_str_in(hname, "i32-vec-pack-cond", "i32-vec-argon2-fill-block"))) ||
        (al_equal(argc, int64_t{8}) && al_equal(hname, "u8-vec-resample-h")) ||
        (al_equal(argc, int64_t{10}) && al_equal(hname, "f32-vec-rng-select"))) {
        return "i32-vec";
      } else if ((al_equal(argc, int64_t{1}) && al_equal(hname, "u8-vec-from-list")) ||
        (al_equal(argc, int64_t{2}) &&
          al_truthy(xa_str_in(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"))) ||
        (al_equal(argc, int64_t{3}) &&
          al_truthy(xa_str_in(
            hname,
            "u8-vec-set",
            "u8-vec-set-u16",
            "u8-vec-set-u32",
            "u8-vec-set-u56",
            "ffi-read-bytes-into!",
            "fd-mmap-read-u8"
          ))) ||
        (al_equal(argc, int64_t{4}) && al_equal(hname, "u8-vec-fill")) ||
        (al_equal(argc, int64_t{5}) &&
          al_truthy(xa_str_in(hname, "i32-vec-mask-range", "u8-vec-copy-str-2d", "u8-vec-copy"))) ||
        (al_equal(argc, int64_t{6}) &&
          al_truthy(xa_str_in(
            hname,
            "f64-vec-mask-filter",
            "u8-vec-lut256",
            "u8-vec-swizzle4",
            "u8-vec-vp8-lpf"
          ))) ||
        (al_equal(argc, int64_t{7}) &&
          al_truthy(xa_str_in(hname, "u8-vec-deinterleave", "u8-vec-interleave"))) ||
        (al_equal(argc, int64_t{8}) &&
          al_truthy(xa_str_in(
            hname,
            "u8-vec-blit-2d",
            "u8-vec-byte-op",
            "u8-vec-macc-u8",
            "u8-vec-resample-v16"
          ))) ||
        (al_equal(argc, int64_t{9}) && al_equal(hname, "u8-vec-png-unfilter-row"))) {
        return "u8-vec";
      } else if (al_equal(argc, int64_t{2}) && al_equal(hname, "ffi-read-cstr")) {
        return "opt:str";
      } else if (al_equal(argc, int64_t{1}) &&
        al_truthy(xa_str_in(hname, "string-to-symbol", "slice-to-symbol", "sym"))) {
        return "sym";
      } else if (al_equal(argc, int64_t{3}) && al_equal(hname, "slice")) {
        return "slice";
      } else if ((al_equal(argc, int64_t{0}) && al_equal(hname, "make-map")) ||
        (al_equal(argc, int64_t{1}) && al_equal(hname, "map-from-pairs")) ||
        (al_equal(argc, int64_t{2}) && al_truthy(xa_str_in(hname, "map-del", "del", "map-merge"))) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "map-put"))) {
        return "map";
      } else if ((al_equal(argc, int64_t{0}) && al_equal(hname, "pvec-empty")) ||
        (al_equal(argc, int64_t{2}) && al_equal(hname, "pvec-push")) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "pvec-set"))) {
        return "pvec";
      } else if (al_truthy(xa_str_in(
          hname,
          "vec",
          "__xa_par_vec",
          "xa-jit-sandbox",
          "xa-jit-sandbox-stats",
          "xa-jit-sandbox-isolated"
        )) ||
        (al_equal(argc, int64_t{1}) && al_equal(hname, "try-parse-lisp")) ||
        (al_equal(argc, int64_t{2}) && al_equal(hname, "pmap-vec")) ||
        (al_equal(argc, int64_t{1}) && al_equal(hname, "__xa_par_run")) ||
        (al_equal(argc, int64_t{3}) && al_equal(hname, "vec-set"))) {
        return "vec";
      } else if ((al_equal(argc, int64_t{0}) && al_equal(hname, "self")) ||
        (al_equal(argc, int64_t{2}) && al_truthy(xa_str_in(hname, "spawn", "make-pid")))) {
        return "pid";
      } else {
        return xa_word_ret_type(hname, argc);
      }
    }
  }
}

