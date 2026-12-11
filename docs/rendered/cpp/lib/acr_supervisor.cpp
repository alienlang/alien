// [Alien pure view (cpp) | 40 fns, 1 structs | 27 effectful]
// effects: spawn=2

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

template <typename M = void>
struct AlPid {
  int64_t id{};
  AlPid() = default;
  AlPid(int64_t v) : id(v) {}
  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>
  AlPid(const AlPid<U>& o) : id(o.id) {}
  operator int64_t() const { return id; }
  bool operator==(const AlPid&) const = default;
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
template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }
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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }
inline AlVal al_recv() { return nullptr; }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }
template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};
template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};
template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };
template <template <typename...> class V, typename Head, typename... Tail>
struct al_find_spec<V, Head, Tail...> {
  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;
};
template <typename T, typename U> inline const T* al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (std::is_same_v<D, T>) return &x;
  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);
  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;
  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();
  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();
  else { (void)x; return nullptr; }
}
template <template <typename...> class V, typename... Alts>
inline auto al_get_if(const std::variant<Alts...>& x) {
  using Match = typename al_find_spec<V, Alts...>::type;
  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);
  else return std::get_if<Match>(&x);
}
template <template <typename...> class V, typename U>
inline auto al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (al_is_spec_of<V, D>::value) return &x;
  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {
    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);
  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();
  else { (void)x; return static_cast<const V<>*>(nullptr); }
}
template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }
template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }

