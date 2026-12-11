// [Alien pure view (cpp) | 46 fns, 0 structs | 2 effectful]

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }

[[nodiscard]] AlVal xal_t21_parse_op(auto x, bool signed_);
[[nodiscard]] std::string xal_t21_st_nt_xif(std::string len_src);
[[nodiscard]] bool xal_t21_st_all_stubs_p(XalStrlist xs, bool want);

/// Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot.
[[nodiscard]] bool xal_t21_vec_head_p(std::string hs) {
  return (al_equal(hs, "vec") || al_equal(hs, "!vec") || al_equal(hs, "&vec"));
}

/// Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings.
[[nodiscard]] bool xal_t21_lenvec_head_p(std::string hs) {
  return (al_equal(hs, "f64-vec") ||
    al_equal(hs, "i64-vec") ||
    al_equal(hs, "f32-vec") ||
    al_equal(hs, "i32-vec") ||
    al_equal(hs, "u8-vec") ||
    al_equal(hs, "!f64-vec") ||
    al_equal(hs, "!i64-vec") ||
    al_equal(hs, "!f32-vec") ||
    al_equal(hs, "!i32-vec") ||
    al_equal(hs, "!u8-vec") ||
    al_equal(hs, "&f64-vec") ||
    al_equal(hs, "&i64-vec") ||
    al_equal(hs, "&f32-vec") ||
    al_equal(hs, "&i32-vec") ||
    al_equal(hs, "&u8-vec"));
}

/// True for an exact integer literal (non-float number).
[[nodiscard]] bool xal_t21_int_lit_p(auto x) {
  return (al_is_int(x) && (!al_is_f64(x)));
}

/// Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input.
[[nodiscard]] bool xal_t21_in_bound_p(auto x, int64_t lim) {
  return (xal_t21_int_lit_p(x) && (x >= (int64_t{0} - lim)) && (x <= lim));
}

/// Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`).
[[nodiscard]] bool xal_t21_prim_type_p(std::string s) {
  return al_truthy(xal_t15_member_p(
    s,
    sexp(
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
      "dyn",
      "num",
      "number"
    )
  ));
}

/// Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`).
[[nodiscard]] std::optional<std::string> xal_t21_len_sym_name(auto x) {
  if (!al_is_sym(x)) {
    return std::nullopt;
  } else {
    const auto s = al_string_downcase(al_str(x));
    if (al_len(s) == int64_t{0}) {
      return std::nullopt;
    } else if (al_at_c<0>(s) == int64_t{33}) {
      return std::nullopt;
    } else if (xal_t21_prim_type_p(s)) {
      return std::nullopt;
    } else {
      return s;
    }
  }
}

/// Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound.
[[nodiscard]] AlVal xal_t21_insert(std::string v, auto c, auto ts, auto acc) {
  if (al_equal(c, int64_t{0})) {
    return al_cons(true, al_append(al_reverse(acc), ts));
  } else if (al_is_null(ts)) {
    return al_cons(true, al_reverse(al_cons(al_cons(v, c), acc)));
  } else {
    const auto e = al_head(ts);
    if (al_truthy(xal_t18_str_lt_p(v, al_head(e)))) {
      return al_cons(true, al_append(al_reverse(al_cons(al_cons(v, c), acc)), ts));
    } else if (al_truthy(xal_t18_str_lt_p(al_head(e), v))) {
      return xal_t21_insert(v, c, al_tail(ts), al_cons(e, acc));
    } else {
      const auto n = (c + al_tail(e));
      if (!(xal_t21_in_bound_p(n, int64_t{1073741824}))) {
        return nullptr;
      } else if (al_equal(n, int64_t{0})) {
        return al_cons(true, al_append(al_reverse(acc), al_tail(ts)));
      } else {
        return al_cons(true, al_append(al_reverse(al_cons(al_cons(v, n), acc)), al_tail(ts)));
      }
    }
  }
}

/// Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow.
[[nodiscard]] AlVal xal_t21_insert_all(auto xs, auto ts) {
  if (al_is_null(xs)) {
    return al_cons(true, ts);
  } else {
    const auto e = al_head(xs);
    const auto r = al_if(xal_t21_in_bound_p(al_tail(e), int64_t{1073741824}), [&]() { return xal_t21_insert(al_head(e), al_tail(e), ts, nullptr); }, [&]() { return nullptr; });
    if (al_is_null(r)) {
      return nullptr;
    } else {
      return xal_t21_insert_all(al_tail(xs), al_tail(r));
    }
  }
}

/// Scales a canonical term list by exact integer `k` within the 2^30 work bound.
[[nodiscard]] AlVal xal_t21_scale_terms(auto ts, auto k, auto acc) {
  if (al_is_null(ts)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto n = (k * al_tail(al_head(ts)));
    if (xal_t21_in_bound_p(n, int64_t{1073741824})) {
      return xal_t21_scale_terms(
        al_tail(ts),
        k,
        al_if(al_equal(n, int64_t{0}), [&]() { return acc; }, [&]() { return al_cons(al_cons(al_head(al_head(ts)), n), acc); })
      );
    } else {
      return nullptr;
    }
  }
}

/// Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap.
[[nodiscard]] AlVal xal_t21_work_add(auto a, auto b) {
  if (al_truthy(a) && al_truthy(b)) {
    const auto c = (al_head(a) + al_head(b));
    const auto r = xal_t21_insert_all(al_nth(int64_t{1}, b), al_nth(int64_t{1}, a));
    if (al_truthy(r) &&
      xal_t21_in_bound_p(c, int64_t{1073741824}) &&
      (xal_list_len(al_tail(r)) <= int64_t{16})) {
      return al_list(c, al_tail(r));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Scales one work form by exact integer `k` within the 2^30 work bound.
[[nodiscard]] AlVal xal_t21_work_scale(auto a, auto k) {
  if (al_truthy(a) && xal_t21_in_bound_p(k, int64_t{1073741824})) {
    const auto c = (al_head(a) * k);
    const auto r = xal_t21_scale_terms(al_nth(int64_t{1}, a), k, nullptr);
    if (al_truthy(r) && xal_t21_in_bound_p(c, int64_t{1073741824})) {
      return al_list(c, al_tail(r));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Checks that every final canonical coefficient lies within `[-lim, lim]`.
[[nodiscard]] bool xal_t21_coeffs_in_bound_p(auto ts, int64_t lim) {
  if (al_is_null(ts)) {
    return true;
  } else if (xal_t21_in_bound_p(al_tail(al_head(ts)), lim)) {
    return xal_t21_coeffs_in_bound_p(al_tail(ts), lim);
  } else {
    return false;
  }
}

/// Pushes child operands of a length application onto the parser budget worklist at `depth`.
[[nodiscard]] AlVal xal_t21_push_nodes(auto xs, int64_t depth, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xal_t21_push_nodes(al_tail(xs), depth, al_cons(al_cons(al_head(xs), depth), acc));
  }
}

/// Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`).
[[nodiscard]] bool xal_t21_scan(auto pending, int64_t count, XalStrset names, bool signed_) {
  if (al_is_null(pending)) {
    return (xal_list_len(al_map_keys(names)) <= int64_t{8});
  } else if ((count >= int64_t{32}) || (al_tail(al_head(pending)) > int64_t{8})) {
    return false;
  } else {
    const auto node = al_head(al_head(pending));
    const auto depth = al_tail(al_head(pending));
    const auto rem = al_tail(pending);
    if (al_is_pair(node)) {
      if (al_truthy(xal_xif_proper_list_p(node))) {
        return xal_t21_scan(
          xal_t21_push_nodes(al_tail(node), al_fx_add(depth, int64_t{1}), rem),
          al_fx_add(count, int64_t{1}),
          names,
          signed_
        );
      } else {
        return false;
      }
    } else if (xal_t21_int_lit_p(node) && (!signed_) && (node < int64_t{0})) {
      return false;
    } else {
      const auto nm = xal_t21_len_sym_name(node);
      return xal_t21_scan(
        rem,
        al_fx_add(count, int64_t{1}),
        al_if(al_truthy(nm), [&]() { return al_put(names, nm, true); }, [&]() { return names; }),
        signed_
      );
    }
  }
}

/// Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget.
[[nodiscard]] AlVal xal_t21_parse_work(auto x, bool signed_) {
  const auto nm = xal_t21_len_sym_name(x);
  if (xal_t21_in_bound_p(x, int64_t{1048576})) {
    return al_list(x, nullptr);
  } else if (xal_t21_int_lit_p(x)) {
    return nullptr;
  } else if (al_truthy(nm)) {
    return al_list(int64_t{0}, al_list(al_cons(nm, int64_t{1})));
  } else if (al_is_pair(x) &&
    al_truthy(xal_xif_proper_list_p(x)) &&
    al_is_sym(al_head(x)) &&
    (!al_is_null(al_head(x)))) {
    return xal_t21_parse_op(x, signed_);
  } else {
    return nullptr;
  }
}

/// Folds a validated `+` operand list left to right within work bounds.
[[nodiscard]] AlVal xal_t21_parse_sum(auto xs, auto w, bool signed_) {
  if (al_is_null(xs) || al_is_null(w)) {
    return w;
  } else {
    return xal_t21_parse_sum(
      al_tail(xs),
      xal_t21_work_add(w, xal_t21_parse_work(al_head(xs), signed_)),
      signed_
    );
  }
}

/// Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application.
[[nodiscard]] AlVal xal_t21_parse_op(auto x, bool signed_) {
  const auto op = al_str(al_head(x));
  const auto xs = al_tail(x);
  const auto n = xal_list_len(xs);
  if (al_equal(op, "+")) {
    if ((n >= int64_t{2}) && (n <= int64_t{8})) {
      return xal_t21_parse_sum(xs, al_list(int64_t{0}, nullptr), signed_);
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "-")) {
    if (n == int64_t{2}) {
      return xal_t21_work_add(
        xal_t21_parse_work(al_head(xs), signed_),
        xal_t21_work_scale(xal_t21_parse_work(al_nth(int64_t{1}, xs), signed_), int64_t{-1})
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "*")) {
    if (!(n == int64_t{2})) {
      return nullptr;
    } else if (xal_t21_in_bound_p(al_head(xs), int64_t{1048576})) {
      if (signed_ || (al_head(xs) >= int64_t{0})) {
        return xal_t21_work_scale(xal_t21_parse_work(al_nth(int64_t{1}, xs), signed_), al_head(xs));
      } else {
        return nullptr;
      }
    } else if (xal_t21_in_bound_p(al_nth(int64_t{1}, xs), int64_t{1048576})) {
      if (signed_ || (al_nth(int64_t{1}, xs) >= int64_t{0})) {
        return xal_t21_work_scale(xal_t21_parse_work(al_head(xs), signed_), al_nth(int64_t{1}, xs));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants.
[[nodiscard]] bool xal_t21_vlin_ok_p(auto expr, bool signed_) {
  if (!(xal_t21_scan(al_list(al_cons(expr, int64_t{1})), int64_t{0}, AlMap{}, signed_))) {
    return false;
  } else {
    const auto w = xal_t21_parse_work(expr, signed_);
    return ((!al_is_null(w)) &&
      xal_t21_in_bound_p(al_head(w), int64_t{1048576}) &&
      xal_t21_coeffs_in_bound_p(al_nth(int64_t{1}, w), int64_t{1048576}) &&
      (signed_ || (!(al_is_null(al_nth(int64_t{1}, w)))) || (al_head(w) >= int64_t{0})));
  }
}

/// True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc.
[[nodiscard]] bool xal_t21_vec_form_p(auto x) {
  if (al_is_pair(x) &&
    al_truthy(xal_xif_proper_list_p(x)) &&
    al_is_sym(al_head(x)) &&
    (!al_is_null(al_head(x)))) {
    const auto hs = al_string_downcase(al_str(al_head(x)));
    const auto n = xal_list_len(x);
    return ((xal_t21_vec_head_p(hs) && (n == int64_t{3})) ||
      (xal_t21_lenvec_head_p(hs) && (n == int64_t{2})));
  } else {
    return false;
  }
}

/// Length slot of a validated `xal-t21-vec-form-p` vector type.
[[nodiscard]] AlVal xal_t21_vec_len_of(auto x) {
  if (xal_list_len(x) == int64_t{3}) {
    return al_nth(int64_t{2}, x);
  } else {
    return al_nth(int64_t{1}, x);
  }
}

/// Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression).
[[nodiscard]] bool xal_t21_vec_type_ok_p(auto x) {
  const auto l = xal_t21_vec_len_of(x);
  if (xal_t21_int_lit_p(l)) {
    return ((l >= int64_t{0}) && (l <= int64_t{1048576}));
  } else if (al_is_sym(l)) {
    return (!al_is_null(xal_t21_len_sym_name(l)));
  } else if (al_is_pair(l)) {
    return xal_t21_vlin_ok_p(l, false);
  } else {
    return false;
  }
}

/// Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation.
[[nodiscard]] AlVal xal_t21_vec_push_types(auto x, auto rem) {
  if (xal_list_len(x) == int64_t{3}) {
    return al_cons(al_nth(int64_t{1}, x), rem);
  } else {
    return rem;
  }
}

/// Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type.
[[nodiscard]] bool xal_t21_rec_fields_ok_p(auto items) {
  if (!al_is_pair(items)) {
    return true;
  } else if (al_is_sym(al_head(items)) &&
    (!al_is_null(al_head(items))) &&
    al_equal(al_string_downcase(al_str(al_head(items))), "&open")) {
    return true;
  } else {
    const auto it = al_head(items);
    const auto fty = [&]() -> AlVal {
      if (!(al_is_pair(it) && al_is_pair(al_tail(it)))) {
        return nullptr;
      } else if (al_is_pair(al_tail(al_tail(it)))) {
        return al_nth(int64_t{2}, it);
      } else {
        return al_nth(int64_t{1}, it);
      }
    }();
    if (xal_t21_vec_form_p(fty) && al_is_pair(xal_t21_vec_len_of(fty))) {
      return false;
    } else {
      return xal_t21_rec_fields_ok_p(al_tail(items));
    }
  }
}

/// Canonical XIF1 feature marker string for Wave-T21.
[[nodiscard]] std::string xal_t21_marker_str() {
  return "(__xa_xif_feat \"t21\")";
}

/// Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix.
[[nodiscard]] bool xal_t21_desc_str_p(std::string s) {
  const auto idx = al_string_find(s, "#L:", int64_t{0});
  if (idx < int64_t{0}) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(al_sub(s, al_fx_add(idx, int64_t{3}), al_len(s)));
    return (al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_null(al_tail(al_at_c<1>(r))) &&
      xal_t21_vlin_ok_p(al_head(al_at_c<1>(r)), true));
  }
}

/// Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears.
[[nodiscard]] bool xal_t21_types_need_p(auto stk, int64_t n) {
  if (al_is_null(stk)) {
    return false;
  } else if (n > int64_t{100000}) {
    throw std::runtime_error(al_str("XIF1: length feature scan exceeds the type budget"));
  } else if (al_is_str(al_head(stk))) {
    if (al_string_find(al_head(stk), "#L:", int64_t{0}) >= int64_t{0}) {
      return true;
    } else {
      return xal_t21_types_need_p(al_tail(stk), al_fx_add(n, int64_t{1}));
    }
  } else if (!(al_is_pair(al_head(stk)) && al_truthy(xal_xif_proper_list_p(al_head(stk))))) {
    return xal_t21_types_need_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  } else if (!(al_is_sym(al_head(al_head(stk))) && (!al_is_null(al_head(al_head(stk)))))) {
    return xal_t21_types_need_p(
      xal_xif_push_elems(al_head(stk), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    const auto hs = al_string_downcase(al_str(al_head(x)));
    if (al_equal(hs, "quote")) {
      return xal_t21_types_need_p(rem, al_fx_add(n, int64_t{1}));
    } else if (xal_t21_vec_form_p(x)) {
      if (al_is_pair(xal_t21_vec_len_of(x))) {
        return true;
      } else {
        return xal_t21_types_need_p(xal_t21_vec_push_types(x, rem), al_fx_add(n, int64_t{1}));
      }
    } else if (al_equal(hs, "record") || al_equal(hs, "!record") || al_equal(hs, "&record")) {
      return xal_t21_types_need_p(xal_xif_rec_push_types(al_tail(x), rem), al_fx_add(n, int64_t{1}));
    } else if (al_equal(hs, "fn") && al_is_pair(al_tail(x)) && al_is_pair(al_tail(al_tail(x)))) {
      const auto rem1 = al_cons(al_nth(int64_t{2}, x), rem);
      return xal_t21_types_need_p(
        al_if(al_truthy(xal_xif_proper_list_p(al_nth(int64_t{1}, x))), [&]() { return al_append(al_nth(int64_t{1}, x), rem1); }, [&]() { return rem1; }),
        al_fx_add(n, int64_t{1})
      );
    } else if (al_equal(hs, "dyn") && al_is_pair(al_tail(x)) && al_is_pair(al_nth(int64_t{1}, x))) {
      return xal_t21_types_need_p(xal_t18_dyn_push_types(x, rem), al_fx_add(n, int64_t{1}));
    } else {
      return xal_t21_types_need_p(xal_xif_push_elems(al_tail(x), rem), al_fx_add(n, int64_t{1}));
    }
  }
}

/// Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`.
[[nodiscard]] AlVal xal_t21_where_types(auto xs, auto acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else if (al_is_sym(al_head(xs)) &&
    (!al_is_null(al_head(xs))) &&
    al_equal(al_string_downcase(al_str(al_head(xs))), ":where")) {
    return al_append(al_tail(xs), acc);
  } else {
    return xal_t21_where_types(al_tail(xs), acc);
  }
}

/// Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form.
[[nodiscard]] AlVal xal_t21_def_types(auto f, auto acc) {
  if (!(al_is_pair(f) && al_is_pair(al_tail(f)) && al_is_pair(al_tail(al_tail(f))))) {
    return acc;
  } else {
    const auto hdr = al_nth(int64_t{1}, f);
    const auto a1 = al_if(al_is_pair(hdr), [&]() { return xal_t21_where_types(al_tail(hdr), acc); }, [&]() { return acc; });
    const auto a2 = xal_xif_stub_param_types(al_nth(int64_t{2}, f), a1);
    const auto tail = al_tail(al_tail(al_tail(f)));
    if (al_is_pair(tail) &&
      al_is_sym(al_head(tail)) &&
      al_equal(al_str(al_head(tail)), "->") &&
      al_is_pair(al_tail(tail))) {
      return al_cons(al_nth(int64_t{1}, tail), a2);
    } else {
      return a2;
    }
  }
}

/// Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples.
[[nodiscard]] AlVal xal_t21_tmethods_types(auto ms, auto acc) {
  if (!al_is_pair(ms)) {
    return acc;
  } else {
    const auto m = al_head(ms);
    return xal_t21_tmethods_types(
      al_tail(ms),
      al_if((al_is_pair(m) && al_is_pair(al_tail(m)) && al_is_pair(al_tail(al_tail(m)))), [&]() { return xal_xif_stub_param_types(al_nth(int64_t{1}, m), al_cons(al_nth(int64_t{2}, m), acc)); }, [&]() { return acc; })
    );
  }
}

/// Collects associated-type RHS types from `__xa_impl_meta2` bindings.
[[nodiscard]] AlVal xal_t21_binds_types(auto bs, auto acc) {
  if (!al_is_pair(bs)) {
    return acc;
  } else {
    return xal_t21_binds_types(
      al_tail(bs),
      al_if((al_is_pair(al_head(bs)) && al_is_pair(al_tail(al_head(bs)))), [&]() { return al_cons(al_nth(int64_t{1}, al_head(bs)), acc); }, [&]() { return acc; })
    );
  }
}

/// Collects descriptor codes and raw field types from `__xa_data_meta` variants.
[[nodiscard]] AlVal xal_t21_data_types(auto vmeta, auto rawvars, auto acc) {
  if (al_is_pair(vmeta)) {
    const auto v = al_head(vmeta);
    return xal_t21_data_types(
      al_tail(vmeta),
      rawvars,
      al_if((al_is_pair(v) && (xal_list_len(v) >= int64_t{4}) && al_is_pair(al_nth(int64_t{3}, v))), [&]() { return al_append(al_nth(int64_t{3}, v), acc); }, [&]() { return acc; })
    );
  } else if (al_is_pair(rawvars)) {
    const auto v = al_head(rawvars);
    return xal_t21_data_types(
      nullptr,
      al_tail(rawvars),
      al_if((al_is_pair(v) && al_is_pair(al_tail(v))), [&]() { return al_append(al_tail(v), acc); }, [&]() { return acc; })
    );
  } else {
    return acc;
  }
}

/// Collects signature types from a template's `def` forms and `links` stubs.
[[nodiscard]] AlVal xal_t21_defs_links_types(auto defs, auto links, auto acc) {
  if (al_is_pair(defs)) {
    return xal_t21_defs_links_types(al_tail(defs), links, xal_t21_def_types(al_head(defs), acc));
  } else if (al_is_pair(links)) {
    const auto e = al_head(links);
    return xal_t21_defs_links_types(
      nullptr,
      al_tail(links),
      al_if((al_is_pair(e) && (xal_list_len(e) >= int64_t{6}) && al_is_pair(al_nth(int64_t{5}, e))), [&]() { return xal_t21_def_types(al_nth(int64_t{5}, e), acc); }, [&]() { return acc; })
    );
  } else {
    return acc;
  }
}

/// Extracts the type-position worklist of a parsed XIF1 metadata record `f` (a `__xa_newtype_meta` contributes its base type).
[[nodiscard]] AlVal xal_t21_meta_form_types(auto f) {
  const auto h = al_string_downcase(al_str(al_head(f)));
  const auto ml = xal_list_len(f);
  if (al_equal(h, "__xa_type_meta")) {
    const auto a0 = al_if((ml >= int64_t{5}), [&]() { return al_list(al_nth(int64_t{4}, f)); }, [&]() { return nullptr; });
    if ((ml == int64_t{6}) &&
      al_is_pair(al_nth(int64_t{5}, f)) &&
      al_is_sym(al_head(al_nth(int64_t{5}, f))) &&
      al_equal(al_string_downcase(al_str(al_head(al_nth(int64_t{5}, f)))), "ctr") &&
      al_is_pair(al_tail(al_nth(int64_t{5}, f)))) {
      return al_cons(al_nth(int64_t{1}, al_nth(int64_t{5}, f)), a0);
    } else {
      return a0;
    }
  } else if (al_equal(h, "__xa_struct_meta")) {
    const auto a0 = al_if(((ml >= int64_t{4}) && al_is_pair(al_nth(int64_t{3}, f))), [&]() { return al_nth(int64_t{3}, f); }, [&]() { return nullptr; });
    if ((ml >= int64_t{6}) && al_is_pair(al_nth(int64_t{5}, f))) {
      return al_append(al_nth(int64_t{5}, f), a0);
    } else {
      return a0;
    }
  } else if (al_equal(h, "__xa_data_meta")) {
    return xal_t21_data_types(
      al_if((ml >= int64_t{4}), [&]() { return al_nth(int64_t{3}, f); }, [&]() { return nullptr; }),
      al_if((ml >= int64_t{7}), [&]() { return al_nth(int64_t{6}, f); }, [&]() { return nullptr; }),
      nullptr
    );
  } else if (al_equal(h, "__xa_trait_meta") || al_equal(h, "__xa_trait_meta2")) {
    if (ml >= int64_t{5}) {
      return xal_t21_tmethods_types(al_nth(int64_t{4}, f), nullptr);
    } else {
      return nullptr;
    }
  } else if (al_equal(h, "__xa_impl_meta2")) {
    if (ml >= int64_t{6}) {
      return xal_t21_binds_types(al_nth(int64_t{5}, f), nullptr);
    } else {
      return nullptr;
    }
  } else if (al_equal(h, "__xa_tgen_meta")) {
    return xal_t21_defs_links_types(
      al_if((ml >= int64_t{4}), [&]() { return al_list(al_nth(int64_t{3}, f)); }, [&]() { return nullptr; }),
      al_if((ml >= int64_t{5}), [&]() { return al_nth(int64_t{4}, f); }, [&]() { return nullptr; }),
      nullptr
    );
  } else if (al_equal(h, "__xa_pimpl_meta")) {
    return xal_t21_defs_links_types(
      al_if((ml >= int64_t{7}), [&]() { return al_nth(int64_t{6}, f); }, [&]() { return nullptr; }),
      al_if((ml >= int64_t{8}), [&]() { return al_nth(int64_t{7}, f); }, [&]() { return nullptr; }),
      nullptr
    );
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return xal_t21_defs_links_types(
      al_if((ml >= int64_t{5}), [&]() { return al_list(al_nth(int64_t{4}, f)); }, [&]() { return nullptr; }),
      al_if((ml >= int64_t{6}), [&]() { return al_nth(int64_t{5}, f); }, [&]() { return nullptr; }),
      nullptr
    );
  } else if (al_equal(h, "__xa_newtype_meta")) {
    if (ml >= int64_t{5}) {
      return al_list(al_nth(int64_t{4}, f));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor).
[[nodiscard]] bool xal_t21_meta_needs_marker_p(std::string m) {
  if ((al_string_find(m, "vec", int64_t{0}) < int64_t{0}) &&
    (al_string_find(m, "#L:", int64_t{0}) < int64_t{0})) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(m);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_pair(al_head(al_at_c<1>(r))))) {
      return false;
    } else {
      return xal_t21_types_need_p(xal_t21_meta_form_types(al_head(al_at_c<1>(r))), int64_t{0});
    }
  }
}

/// True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types).
[[nodiscard]] bool xal_t21_stub_needs_marker_p(std::string stub) {
  if (al_string_find(stub, "vec", int64_t{0}) < int64_t{0}) {
    return false;
  } else {
    const auto r = al_try_parse_lisp(stub);
    if (!(al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_pair(al_head(al_at_c<1>(r))))) {
      return false;
    } else {
      return xal_t21_types_need_p(xal_t21_def_types(al_head(al_at_c<1>(r)), nullptr), int64_t{0});
    }
  }
}

/// Scans an interface's metadata list for any record requiring the `t21` marker.
[[nodiscard]] bool xal_t21_metas_need_marker_p(XalStrlist ms) {
  if (al_is_null(ms)) {
    return false;
  } else if (xal_t21_meta_needs_marker_p(al_head(ms))) {
    return true;
  } else {
    return xal_t21_metas_need_marker_p(al_tail(ms));
  }
}

/// Scans an interface's parsed signature vector list for any stub requiring the `t21` marker.
[[nodiscard]] bool xal_t21_sigs_need_marker_p(XalVeclist sigs) {
  if (al_is_null(sigs)) {
    return false;
  } else if (xal_t21_stub_needs_marker_p(al_at_c<2>(al_head(sigs)))) {
    return true;
  } else {
    return xal_t21_sigs_need_marker_p(al_tail(sigs));
  }
}

/// Validates every compound length and `#L:` descriptor string in a metadata type worklist.
[[nodiscard]] bool xal_t21_types_valid_p(auto stk, int64_t n) {
  if (al_is_null(stk)) {
    return true;
  } else if (n > int64_t{100000}) {
    return false;
  } else if (al_is_str(al_head(stk))) {
    if (al_string_find(al_head(stk), "#L:", int64_t{0}) >= int64_t{0}) {
      return (xal_t21_desc_str_p(al_head(stk)) &&
        xal_t21_types_valid_p(al_tail(stk), al_fx_add(n, int64_t{1})));
    } else {
      return xal_t21_types_valid_p(al_tail(stk), al_fx_add(n, int64_t{1}));
    }
  } else if (!(al_is_pair(al_head(stk)) && al_truthy(xal_xif_proper_list_p(al_head(stk))))) {
    return xal_t21_types_valid_p(al_tail(stk), al_fx_add(n, int64_t{1}));
  } else if (!(al_is_sym(al_head(al_head(stk))) && (!al_is_null(al_head(al_head(stk)))))) {
    return xal_t21_types_valid_p(
      xal_xif_push_elems(al_head(stk), al_tail(stk)),
      al_fx_add(n, int64_t{1})
    );
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    const auto hs = al_string_downcase(al_str(al_head(x)));
    if (al_equal(hs, "quote")) {
      return xal_t21_types_valid_p(rem, al_fx_add(n, int64_t{1}));
    } else if (xal_t21_vec_form_p(x)) {
      return (xal_t21_vec_type_ok_p(x) &&
        xal_t21_types_valid_p(xal_t21_vec_push_types(x, rem), al_fx_add(n, int64_t{1})));
    } else if (al_equal(hs, "record") || al_equal(hs, "!record") || al_equal(hs, "&record")) {
      return (xal_t21_rec_fields_ok_p(al_tail(x)) &&
        xal_t21_types_valid_p(xal_xif_rec_push_types(al_tail(x), rem), al_fx_add(n, int64_t{1})));
    } else if (al_equal(hs, "fn") && al_is_pair(al_tail(x)) && al_is_pair(al_tail(al_tail(x)))) {
      const auto rem1 = al_cons(al_nth(int64_t{2}, x), rem);
      return xal_t21_types_valid_p(
        al_if(al_truthy(xal_xif_proper_list_p(al_nth(int64_t{1}, x))), [&]() { return al_append(al_nth(int64_t{1}, x), rem1); }, [&]() { return rem1; }),
        al_fx_add(n, int64_t{1})
      );
    } else if (al_equal(hs, "dyn") && al_is_pair(al_tail(x)) && al_is_pair(al_nth(int64_t{1}, x))) {
      return xal_t21_types_valid_p(xal_t18_dyn_push_types(x, rem), al_fx_add(n, int64_t{1}));
    } else {
      return xal_t21_types_valid_p(xal_xif_push_elems(al_tail(x), rem), al_fx_add(n, int64_t{1}));
    }
  }
}

/// Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`.
[[nodiscard]] bool xal_t21_metas_vlin_ok_p(XalStrlist ms) {
  if (al_is_null(ms)) {
    return true;
  } else if ((al_string_find(al_head(ms), "vec", int64_t{0}) < int64_t{0}) &&
    (al_string_find(al_head(ms), "#L:", int64_t{0}) < int64_t{0})) {
    return xal_t21_metas_vlin_ok_p(al_tail(ms));
  } else {
    const auto r = al_try_parse_lisp(al_head(ms));
    return (al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_pair(al_at_c<1>(r)) &&
      al_is_pair(al_head(al_at_c<1>(r))) &&
      xal_t21_types_valid_p(xal_t21_meta_form_types(al_head(al_at_c<1>(r))), int64_t{0}) &&
      xal_t21_metas_vlin_ok_p(al_tail(ms)));
  }
}

/// Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed.
[[nodiscard]] bool xal_t21_iface_ok_p(XalStrlist metas, XalVeclist sigs) {
  return (xal_t21_metas_vlin_ok_p(metas) &&
    al_truthy((al_truthy(xal_t15_member_p(xal_t21_marker_str(), metas)) ? true : (!(xal_t21_metas_need_marker_p(metas) || xal_t21_sigs_need_marker_p(sigs))))));
}

/// Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation.
[[nodiscard]] std::optional<std::string> xal_t21_st_grammar() {
  const auto ok_stubs = al_list(
    "(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
    "(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
    "(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
    "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
    "(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)"
  );
  const auto bad_stubs = al_list(
    "(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
    "(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
    "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
    "(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
    "(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
    "(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)"
  );
  if (!(al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) &&
    (!(al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t99\")")))) &&
    al_is_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")))) {
    return "Self-test failed: Wave-T21 feature marker validation or dup key";
  } else if (!(xal_t21_st_all_stubs_p(ok_stubs, true))) {
    return "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub";
  } else if (!(xal_t21_st_all_stubs_p(bad_stubs, false))) {
    return "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub";
  } else if (!(al_is_null(xal_err_of(xal_xif_parse(xal_t21_st_nt_xif("(+ 2 3)")))) &&
    al_truthy(xal_err_of(xal_xif_parse(xal_t21_st_nt_xif("(* 1048576 (* 2 3))")))))) {
    return "Self-test failed: XIF1 newtype base type skipped Pillar C linear-length validation";
  } else {
    return std::nullopt;
  }
}

/// One-newtype XIF1 interface (marker plus a `__xa_newtype_meta` whose base is `(vec i64 <len>)`).
[[nodiscard]] std::string xal_t21_st_nt_xif(std::string len_src) {
  return al_cat("XIF1\nT big\nM (__xa_xif_feat \"t21\")\nM (__xa_newtype_meta \"big\" 0 () (vec i64 ", len_src, ") \"val\" nil)\n");
}

/// Checks that every stub in `xs` matches expected validity `want`.
[[nodiscard]] bool xal_t21_st_all_stubs_p(XalStrlist xs, bool want) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_eq(xal_xif_valid_stub_p("f", al_head(xs)), want)) {
    return xal_t21_st_all_stubs_p(al_tail(xs), want);
  } else {
    return false;
  }
}

/// True when an `xa-try` result trapped with an error message containing `needle`.
[[nodiscard]] bool xal_t21_st_err_has_p(auto res, std::string needle) {
  return ((!(al_eq(al_at_c<0>(res), al_sym("ok")))) &&
    al_is_str(al_at_c<1>(res)) &&
    (al_string_find(al_at_c<1>(res), needle, int64_t{0}) >= int64_t{0}));
}

/// Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups.
// effects: !try
[[nodiscard]] std::optional<std::string> xal_t21_st_provenance() {
  const auto st_t21 = "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)";
  const auto st_plain = "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)";
  const auto m_t21 = "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))";
  const auto m_t21_feat = xal_t21_marker_str();
  const auto xif_ok = al_bytes_concat(al_list("XIF1\nT\nM ", m_t21_feat, "\nS grow 1 ", st_t21, "\n"));
  const auto xif_no_s = al_bytes_concat(al_list("XIF1\nT\nS grow 1 ", st_t21, "\n"));
  const auto xif_no_m = al_bytes_concat(al_list("XIF1\nT vplus\nM ", m_t21, "\n"));
  const auto xif_bad_m = al_bytes_concat(al_list(
    "XIF1\nT vplus\nM ",
    m_t21_feat,
    "\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n"
  ));
  const auto r_a = std::vector<AlVal>{
    nullptr,
    al_list(m_t21_feat),
    al_list(std::vector<AlVal>{"grow", int64_t{1}, st_t21}),
  };
  const auto r_b_bad = std::vector<AlVal>{
    nullptr,
    nullptr,
    al_list(
      std::vector<AlVal>{
        "grow2",
        int64_t{1},
        "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)",
      }
    ),
  };
  const auto r_b_ok = std::vector<AlVal>{
    nullptr,
    nullptr,
    al_list(std::vector<AlVal>{"idv", int64_t{1}, st_plain}),
  };
  const auto r_m_ok = std::vector<AlVal>{al_list("vplus"), al_list(m_t21_feat, m_t21), nullptr};
  const auto r_m_bad = std::vector<AlVal>{al_list("vplus"), al_list(m_t21), nullptr};
  const auto imap_ab = al_put(al_put(al_put(AlMap{}, int64_t{0}, r_a), int64_t{1}, r_b_ok), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto imap_ba = al_put(al_put(al_put(AlMap{}, int64_t{0}, r_b_ok), int64_t{1}, r_a), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto imap_bad_ab = al_put(al_put(al_put(AlMap{}, int64_t{0}, r_a), int64_t{1}, r_b_bad), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto imap_bad_ba = al_put(al_put(al_put(AlMap{}, int64_t{0}, r_b_bad), int64_t{1}, r_a), int64_t{2}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto imap_m_ok = al_put(al_put(AlMap{}, int64_t{0}, r_m_ok), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto imap_m_bad = al_put(al_put(AlMap{}, int64_t{0}, r_m_bad), int64_t{1}, std::vector<AlVal>{nullptr, nullptr, nullptr});
  const auto ictx_ab = xal_xif_context(imap_ab, int64_t{3}, al_put(AlMap{}, "vec-get-or", true));
  const auto ictx_ba = xal_xif_context(imap_ba, int64_t{3}, al_put(AlMap{}, "vec-get-or", true));
  const auto ictx_bad_ab = xal_xif_context(imap_bad_ab, int64_t{3}, AlMap{});
  const auto ictx_bad_ba = xal_xif_context(imap_bad_ba, int64_t{3}, AlMap{});
  const auto ictx_m_ok = xal_xif_context(imap_m_ok, int64_t{2}, AlMap{});
  const auto ictx_m_bad = xal_xif_context(imap_m_bad, int64_t{2}, AlMap{});
  const auto cbin = al_bytes_concat(al_list(
    al_bytes_u32(int64_t{4}),
    "grow",
    al_bytes_u32(int64_t{3}),
    "idv",
    al_bytes_u32(int64_t{10}),
    "vec-get-or"
  ));
  const auto cbin_bad = al_bytes_concat(al_list(al_bytes_u32(int64_t{4}), "grow", al_bytes_u32(int64_t{5}), "grow2"));
  const auto cbin_m = al_bytes_concat(al_list(al_bytes_u32(int64_t{5}), "vplus"));
  const auto txt_ab = xal_xif_text_for(int64_t{2}, cbin, "", "", ictx_ab);
  const auto txt_ba = xal_xif_text_for(int64_t{2}, cbin, "", "", ictx_ba);
  const auto mtxt_ok = xal_xif_items_with_pins(
    xal_xif_meta_text_for(int64_t{1}, cbin_m, "", "", ictx_m_ok),
    "(xif-meta (__xa_data_base \"d\" 1000))"
  );
  const auto want = "uses Wave-T21 records without the t21 marker";
  const auto err_bad_ab = al_try([=]() -> AlVal {
    return xal_xif_text_for(int64_t{2}, cbin_bad, "", "", ictx_bad_ab);
  });
  const auto err_bad_ba = al_try([=]() -> AlVal {
    return xal_xif_text_for(int64_t{2}, cbin_bad, "", "", ictx_bad_ba);
  });
  const auto err_m_bad = al_try([=]() -> AlVal {
    return xal_xif_meta_text_for(int64_t{1}, cbin_m, "", "", ictx_m_bad);
  });
  const auto err_mi_bad = al_try([=]() -> AlVal {
    return xal_xif_meta_items(al_list(int64_t{0}), ictx_m_bad, nullptr);
  });
  const auto err_sel_bad = al_try([=]() -> AlVal {
    return xal_xif_add_sig("grow2", int64_t{2}, ictx_bad_ab, AlMap{});
  });
  if (al_truthy(xal_err_of(xal_xif_parse(xif_ok)))) {
    return "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker";
  } else if (!(al_truthy(xal_err_of(xal_xif_parse(xif_no_s))) &&
    al_truthy(xal_err_of(xal_xif_parse(xif_no_m))) &&
    al_truthy(xal_err_of(xal_xif_parse(xif_bad_m))))) {
    return "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata";
  } else if ((al_string_find(txt_ab, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", int64_t{0}) < int64_t{0}) ||
    (al_string_find(txt_ab, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", int64_t{0}) < int64_t{0}) ||
    (al_string_find(txt_ab, "(xif-ustd \"vec-get-or\")", int64_t{0}) < int64_t{0}) ||
    (al_string_find(txt_ba, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", int64_t{0}) < int64_t{0}) ||
    (al_string_find(txt_ba, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", int64_t{0}) < int64_t{0})) {
    return "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order";
  } else if ((al_string_find(mtxt_ok, "(xif-unit 0 t)\n", int64_t{0}) < int64_t{0}) ||
    (al_string_find(mtxt_ok, "(xif-meta (__xa_data_base \"d\" 1000)))", int64_t{0}) < int64_t{0})) {
    return "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin";
  } else if (!(xal_t21_st_err_has_p(err_bad_ab, want) &&
    xal_t21_st_err_has_p(err_bad_ba, want) &&
    xal_t21_st_err_has_p(err_m_bad, want) &&
    xal_t21_st_err_has_p(err_mi_bad, want) &&
    xal_t21_st_err_has_p(err_sel_bad, want))) {
    return "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening";
  } else {
    return std::nullopt;
  }
}

/// Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil.
// effects: !try
[[nodiscard]] std::optional<std::string> xal_run_self_test_t21() {
  return al_or(
    xal_t21_st_grammar(),
    [&]() -> AlVal {
      return al_or(
        xal_t21_st_provenance(),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto r = al_try([=]() -> AlVal {
              return xal_t21_types_need_p(
                sexp(sexp(al_sym("vec"), al_sym("i64"), sexp(al_sym("+"), al_sym("n"), int64_t{1}))),
                int64_t{100001}
              );
            });
            if (al_eq(al_at_c<0>(r), al_sym("err")) &&
              (al_string_find(al_str(al_at_c<1>(r)), "exceeds the type budget", int64_t{0}) >= int64_t{0})) {
              return nullptr;
            } else {
              return "T21 XIF type walk must fail closed on budget exhaustion";
            }
          }();
        }
      );
    }
  );
}

