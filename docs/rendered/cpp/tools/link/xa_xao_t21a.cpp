// [Alien pure view (cpp) | 43 fns, 0 structs | 4 effectful]
// effects: pmap=2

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
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
}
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
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }

/// True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string.
// local
[[nodiscard]] bool xal_t21a_tparams_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (!al_is_pair(xs)) {
    return false;
  } else if (al_truthy(xal_t15_name_p(al_head(xs))) &&
    al_equal(al_head(xs), al_string_downcase(al_head(xs)))) {
    return xal_t21a_tparams_p(al_tail(xs));
  } else {
    return false;
  }
}

/// True when a raw base type slot is a non-boolean symbol or a non-empty proper list.
// local
[[nodiscard]] bool xal_t21a_raw_type_p(auto x) {
  return ((al_is_sym(x) && (!al_is_null(x)) && (!(al_eq(x, true)))) ||
    (al_is_pair(x) && al_truthy(xal_xif_proper_list_p(x))));
}

/// Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes.
// local
[[nodiscard]] bool xal_t21a_clean_p(std::vector<AlVal> stk, int64_t n) {
  if (al_list_empty(stk)) {
    return true;
  } else if (n > int64_t{4096}) {
    return false;
  } else if (al_is_pair(al_head(stk))) {
    if (al_truthy(xal_xif_proper_list_p(al_head(stk)))) {
      return xal_t21a_clean_p(al_append(al_head(stk), al_tail(stk)), al_fx_add(n, int64_t{1}));
    } else {
      return false;
    }
  } else if (al_is_sym(al_head(stk)) &&
    (!al_is_null(al_head(stk))) &&
    al_truthy([&]() -> AlVal {
      const auto s = al_string_downcase(al_str(al_head(stk)));
      return ((al_len(s) >= int64_t{5}) && al_equal(al_sub(s, int64_t{0}, int64_t{5}), "__xa_"));
    }())) {
    return false;
  } else {
    return xal_t21a_clean_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  }
}

/// Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record.
[[nodiscard]] bool xal_t21a_meta_p(std::string m, auto f) {
  return (al_string_eq_at(m, int64_t{0}, "(__xa_newtype_meta ") &&
    (xal_list_len(f) == int64_t{7}) &&
    al_truthy([&]() -> AlVal {
      const auto nm = al_nth(int64_t{1}, f);
      const auto ntp = al_nth(int64_t{2}, f);
      const auto tps = al_nth(int64_t{3}, f);
      const auto base = al_nth(int64_t{4}, f);
      const auto fld = al_nth(int64_t{5}, f);
      const auto preds = al_nth(int64_t{6}, f);
      return al_and(
        xal_t15_name_p(nm),
        [&]() -> AlVal {
          return al_and(
            al_equal(nm, al_string_downcase(nm)),
            [&]() -> AlVal {
              return al_and(
                al_is_int(ntp),
                [&]() -> AlVal {
                  return al_and(
                    (!al_is_f64(ntp)),
                    [&]() -> AlVal {
                      return al_and(
                        (ntp >= int64_t{0}),
                        [&]() -> AlVal {
                          return al_and(
                            xal_xif_proper_list_p(tps),
                            [&]() -> AlVal {
                              return al_and(
                                (xal_list_len(tps) == ntp),
                                [&]() -> AlVal {
                                  return al_and(
                                    xal_t21a_tparams_p(tps),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xal_t21a_raw_type_p(base),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xal_t21a_clean_p(std::vector<AlVal>{base}, int64_t{0}),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xal_t15_name_p(fld),
                                                [&]() -> AlVal {
                                                  return al_or(
                                                    al_is_null(preds),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_is_pair(preds),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xal_xif_proper_list_p(preds),
                                                            [&]() -> AlVal {
                                                              return xal_t21a_clean_p(std::vector<AlVal>{preds}, int64_t{0});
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
    }()));
}

/// Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable.
[[nodiscard]] AlVal xal_t21a_dup_key(std::string m) {
  const auto nm = xal_xif_meta_name(m);
  if (al_is_null(nm)) {
    return nullptr;
  } else {
    return al_cons("nt", nm);
  }
}

/// Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
/// Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
/// `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
[[nodiscard]] std::pair<AlVal, std::unordered_map<std::string, AlVal>> xal_t21a_dup_step(std::string m, auto kn, int64_t idx, XalStrlist paths, std::unordered_map<std::string, AlVal> seen) {
  const auto kind = al_head(kn);
  const auto nm = al_tail(kn);
  const auto key = al_cat(kind, ":", nm);
  const auto prev = al_get(seen, key);
  if (al_equal(kind, "nt")) {
    const auto tprev = al_get(seen, al_cat("typ:", nm));
    if ((!al_is_null(tprev)) && (!(tprev == idx))) {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{al_cat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", al_nth(tprev, paths), " and ", al_nth(idx, paths), ")"), seen};
    } else if (al_is_null(prev)) {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{nullptr, al_put(seen, key, al_cons(idx, m))};
    } else if (al_equal(al_tail(prev), m)) {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{nullptr, seen};
    } else {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{al_cat("Link error: cross-unit newtype mismatch: ", nm, " (defined differently in ", al_nth(al_head(prev), paths), " and ", al_nth(idx, paths), ")"), seen};
    }
  } else if (al_equal(kind, "typ") && al_has(seen, al_cat("nt:", nm))) {
    const auto nprev = al_get(seen, al_cat("nt:", nm));
    if (!(al_head(nprev) == idx)) {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{al_cat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", al_nth(al_head(nprev), paths), " and ", al_nth(idx, paths), ")"), seen};
    } else {
      return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{nullptr, al_put(seen, key, idx)};
    }
  } else if ((!al_is_null(prev)) && (!(prev == idx))) {
    return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{al_cat(xal_xif_dup_kind_msg(kind), nm, " defined in both ", al_nth(prev, paths), " and ", al_nth(idx, paths)), seen};
  } else {
    return std::pair<AlVal, std::unordered_map<std::string, AlVal>>{nullptr, al_put(seen, key, idx)};
  }
}

/// Strips a single leading `!` or `&` sigil from a lowercased type name token.
// local
[[nodiscard]] std::string xal_t21a_strip_sigil(std::string s) {
  if ((al_len(s) > int64_t{1}) &&
    ((al_at_c<0>(s) == int64_t{33}) || (al_at_c<0>(s) == int64_t{38}))) {
    return al_sub(s, int64_t{1}, al_len(s));
  } else {
    return s;
  }
}

/// True for the five packed vector family base names (after sigil stripping).
// local
[[nodiscard]] bool xal_t21a_packed_vec_p(std::string s) {
  return (al_equal(s, "i64-vec") ||
    al_equal(s, "f64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec"));
}

/// Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`.
// local
[[nodiscard]] XalStrset xal_t21a_collect_nt_metas(XalStrlist ms, XalStrset acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto m = al_head(ms);
    const auto nm = al_if(al_equal(xal_t15_meta_head(m), "__xa_newtype_meta"), [&]() { return xal_xif_meta_name(m); }, [&]() { return nullptr; });
    return xal_t21a_collect_nt_metas(
      al_tail(ms),
      al_if(al_truthy(nm), [&]() { return al_put(acc, al_string_downcase(nm), true); }, [&]() { return acc; })
    );
  }
}

/// Walks every unit index in `ks` to union all declared newtype names in `imap`.
// local
[[nodiscard]] XalStrset xal_t21a_nt_names_loop(XalIntlist ks, XalIdxvecmap imap, XalStrset acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto rec = al_get(imap, al_head(ks));
    return xal_t21a_nt_names_loop(
      al_tail(ks),
      imap,
      al_if(al_is_null(rec), [&]() { return acc; }, [&]() { return xal_t21a_collect_nt_metas(al_at_c<1>(rec), acc); })
    );
  }
}

/// Set of all lowercase newtype names declared anywhere in `imap`.
[[nodiscard]] XalStrset xal_t21a_nt_names(XalIdxvecmap imap) {
  return xal_t21a_nt_names_loop(al_map_keys(imap), imap, AlMap{});
}

/// Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length.
// local
[[nodiscard]] bool xal_t21a_type_needs_t21_p(std::vector<AlVal> stk, XalStrset nt_names, int64_t n) {
  if (al_list_empty(stk) || (n > int64_t{100000})) {
    return false;
  } else if (al_is_sym(al_head(stk)) && (!al_is_null(al_head(stk)))) {
    const auto low = xal_t21a_strip_sigil(al_string_downcase(al_str(al_head(stk))));
    if (al_has(nt_names, low)) {
      return true;
    } else {
      return xal_t21a_type_needs_t21_p(al_tail(stk), nt_names, al_fx_add(n, int64_t{1}));
    }
  } else if (al_is_pair(al_head(stk))) {
    const auto x = al_head(stk);
    if (al_truthy(xal_xif_proper_list_p(x)) && al_is_sym(al_head(x)) && (!al_is_null(al_head(x)))) {
      const auto hlow = xal_t21a_strip_sigil(al_string_downcase(al_str(al_head(x))));
      const auto ln = xal_list_len(x);
      if (al_has(nt_names, hlow)) {
        return true;
      } else if (al_equal(hlow, "vec") && (ln == int64_t{3}) && al_is_pair(al_nth(int64_t{2}, x))) {
        return true;
      } else if (xal_t21a_packed_vec_p(hlow) && (ln == int64_t{2}) && al_is_pair(al_nth(int64_t{1}, x))) {
        return true;
      } else {
        return xal_t21a_type_needs_t21_p(
          xal_xif_push_elems(al_tail(x), al_tail(stk)),
          nt_names,
          al_fx_add(n, int64_t{1})
        );
      }
    } else {
      return xal_t21a_type_needs_t21_p(
        xal_xif_push_elems(x, al_tail(stk)),
        nt_names,
        al_fx_add(n, int64_t{1})
      );
    }
  } else {
    return xal_t21a_type_needs_t21_p(al_tail(stk), nt_names, al_fx_add(n, int64_t{1}));
  }
}

/// True when one XIF1 `M` metadata record requires the `t21` feature marker.
[[nodiscard]] bool xal_t21a_meta_needs_t21_p(std::string m, XalStrset nt_names) {
  const auto h = xal_t15_meta_head(m);
  if (al_equal(h, "__xa_newtype_meta")) {
    return true;
  } else if (al_equal(h, "__xa_xif_feat") ||
    al_equal(h, "__xa_mod_meta") ||
    al_equal(h, "__xa_data_base") ||
    al_equal(h, "__xa_tgen_retry") ||
    al_equal(h, "__xa_tgen_none")) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_pair(al_head(al_at_c<1>(r))))) {
      return false;
    } else {
      const auto f = al_head(al_at_c<1>(r));
      if (al_equal(h, "__xa_struct_meta") && (xal_list_len(f) >= int64_t{6})) {
        return xal_t21a_type_needs_t21_p(
          std::vector<AlVal>{al_nth(int64_t{5}, f)},
          nt_names,
          int64_t{0}
        );
      } else if (al_equal(h, "__xa_data_meta") && (xal_list_len(f) >= int64_t{7})) {
        return xal_t21a_type_needs_t21_p(
          std::vector<AlVal>{al_nth(int64_t{6}, f)},
          nt_names,
          int64_t{0}
        );
      } else if (al_equal(h, "__xa_type_meta") && (xal_list_len(f) >= int64_t{5})) {
        return xal_t21a_type_needs_t21_p(
          std::vector<AlVal>{al_nth(int64_t{4}, f)},
          nt_names,
          int64_t{0}
        );
      } else if (al_equal(h, "__xa_trait_meta") ||
        al_equal(h, "__xa_trait_meta2") ||
        al_equal(h, "__xa_impl_meta") ||
        al_equal(h, "__xa_impl_meta2") ||
        al_equal(h, "__xa_tgen_meta")) {
        return xal_t21a_type_needs_t21_p(std::vector<AlVal>{al_tail(f)}, nt_names, int64_t{0});
      } else {
        return false;
      }
    }
  }
}

/// True when any metadata entry of a unit requires the `t21` feature marker.
// local
[[nodiscard]] bool xal_t21a_metas_need_t21_p(XalStrlist ms, XalStrset nt_names) {
  if (al_is_null(ms)) {
    return false;
  } else if (xal_t21a_meta_needs_t21_p(al_head(ms), nt_names)) {
    return true;
  } else {
    return xal_t21a_metas_need_t21_p(al_tail(ms), nt_names);
  }
}

/// True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions.
[[nodiscard]] bool xal_t21a_sig_needs_t21_p(std::string stub, XalStrset nt_names) {
  const auto r = al_try_parse_lisp(stub);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
    al_is_pair(al_at_c<1>(r)) &&
    al_is_pair(al_head(al_at_c<1>(r))))) {
    return false;
  } else {
    const auto f = al_head(al_at_c<1>(r));
    if (al_is_pair(al_tail(f)) &&
      al_is_pair(al_tail(al_tail(f))) &&
      al_is_pair(al_tail(al_tail(al_tail(f))))) {
      return xal_t21a_type_needs_t21_p(
        xal_xif_stub_param_types(al_nth(int64_t{2}, f), al_list(al_tail(al_tail(al_tail(f))))),
        nt_names,
        int64_t{0}
      );
    } else {
      return false;
    }
  }
}

/// True when any signature record of a unit requires the `t21` feature marker.
// local
[[nodiscard]] bool xal_t21a_sigs_need_t21_p(XalVeclist sigs, XalStrset nt_names) {
  if (al_is_null(sigs)) {
    return false;
  } else if (xal_t21a_sig_needs_t21_p(al_at_c<2>(al_head(sigs)), nt_names)) {
    return true;
  } else {
    return xal_t21a_sigs_need_t21_p(al_tail(sigs), nt_names);
  }
}

/// Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
/// `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
// local
[[nodiscard]] XalIdxvecmap xal_t21a_build_pmap(XalIntlist ks, XalIdxvecmap imap, XalStrset nt_names, XalIdxvecmap acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto u = al_head(ks);
    const auto rec = al_get(imap, u);
    const auto metas = al_if(al_is_null(rec), [&]() { return nullptr; }, [&]() { return al_at_c<1>(rec); });
    const auto sigs = al_if(al_is_null(rec), [&]() { return nullptr; }, [&]() { return al_at_c<2>(rec); });
    const auto has_mk = xal_t15_member_p("(__xa_xif_feat \"t21\")", metas);
    const auto needs = al_or(
      xal_t21a_metas_need_t21_p(metas, nt_names),
      [&]() -> AlVal {
        return al_or(
          xal_t21a_sigs_need_t21_p(sigs, nt_names),
          [&]() -> AlVal {
            return al_or(
              xal_t21_metas_need_marker_p(metas),
              [&]() -> AlVal {
                return xal_t21_sigs_need_marker_p(sigs);
              }
            );
          }
        );
      }
    );
    const auto err = al_if((al_truthy(needs) && (!al_truthy(has_mk))), [&]() { return al_cat("cross-unit interface of ", al_str(u), " uses Wave-T21 records without the t21 marker"); }, [&]() { return nullptr; });
    return xal_t21a_build_pmap(
      al_tail(ks),
      imap,
      nt_names,
      al_put(acc, u, std::vector<AlVal>{has_mk, needs, err})
    );
  }
}

/// Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`.
[[nodiscard]] std::vector<AlVal> xal_t21a_build_info(XalIdxvecmap imap) {
  const auto nt_names = xal_t21a_nt_names(imap);
  return std::vector<AlVal>{
    nt_names,
    xal_t21a_build_pmap(al_map_keys(imap), imap, nt_names, AlMap{}),
  };
}

/// Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6.
[[nodiscard]] std::vector<AlVal> xal_t21a_info_of(std::vector<AlVal> ictx) {
  const auto cached = al_vec_get_or(ictx, int64_t{6}, nullptr);
  if (al_is_null(cached)) {
    return xal_t21a_build_info(al_at_c<0>(ictx));
  } else {
    return cached;
  }
}

/// Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] std::vector<AlVal> xal_t21a_run_pipe(std::function<std::vector<AlVal>()> thunk) {
  const auto r = al_try(thunk);
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_at_c<1>(r);
  } else {
    return std::vector<AlVal>{
      nullptr,
      nullptr,
      int64_t{0},
      int64_t{0},
      al_str(al_at_c<1>(r)),
      nullptr,
    };
  }
}

/// Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
/// diagnostic if its metadata or signatures use Wave-T21 records without the marker.
[[nodiscard]] bool xal_t21a_chk_producer(int64_t pidx, std::vector<AlVal> ictx) {
  const auto pmap = al_at_c<1>(xal_t21a_info_of(ictx));
  const auto pinfo = al_get(pmap, pidx);
  if (al_truthy(pinfo) && al_truthy(al_at_c<2>(pinfo))) {
    throw std::runtime_error(al_str(al_at_c<2>(pinfo)));
  } else {
    return true;
  }
}

/// True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap).
// local
[[nodiscard]] bool xal_t21a_pids_pending_p(XalIntlist pids, XalIdxvecmap pmap) {
  if (al_is_null(pids)) {
    return false;
  } else {
    const auto pinfo = al_get(pmap, al_head(pids));
    if (al_truthy(pinfo) && al_truthy(al_at_c<2>(pinfo))) {
      return true;
    } else {
      return xal_t21a_pids_pending_p(al_tail(pids), pmap);
    }
  }
}

/// True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
/// own phase-2 re-derivation.
[[nodiscard]] bool xal_t21a_any_pending_p(std::vector<AlVal> ictx) {
  const auto pmap = al_at_c<1>(xal_t21a_info_of(ictx));
  return xal_t21a_pids_pending_p(al_map_keys(pmap), pmap);
}

/// Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`).
// local
[[nodiscard]] XalIdxvecmap xal_t21a_relax_pmap(XalIntlist ks, XalIdxvecmap pmap) {
  if (al_is_null(ks)) {
    return pmap;
  } else {
    const auto pinfo = al_get(pmap, al_head(ks));
    return xal_t21a_relax_pmap(
      al_tail(ks),
      al_if((al_truthy(pinfo) && al_truthy(al_at_c<2>(pinfo))), [&]() { return al_put(pmap, al_head(ks), std::vector<AlVal>{true, al_at_c<1>(pinfo), nullptr}); }, [&]() { return pmap; })
    );
  }
}

/// Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
/// from the same compiler, and the strict context is still used for the final interfaces and every object compile.
[[nodiscard]] std::vector<AlVal> xal_t21a_relax_pending(std::vector<AlVal> ictx) {
  const auto info = xal_t21a_info_of(ictx);
  return std::vector<AlVal>{
    al_at_c<0>(ictx),
    al_at_c<1>(ictx),
    al_at_c<2>(ictx),
    al_at_c<3>(ictx),
    al_vec_get_or(ictx, int64_t{4}, nullptr),
    al_vec_get_or(ictx, int64_t{5}, nullptr),
    std::vector<AlVal>{
      al_at_c<0>(info),
      xal_t21a_relax_pmap(al_map_keys(al_at_c<1>(info)), al_at_c<1>(info)),
    },
  };
}

/// True when producer `pidx` carries `(__xa_xif_feat "t21")`.
// local
[[nodiscard]] bool xal_t21a_prod_has_marker_p(int64_t pidx, std::vector<AlVal> ictx) {
  const auto pinfo = al_get(al_at_c<1>(xal_t21a_info_of(ictx)), pidx);
  if (al_is_null(pinfo)) {
    return false;
  } else {
    return al_truthy(al_at_c<0>(pinfo));
  }
}

/// True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker.
[[nodiscard]] bool xal_t21a_any_t21_producer_p(XalIntlist pids, std::vector<AlVal> ictx) {
  if (al_is_null(pids)) {
    return false;
  } else {
    const auto pinfo = al_get(al_at_c<1>(xal_t21a_info_of(ictx)), al_head(pids));
    if (al_truthy(pinfo) && (al_truthy(al_at_c<0>(pinfo)) || al_truthy(al_at_c<1>(pinfo)))) {
      return true;
    } else {
      return xal_t21a_any_t21_producer_p(al_tail(pids), ictx);
    }
  }
}

/// True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters.
// local
[[nodiscard]] bool xal_t21a_nt_meta_needs_p(std::string m, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  const auto r = al_try_parse_lisp(m);
  if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
    al_is_pair(al_at_c<1>(r)) &&
    al_is_pair(al_head(al_at_c<1>(r))))) {
    return false;
  } else {
    const auto f = al_head(al_at_c<1>(r));
    if (xal_list_len(f) == int64_t{7}) {
      return al_truthy(xal_xif_syms_hit_sib(
        xal_xif_syms_loop(al_list(al_nth(int64_t{4}, f)), nullptr),
        al_nth(int64_t{3}, f),
        self,
        tmap
      ));
    } else {
      return false;
    }
  }
}

/// Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger.
// local
[[nodiscard]] bool xal_t21a_nt_metas_refine_p(XalStrlist metas, int64_t self, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_is_null(metas)) {
    return false;
  } else if (al_string_eq_at(al_head(metas), int64_t{0}, "(__xa_newtype_meta ") &&
    xal_t21a_nt_meta_needs_p(al_head(metas), self, tmap)) {
    return true;
  } else {
    return xal_t21a_nt_metas_refine_p(al_tail(metas), self, tmap);
  }
}

/// Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement).
// local
[[nodiscard]] bool xal_t21a_sigs_refine_p(XalVeclist sigs, int64_t self, XalStrset nt_names, std::unordered_map<std::string, XalIntlist> tmap) {
  if (al_is_null(sigs)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto stub = al_at_c<2>(al_head(sigs));
    return al_and(
      xal_t21a_sig_needs_t21_p(stub, nt_names),
      [&]() -> AlVal {
        return xal_xif_syms_hit_sib(xal_xif_meta_trig_syms(stub), nullptr, self, tmap);
      }
    );
  }())) {
    return true;
  } else {
    return xal_t21a_sigs_refine_p(al_tail(sigs), self, nt_names, tmap);
  }
}

/// Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes.
[[nodiscard]] bool xal_t21a_needs_refine_p(int64_t self, std::vector<AlVal> rec, std::vector<AlVal> ictx) {
  const auto nt_names = al_at_c<0>(xal_t21a_info_of(ictx));
  const auto tmap = al_at_c<1>(ictx);
  return (xal_t21a_nt_metas_refine_p(al_at_c<1>(rec), self, tmap) ||
    ((al_len(nt_names) > int64_t{0}) &&
      xal_t21a_sigs_refine_p(al_at_c<2>(rec), self, nt_names, tmap)));
}

/// Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`.
// local
[[nodiscard]] XalIdxset xal_t21a_sig_prods(XalStrlist snames, XalVecmap smap, XalIdxset acc) {
  if (al_is_null(snames)) {
    return acc;
  } else {
    const auto rec = al_get(smap, al_head(snames));
    return xal_t21a_sig_prods(
      al_tail(snames),
      smap,
      al_if(al_truthy(rec), [&]() { return al_put(acc, al_at_c<0>(rec), true); }, [&]() { return acc; })
    );
  }
}

/// Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order.
// local
[[nodiscard]] XalStrlist xal_t21a_sigs_for_prod(XalStrlist snames, int64_t pidx, XalVecmap smap, XalStrlist acc) {
  if (al_is_null(snames)) {
    return al_reverse(acc);
  } else {
    const auto rec = al_get(smap, al_head(snames));
    return xal_t21a_sigs_for_prod(
      al_tail(snames),
      pidx,
      smap,
      al_if((al_truthy(rec) && (al_at_c<0>(rec) == pidx)), [&]() { return al_cons(al_head(snames), acc); }, [&]() { return acc; })
    );
  }
}

/// Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order).
// local
[[nodiscard]] XalStrlist xal_t21a_push_rev(XalStrlist xs, XalStrlist acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xal_t21a_push_rev(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
/// in sorted name order, accumulating items in reverse order into `acc`.
// local
[[nodiscard]] XalStrlist xal_t21a_group_items_loop(XalIntlist pids, XalIdxset mods, XalStrlist snames, std::vector<AlVal> ictx, XalStrlist acc) {
  if (al_is_null(pids)) {
    return acc;
  } else {
    const auto p = al_head(pids);
    [[maybe_unused]] const auto _chk = xal_t21a_chk_producer(p, ictx);
    const auto m_rev = al_if(al_has(mods, p), [&]() { return xal_xif_meta_items_one(al_at_c<1>(al_get(al_at_c<0>(ictx), p)), nullptr); }, [&]() { return nullptr; });
    const auto psigs = xal_t21a_sigs_for_prod(snames, p, al_at_c<2>(ictx), nullptr);
    const auto s_rev = xal_xif_sig_items(psigs, al_at_c<2>(ictx), nullptr);
    if (al_is_null(m_rev) && al_is_null(s_rev)) {
      return xal_t21a_group_items_loop(al_tail(pids), mods, snames, ictx, acc);
    } else {
      const auto bnd = al_cat("(xif-unit ", al_str(p), " ", (xal_t21a_prod_has_marker_p(p, ictx) ? "t" : "nil"), ")\n");
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(bnd, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xal_t21a_push_rev(al_reverse(m_rev), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xal_t21a_push_rev(al_reverse(s_rev), _x_th_3);
      return xal_t21a_group_items_loop(al_tail(pids), mods, snames, ictx, _x_th_4);
    }
  }
}

/// Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
/// Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
[[nodiscard]] std::string xal_t21a_meta_text_for(XalIdxset mods, std::vector<AlVal> ictx) {
  const auto midx = xal_xif_sort_fx(al_map_keys(mods));
  if (al_is_null(midx)) {
    return "";
  } else if (xal_t21a_any_t21_producer_p(midx, ictx)) {
    const auto items = xal_t21a_group_items_loop(midx, mods, nullptr, ictx, nullptr);
    if (al_is_null(items)) {
      return "";
    } else {
      return al_bytes_concat(al_cons("(", al_append(al_reverse(items), al_list(")\n"))));
    }
  } else {
    const auto m_items = xal_xif_meta_items(midx, ictx, nullptr);
    if (al_is_null(m_items)) {
      return "";
    } else {
      return al_bytes_concat(al_cons("(", al_append(al_reverse(m_items), al_list(")\n"))));
    }
  }
}

/// Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
/// when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
[[nodiscard]] std::string xal_t21a_text_of(XalIdxset mods, XalStrlist snames, XalStrset ustd, std::vector<AlVal> ictx) {
  const auto p_all = xal_t21a_sig_prods(snames, al_at_c<2>(ictx), mods);
  const auto pids = xal_xif_sort_fx(al_map_keys(p_all));
  const auto u_items = xal_xif_ustd_items(xal_sort_str_list(al_map_keys(ustd)), nullptr);
  if (xal_t21a_any_t21_producer_p(pids, ictx)) {
    const auto g_items = xal_t21a_group_items_loop(pids, mods, snames, ictx, nullptr);
    if (al_is_null(g_items) && al_is_null(u_items)) {
      return "";
    } else {
      return al_bytes_concat(al_cons("(", al_append(al_reverse(g_items), al_append(al_reverse(u_items), al_list(")\n")))));
    }
  } else {
    const auto midx = xal_xif_sort_fx(al_map_keys(mods));
    const auto m_items = xal_xif_meta_items(midx, ictx, nullptr);
    const auto s_items = xal_xif_sig_items(snames, al_at_c<2>(ictx), nullptr);
    if (al_is_null(m_items) && al_is_null(s_items) && al_is_null(u_items)) {
      return "";
    } else {
      return al_bytes_concat(al_cons("(", al_append(al_reverse(m_items), al_append(al_reverse(s_items), al_append(al_reverse(u_items), al_list(")\n"))))));
    }
  }
}

/// Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text.
// local
// effects: !try
[[nodiscard]] std::optional<std::string> xal_t21a_st_expect_err(std::string label, std::string needle, std::function<AlVal()> thunk) {
  const auto r = al_try(thunk);
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_cat("Self-test failed: t21a ", label, ": expected error containing ", needle, ", got ok");
  } else if (al_string_find(al_str(al_at_c<1>(r)), needle, int64_t{0}) >= int64_t{0}) {
    return std::nullopt;
  } else {
    return al_cat("Self-test failed: t21a ", label, ": expected ", needle, ", got ", al_str(al_at_c<1>(r)));
  }
}

/// Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers.
// local
[[nodiscard]] std::optional<std::string> xal_t21a_st_records() {
  const auto nt1 = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const auto nt2 = "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)";
  const auto nt3 = "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)";
  const auto nt4 = "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))";
  const auto nt5 = "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)";
  const auto bad = al_list(
    "(__xa_xif_feat \"t99\")",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
    "(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
    "(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
    "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))"
  );
  const auto dh1 = al_at_c<7>(xal_scan_sigs("(newtype UserId i64)\n"));
  const auto dh2 = al_at_c<7>(xal_scan_sigs("(newtype UserId f64)\n"));
  const auto tmap = al_put(AlMap{}, "buf", al_list(int64_t{0}));
  const auto [hk1, may1] = xal_iface_header_key("(newtype UserId i64)\n", "0123456789abcdef");
  const auto [hk2, may2] = xal_iface_header_key("(newtype UserId f64)\n", "fedcba9876543210");
  if (!(al_equal(xal_sig_scanner_ver(), "xsg8-scan-v10"))) {
    return "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10";
  } else if (!(al_map_get_or(al_at_c<8>(xal_scan_sigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)")), "f-rec", int64_t{0}) == int64_t{1})) {
    return "Self-test failed: xal-scan-sigs missed !record uniqueness bit";
  } else if (!(al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) &&
    al_is_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")))) {
    return "Self-test failed: t21a feature marker validation or dup key";
  } else if (!(al_truthy(xal_xif_valid_meta_p(nt1)) &&
    al_truthy(xal_xif_valid_meta_p(nt2)) &&
    al_truthy(xal_xif_valid_meta_p(nt3)) &&
    al_truthy(xal_xif_valid_meta_p(nt4)) &&
    al_truthy(xal_xif_valid_meta_p(nt5)))) {
    return "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta";
  } else if (al_truthy(xal_st_any_valid_meta_p(bad))) {
    return "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker";
  } else if ((!al_truthy(may1)) ||
    (!al_truthy(may2)) ||
    (al_len(hk1) == int64_t{0}) ||
    al_equal(hk1, hk2)) {
    return "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype";
  } else if ((al_len(dh1) == int64_t{0}) || al_equal(dh1, dh2)) {
    return "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration";
  } else if (!(al_equal(xal_xif_trig_idxs("&buf", tmap), al_list(int64_t{0})) &&
    al_equal(xal_xif_trig_idxs("!buf", tmap), al_list(int64_t{0})))) {
    return "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &";
  } else {
    return std::nullopt;
  }
}

/// Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision.
// local
[[nodiscard]] std::optional<std::string> xal_t21a_st_dups() {
  const auto nt_i = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const auto nt_f = "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)";
  const auto st_u = "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)";
  const auto paths = al_list("a.aln", "b.aln");
  const auto imap_same = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(nt_i), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(nt_i), nullptr});
  const auto imap_diff = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(nt_i), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(nt_f), nullptr});
  const auto imap_coll = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(st_u), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(nt_i), nullptr});
  const auto err_same = xal_xif_dup_check(int64_t{0}, int64_t{2}, imap_same, paths, AlMap{});
  const auto err_diff = xal_xif_dup_check(int64_t{0}, int64_t{2}, imap_diff, paths, AlMap{});
  const auto err_coll = xal_xif_dup_check(int64_t{0}, int64_t{2}, imap_coll, paths, AlMap{});
  if (!al_is_null(err_same)) {
    return al_cat("Self-test failed: t21a identical newtype metas did not merge: ", al_str(err_same));
  } else if (al_is_null(err_diff) ||
    (al_string_find(err_diff, "cross-unit newtype mismatch: userid", int64_t{0}) < int64_t{0})) {
    return al_cat("Self-test failed: t21a conflicting newtype metas not rejected: ", al_str(err_diff));
  } else if (al_is_null(err_coll) ||
    (al_string_find(err_coll, "cross-unit newtype mismatch: userid", int64_t{0}) < int64_t{0})) {
    return al_cat("Self-test failed: t21a newtype/struct collision not rejected: ", al_str(err_coll));
  } else {
    return std::nullopt;
  }
}

/// Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders.
// local
// effects: !try
[[nodiscard]] std::optional<std::string> xal_t21a_st_producers() {
  const auto mk = "(__xa_xif_feat \"t21\")";
  const auto nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const auto sg_nt = std::vector<AlVal>{"use-id", int64_t{1}, "(def use-id ((u UserId)) -> i64 nil)"};
  const auto sg_ok = std::vector<AlVal>{"plain", int64_t{1}, "(def plain ((x i64)) -> i64 nil)"};
  const auto sg_cl = std::vector<AlVal>{
    "grow",
    int64_t{1},
    "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)",
  };
  const auto im_nomk = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("userid"), al_list(nt), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_nomk = xal_xif_context(im_nomk, int64_t{2}, AlMap{});
  const auto im_sig_ok = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(mk), al_list(sg_nt)}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_sig_ok = xal_xif_context(im_sig_ok, int64_t{3}, AlMap{});
  const auto im_sig_bad = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_nt)}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_sig_bad = xal_xif_context(im_sig_bad, int64_t{3}, AlMap{});
  const auto im_rev_bad = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_nt)}), int64_t{1}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), nullptr}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_rev_bad = xal_xif_context(im_rev_bad, int64_t{3}, AlMap{});
  const auto im_ab_ok = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), nullptr}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_ok)}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_ab_ok = xal_xif_context(im_ab_ok, int64_t{3}, AlMap{});
  const auto im_ba_ok = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_ok)}), int64_t{1}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), nullptr}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_ba_ok = xal_xif_context(im_ba_ok, int64_t{3}, AlMap{});
  const auto im_cl_bad = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_cl)}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_cl_bad = xal_xif_context(im_cl_bad, int64_t{2}, AlMap{});
  const auto c_uid = al_bytes_concat(al_list(al_bytes_u32(int64_t{6}), "userid"));
  const auto c_use = al_bytes_concat(al_list(al_bytes_u32(int64_t{6}), "use-id"));
  const auto c_both = al_bytes_concat(al_list(al_bytes_u32(int64_t{6}), "userid", al_bytes_u32(int64_t{5}), "plain"));
  const auto c_grow = al_bytes_concat(al_list(al_bytes_u32(int64_t{4}), "grow"));
  return al_or(
    xal_t21a_st_expect_err(
      "meta-without-marker",
      "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
      [=]() -> AlVal {
        return xal_xif_meta_text_for(int64_t{1}, c_uid, "", "", ic_nomk);
      }
    ),
    [&]() -> AlVal {
      return al_or(
        xal_t21a_st_expect_err(
          "sig-only-without-marker",
          "cross-unit interface of 1 uses Wave-T21 records without the t21 marker",
          [=]() -> AlVal {
            return xal_xif_text_for(int64_t{2}, c_use, "", "", ic_sig_bad);
          }
        ),
        [&]() -> AlVal {
          return al_or(
            xal_t21a_st_expect_err(
              "two-prods-ba-rej",
              "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
              [=]() -> AlVal {
                return xal_xif_text_for(int64_t{2}, c_use, "", "", ic_rev_bad);
              }
            ),
            [&]() -> AlVal {
              return al_or(
                xal_t21a_st_expect_err(
                  "compound-len-without-marker",
                  "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
                  [=]() -> AlVal {
                    return xal_xif_text_for(int64_t{1}, c_grow, "", "", ic_cl_bad);
                  }
                ),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto ok1 = xal_xif_text_for(int64_t{2}, c_use, "", "", ic_sig_ok);
                    const auto ok2 = xal_xif_text_for(int64_t{2}, c_both, "", "", ic_ab_ok);
                    const auto ok3 = xal_xif_text_for(int64_t{2}, c_both, "", "", ic_ba_ok);
                    if ((al_string_find(ok1, "(xif-unit 0 t)\n", int64_t{0}) < int64_t{0}) ||
                      (al_string_find(ok1, "(xif-unit 1 t)\n", int64_t{0}) < int64_t{0}) ||
                      (al_string_find(ok1, "(xif-sig \"use-id\"", int64_t{0}) < int64_t{0})) {
                      return al_cat("Self-test failed: t21a sig-only producer grouping: ", ok1);
                    } else if ((al_string_find(ok2, "(xif-unit 0 t)\n", int64_t{0}) < int64_t{0}) ||
                      (al_string_find(ok2, "(xif-unit 1 nil)\n", int64_t{0}) < int64_t{0})) {
                      return al_cat("Self-test failed: t21a two-producers AB grouping: ", ok2);
                    } else if ((al_string_find(ok3, "(xif-unit 0 nil)\n", int64_t{0}) < int64_t{0}) ||
                      (al_string_find(ok3, "(xif-unit 1 t)\n", int64_t{0}) < int64_t{0})) {
                      return al_cat("Self-test failed: t21a two-producers BA grouping: ", ok3);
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
    }
  );
}

/// Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
/// stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
// local
[[nodiscard]] std::optional<std::string> xal_t21a_st_grouping() {
  const auto mk = "(__xa_xif_feat \"t21\")";
  const auto nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)";
  const auto st = "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)";
  const auto sg_a = std::vector<AlVal>{"alpha", int64_t{1}, "(def alpha ((u UserId)) -> i64 nil)"};
  const auto sg_b = std::vector<AlVal>{"beta", int64_t{1}, "(def beta ((x i64)) -> i64 nil)"};
  const auto im_leg = al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("pt"), al_list(st), al_list(sg_b)}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_leg = xal_xif_context(im_leg, int64_t{2}, AlMap{});
  const auto c_leg = al_bytes_concat(al_list(al_bytes_u32(int64_t{2}), "pt", al_bytes_u32(int64_t{4}), "beta"));
  const auto t_leg = xal_xif_text_for(int64_t{1}, c_leg, "", "", ic_leg);
  const auto m_leg = xal_xif_meta_text_for(int64_t{1}, c_leg, "", "", ic_leg);
  const auto im_t21 = al_put(al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{al_list("userid"), al_list(mk, nt), al_list(sg_a)}), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, al_list(sg_b)}), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ic_t21 = xal_xif_context(im_t21, int64_t{3}, al_put(AlMap{}, "my-std", true));
  const auto c_t21 = al_bytes_concat(al_list(
    al_bytes_u32(int64_t{6}),
    "userid",
    al_bytes_u32(int64_t{5}),
    "alpha",
    al_bytes_u32(int64_t{4}),
    "beta",
    al_bytes_u32(int64_t{6}),
    "my-std"
  ));
  const auto t_t21 = xal_xif_text_for(int64_t{2}, c_t21, "", "", ic_t21);
  const auto t_pin = xal_xif_items_with_pins(t_t21, "(xif-meta (__xa_data_base \"d\" 1000))");
  const auto m_t21 = xal_xif_meta_text_for(int64_t{2}, c_t21, "", "", ic_t21);
  const auto p_u0 = al_string_find(t_pin, "(xif-unit 0 t)\n", int64_t{0});
  const auto p_nt = al_string_find(t_pin, "(xif-meta (__xa_newtype_meta", int64_t{0});
  const auto p_al = al_string_find(t_pin, "(xif-sig \"alpha\"", int64_t{0});
  const auto p_u1 = al_string_find(t_pin, "(xif-unit 1 nil)\n", int64_t{0});
  const auto p_be = al_string_find(t_pin, "(xif-sig \"beta\"", int64_t{0});
  const auto p_us = al_string_find(t_pin, "(xif-ustd \"my-std\")", int64_t{0});
  const auto p_db = al_string_find(t_pin, "(xif-meta (__xa_data_base", int64_t{0});
  if ((al_string_find(t_leg, "xif-unit", int64_t{0}) >= int64_t{0}) ||
    (al_string_find(m_leg, "xif-unit", int64_t{0}) >= int64_t{0})) {
    return "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary";
  } else if (!((p_u0 >= int64_t{0}) &&
    (p_nt > p_u0) &&
    (p_al > p_nt) &&
    (p_u1 > p_al) &&
    (p_be > p_u1) &&
    (p_us > p_be) &&
    (p_db > p_us))) {
    return al_cat("Self-test failed: t21a grouped output order wrong: ", t_pin);
  } else if ((al_string_find(m_t21, "(xif-unit 0 t)\n", int64_t{0}) < int64_t{0}) ||
    (al_string_find(m_t21, "(xif-meta (__xa_newtype_meta", int64_t{0}) < int64_t{0}) ||
    (al_string_find(m_t21, "xif-sig", int64_t{0}) >= int64_t{0})) {
    return al_cat("Self-test failed: t21a meta-text-for grouping wrong: ", m_t21);
  } else if (!(xal_t21a_needs_refine_p(
    int64_t{1},
    std::vector<AlVal>{nullptr, nullptr, al_list(sg_a)},
    ic_t21
  ))) {
    return "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype";
  } else {
    return std::nullopt;
  }
}

/// Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil.
// effects: !try
[[nodiscard]] std::optional<std::string> xal_run_self_test_t21a() {
  return al_or(
    xal_t21a_st_records(),
    [&]() -> AlVal {
      return al_or(
        xal_t21a_st_dups(),
        [&]() -> AlVal {
          return al_or(xal_t21a_st_producers(), [&]() -> AlVal { return xal_t21a_st_grouping(); });
        }
      );
    }
  );
}