namespace acr_supervisor {

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl, supstrategy

/// Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
/// supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
using SupStrategy = AlSym /* 'one-for-one | 'one-for-all | 'rest-for-one */;

/// Validated restart budget: max-restarts in the intensity window is never negative.
using SupRestarts = int64_t /* refine n: (>= n 0) */;

/// Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1.
using SupWindow = int64_t /* refine n: (>= n 1) */;

/// Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
/// (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
using SupPid = AlPid<AlSym>;

/// Child id as carried in specs, notices, and summaries: the symbol of the documented
/// (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
using ChildId = AlSym;

/// Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
/// restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
template <typename I = AlVal, typename R = AlVal>
struct ChildSpec {
  I id;
  std::function<R()> start;
};

template <typename I, typename R>
[[nodiscard]] inline ChildSpec<I, R> make_childspec(I id, std::function<R()> start) {
  return ChildSpec<I, R>{std::move(id), std::move(start)};
}

/// Running supervised child record carrying live pid, child id, and the spec that (re)starts it.
template <typename I = AlVal, typename R = AlVal>
using ChildEntry = std::tuple<SupPid, ChildId, ChildSpec<I, R>>;

/// Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
using ChildSummaryItem = std::pair<ChildId, std::vector<SupPid>>;

/// Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries).
template <typename I = AlVal, typename R = AlVal>
using ChildSplit = std::tuple<std::vector<ChildEntry<I, R>>, ChildEntry<I, R>, std::vector<ChildEntry<I, R>>>;

/// Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
/// (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
/// whose elements are tags and ids, pids, restart counts, and child summaries.
using SupNotice = std::vector<AlVal /* AlSym | int64_t | SupPid | std::vector<ChildSummaryItem> */>;

/// Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
/// (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
using SupCtl = AlVal /* AlSym | std::vector<AlVal> */;

/// Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
/// so only this adapter is instantiated at !dyn and pays for dynamic application.
template <typename I = AlVal, typename R = AlVal>
using LegacySpec = ChildSpec<I, R>;

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
/// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool _x_acr_rt_link(AlPid<M> p) {
  [[maybe_unused]] const auto _s = al_self();
  return al_eq(p, _s);
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool _x_acr_rt_unlink(AlPid<M> p) {
  [[maybe_unused]] const auto _s = al_self();
  return al_eq(p, _s);
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
// local
// effects: !actors
[[nodiscard]] bool _x_acr_rt_trap_exit(bool flag) {
  [[maybe_unused]] const auto _s = al_self();
  if (flag) {
    return true;
  } else {
    return false;
  }
}

/// Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
// local
// effects: !actors
template <typename M = AlVal, typename A = AlVal>
[[nodiscard]] bool _x_acr_rt_exit_signal(AlPid<M> p, A reason) {
  [[maybe_unused]] const auto _s = al_self();
  if (al_eq(p, _s)) {
    return (!al_is_null(reason));
  } else {
    return true;
  }
}

/// Establish a bidirectional supervision link between the current actor and target pid p,
/// whose message protocol m stays opaque to the link.
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool link(AlPid<M> p) {
  return _x_acr_rt_link(p);
}

/// Remove a bidirectional supervision link between the current actor and target pid p.
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool unlink(AlPid<M> p) {
  return _x_acr_rt_unlink(p);
}

/// Enable or disable exit trapping on the current actor, returning the previous boolean state.
// effects: !actors
[[nodiscard]] bool trap_exit(bool flag) {
  return _x_acr_rt_trap_exit(flag);
}

/// Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
/// message, so p's own protocol m is unconstrained).
// effects: !actors
template <typename M = AlVal, typename A = AlVal>
[[nodiscard]] bool exit_actor(AlPid<M> p, A reason) {
  return _x_acr_rt_exit_signal(p, reason);
}

/// Gate the child until its link is installed, even if its body exits immediately.
/// The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] SupPid sup_spawn_child(ChildSpec<I, R> spec) {
  const auto p = al_spawn([=]() -> AlVal {
    (void)(al_recv());
    return spec.start();
  }, nullptr);
  (void)(link(p));
  (void)(al_send(p, al_sym("start")));
  return p;
}

/// Check that apply can consume the argument list before starting any actors.
// local
template <typename A = AlVal>
[[nodiscard]] bool sup_proper_list_p(A xs0) {
  const auto xs = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("xs"); }, [&]() { return xs0; });
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs)) {
    return sup_proper_list_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Return t iff child id cid already appears in seen (by structural equality).
// local
template <typename A = AlVal>
[[nodiscard]] bool sup_id_mem_p(A cid, std::vector<A> seen) {
  if (al_list_empty(seen)) {
    return false;
  } else if (al_equal(cid, al_head(seen))) {
    return true;
  } else {
    return sup_id_mem_p(cid, al_tail(seen));
  }
}

/// Validate every legacy child spec synchronously before spawning: proper spec list, exact
/// (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
// local
template <typename E = AlVal>
[[nodiscard]] bool sup_validate_specs(std::vector<E> specs, std::vector<E> seen) {
  if (al_list_empty(specs)) {
    return true;
  } else if (!al_is_pair(specs)) {
    throw std::runtime_error(al_str("supervisor: child-specs must be a proper list"));
  } else {
    const auto sp0 = al_head(specs);
    const auto sp = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("spec"); }, [&]() { return sp0; });
    if (!(al_is_pair(sp) &&
      al_is_pair(al_tail(sp)) &&
      al_is_pair(al_tail(al_tail(sp))) &&
      al_is_null(al_tail(al_tail(al_tail(sp)))))) {
      throw std::runtime_error(al_str("supervisor: child spec must be (list id fn args)"));
    } else if (!(al_truthy(functionp(al_nth(int64_t{1}, sp))))) {
      throw std::runtime_error(al_str(al_cat("supervisor: child fn must be callable for id: ", al_str(al_nth(int64_t{0}, sp)))));
    } else if (!(sup_proper_list_p(al_nth(int64_t{2}, sp)))) {
      throw std::runtime_error(al_str(al_cat("supervisor: child args must be a proper list for id: ", al_str(al_nth(int64_t{0}, sp)))));
    } else if (sup_id_mem_p(al_nth(int64_t{0}, sp), seen)) {
      throw std::runtime_error(al_str(al_cat("supervisor: duplicate child id: ", al_str(al_nth(int64_t{0}, sp)))));
    } else {
      return sup_validate_specs(al_tail(specs), al_cons(al_nth(int64_t{0}, sp), seen));
    }
  }
}

/// Reject duplicate child ids among typed child specs (by structural equality) before spawning anything.
// local
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] bool sup_check_typed_ids(std::vector<ChildSpec<I, R>> specs, std::vector<I> seen) {
  if (al_list_empty(specs)) {
    return true;
  } else if (sup_id_mem_p(al_head(specs).id, seen)) {
    throw std::runtime_error(al_str(al_cat("supervisor: duplicate child id: ", al_str(al_head(specs).id))));
  } else {
    return sup_check_typed_ids(al_tail(specs), al_cons(al_head(specs).id, seen));
  }
}

/// Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1.
// local
[[nodiscard]] bool sup_check_intensity(int64_t max_restarts, int64_t max_seconds) {
  if (max_restarts < int64_t{0}) {
    throw std::runtime_error(al_str(al_cat("supervisor: max-restarts must be >= 0, got: ", al_str(max_restarts))));
  } else if (max_seconds < int64_t{1}) {
    throw std::runtime_error(al_str(al_cat("supervisor: max-seconds must be >= 1, got: ", al_str(max_seconds))));
  } else {
    return true;
  }
}

/// Spawn and link every validated child spec, preserving declaration order.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_spawn_all(std::vector<ChildSpec<I, R>> specs, std::vector<ChildEntry<I, R>> acc) {
  if (al_list_empty(specs)) {
    return al_reverse(acc);
  } else {
    const auto sp = al_head(specs);
    const auto cpid = sup_spawn_child(sp);
    return sup_spawn_all(
      al_tail(specs),
      al_cons(std::vector<AlVal>{cpid, al_nth(int64_t{0}, al_list(sp.id, al_sym("id"))), sp}, acc)
    );
  }
}

/// Respawn and link every child from existing ChildEntry tuples, preserving spec order.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_respawn_all(std::vector<ChildEntry<I, R>> entries, std::vector<ChildEntry<I, R>> acc) {
  if (al_list_empty(entries)) {
    return al_reverse(acc);
  } else {
    const auto ent = al_head(entries);
    const auto sp = al_at_c<2>(ent);
    const auto cpid = sup_spawn_child(sp);
    return sup_respawn_all(
      al_tail(entries),
      al_cons(std::vector<AlVal>{cpid, al_at_c<1>(ent), sp}, acc)
    );
  }
}

/// Collect (list id pid) pairs for all currently supervised children.
// local
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildSummaryItem> sup_child_summary(std::vector<ChildEntry<I, R>> children, std::vector<ChildSummaryItem> acc) {
  if (al_list_empty(children)) {
    return al_reverse(acc);
  } else {
    const auto ent = al_head(children);
    return sup_child_summary(
      al_tail(children),
      al_cons(al_cons(al_at_c<1>(ent), al_cons(al_at_c<0>(ent), nullptr)), acc)
    );
  }
}

/// Reverse child entry list xs onto acc without allocating an intermediate reversed list.
// local
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_rev_append(std::vector<ChildEntry<I, R>> xs, std::vector<ChildEntry<I, R>> acc) {
  if (al_list_empty(xs)) {
    return acc;
  } else {
    return sup_rev_append(al_tail(xs), al_cons(al_head(xs), acc));
  }
}

/// Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
/// then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
// local
// effects: !actors
[[nodiscard]] bool sup_await_down(SupPid cpid) {
  const auto done = [&]() -> AlVal {
    const auto xar_msg = al_recv_timeout(int64_t{250}); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_equal(p, cpid)) {
          return true;
        }
      }
      return nullptr;
    }
  }();
  if (al_truthy(done)) {
    {
      const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
      if (al_is_null(xar_msg)) {
        (void)(nullptr);
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        bool xar_mdone = false;
        if (!xar_mdone && ((al_is_pair(xar_m) &&
          al_eq(al_head(xar_m), al_sym("exit")) &&
          (al_is_pair(al_tail(xar_m)) &&
            (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))))) {
          const auto p = al_head(al_tail(xar_m));
          if (al_equal(p, cpid)) {
            xar_mdone = true;
            (void)(true);
          }
        }
      }
    }
    return true;
  } else {
    (void)(exit_actor(cpid, al_sym("kill")));
    return sup_await_down(cpid);
  }
}

/// Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
/// send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
/// dead before replacements spawn or stop confirmation is sent.
// local
// effects: !actors
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] bool sup_kill_all(std::vector<ChildEntry<I, R>> children) {
  if (al_list_empty(children)) {
    return true;
  } else {
    const auto cpid = al_at_c<0>(al_head(children));
    (void)(al_monitor(cpid));
    (void)(unlink(cpid));
    (void)(exit_actor(cpid, al_sym("kill")));
    (void)(sup_await_down(cpid));
    return sup_kill_all(al_tail(children));
  }
}

/// Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent.
// local
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<ChildSplit<I, R>> sup_split_at(std::vector<ChildEntry<I, R>> children, SupPid target_pid, std::vector<ChildEntry<I, R>> prefix_rev) {
  if (al_list_empty(children)) {
    return std::nullopt;
  } else if (al_equal(al_at_c<0>(al_head(children)), target_pid)) {
    return std::vector<AlVal>{prefix_rev, al_head(children), al_tail(children)};
  } else {
    return sup_split_at(al_tail(children), target_pid, al_cons(al_head(children), prefix_rev));
  }
}

/// Prune newest-first restart timestamps strictly older than window-ns relative to now,
/// using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
// local
[[nodiscard]] std::vector<int64_t> sup_prune_ts(std::vector<int64_t> ts_list, int64_t now, int64_t window_ns, std::vector<int64_t> acc) {
  if (al_list_empty(ts_list)) {
    return al_reverse(acc);
  } else {
    const auto t0 = al_head(ts_list);
    if (al_fx_sub(now, t0) <= window_ns) {
      return sup_prune_ts(al_tail(ts_list), now, window_ns, al_cons(t0, acc));
    } else {
      return al_reverse(acc);
    }
  }
}

/// Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names.
// local
[[nodiscard]] SupStrategy sup_check_strategy(AlSym strategy) {
  const auto xar_case_k = strategy;
  if (al_equal(xar_case_k, al_sym("one-for-one"))) {
    return al_sym("one-for-one");
  } else if (al_equal(xar_case_k, al_sym("one-for-all"))) {
    return al_sym("one-for-all");
  } else if (al_equal(xar_case_k, al_sym("rest-for-one"))) {
    return al_sym("rest-for-one");
  } else {
    throw std::runtime_error(al_str(al_cat("supervisor: unsupported strategy: ", al_str(strategy))));
  }
}

/// Build a typed parent notice as cons cells, preserving the wire order without a runtime builder.
// macro
[[nodiscard]] AlVal sup_send_notice(auto parent, auto tag, const std::vector<AlVal>& fields) {
  const auto cells = [=](auto loop, auto xs, auto acc) -> AlVal {
    if (al_is_null(xs)) {
      return acc;
    } else {
      return loop(loop, al_tail(xs), al_list(al_sym("cons"), al_head(xs), acc));
    }
  };
  return al_list(
    al_sym("send"),
    parent,
    al_list(al_sym("cons"), tag, cells(cells, al_reverse(fields), nullptr))
  );
}

/// one-for-one: respawn only the crashed entry in place and report child-restarted to the parent.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_restart_one(AlPid<SupNotice> parent, ChildEntry<I, R> entry, std::vector<ChildEntry<I, R>> prefix_rev, std::vector<ChildEntry<I, R>> suffix, int64_t recent_count) {
  const auto spec = al_at_c<2>(entry);
  const auto new_pid = sup_spawn_child(spec);
  const auto next_children = sup_rev_append(
    prefix_rev,
    al_cons(std::vector<AlVal>{new_pid, al_at_c<1>(entry), spec}, suffix)
  );
  (void)(sup_send_notice(
    parent,
    al_sym("child-restarted"),
    al_at_c<1>(entry),
    al_at_c<0>(entry),
    new_pid,
    recent_count
  ));
  return next_children;
}

/// one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
/// and report children-restarted with the fresh child summary.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_restart_all(AlPid<SupNotice> parent, std::vector<ChildEntry<I, R>> children, ChildEntry<I, R> entry, std::vector<ChildEntry<I, R>> prefix_rev, std::vector<ChildEntry<I, R>> suffix, int64_t recent_count) {
  (void)(sup_kill_all(sup_rev_append(suffix, prefix_rev)));
  const auto next_children = sup_respawn_all(children, {});
  (void)(sup_send_notice(
    parent,
    al_sym("children-restarted"),
    al_sym("one-for-all"),
    al_at_c<1>(entry),
    al_at_c<0>(entry),
    sup_child_summary(next_children, {}),
    recent_count
  ));
  return next_children;
}

/// rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
/// child and those siblings in spec order, and report children-restarted with the fresh child summary.
// local
// effects: (!actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<ChildEntry<I, R>> sup_restart_rest(AlPid<SupNotice> parent, ChildEntry<I, R> entry, std::vector<ChildEntry<I, R>> prefix_rev, std::vector<ChildEntry<I, R>> suffix, int64_t recent_count) {
  (void)(sup_kill_all(al_reverse(suffix)));
  const auto next_children = sup_rev_append(prefix_rev, sup_respawn_all(al_cons(entry, suffix), {}));
  (void)(sup_send_notice(
    parent,
    al_sym("children-restarted"),
    al_sym("rest-for-one"),
    al_at_c<1>(entry),
    al_at_c<0>(entry),
    sup_child_summary(next_children, {}),
    recent_count
  ));
  return next_children;
}

/// Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
/// Parent notices are consed so every element checks against the typed SupNotice handle protocol.
// local
// effects: (!io !actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] AlSym sup_loop(AlPid<SupNotice> parent, SupStrategy strategy, std::vector<ChildEntry<I, R>> children, std::vector<int64_t> restart_ts, SupRestarts max_restarts, SupWindow window_ns) {
  const auto msg = al_recv();
  if (al_eq(msg, al_sym("stop"))) {
    (void)(sup_kill_all(al_reverse(children)));
    (void)(sup_send_notice(parent, al_sym("sup-stopped"), al_self()));
    return al_sym("stopped");
  } else if (!al_is_pair(msg)) {
    return sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns);
  } else {
    const auto tag = al_head(msg);
    const auto rest1 = al_tail(msg);
    if (al_eq(tag, al_sym("exit")) && al_is_pair(rest1) && al_is_pair(al_tail(rest1))) {
      const auto dead_pid = al_head(rest1);
      const auto reason = al_head(al_tail(rest1));
      if (!al_is_pid(dead_pid)) {
        return sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns);
      } else if (al_equal(dead_pid, parent)) {
        (void)(sup_kill_all(al_reverse(children)));
        if (al_eq(reason, al_sym("normal"))) {
          return al_sym("parent-exit");
        } else {
          throw std::runtime_error(al_str(al_cat("supervisor: parent exited: ", al_str(reason))));
        }
      } else {
        const auto sp = sup_split_at(children, dead_pid, {});
        if (al_is_null(sp)) {
          return sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns);
        } else {
          const auto prefix_rev = al_at_c<0>(sp);
          const auto entry = al_at_c<1>(sp);
          const auto suffix = al_at_c<2>(sp);
          const auto child_pid = al_at_c<0>(entry);
          const auto cid = al_at_c<1>(entry);
          if (al_eq(reason, al_sym("normal"))) {
            (void)(sup_send_notice(parent, al_sym("child-done"), cid, child_pid));
            return sup_loop(
              parent,
              strategy,
              sup_rev_append(prefix_rev, suffix),
              restart_ts,
              max_restarts,
              window_ns
            );
          } else {
            const auto now = al_sys_time_ns();
            const auto recent = al_cons(now, sup_prune_ts(restart_ts, now, window_ns, {}));
            const auto recent_count = al_len(recent);
            if (recent_count > max_restarts) {
              (void)(sup_kill_all(sup_rev_append(suffix, prefix_rev)));
              (void)(sup_send_notice(
                parent,
                al_sym("sup-max-restarts"),
                cid,
                child_pid,
                al_fx_sub(recent_count, int64_t{1})
              ));
              return al_sym("max-restarts");
            } else {
              return sup_loop(
                parent,
                strategy,
                [&]() -> AlVal {
                  const auto xar_case_k = strategy;
                  if (al_equal(xar_case_k, al_sym("one-for-one"))) {
                    return sup_restart_one(parent, entry, prefix_rev, suffix, recent_count);
                  } else if (al_equal(xar_case_k, al_sym("one-for-all"))) {
                    return sup_restart_all(parent, children, entry, prefix_rev, suffix, recent_count);
                  } else if (al_equal(xar_case_k, al_sym("rest-for-one"))) {
                    return sup_restart_rest(parent, entry, prefix_rev, suffix, recent_count);
                  } else {
                    return nullptr;
                  }
                }(),
                recent,
                max_restarts,
                window_ns
              );
            }
          }
        }
      }
    } else if (al_eq(tag, al_sym("which-children")) && al_is_pair(rest1)) {
      {
        const auto reply_to = al_head(rest1);
        if (al_is_pid(reply_to)) {
          (void)(al_send(reply_to, al_list(al_sym("children"), sup_child_summary(children, {}))));
        }
      }
      return sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns);
    } else if (al_eq(tag, al_sym("stop")) && al_is_pair(rest1)) {
      (void)(sup_kill_all(al_reverse(children)));
      {
        const auto reply_to = al_head(rest1);
        if (al_is_pid(reply_to)) {
          (void)(al_send(reply_to, al_list(al_sym("sup-stopped"), al_self())));
        } else {
          (void)(sup_send_notice(parent, al_sym("sup-stopped"), al_self()));
        }
      }
      return al_sym("stopped");
    } else {
      return sup_loop(parent, strategy, children, restart_ts, max_restarts, window_ns);
    }
  }
}

/// Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
/// children, notifies parent, and loops.
// local
// effects: (!io !actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] AlSym sup_entry(AlPid<SupNotice> parent, SupStrategy strategy, std::vector<ChildSpec<I, R>> child_specs, SupRestarts max_restarts, SupWindow max_seconds) {
  (void)(trap_exit(true));
  const auto win_sec = [&]() -> AlVal {
    if (max_seconds < int64_t{1}) {
      return int64_t{1};
    } else if (max_seconds > int64_t{1000000000}) {
      return int64_t{1000000000};
    } else {
      return max_seconds;
    }
  }();
  const auto window_ns = al_fx_mul(win_sec, int64_t{1000000000});
  const auto children = sup_spawn_all(child_specs, {});
  (void)(sup_send_notice(parent, al_sym("sup-ready"), al_self(), sup_child_summary(children, {})));
  return sup_loop(parent, strategy, children, {}, max_restarts, window_ns);
}

/// Spawn the supervisor actor itself, which owns starting and restarting the given specs.
// local
// effects: (!io !actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<SupCtl> sup_start(AlPid<SupNotice> parent, SupStrategy strategy, std::vector<ChildSpec<I, R>> child_specs, SupRestarts max_restarts, SupWindow max_seconds) {
  return al_spawn([=]() -> AlVal {
    return sup_entry(parent, strategy, child_specs, max_restarts, max_seconds);
  }, nullptr);
}

/// Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
/// make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
// local
template <typename A = AlVal>
[[nodiscard]] bool sup_typed_spec_p(A spec0) {
  const auto spec = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("spec"); }, [&]() { return spec0; });
  return al_truthy(al_is<ChildSpec>(spec));
}

/// Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously.
// local
template <typename A = AlVal>
[[nodiscard]] bool sup_check_typed_specs_loop(A specs0) {
  const auto specs = al_if((int64_t{0} == int64_t{1}), [&]() { return al_sym("specs"); }, [&]() { return specs0; });
  if (al_is_null(specs)) {
    return true;
  } else if (!al_is_pair(specs)) {
    throw std::runtime_error(al_str("supervisor: typed child specs must be a proper list"));
  } else if (sup_typed_spec_p(al_head(specs))) {
    return sup_check_typed_specs_loop(al_tail(specs));
  } else {
    throw std::runtime_error(al_str("supervisor: typed child spec must be a ChildSpec created by acr-child-spec"));
  }
}

/// Reject a malformed typed child-spec list in the caller before spawning the supervisor or children.
// local
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] bool sup_check_typed_specs(std::vector<ChildSpec<I, R>> specs) {
  return sup_check_typed_specs_loop(specs);
}

/// Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
/// Taking !e here is what stops a pure caller from smuggling in an effectful child.
// effects: !e
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] ChildSpec<I, R> acr_child_spec(I id, std::type_identity_t<std::function<R()>> start) {
  return make_childspec(id, start);
}

/// Start a supervisor over typed child specs with an explicit sliding intensity window
/// (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
// effects: (!io !actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<SupCtl> start_supervisor_typed_opts(AlSym strategy, std::vector<ChildSpec<I, R>> child_specs, int64_t max_restarts, int64_t max_seconds) {
  (void)(sup_check_intensity(max_restarts, max_seconds));
  (void)(sup_check_typed_specs(child_specs));
  (void)(sup_check_typed_ids(child_specs, {}));
  return sup_start(
    al_self(),
    sup_check_strategy(strategy),
    child_specs,
    max_restarts,
    max_seconds
  );
}

/// Start a supervisor over typed child specs with the default 60-second restart-intensity window.
// effects: (!io !actors !e)
template <typename I = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<SupCtl> start_supervisor_typed(AlSym strategy, std::vector<ChildSpec<I, R>> child_specs, int64_t max_restarts) {
  return start_supervisor_typed_opts(strategy, child_specs, max_restarts, int64_t{60});
}

/// Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args.
// local
// effects: !dyn
template <typename E = AlVal, typename I = AlVal, typename R = AlVal>
[[nodiscard]] LegacySpec<I, R> legacy_child_spec(E spec0) {
  const auto spec = al_nth(int64_t{0}, al_list(spec0, al_sym("spec")));
  const auto cfn = al_nth(int64_t{1}, spec);
  const auto cargs = al_nth(int64_t{2}, spec);
  return make_childspec(
    al_nth(int64_t{0}, spec),
    [=]() -> AlVal {
      return al_apply(cfn, cargs);
    }
  );
}

/// Convert a validated legacy child-spec list into typed specs, preserving declaration order.
// local
// effects: !dyn
template <typename E = AlVal, typename I = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<LegacySpec<I, R>> legacy_child_specs(std::vector<E> specs, std::vector<LegacySpec<I, R>> acc) {
  if (al_list_empty(specs)) {
    return al_reverse(acc);
  } else {
    return legacy_child_specs(al_tail(specs), al_cons(legacy_child_spec(al_head(specs)), acc));
  }
}

/// Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
/// typed specs.
// local
// effects: (!io !actors !dyn)
template <typename E = AlVal>
[[nodiscard]] AlPid<SupCtl> sup_start_legacy(AlPid<SupNotice> parent, SupStrategy strategy, std::vector<E> child_specs, int64_t max_restarts, int64_t max_seconds) {
  (void)(sup_check_intensity(max_restarts, max_seconds));
  (void)(sup_validate_specs(child_specs, {}));
  return sup_start(
    parent,
    strategy,
    legacy_child_specs(child_specs, {}),
    max_restarts,
    max_seconds
  );
}

/// Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
/// child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
// effects: (!io !actors !dyn)
template <typename E = AlVal>
[[nodiscard]] AlPid<SupCtl> start_supervisor_opts(AlSym strategy, std::vector<E> child_specs, int64_t max_restarts, int64_t max_seconds) {
  return sup_start_legacy(
    al_self(),
    sup_check_strategy(strategy),
    child_specs,
    max_restarts,
    max_seconds
  );
}

/// Start a supervisor actor with a default 60-second sliding restart-intensity window.
/// Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
// effects: (!io !actors !dyn)
template <typename S = AlVal, typename E = AlVal>
[[nodiscard]] AlPid<SupCtl> start_supervisor(S strategy_or_parent, std::vector<E> child_specs, int64_t max_restarts) {
  if (al_is_pid(strategy_or_parent)) {
    const auto parent = al_nth(int64_t{0}, al_list(strategy_or_parent, al_sym("pid")));
    return sup_start_legacy(parent, al_sym("one-for-one"), child_specs, max_restarts, int64_t{60});
  } else if (al_is_sym(strategy_or_parent)) {
    return sup_start_legacy(
      al_self(),
      sup_check_strategy(al_sym(al_str(strategy_or_parent))),
      child_specs,
      max_restarts,
      int64_t{60}
    );
  } else {
    throw std::runtime_error(al_str(al_cat("supervisor: expected strategy symbol or parent pid, got: ", al_str(strategy_or_parent))));
  }
}

}  // namespace acr_supervisor

