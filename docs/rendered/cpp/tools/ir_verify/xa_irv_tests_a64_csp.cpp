// [Alien pure view (cpp) | 99 fns, 0 structs | 3 effectful]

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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline AlVal al_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

[[nodiscard]] std::vector<AlVal> xav_a64_csp_subst_acc(std::vector<AlVal> xs, AlVal old, std::vector<AlVal> new_, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_pos_r703_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_andbm_gap_dump(std::string fname, bool clob_src_p);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_r5ub_dump(std::string fname, bool fix_p, int64_t step, bool spill_gc_p);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lit_i64_dump(std::string fname, int64_t w, bool reload_p);
[[nodiscard]] std::vector<AlVal> xav_a64_r14_phi_dump(std::string prefix, AlSym mode);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_nhr_call_dump(std::string fname, std::string rt_nm);
[[nodiscard]] std::vector<AlVal> xav_a64_neg_nhr_excl_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_r1074_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_tag0_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_movw_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neon_q2_dump(std::string fname, std::vector<AlVal> pre, std::vector<AlVal> mid, std::vector<AlVal> post);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neon_q_dump(std::string fname, std::vector<AlVal> mid);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_tstbm_slot_cases();
[[nodiscard]] std::vector<AlVal> xav_a64_csp_drop_n(std::vector<AlVal> xs, int64_t k);
[[nodiscard]] std::string xav_a64_csp_far_binds(int64_t i, std::vector<AlVal> acc);
[[nodiscard]] std::string xav_a64_csp_far_uses(int64_t i, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_set_nth(std::vector<AlVal> xs, int64_t i, auto x);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_set_nth_acc(std::vector<AlVal> xs, int64_t i, auto x, std::vector<AlVal> acc);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_take_n(std::vector<AlVal> xs, int64_t k);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_upd_ent(std::vector<AlVal> form, int64_t e, std::function<std::vector<AlVal>(std::vector<AlVal>)> f);
[[nodiscard]] int64_t xav_a64_csp_find(std::vector<AlVal> v, int64_t i, int64_t step, std::function<bool(std::vector<AlVal>)> p);
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lmap(std::function<AlVal(AlVal)> f, AlVal xs);
[[nodiscard]] int64_t xav_a64_csp_rnum(std::string s);
[[nodiscard]] AlVal xav_a64_csp_real_dump(std::string comp, std::string td, std::string nm, std::string src, bool o2);

/// Build a `-v2` AArch64 MIR dump of one entry `(fname ngc 80 t insts nil ev)` without AIR-L.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_v2(std::string fname, int64_t ngc, std::vector<AlVal> insts, AlVal ev) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-test",
    nullptr,
    nullptr,
    al_list(al_list(fname, ngc, int64_t{80}, true, insts, nullptr, ev)),
  };
}

/// `(IDX ORIGIN SP)` records of every call of `v` from `i`, re-derived by xav-a64-csp-origin.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_t_calls(std::vector<AlVal> v, int64_t i, std::vector<AlVal> acc) {
  if (i >= al_len(v)) {
    return al_reverse(acc);
  } else if (al_truthy(al_member(al_head(al_at(v, i)), sexp(al_sym("bl"), al_sym("blr"))))) {
    const auto o = xav_a64_csp_origin(v, i, al_len(v));
    return xav_a64_csp_t_calls(
      v,
      al_fx_add(i, int64_t{1}),
      al_cons(al_list(i, al_head(al_parse_lisp(al_head(o))), al_tail(o)), acc)
    );
  } else {
    return xav_a64_csp_t_calls(v, al_fx_add(i, int64_t{1}), acc);
  }
}

/// Evidence element of machine-only `insts` re-derived with the verifier's own rules (empty binding, no site).
[[nodiscard]] std::vector<AlVal> xav_a64_csp_t_ev(std::vector<AlVal> insts) {
  const auto v = al_vec_from_list(insts);
  const auto fr = xav_a64_csp_frame(v);
  return std::vector<AlVal>{
    al_sym("ev"),
    int64_t{1},
    al_list(
      al_sym("csp-v1"),
      al_head(fr),
      al_tail(fr),
      sexp(al_sym("imap")),
      sexp(al_sym("def")),
      sexp(al_sym("use")),
      al_cons(al_sym("calls"), xav_a64_csp_t_calls(v, int64_t{0}, {}))
    ),
  };
}

/// `-v2` dump of `insts` with its derived evidence.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_t_dump(std::string fname, int64_t ngc, std::vector<AlVal> insts) {
  return xav_a64_csp_v2(fname, ngc, insts, xav_a64_csp_t_ev(insts));
}

/// `xs` with the first element equal to `old` replaced by the elements of `new` (none: deleted).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_subst(std::vector<AlVal> xs, AlVal old, std::vector<AlVal> new_) {
  return xav_a64_csp_subst_acc(xs, old, new_, {});
}

/// Tail loop of xav-a64-csp-subst with the passed prefix reversed on `acc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_subst_acc(std::vector<AlVal> xs, AlVal old, std::vector<AlVal> new_, std::vector<AlVal> acc) {
  if (al_list_empty(xs)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(xs), old)) {
    return al_append(al_reverse(acc), al_append(new_, al_tail(xs)));
  } else {
    return xav_a64_csp_subst_acc(al_tail(xs), old, new_, al_cons(al_head(xs), acc));
  }
}

/// `ev` (an `(ev 1 (csp-v1 ...))` element) with its csp-v1 section transformed by `f`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_map_sec(std::vector<AlVal> ev, std::function<std::vector<AlVal>(std::vector<AlVal>)> f) {
  return std::vector<AlVal>{al_sym("ev"), int64_t{1}, f(al_nth(int64_t{2}, ev))};
}

/// `trap user` fixture: two staged arguments, `bl rt_b_error`, the stage scrub and the forwarding epilogue.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_f_trapu(std::string fname) {
  return al_append(al_list(al_list(al_sym("lbl"), fname)), sexp(
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    sexp(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
    sexp(al_sym("bcond"), "ls", "rt_sb_stack_err"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{5}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{17}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("stp-off"), int64_t{17}, int64_t{17}, int64_t{29}, int64_t{-4}),
    sexp(al_sym("stp-off"), int64_t{17}, int64_t{17}, int64_t{29}, int64_t{-6}),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
    sexp(al_sym("bcond"), "le", int64_t{7}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{7}),
    sexp(al_sym("adr-lbl-add"), int64_t{2}, "xstr_9", int64_t{2}),
    sexp(al_sym("stp-off"), int64_t{2}, int64_t{0}, int64_t{29}, int64_t{-5}),
    sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}),
    sexp(al_sym("sub-i"), int64_t{1}, int64_t{29}, int64_t{40}),
    sexp(al_sym("bl"), "rt_b_error"),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
    sexp(al_sym("bcond"), "ne", int64_t{10}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{29}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    sexp(al_sym("lbl"), int64_t{10}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  ));
}

/// Divide fixture: the hot `sdiv` / `msub` remainder with frameless `rt_div_zero` noreturn trap pads.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_f_div(std::string fname) {
  return al_append(al_list(al_list(al_sym("lbl"), fname)), sexp(
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    sexp(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
    sexp(al_sym("bcond"), "ls", "rt_sb_stack_err"),
    sexp(al_sym("cbz"), int64_t{1}, int64_t{13}),
    sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{3}, int64_t{63}),
    sexp(al_sym("sbfm"), int64_t{2}, int64_t{1}, int64_t{3}, int64_t{63}),
    sexp(al_sym("cbz"), int64_t{2}, int64_t{16}),
    sexp(al_sym("sdiv"), int64_t{3}, int64_t{0}, int64_t{2}),
    sexp(al_sym("msub"), int64_t{0}, int64_t{3}, int64_t{2}, int64_t{0}),
    sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), int64_t{13}),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("bl"), "rt_div_zero"),
    sexp(al_sym("brk"), int64_t{0}),
    sexp(al_sym("lbl"), int64_t{16}),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("bl"), "rt_div_zero"),
    sexp(al_sym("brk"), int64_t{0})
  ));
}

/// The trap-user fixture with `ins` inserted after its counted prologue (before `(cmp-i 0 0)`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_f_body(std::string fname, std::vector<AlVal> ins) {
  return xav_a64_csp_subst(
    xav_a64_csp_f_trapu(fname),
    sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
    al_append(ins, sexp(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0})))
  );
}

/// The trap-user fixture with an explicit, continuing `rt_b_error` call followed by `ins`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_f_call(std::string fname, std::vector<AlVal> ins) {
  return xav_a64_csp_subst(
    xav_a64_csp_f_trapu(fname),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    al_append(ins, sexp(
      sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0})
    ))
  );
}

/// Positive machine-only csp-v1 fixtures.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_cases() {
  return al_append(xav_a64_csp_pos_r1074_cases(), al_append(xav_a64_csp_pos_tag0_cases(), al_append(xav_a64_csp_pos_movw_cases(), al_append(xav_a64_csp_pos_tstbm_slot_cases(), al_append(al_list(
    al_list(
      "a64-csp-pos-trap-user",
      nullptr,
      xav_a64_csp_t_dump("xfn_csp3", int64_t{5}, xav_a64_csp_f_trapu("xfn_csp3"))
    ),
    al_list(
      "a64-csp-pos-trap-user-far-scrub",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_csp3f",
        int64_t{5},
        xav_a64_csp_subst(
          xav_a64_csp_f_trapu("xfn_csp3f"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
          sexp(
            sexp(al_sym("sub-i"), int64_t{17}, int64_t{29}, int64_t{40}),
            sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{0})
          )
        )
      )
    ),
    al_list(
      "a64-pos-x27-dyn-bounded-aligned",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_dyn_ok",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_dyn_ok"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{8192}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
          sexp(al_sym("bcond"), "gt", ".Lnz"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lnz"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{7}),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-csp-pos-div-trap",
      nullptr,
      xav_a64_csp_t_dump("xfn_csp4", int64_t{0}, xav_a64_csp_f_div("xfn_csp4"))
    ),
    al_list(
      "a64-csp-pos-x16-across-lbl",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_csp7",
        int64_t{5},
        xav_a64_csp_f_body(
          "xfn_csp7",
          sexp(
            sexp(al_sym("movz"), int64_t{16}, int64_t{9}, int64_t{0}),
            sexp(al_sym("lbl"), int64_t{98}),
            sexp(al_sym("mov-rr"), int64_t{3}, int64_t{16})
          )
        )
      )
    ),
    al_list(
      "a64-csp-pos-frame-store",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_csp6",
        int64_t{5},
        xav_a64_csp_f_body(
          "xfn_csp6",
          sexp(
            sexp(al_sym("sub-i"), int64_t{8}, int64_t{29}, int64_t{24}),
            sexp(al_sym("stur-x"), int64_t{0}, int64_t{8}, int64_t{0})
          )
        )
      )
    ),
    al_list(
      "a64-csp-pos-air-rt-b-error",
      nullptr,
      xav_a64_csp_t_dump("xfn_csp5", int64_t{5}, xav_a64_csp_f_call("xfn_csp5", {}))
    ),
    al_list(
      "a64-r14-pos-counted-nil-root",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14p1",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-fixnum-guard-mul",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14p2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("movz"), int64_t{11}, int64_t{3}, int64_t{0}),
          sexp(al_sym("mul"), int64_t{19}, int64_t{0}, int64_t{11}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-neon-nil-fill",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14p3",
        int64_t{5},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14p3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{5}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{31}, int64_t{16}),
          sexp(al_sym("stp-q-off"), int64_t{31}, int64_t{31}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-csp-pos-rt-b-str-eq",
      true,
      xav_a64_csp_t_dump(
        "xfn_streq_a64",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_streq_a64"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str_eq"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-csp-pos-lit-i64",
      nullptr,
      xav_a64_csp_lit_i64_dump("xfn_liti64_ok", int64_t{40}, true)
    ),
    al_list(
      "a64-r14-pos-air-phi-fixret",
      nullptr,
      xav_a64_r14_phi_dump("xfn_phip", al_sym("ok"))
    ),
    al_list(
      "a64-r14-pos-ubfiz-shift3",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r525p1",
        int64_t{6},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{6}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-6}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{5}, int64_t{0}),
          sexp(al_sym("ubfm"), int64_t{1}, int64_t{1}, int64_t{61}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("bl"), "rt_fbip_i64_vec_ecc"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-sbfm-keeps-gpr-tag",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r525p2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{10}, int64_t{2}, int64_t{0}, int64_t{2}),
          sexp(al_sym("sbfm"), int64_t{11}, int64_t{3}, int64_t{3}, int64_t{63}),
          sexp(al_sym("cbnz"), int64_t{10}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{2}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-popcnt-fixret",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r525p3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525p3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_i64_popcnt"),
          sexp(al_sym("add-r"), int64_t{19}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-ccmp-fixnum-guard",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r581p1",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_r581p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("stp-off"), int64_t{21}, int64_t{20}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{19}, int64_t{0}, int64_t{2}),
          sexp(al_sym("ccmp-i"), int64_t{19}, int64_t{0}, int64_t{4}, "eq"),
          sexp(al_sym("bcond"), "le", ".Lskip"),
          sexp(al_sym("sbfm"), int64_t{1}, int64_t{19}, int64_t{3}, int64_t{63}),
          sexp(al_sym("mul"), int64_t{1}, int64_t{1}, int64_t{19}),
          sexp(al_sym("add-r-lsl"), int64_t{21}, int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-x25-copy-fixnum-guard",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r581p2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r581p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("stur-x"), int64_t{25}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{25}, int64_t{2}),
          sexp(al_sym("tst-bm"), int64_t{2}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{25}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("ldur-x"), int64_t{25}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r672-pos-tcb-store-keeps-slot-alias",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r672p1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{200}),
          sexp(al_sym("tst-bm"), int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{2}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r672-pos-movz-csel-pfix",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r672p2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{0}, int64_t{0}, int64_t{2}, "eq"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r672-pos-orrbm-tag0-gcslot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r672p3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672p3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm"), int64_t{16}, int64_t{31}, int64_t{61}, int64_t{51}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-csp-pos-vdup-d2-vmov-sturq-nil",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_p1",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("v-mov"), int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56})
        )
      )
    ),
    al_list(
      "a64-csp-pos-call-v8-qk-lo-nil",
      nullptr,
      xav_a64_csp_neon_q2_dump(
        "xfn_vq_p2",
        sexp(
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{8}, int64_t{5})
        ),
        sexp(sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{8})),
        sexp(sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-32}))
      )
    )
  ), xav_a64_pos_r703_cases())))));
}

/// Build an AIR-bound `-v2` dump with a verified all-fixnum quote vector `xq_r703` for R703 bounds-checked load fixtures.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r703_fxv_dump(std::string fname, std::vector<AlVal> tail) {
  const auto ins = al_append(al_append(al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_r703")
  ), tail), sexp(
    sexp(al_sym("lbl"), ".Lskip"),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  ));
  const auto ni = xav_list_len(ins);
  const auto ci = xav_list_len(
    al_append(al_list(
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    ), tail)
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r703fxv",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("data"),
        al_sym("v_r703"),
        al_sym("vec"),
        std::vector<AlVal>{int64_t{8}, int64_t{16}, int64_t{24}}
      ),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("q"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("v_r703")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("e"), al_sym("val")),
            sexp(
              al_sym("l.load"),
              sexp(al_sym("type"), al_sym("val")),
              al_sym("q"),
              sexp(al_sym("i"), int64_t{11})
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("e"),
              al_sym("b")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{48},
        true,
        ins,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              al_list(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{9}),
              al_list(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{9}, al_fx_sub(ci, int64_t{1})),
              al_list(int64_t{0}, int64_t{2}, al_sym("main"), al_fx_sub(ci, int64_t{1}), ci),
              al_list(int64_t{0}, int64_t{3}, al_sym("main"), ci, ni)
            ),
            al_list(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("b", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("q", sexp(sexp(al_sym("main"), int64_t{8}, int64_t{0})), "x0"),
              al_list(
                "r",
                al_list(al_list(al_sym("main"), al_fx_sub(ci, int64_t{1}), int64_t{0})),
                "x0"
              )
            ),
            sexp(al_sym("use")),
            al_list(
              al_sym("calls"),
              al_list(
                al_fx_sub(ci, int64_t{1}),
                sexp(al_sym("air"), int64_t{0}, int64_t{2}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build a GC-path twin of `xav-a64-r703-fxv-dump` adding a 1-arg companion function that returns `v_r703`,
/// pinning `strict-esc = t` in `xav-a64-csp-fix-vecs-gc`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r703_fxv_gc_esc_dump(std::string fname) {
  const auto base = xav_a64_r703_fxv_dump(
    fname,
    sexp(
      sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{3}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
      sexp(al_sym("cmp-r-lsl"), int64_t{16}, int64_t{2}, int64_t{3}),
      sexp(al_sym("bcond"), "cs", ".Lskip"),
      sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
      sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
      sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
      sexp(al_sym("bl"), "rt_b_cons")
    )
  );
  const auto lmod = al_nth(int64_t{3}, base);
  const auto mirs = al_nth(int64_t{4}, base);
  const auto esc_air = sexp(
    al_sym("func"),
    al_sym("fv_gc_esc"),
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs")),
    sexp(
      al_sym("block"),
      al_sym("entry"),
      sexp(sexp(al_sym("x"), al_sym("val"))),
      sexp(
        al_sym("="),
        sexp(al_sym("v0"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("v_r703")))
      ),
      sexp(al_sym("ret"), al_sym("v0"))
    )
  );
  const auto esc_mir = al_list(
    "xfn_r703_esc",
    int64_t{0},
    int64_t{0},
    nullptr,
    sexp(
      sexp(al_sym("lbl"), "xfn_r703_esc"),
      sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_r703"),
      sexp(al_sym("ret"))
    ),
    nullptr,
    sexp(
      al_sym("ev"),
      int64_t{1},
      sexp(
        al_sym("csp-v1"),
        int64_t{0},
        int64_t{-1},
        sexp(
          al_sym("imap"),
          sexp(al_sym("fn"), "fv_gc_esc"),
          sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2}),
          sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{2}, int64_t{3})
        ),
        sexp(
          al_sym("def"),
          sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
          sexp("v0", sexp(sexp(al_sym("main"), int64_t{1}, int64_t{0})), "x0")
        ),
        sexp(al_sym("use")),
        sexp(al_sym("calls"))
      ),
      sexp(al_sym("air-fn"), "fv_gc_esc"),
      sexp(
        al_sym("tier2-v1"),
        sexp(
          al_sym("sig"),
          sexp(al_sym("params"), al_sym("val")),
          sexp(al_sym("rets"), al_sym("val")),
          al_sym("legacy")
        ),
        sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
        int64_t{0},
        int64_t{0},
        sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
        sexp(al_sym("calls"))
      )
    )
  );
  return std::vector<AlVal>{
    al_nth(int64_t{0}, base),
    al_nth(int64_t{1}, base),
    al_nth(int64_t{2}, base),
    al_append(lmod, al_list(esc_air)),
    al_append(mirs, al_list(esc_mir)),
  };
}

/// Build an AIR-bound 2-fn `-v2` dump testing GFP `raw-mv` fixnum return propagation into A-CSP (`x23` across safepoint).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r703_rawmv_dump(std::string fname, bool nonfix_p) {
  const auto cnm = al_cat(fname, "_cal");
  const auto cins = [&]() -> AlVal {
    if (nonfix_p) {
      return al_list(
        al_list(al_sym("lbl"), cnm),
        sexp(al_sym("cbnz"), int64_t{1}, ".Lb1"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{1}, int64_t{16}, int64_t{0}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), ".Lb1"),
        sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
        sexp(al_sym("ret"))
      );
    } else {
      return al_list(
        al_list(al_sym("lbl"), cnm),
        sexp(al_sym("cbnz"), int64_t{1}, ".Lb1"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{1}, int64_t{16}, int64_t{0}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), ".Lb1"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{1}, int64_t{24}, int64_t{0}),
        sexp(al_sym("ret"))
      );
    }
  }();
  const auto minss = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("stur-x"), int64_t{23}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    al_list(al_sym("bl"), cnm),
    sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("mov-rr"), int64_t{23}, int64_t{1}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{23}, int64_t{8}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("ldur-x"), int64_t{23}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r703mv",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(cnm),
        sexp(sexp(al_sym("p"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
        al_sym("->"),
        sexp(al_sym("val"), al_sym("val")),
        sexp(al_sym("attrs"), al_sym("raw-mv")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("p"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b0"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b0"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("a"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{1})),
            sexp(al_sym("facts"), al_sym("fix"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("b"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{2})),
            sexp(al_sym("facts"), al_sym("fix"))
          ),
          sexp(al_sym("ret"), al_sym("a"), al_sym("b"))
        ),
        [&]() -> AlVal {
          if (nonfix_p) {
            return sexp(
              al_sym("block"),
              al_sym("b1"),
              nullptr,
              sexp(
                al_sym("="),
                sexp(al_sym("a2"), al_sym("val")),
                sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{1})),
                sexp(al_sym("facts"), al_sym("fix"))
              ),
              sexp(al_sym("ret"), al_sym("a2"), al_sym("p"))
            );
          } else {
            return sexp(
              al_sym("block"),
              al_sym("b1"),
              nullptr,
              sexp(
                al_sym("="),
                sexp(al_sym("a2"), al_sym("val")),
                sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{1})),
                sexp(al_sym("facts"), al_sym("fix"))
              ),
              sexp(
                al_sym("="),
                sexp(al_sym("b2"), al_sym("val")),
                sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{3})),
                sexp(al_sym("facts"), al_sym("fix"))
              ),
              sexp(al_sym("ret"), al_sym("a2"), al_sym("b2"))
            );
          }
        }()
      ),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
          al_list(
            al_sym("="),
            sexp(sexp(al_sym("r0"), al_sym("val")), sexp(al_sym("r1"), al_sym("val"))),
            al_list(al_sym("call"), al_list(al_sym("sym"), al_sym(cnm)), al_sym("x"), al_sym("c")),
            sexp(al_sym("attr"), al_sym("mv-exact"), true),
            sexp(
              al_sym("attr"),
              al_sym("abi"),
              sexp(
                sexp(al_sym("raw-mv")),
                sexp(al_sym("params"), "val", "b1"),
                sexp(al_sym("rets"), "val", "val")
              )
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("b1"), al_sym("i64")),
            sexp(al_sym("l.val.bits"), al_sym("r1"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("k"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("x"),
              al_sym("x")
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("k2"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("x"),
              al_sym("r1")
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("b2"), al_sym("i64")),
            sexp(al_sym("l.add"), al_sym("b1"), sexp(al_sym("i"), int64_t{8}))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("v"), al_sym("val")),
            sexp(al_sym("l.fix.word"), al_sym("b2")),
            sexp(al_sym("attr"), al_sym("tag0"), true)
          ),
          sexp(al_sym("ret"), al_sym("v"))
        )
      )
    ),
    al_list(
      al_list(
        cnm,
        int64_t{0},
        int64_t{16},
        true,
        cins,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            al_append(al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), cnm),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{2}, int64_t{3}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{1}, int64_t{2}, al_sym("main"), int64_t{4}, int64_t{5})
            ), [&]() -> AlVal {
              if (nonfix_p) {
                return sexp(
                  sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{5}, int64_t{8}),
                  sexp(int64_t{2}, int64_t{1}, al_sym("main"), int64_t{8}, int64_t{9})
                );
              } else {
                return sexp(
                  sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{5}, int64_t{7}),
                  sexp(int64_t{2}, int64_t{1}, al_sym("main"), int64_t{7}, int64_t{8}),
                  sexp(int64_t{2}, int64_t{2}, al_sym("main"), int64_t{8}, int64_t{9})
                );
              }
            }()),
            [&]() -> AlVal {
              if (nonfix_p) {
                return sexp(
                  al_sym("def"),
                  sexp("p", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
                  sexp("a", sexp(sexp(al_sym("main"), int64_t{2}, int64_t{0})), "x0"),
                  sexp("b", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x1"),
                  sexp("a2", sexp(sexp(al_sym("main"), int64_t{7}, int64_t{0})), "x0")
                );
              } else {
                return sexp(
                  al_sym("def"),
                  sexp("p", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
                  sexp("a", sexp(sexp(al_sym("main"), int64_t{2}, int64_t{0})), "x0"),
                  sexp("b", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x1"),
                  sexp("a2", sexp(sexp(al_sym("main"), int64_t{6}, int64_t{0})), "x0"),
                  sexp("b2", sexp(sexp(al_sym("main"), int64_t{7}, int64_t{0})), "x1")
                );
              }
            }(),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          al_list(al_sym("air-fn"), cnm),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val"), al_sym("val")),
              sexp(al_sym("raw-mv"))
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("b1"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        fname,
        int64_t{2},
        int64_t{64},
        true,
        minss,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{9}, int64_t{12}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{12}, int64_t{13}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{13}, int64_t{16}),
              sexp(int64_t{0}, int64_t{3}, al_sym("main"), int64_t{16}, int64_t{19}),
              sexp(int64_t{0}, int64_t{4}, al_sym("main"), int64_t{19}, int64_t{20}),
              sexp(int64_t{0}, int64_t{5}, al_sym("main"), int64_t{20}, int64_t{20}),
              sexp(int64_t{0}, int64_t{6}, al_sym("main"), int64_t{20}, int64_t{25})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("r0", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{0})), "x0"),
              sexp("r1", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{1})), "x1"),
              sexp("b1", sexp(sexp(al_sym("main"), int64_t{12}, int64_t{0})), "x23"),
              sexp("k", sexp(sexp(al_sym("main"), int64_t{15}, int64_t{0})), "x0"),
              sexp("k2", sexp(sexp(al_sym("main"), int64_t{18}, int64_t{0})), "x0"),
              sexp("b2", sexp(sexp(al_sym("main"), int64_t{19}, int64_t{0})), "x0"),
              sexp("v", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=b2")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{10},
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{0}
              ),
              sexp(
                int64_t{15},
                sexp(al_sym("air"), int64_t{0}, int64_t{2}, al_sym("main")),
                int64_t{1}
              ),
              sexp(
                int64_t{18},
                sexp(al_sym("air"), int64_t{0}, int64_t{3}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("b1"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// R703 positive fixtures for `N=0` bitmask `orr-bm0`/`and-bm0`, `SP`-adj preserving tag-tests, store between `orr-r`
/// and `tst-bm`, bounds-checked quote-fixvec indexed load, and GFP `raw-mv` fixnum return across safepoint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_pos_r703_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r703-pos-orrbm0-es32-gcslot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703p1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{31}, int64_t{29}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r703-pos-orrbm0-es4-gcslot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703p2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703p2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{31}, int64_t{1}, int64_t{56}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r703-pos-andbm0-es32-gcslot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703p3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703p3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm0"), int64_t{16}, int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r703-pos-sp-adj-keeps-tagtest",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703p4",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703p4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{12}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{31}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("cbnz"), int64_t{12}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r703-pos-orr-store-tstbm-mul",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703p5",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703p5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-r"), int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("tst-bm"), int64_t{16}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("mul"), int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r703-pos-fxv-bchk-ldur11",
      nullptr,
      xav_a64_r703_fxv_dump(
        "xfn_r703p6",
        sexp(
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{3}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
          sexp(al_sym("cmp-r-lsl"), int64_t{16}, int64_t{2}, int64_t{3}),
          sexp(al_sym("bcond"), "cs", ".Lskip"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      )
    ),
    al_list(
      "a64-r703-pos-rawmv-gfp-x23",
      nullptr,
      xav_a64_r703_rawmv_dump("xfn_r703p7", false)
    ),
    al_list(
      "a64-csp-pos-r5ub-fix-step8",
      nullptr,
      xav_a64_csp_r5ub_dump("xfn_r5ub_p1", true, int64_t{8}, false)
    ),
    al_list(
      "a64-csp-pos-r5ub-fix-step1",
      nullptr,
      xav_a64_csp_r5ub_dump("xfn_r5ub_p2", true, int64_t{1}, false)
    ),
    al_list(
      "a64-r14-pos-andbm-merge-intp",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_intp_p1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_intp_p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{10}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cbz"), int64_t{10}, ".Ljoin"),
          sexp(al_sym("cmp-i"), int64_t{10}, int64_t{6}),
          sexp(al_sym("bcond"), "eq", ".Ljoin"),
          sexp(al_sym("b"), ".Lskip"),
          sexp(al_sym("lbl"), ".Ljoin"),
          sexp(al_sym("cbnz"), int64_t{10}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-r14-pos-cmpi-cmni-fixconst",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_fxc_p1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_fxc_p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{64}),
          sexp(al_sym("bcond"), "eq", ".Lfx"),
          sexp(al_sym("cmn-i"), int64_t{0}, int64_t{32}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("lbl"), ".Lfx"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
    al_list(
      "a64-csp-pos-andbm-gap-raw-spill",
      nullptr,
      xav_a64_csp_andbm_gap_dump("xfn_abgap_p1", false)
    ),
    al_list(
      "a64-csp-pos-nhr-char-code-at",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_ok", "rt_b_char_code_at")
    ),
  };
}

/// Build a `csp-v1` dump testing `and-bm r src 0 2` separated from `cbnz r` by unrelated instructions (`clob-src-p` nil)
/// vs a clobber of `src` (`clob-src-p` t), followed by a raw-slot spill of `src` across a safepoint and reload into `x17`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_andbm_gap_dump(std::string fname, bool clob_src_p) {
  const auto mid = al_if(clob_src_p, [&]() { return sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}); }, [&]() { return sexp(al_sym("sub-i"), int64_t{16}, int64_t{16}, int64_t{8}); });
  const auto insts = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("and-bm"), int64_t{10}, int64_t{1}, int64_t{0}, int64_t{2}),
    mid,
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("cbnz"), int64_t{10}, ".Ltrap"),
    sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-48}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-48}),
    sexp(al_sym("add-i"), int64_t{0}, int64_t{17}, int64_t{8}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), ".Ltrap"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
    sexp(al_sym("bl"), "rt_err_i64_val"),
    sexp(al_sym("brk"), int64_t{0})
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-abgap",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("p"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("p"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("b0"), al_sym("i64")),
            sexp(al_sym("l.val.bits"), al_sym("p"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("t0"), al_sym("i64")),
            sexp(al_sym("l.and"), al_sym("b0"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("c0"), al_sym("b1")),
            sexp(al_sym("l.eq"), al_sym("t0"), sexp(al_sym("i"), int64_t{0}))
          ),
          sexp(al_sym("br"), al_sym("c0"), al_sym("ok"), al_sym("bad"))
        ),
        sexp(
          al_sym("block"),
          al_sym("ok"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("s0"), al_sym("i64")),
            sexp(al_sym("l.add"), al_sym("b0"), sexp(al_sym("i"), int64_t{8}))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("rv"), al_sym("val")),
            sexp(al_sym("l.fix.word"), al_sym("s0")),
            sexp(al_sym("attr"), al_sym("tag0"), true)
          ),
          sexp(al_sym("ret"), al_sym("rv"))
        ),
        sexp(
          al_sym("block"),
          al_sym("bad"),
          nullptr,
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(al_sym("trap"), sexp(al_sym("sym"), al_sym("i64")), al_sym("p"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{64},
        true,
        insts,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{9}, int64_t{9}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{9}, int64_t{12}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{12}, int64_t{12}),
              sexp(int64_t{0}, int64_t{3}, al_sym("main"), int64_t{12}, int64_t{13}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{13}, int64_t{17}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{17}, int64_t{19}),
              sexp(int64_t{1}, int64_t{2}, al_sym("main"), int64_t{19}, int64_t{19}),
              sexp(int64_t{1}, int64_t{3}, al_sym("main"), int64_t{19}, int64_t{23}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{23}, int64_t{27})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("p", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("b0", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=p"),
              sexp("t0", sexp(sexp(al_sym("main"), int64_t{9}, int64_t{0})), "x10"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{16}, int64_t{0})), "x0"),
              sexp("s0", sexp(sexp(al_sym("main"), int64_t{18}, int64_t{0})), "x0"),
              sexp("rv", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=s0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{16},
                sexp(al_sym("air"), int64_t{1}, int64_t{0}, al_sym("main")),
                int64_t{1}
              ),
              sexp(int64_t{25}, sexp(al_sym("rt"), al_sym("trap")), int64_t{0})
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an AIR-bound `-v2` bottom-test loop dump exercising an R5-unboxed `l.val.bits` param (`fix-p`) carried in `x24`
/// across a safepoint call with step `step` and optional GC-slot store (`spill-gc-p`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_r5ub_dump(std::string fname, bool fix_p, int64_t step, bool spill_gc_p) {
  const auto pp = [&]() -> AlVal {
    if (fix_p) {
      return sexp(
        al_sym("p"),
        al_sym("val"),
        sexp(sexp(al_sym("range"), int64_t{0}, int64_t{1000}), al_sym("fix"))
      );
    } else {
      return sexp(al_sym("p"), al_sym("val"));
    }
  }();
  const auto sp_ins = al_if(spill_gc_p, [&]() { return sexp(sexp(al_sym("stur-x"), int64_t{24}, int64_t{29}, int64_t{-24})); }, [&]() { return nullptr; });
  const auto ci = (spill_gc_p ? int64_t{16} : int64_t{15});
  const auto sub_i = al_fx_add(ci, int64_t{2});
  const auto hdr_i = al_fx_add(sub_i, int64_t{1});
  const auto done_i = al_fx_add(hdr_i, int64_t{2});
  const auto end_i = al_fx_add(done_i, int64_t{7});
  const auto insts = al_append(al_append(al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("stur-x"), int64_t{24}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("mov-rr"), int64_t{24}, int64_t{1}),
    sexp(al_sym("b"), ".Lhdr"),
    sexp(al_sym("lbl"), ".Lbody"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19})
  ), sp_ins), al_list(
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    al_list(al_sym("sub-i"), int64_t{24}, int64_t{24}, step),
    sexp(al_sym("lbl"), ".Lhdr"),
    sexp(al_sym("tbz"), int64_t{24}, int64_t{63}, ".Lbody"),
    sexp(al_sym("lbl"), ".Ldone"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("ldur-x"), int64_t{24}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  ));
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r5ub",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        al_list(sexp(al_sym("a"), al_sym("val")), pp),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("pre"),
          al_list(sexp(al_sym("a"), al_sym("val")), pp),
          sexp(
            al_sym("="),
            sexp(al_sym("_r5ub_0"), al_sym("i64")),
            sexp(al_sym("l.val.bits"), al_sym("p"))
          ),
          sexp(al_sym("jump"), al_sym("entry"), al_sym("a"), al_sym("_r5ub_0"))
        ),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a1"), al_sym("val")), sexp(al_sym("l_0"), al_sym("i64"))),
          sexp(
            al_sym("="),
            sexp(al_sym("c"), al_sym("b1")),
            sexp(al_sym("l.ge"), al_sym("l_0"), sexp(al_sym("i"), int64_t{0}))
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("body"), al_sym("done"))
        ),
        al_list(
          al_sym("block"),
          al_sym("body"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a1"),
              al_sym("a1")
            )
          ),
          al_list(
            al_sym("="),
            sexp(al_sym("l_next"), al_sym("i64")),
            al_list(al_sym("l.sub"), al_sym("l_0"), al_list(al_sym("i"), step))
          ),
          sexp(al_sym("jump"), al_sym("entry"), al_sym("r"), al_sym("l_next"))
        ),
        sexp(al_sym("block"), al_sym("done"), nullptr, sexp(al_sym("ret"), al_sym("a1")))
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{64},
        true,
        insts,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{10}, int64_t{11}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{11}, int64_t{11}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{11}, int64_t{11}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{11}, int64_t{12}),
              al_list(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{12}, al_fx_add(ci, int64_t{2})),
              al_list(int64_t{2}, int64_t{1}, al_sym("main"), al_fx_add(ci, int64_t{2}), done_i),
              al_list(int64_t{2}, int64_t{2}, al_sym("main"), done_i, done_i),
              al_list(int64_t{3}, int64_t{0}, al_sym("main"), done_i, end_i)
            ),
            al_list(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("p", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("a1", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("l_0", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x24"),
              sexp("_r5ub_0", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{0})), "x24"),
              al_list("r", al_list(al_list(al_sym("main"), ci, int64_t{0})), "x0"),
              al_list("l_next", al_list(al_list(al_sym("main"), sub_i, int64_t{0})), "x24")
            ),
            sexp(al_sym("use")),
            al_list(
              al_sym("calls"),
              al_list(ci, sexp(al_sym("air"), int64_t{2}, int64_t{0}, al_sym("main")), int64_t{1})
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an AIR-bound `-v2` dump passing a `gcok`-joined heap pointer in `x24` into a `(fix)` block parameter `tp` across
/// a safepoint call, verifying `c0` never upgrades `gcok` to `tag0`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_c0_gcok_dump(std::string fname) {
  const auto insts = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("stur-x"), int64_t{24}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("cbnz"), int64_t{2}, ".Lb1"),
    sexp(al_sym("mov-rr"), int64_t{24}, int64_t{1}),
    sexp(al_sym("b"), ".Lj1"),
    sexp(al_sym("lbl"), ".Lb1"),
    sexp(al_sym("mov-rr"), int64_t{24}, int64_t{0}),
    sexp(al_sym("lbl"), ".Lj1"),
    sexp(al_sym("b"), ".Lj2"),
    sexp(al_sym("lbl"), ".Lj2"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{24}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("ldur-x"), int64_t{24}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-c0neg",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(
          sexp(al_sym("a"), al_sym("val")),
          sexp(al_sym("b"), al_sym("val")),
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("a"), al_sym("val")),
            sexp(al_sym("b"), al_sym("val")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b2"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(al_sym("jump"), al_sym("j1"), al_sym("a"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(al_sym("jump"), al_sym("j1"), al_sym("b"))
        ),
        sexp(
          al_sym("block"),
          al_sym("j1"),
          sexp(sexp(al_sym("m"), al_sym("val"))),
          sexp(al_sym("jump"), al_sym("j2"), al_sym("m"))
        ),
        sexp(
          al_sym("block"),
          al_sym("j2"),
          sexp(sexp(al_sym("tp"), al_sym("val"), sexp(al_sym("fix")))),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("tp"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{64},
        true,
        insts,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{10}, int64_t{11}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{11}, int64_t{13}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{13}, int64_t{15}),
              sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{15}, int64_t{17}),
              sexp(int64_t{4}, int64_t{0}, al_sym("main"), int64_t{17}, int64_t{21}),
              sexp(int64_t{4}, int64_t{1}, al_sym("main"), int64_t{21}, int64_t{27})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("b", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x2"),
              sexp("m", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x24"),
              sexp("tp", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x24"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{20}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{20},
                sexp(al_sym("air"), int64_t{4}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1}),
              sexp(int64_t{2}, al_sym("b1"), al_sym("gpr"), int64_t{2})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an AIR-bound AArch64 MIR dump testing two-predecessor `(jump join b)` vs `(jump join (i 40))` with optional reload.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lit_i64_dump(std::string fname, int64_t w, bool reload_p) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-liti64",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(
          sexp(al_sym("a"), al_sym("val")),
          sexp(al_sym("b"), al_sym("i64")),
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("a"), al_sym("val")),
            sexp(al_sym("b"), al_sym("i64")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b2"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(al_sym("jump"), al_sym("join"), al_sym("b"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(al_sym("jump"), al_sym("join"), sexp(al_sym("i"), int64_t{40}))
        ),
        sexp(
          al_sym("block"),
          al_sym("join"),
          sexp(sexp(al_sym("p"), al_sym("i64"))),
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(
            al_sym("="),
            sexp(al_sym("v"), al_sym("val")),
            sexp(al_sym("l.fix.word"), al_sym("p")),
            sexp(al_sym("attr"), al_sym("tag0"), true)
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("v"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{32},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cbnz"), int64_t{2}, ".Lb1"),
          sexp(al_sym("lbl"), ".Lb2"),
          al_list(al_sym("movz"), int64_t{3}, w, int64_t{0}),
          sexp(al_sym("b"), ".Ljoin"),
          sexp(al_sym("lbl"), ".Lb1"),
          sexp(al_sym("mov-rr"), int64_t{3}, int64_t{1}),
          sexp(al_sym("lbl"), ".Ljoin"),
          sexp(al_sym("stur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          al_if(reload_p, [&]() { return sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}); }, [&]() { return sexp(al_sym("movz"), int64_t{3}, int64_t{0}, int64_t{0}); }),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{9}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{9}, int64_t{12}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{12}, int64_t{14}),
              sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{14}, int64_t{14}),
              sexp(int64_t{3}, int64_t{1}, al_sym("main"), int64_t{14}, int64_t{21}),
              sexp(int64_t{3}, int64_t{2}, al_sym("main"), int64_t{21}, int64_t{26})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("b", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x2"),
              sexp("p", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x3"),
              sexp("v", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=p"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{17}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{17},
                sexp(al_sym("air"), int64_t{3}, int64_t{1}, al_sym("main")),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("site"),
              int64_t{17},
              sexp(al_sym("plan"), sexp("x3", al_sym("val"), int64_t{-24}))
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("i64"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("i64"), al_sym("gpr"), int64_t{1}),
              sexp(int64_t{2}, al_sym("b1"), al_sym("gpr"), int64_t{2})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build a 2-function AArch64 R1-R4 dump where caller adds 8 to `h`'s return and stores into a GC slot.
/// `mode`: `'ok` (fixnum join), `'nonfix` (mixed edge), `'handler` (`(attrs handler)`), `'entry` (entry backedge), `'switch`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r14_phi_dump(std::string prefix, AlSym mode) {
  const auto hnm = al_cat(prefix, "_h");
  const auto cnm = al_cat(prefix, "_c");
  const auto hsym = al_sym(hnm);
  const auto h_air = [&]() -> AlVal {
    if (al_eq(mode, al_sym("entry"))) {
      return al_list(
        al_sym("func"),
        hsym,
        sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
          sexp(
            al_sym("="),
            sexp(al_sym("z"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{0}))
          ),
          sexp(
            al_sym("br"),
            al_sym("c"),
            sexp(al_sym("done")),
            sexp(al_sym("entry"), al_sym("z"), al_sym("c"))
          )
        ),
        sexp(al_sym("block"), al_sym("done"), nullptr, sexp(al_sym("ret"), al_sym("x")))
      );
    } else if (al_eq(mode, al_sym("switch"))) {
      return al_list(
        al_sym("func"),
        hsym,
        sexp(
          sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
          sexp(al_sym("y"), al_sym("val")),
          sexp(al_sym("k"), al_sym("i64")),
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
            sexp(al_sym("y"), al_sym("val")),
            sexp(al_sym("k"), al_sym("i64")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          sexp(al_sym("br"), al_sym("c"), sexp(al_sym("join"), al_sym("x")), al_sym("swb"))
        ),
        sexp(
          al_sym("block"),
          al_sym("swb"),
          nullptr,
          sexp(
            al_sym("switch"),
            al_sym("k"),
            sexp(sexp(sexp(al_sym("i"), int64_t{1}), sexp(al_sym("join"), al_sym("y")))),
            sexp(al_sym("default"), sexp(al_sym("join"), al_sym("x")))
          )
        ),
        sexp(
          al_sym("block"),
          al_sym("join"),
          sexp(sexp(al_sym("p"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("p"))
        )
      );
    } else {
      return al_list(
        al_sym("func"),
        hsym,
        [&]() -> AlVal {
          if (al_eq(mode, al_sym("nonfix"))) {
            return sexp(
              sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
              sexp(al_sym("y"), al_sym("val")),
              sexp(al_sym("c"), al_sym("b1"))
            );
          } else {
            return sexp(
              sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
              sexp(al_sym("y"), al_sym("val"), sexp(al_sym("fix"))),
              sexp(al_sym("c"), al_sym("b1"))
            );
          }
        }(),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("x"), al_sym("val")),
            sexp(al_sym("y"), al_sym("val")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          sexp(
            al_sym("br"),
            al_sym("c"),
            sexp(al_sym("join"), al_sym("x")),
            sexp(al_sym("join"), al_sym("y"))
          )
        ),
        [&]() -> AlVal {
          if (al_eq(mode, al_sym("handler"))) {
            return sexp(
              al_sym("block"),
              al_sym("join"),
              sexp(sexp(al_sym("p"), al_sym("val"))),
              sexp(al_sym("attrs"), al_sym("handler")),
              sexp(al_sym("ret"), al_sym("p"))
            );
          } else {
            return sexp(
              al_sym("block"),
              al_sym("join"),
              sexp(sexp(al_sym("p"), al_sym("val"))),
              sexp(al_sym("ret"), al_sym("p"))
            );
          }
        }()
      );
    }
  }();
  const auto c_air = [&]() -> AlVal {
    if (al_eq(mode, al_sym("entry"))) {
      return al_list(
        al_sym("func"),
        al_sym(cnm),
        sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
          al_list(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            al_list(al_sym("call"), al_list(al_sym("sym"), hsym), al_sym("x"), al_sym("c"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      );
    } else if (al_eq(mode, al_sym("switch"))) {
      return al_list(
        al_sym("func"),
        al_sym(cnm),
        sexp(
          sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
          sexp(al_sym("y"), al_sym("val")),
          sexp(al_sym("k"), al_sym("i64")),
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
            sexp(al_sym("y"), al_sym("val")),
            sexp(al_sym("k"), al_sym("i64")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          al_list(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            al_list(
              al_sym("call"),
              al_list(al_sym("sym"), hsym),
              al_sym("x"),
              al_sym("y"),
              al_sym("k"),
              al_sym("c")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      );
    } else {
      return al_list(
        al_sym("func"),
        al_sym(cnm),
        sexp(
          sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
          sexp(al_sym("y"), al_sym("val")),
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(
            sexp(al_sym("x"), al_sym("val"), sexp(al_sym("fix"))),
            sexp(al_sym("y"), al_sym("val")),
            sexp(al_sym("c"), al_sym("b1"))
          ),
          al_list(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            al_list(
              al_sym("call"),
              al_list(al_sym("sym"), hsym),
              al_sym("x"),
              al_sym("y"),
              al_sym("c")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      );
    }
  }();
  const auto h_ins = [&]() -> AlVal {
    if (al_eq(mode, al_sym("entry"))) {
      return al_list(
        al_list(al_sym("lbl"), hnm),
        sexp(al_sym("cbnz"), int64_t{1}, ".L1"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
        al_list(al_sym("b"), hnm),
        sexp(al_sym("lbl"), ".L1"),
        sexp(al_sym("ret"))
      );
    } else if (al_eq(mode, al_sym("ok"))) {
      return al_list(
        al_list(al_sym("lbl"), hnm),
        sexp(al_sym("cbnz"), int64_t{2}, ".L1"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
        sexp(al_sym("lbl"), ".L1"),
        sexp(al_sym("ret"))
      );
    } else {
      return al_list(
        al_list(al_sym("lbl"), hnm),
        sexp(al_sym("cbnz"), int64_t{2}, ".L1"),
        sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
        sexp(al_sym("lbl"), ".L1"),
        sexp(al_sym("ret"))
      );
    }
  }();
  const auto c_pre = [&]() -> AlVal {
    if (al_eq(mode, al_sym("ok"))) {
      return sexp(
        sexp(al_sym("movz"), int64_t{0}, int64_t{8}, int64_t{0}),
        sexp(al_sym("movz"), int64_t{1}, int64_t{16}, int64_t{0})
      );
    } else {
      return nullptr;
    }
  }();
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-r14-phi",
    nullptr,
    al_list(al_sym("air-module"), al_sym("m"), h_air, c_air),
    al_list(
      al_list(hnm, int64_t{0}, int64_t{16}, true, h_ins, nullptr),
      al_list(
        cnm,
        int64_t{2},
        int64_t{32},
        true,
        al_append(al_append(al_list(
          al_list(al_sym("lbl"), cnm),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24})
        ), c_pre), al_list(
          al_list(al_sym("bl"), hnm),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{0}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )),
        nullptr
      )
    ),
  };
}

/// Machine-fault negative with re-derived evidence (`want` the rejecting rule's message).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_mfault(std::string nm, int64_t ngc, std::vector<AlVal> insts, std::string want) {
  return std::vector<AlVal>{nm, nullptr, xav_a64_csp_t_dump("xfn_cspm", ngc, insts), want};
}

/// Negative machine-only fixtures: evidence shape, frame and prologue footprint stores (A-CSP-4).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_csp_cases_a() {
  const auto f = xav_a64_csp_f_trapu("xfn_cspn");
  const auto ev = xav_a64_csp_t_ev(f);
  const auto fm = xav_a64_csp_f_trapu("xfn_cspm");
  const auto pro = [=](std::vector<AlVal> ins) -> std::vector<AlVal> {
    return xav_a64_csp_subst(
      fm,
      sexp(al_sym("stp-off"), int64_t{17}, int64_t{17}, int64_t{29}, int64_t{-6}),
      al_cons(sexp(al_sym("stp-off"), int64_t{17}, int64_t{17}, int64_t{29}, int64_t{-6}), ins)
    );
  };
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-no-ev",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump-v2"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(al_list("xfn_cspn", int64_t{5}, int64_t{80}, true, f, nullptr))
      ),
      "lacks its (ev 1"
    ),
    al_list(
      "a64-csp-neg-no-csp-sec",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        sexp(al_sym("ev"), int64_t{1}, sexp(al_sym("tier2-v1")))
      ),
      "lacks its (csp-v1"
    ),
    al_list(
      "a64-csp-neg-unknown-sec",
      nullptr,
      xav_a64_csp_v2("xfn_cspn", int64_t{5}, f, al_append(ev, sexp(sexp(al_sym("bogus-v9"))))),
      "unknown evidence section"
    ),
    al_list(
      "a64-csp-neg-imap-claim",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        xav_a64_csp_map_sec(
          ev,
          [=](std::vector<AlVal> s) -> std::vector<AlVal> {
            return xav_a64_csp_subst(
              s,
              sexp(al_sym("imap")),
              sexp(
                sexp(
                  al_sym("imap"),
                  sexp(al_sym("fn"), "f"),
                  sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{0}, int64_t{1})
                )
              )
            );
          }
        )
      ),
      "bindings in a dump without AIR-L"
    ),
    al_list(
      "a64-csp-neg-site-no-air",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        xav_a64_csp_map_sec(
          ev,
          [=](std::vector<AlVal> s) -> std::vector<AlVal> {
            return al_append(s, sexp(sexp(al_sym("site"), int64_t{24}, sexp(al_sym("plan")))));
          }
        )
      ),
      "site record on a noreturn trap call"
    ),
    al_list(
      "a64-csp-neg-use-claim",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        xav_a64_csp_map_sec(
          ev,
          [=](std::vector<AlVal> s) -> std::vector<AlVal> {
            return xav_a64_csp_subst(s, sexp(al_sym("use")), sexp(sexp(al_sym("use"), sexp(al_sym("x")))));
          }
        )
      ),
      "malformed (csp-v1"
    ),
    al_list(
      "a64-csp-neg-delete-call",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        xav_a64_csp_map_sec(
          ev,
          [=](std::vector<AlVal> s) -> std::vector<AlVal> {
            return xav_a64_csp_subst(s, al_nth(int64_t{6}, s), sexp(sexp(al_sym("calls"))));
          }
        )
      ),
      "has no call record"
    ),
    al_list(
      "a64-csp-neg-pend",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspn",
        int64_t{5},
        f,
        xav_a64_csp_map_sec(
          ev,
          [=](std::vector<AlVal> s) -> std::vector<AlVal> {
            return al_cons(al_nth(int64_t{0}, s), al_cons(al_nth(int64_t{1}, s), al_cons(int64_t{3}, xav_a64_csp_drop_n(s, int64_t{3}))));
          }
        )
      ),
      "differs from the prologue"
    ),
    al_list(
      "a64-csp-neg-ngc",
      nullptr,
      xav_a64_csp_v2("xfn_cspn", int64_t{4}, f, ev),
      "differs from the entry's counted slots"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-pro-stur-d",
      int64_t{5},
      pro(sexp(sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-24}))),
      "raw, FP or non-root word"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-pro-stp-d",
      int64_t{5},
      pro(sexp(sexp(al_sym("stp-d-off"), int64_t{8}, int64_t{9}, int64_t{29}, int64_t{-4}))),
      "raw, FP or non-root word"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-pro-x23",
      int64_t{5},
      pro(sexp(sexp(al_sym("stur-x"), int64_t{23}, int64_t{29}, int64_t{-24}))),
      "raw, FP or non-root word"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-pro-xzr",
      int64_t{5},
      pro(sexp(sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-48}))),
      "raw, FP or non-root word"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-prologue-count",
      int64_t{5},
      xav_a64_csp_subst(
        fm,
        sexp(al_sym("movz"), int64_t{16}, int64_t{5}, int64_t{0}),
        sexp(sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}))
      ),
      "differs from the entry's counted slots"
    ),
  };
}

/// Negative machine-only fixtures: body stores through x29-derived registers, the count header, raw words in GC slots
/// and clobbered scratch reads (A-CSP-4/6).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_csp_cases_b() {
  const auto bd = [=](std::vector<AlVal> ins) -> std::vector<AlVal> {
    return xav_a64_csp_f_body("xfn_cspm", ins);
  };
  return std::vector<AlVal>{
    xav_a64_csp_mfault(
      "a64-csp-neg-str-d-top",
      int64_t{5},
      bd(sexp(sexp(al_sym("stur-d"), int64_t{0}, int64_t{29}, int64_t{-16}))),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-str-d-bottom",
      int64_t{5},
      bd(sexp(sexp(al_sym("stur-d"), int64_t{0}, int64_t{29}, int64_t{-48}))),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-str-w-slot",
      int64_t{5},
      bd(sexp(sexp(al_sym("stur-w"), int64_t{3}, int64_t{29}, int64_t{-40}))),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-hdr-store",
      int64_t{5},
      bd(sexp(sexp(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-8}))),
      "store to the count header"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-mov-x29-d",
      int64_t{5},
      bd(sexp(
        sexp(al_sym("mov-rr"), int64_t{8}, int64_t{29}),
        sexp(al_sym("stur-d"), int64_t{0}, int64_t{8}, int64_t{-16})
      )),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-sub-i-x29-d",
      int64_t{5},
      bd(sexp(
        sexp(al_sym("sub-i"), int64_t{8}, int64_t{29}, int64_t{16}),
        sexp(al_sym("stur-d"), int64_t{0}, int64_t{8}, int64_t{0})
      )),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-sub-r-hdr",
      int64_t{5},
      bd(sexp(
        sexp(al_sym("movz"), int64_t{17}, int64_t{8}, int64_t{0}),
        sexp(al_sym("sub-r"), int64_t{17}, int64_t{29}, int64_t{17}),
        sexp(al_sym("stur-x"), int64_t{0}, int64_t{17}, int64_t{0})
      )),
      "store to the count header"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-sub-i12-slot",
      int64_t{5},
      bd(sexp(
        sexp(al_sym("sub-i12"), int64_t{17}, int64_t{29}, int64_t{1}),
        sexp(al_sym("add-i"), int64_t{17}, int64_t{17}, int64_t{4080}),
        sexp(al_sym("stur-d"), int64_t{0}, int64_t{17}, int64_t{0})
      )),
      "into the GC slot footprint"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-sub-r-unknown",
      int64_t{5},
      bd(sexp(
        sexp(al_sym("sub-r"), int64_t{17}, int64_t{29}, int64_t{9}),
        sexp(al_sym("stur-x"), int64_t{0}, int64_t{17}, int64_t{0})
      )),
      "unknown-offset"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-clob-into-slot",
      int64_t{5},
      xav_a64_csp_f_call(
        "xfn_cspm",
        sexp(sexp(al_sym("stur-x"), int64_t{9}, int64_t{29}, int64_t{-24}))
      ),
      "a clobbered register"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-x16-after-call",
      int64_t{5},
      xav_a64_csp_f_call("xfn_cspm", sexp(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{16}))),
      "x16 read after a call"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-x16-fallthrough-lbl",
      int64_t{5},
      xav_a64_csp_f_call(
        "xfn_cspm",
        sexp(sexp(al_sym("lbl"), int64_t{99}), sexp(al_sym("mov-rr"), int64_t{3}, int64_t{16}))
      ),
      "x16 read after a call"
    ),
    xav_a64_csp_mfault(
      "a64-csp-neg-x9-after-call",
      int64_t{5},
      xav_a64_csp_f_call("xfn_cspm", sexp(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{9}))),
      "x9 read after a call"
    ),
  };
}

/// Negatives over the trap fixtures: forwarding-trap and noreturn-trap origins must match their machine shapes.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_csp_cases_c() {
  const auto tu = xav_a64_csp_f_trapu("xfn_cspt");
  const auto dv = xav_a64_csp_f_div("xfn_cspt");
  const auto ev_tu = xav_a64_csp_t_ev(tu);
  const auto ev_dv = xav_a64_csp_t_ev(dv);
  const auto ab = xav_a64_csp_f_call("xfn_cspt", {});
  const auto cs = [=](std::vector<AlVal> ev, std::vector<AlVal> c) -> std::vector<AlVal> {
    return xav_a64_csp_map_sec(
      ev,
      [=](std::vector<AlVal> s) -> std::vector<AlVal> {
        return xav_a64_csp_subst(s, al_nth(int64_t{6}, s), c);
      }
    );
  };
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-trap-user-as-trap",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        tu,
        cs(ev_tu, sexp(sexp(al_sym("calls"), sexp(int64_t{24}, sexp(al_sym("rt"), al_sym("trap")), int64_t{0}))))
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-trap-user-brk",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        xav_a64_csp_subst(
          tu,
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(
            sexp(al_sym("brk"), int64_t{0}),
            sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0})
          )
        ),
        ev_tu
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-trap-user-no-ret",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        xav_a64_csp_subst(
          tu,
          sexp(al_sym("lbl"), int64_t{10}),
          sexp(sexp(al_sym("lbl"), int64_t{10}), sexp(al_sym("b"), int64_t{10}))
        ),
        ev_tu
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-trap-user-bne-target",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        xav_a64_csp_subst(
          xav_a64_csp_subst(
            tu,
            sexp(al_sym("bcond"), "ne", int64_t{10}),
            sexp(sexp(al_sym("bcond"), "ne", int64_t{11}))
          ),
          sexp(al_sym("lbl"), int64_t{10}),
          sexp(sexp(al_sym("lbl"), int64_t{10}), sexp(al_sym("lbl"), int64_t{11}))
        ),
        ev_tu
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-trap-user-no-forward",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        xav_a64_csp_subst(
          tu,
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(sexp(al_sym("nop")))
        ),
        ev_tu
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-air-rt-b-error-as-trap-user",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        ab,
        cs(xav_a64_csp_t_ev(ab), sexp(
          sexp(
            al_sym("calls"),
            sexp(int64_t{24}, sexp(al_sym("rt"), al_sym("trap-user")), int64_t{0})
          )
        ))
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-div-trap-as-call",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{0},
        dv,
        cs(ev_dv, sexp(
          sexp(
            al_sym("calls"),
            sexp(int64_t{16}, sexp(al_sym("call"), "rt_div_zero"), int64_t{1}),
            sexp(int64_t{21}, sexp(al_sym("rt"), al_sym("trap")), int64_t{0})
          )
        ))
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-div-trap-as-trap-user",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{0},
        dv,
        cs(ev_dv, sexp(
          sexp(
            al_sym("calls"),
            sexp(int64_t{16}, sexp(al_sym("rt"), al_sym("trap-user")), int64_t{0}),
            sexp(int64_t{21}, sexp(al_sym("rt"), al_sym("trap")), int64_t{0})
          )
        ))
      ),
      "does not match its machine shape"
    ),
    al_list(
      "a64-csp-neg-sp-bit",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        ab,
        cs(xav_a64_csp_t_ev(ab), sexp(sexp(al_sym("calls"), sexp(int64_t{24}, sexp(al_sym("call"), "rt_b_error"), int64_t{0}))))
      ),
      "recorded safepoint bit"
    ),
    al_list(
      "a64-csp-neg-dup-call",
      nullptr,
      xav_a64_csp_v2(
        "xfn_cspt",
        int64_t{5},
        ab,
        cs(xav_a64_csp_t_ev(ab), sexp(
          sexp(
            al_sym("calls"),
            sexp(int64_t{24}, sexp(al_sym("call"), "rt_b_error"), int64_t{1}),
            sexp(int64_t{24}, sexp(al_sym("call"), "rt_b_error"), int64_t{1})
          )
        ))
      ),
      "duplicate call record"
    ),
  };
}

/// Build an unprivileged AIR-bound AArch64 MIR dump with one function `fname` and instruction list `insts`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_l2_air_dump(std::string fname, std::vector<AlVal> insts) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "l2-neg",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("b0"),
          sexp(sexp(al_sym("a"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("a"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{0},
        int64_t{16},
        true,
        insts,
        nullptr,
        sexp(al_sym("ev"), int64_t{1})
      )
    ),
  };
}

/// L2-Opus (privileged D4a/system opcodes in unprivileged AArch64 AIR-bound MIR) and L1-Opus (large rt_alloc > 32768 B).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_l2_cases() {
  return std::vector<AlVal>{
    al_list(
      "l2-neg-a64-unpriv-air-msr",
      nullptr,
      xav_a64_l2_air_dump(
        "xfn_a64l2_1",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64l2_1"),
          sexp(al_sym("msr-sysreg"), int64_t{0}, int64_t{24345}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_a64l2_1@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: msr-sysreg"
    ),
    al_list(
      "l2-neg-a64-unpriv-air-dc-ivac",
      nullptr,
      xav_a64_l2_air_dump(
        "xfn_a64l2_2",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64l2_2"),
          sexp(al_sym("dc-ivac"), int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_a64l2_2@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: dc-ivac"
    ),
    al_list(
      "l2-neg-a64-unpriv-air-wfi-dead",
      nullptr,
      xav_a64_l2_air_dump(
        "xfn_a64l2_3",
        sexp(
          sexp(al_sym("lbl"), "xfn_a64l2_3"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("wfi"))
        )
      ),
      "xfn_a64l2_3@3: forbidden privileged/system instruction in unprivileged AIR-bound MIR: wfi"
    ),
    al_list(
      "l1-neg-a64-x27-large-rt-alloc",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_a64l1_1",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_a64l1_1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{1}),
          sexp(al_sym("bl"), "rt_alloc"),
          sexp(al_sym("add-i"), int64_t{27}, int64_t{0}, int64_t{8}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_a64l1_1@6: unaligned or unchecked batch bump on x27 after rt_alloc"
    ),
    al_list(
      "a64-neg-x27-unbounded-add-r",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n1",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n1"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n1@4: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-neg-const-add-r",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n2",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n2"),
          sexp(al_sym("movn"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n2@5: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-unaligned-add-i",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n3",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n3"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{3}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n3@4: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-bounded-unaligned-add-r",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n4",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n4"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{8192}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n4@7: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-stale-hp-pre-across-call",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n6",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc"),
          sexp(al_sym("cmp-r"), int64_t{19}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{19}),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("ldp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n6@10: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-stale-dyn-hp-pre-across-call",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n7",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{19}, int64_t{27}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc"),
          sexp(al_sym("cmp-r"), int64_t{19}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{19}),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("ldp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n7@14: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-stale-hp-cand-across-call",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n8",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{27}, int64_t{16}),
          sexp(al_sym("cmp-r"), int64_t{19}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
          sexp(al_sym("bl"), "rt_alloc"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{19}),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("ldp-off"), int64_t{19}, int64_t{20}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n8@10: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-aligned-unbounded-add-r",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_n5",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_n5"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Lslow"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Lslow"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_n5@5: corrupted heap pointer x27"
    ),
    al_list(
      "t2-neg-a64-raw-mv-stur-tc216",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump-v2"),
        "a64-t2",
        nullptr,
        sexp(
          al_sym("air-module"),
          "m",
          sexp(
            al_sym("func"),
            "f_rmv",
            sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
            al_sym("->"),
            sexp(al_sym("val"), al_sym("val")),
            sexp(al_sym("attrs"), sexp(al_sym("conv"), al_sym("raw-mv"))),
            sexp(
              al_sym("block"),
              al_sym("entry"),
              sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
              sexp(al_sym("ret"), al_sym("x"), al_sym("y"))
            )
          )
        ),
        al_list(
          al_list(
            "xfn_f_rmv",
            int64_t{0},
            int64_t{16},
            nullptr,
            sexp(
              sexp(al_sym("lbl"), "xfn_f_rmv"),
              sexp(al_sym("stur-x"), int64_t{31}, int64_t{28}, int64_t{216}),
              sexp(al_sym("ret"))
            ),
            nullptr,
            sexp(
              al_sym("ev"),
              int64_t{1},
              sexp(
                al_sym("csp-v1"),
                int64_t{0},
                int64_t{-1},
                sexp(
                  al_sym("imap"),
                  sexp(al_sym("fn"), "f_rmv"),
                  sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{3})
                ),
                sexp(
                  al_sym("def"),
                  sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("y", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1")
                ),
                sexp(al_sym("use")),
                sexp(al_sym("calls"))
              ),
              sexp(al_sym("air-fn"), "f_rmv"),
              sexp(
                al_sym("tier2-v1"),
                sexp(
                  al_sym("sig"),
                  sexp(al_sym("params"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("rets"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("raw-mv"))
                ),
                sexp(
                  al_sym("layout"),
                  sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
                  sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
                ),
                int64_t{0},
                int64_t{0},
                sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
                sexp(al_sym("calls"))
              )
            )
          )
        )
      ),
      "xfn_f_rmv@1: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
    ),
  };
}

/// Pin fixtures for AArch64 x27 bump bounds/alignment/merge, raw-mv TC with call, and non-x28 TC copy stores.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_x27_pin_cases() {
  return al_append(xav_a64_neg_nhr_excl_cases(), al_list(
    al_list(
      "a64-neg-x27-cmp-r-signed-gt",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_c04",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_c04"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "gt", ".Ls"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_c04@8: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-cmp-r-1g-hi",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h02",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h02"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{16384}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h02@8: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-cmp-r-flag-collision",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_c02",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_c02"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{16}, int64_t{32768}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_c02@9: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-const-unaligned-add-r",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h04",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h04"),
          sexp(al_sym("movz"), int64_t{1}, int64_t{12}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h04@5: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-chain-unaligned-step",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h10",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h10"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{8}),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{16}, int64_t{7}),
          sexp(al_sym("cmp-r"), int64_t{17}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{17}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h10@5: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-aligned-plus-add-i4",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h12",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h12"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{4}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h12@9: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-ubfm-lsl2",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h14",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h14"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{62}, int64_t{61}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h14@8: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-movrr-unaligned",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h15",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h15"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{1}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{1}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h15@9: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-andbm-lowmask",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h16",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h16"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{5}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h16@6: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-aligned-then-ldrb",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h17",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h17"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("ldr-b"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h17@7: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-merge-nonempty-align",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h18",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h18"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("and-bm"), int64_t{1}, int64_t{1}, int64_t{61}, int64_t{60}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{64}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{0}, int64_t{16}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("cbz"), int64_t{2}, ".Lj"),
          sexp(al_sym("and-bm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
          sexp(al_sym("lbl"), ".Lj"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{27}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h18@12: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-merge-left-delta",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h19",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h19"),
          sexp(al_sym("cbz"), int64_t{2}, ".La"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{8}),
          sexp(al_sym("b"), ".Lj"),
          sexp(al_sym("lbl"), ".La"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("sub-i"), int64_t{16}, int64_t{27}, int64_t{64}),
          sexp(al_sym("lbl"), ".Lj"),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h19@10: corrupted heap pointer x27"
    ),
    al_list(
      "a64-neg-x27-merge-right-delta",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_x27_h19b",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_x27_h19b"),
          sexp(al_sym("cbz"), int64_t{2}, ".La"),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{27}, int64_t{8}),
          sexp(al_sym("sub-i"), int64_t{16}, int64_t{27}, int64_t{64}),
          sexp(al_sym("b"), ".Lj"),
          sexp(al_sym("lbl"), ".La"),
          sexp(al_sym("add-i"), int64_t{16}, int64_t{27}, int64_t{8}),
          sexp(al_sym("lbl"), ".Lj"),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{26}),
          sexp(al_sym("bcond"), "hi", ".Ls"),
          sexp(al_sym("mov-rr"), int64_t{27}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ls"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "xfn_x27_h19b@10: corrupted heap pointer x27"
    ),
    al_list(
      "t2-neg-a64-raw-mv-xzr216-with-call",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump-v2"),
        "a64-t2",
        nullptr,
        sexp(
          al_sym("air-module"),
          "m",
          sexp(
            al_sym("func"),
            "f_rmv2",
            sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
            al_sym("->"),
            sexp(al_sym("val"), al_sym("val")),
            sexp(al_sym("attrs"), sexp(al_sym("conv"), al_sym("raw-mv"))),
            sexp(
              al_sym("block"),
              al_sym("entry"),
              sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
              sexp(al_sym("ret"), al_sym("x"), al_sym("y"))
            )
          )
        ),
        al_list(
          al_list(
            "xfn_f_rmv2",
            int64_t{0},
            int64_t{16},
            nullptr,
            sexp(
              sexp(al_sym("lbl"), "xfn_f_rmv2"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("stur-x"), int64_t{31}, int64_t{28}, int64_t{216}),
              sexp(al_sym("movz"), int64_t{0}, int64_t{16}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc"),
              sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
              sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            ),
            nullptr,
            sexp(
              al_sym("ev"),
              int64_t{1},
              sexp(
                al_sym("csp-v1"),
                int64_t{0},
                int64_t{-1},
                sexp(
                  al_sym("imap"),
                  sexp(al_sym("fn"), "f_rmv2"),
                  sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{12})
                ),
                sexp(
                  al_sym("def"),
                  sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("y", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1")
                ),
                sexp(al_sym("use")),
                sexp(al_sym("calls"), sexp(int64_t{6}, sexp(al_sym("rt"), al_sym("alloc")), int64_t{1}))
              ),
              sexp(al_sym("air-fn"), "f_rmv2"),
              sexp(
                al_sym("tier2-v1"),
                sexp(
                  al_sym("sig"),
                  sexp(al_sym("params"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("rets"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("raw-mv"))
                ),
                sexp(
                  al_sym("layout"),
                  sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
                  sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
                ),
                int64_t{0},
                int64_t{0},
                sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
                sexp(al_sym("calls"))
              )
            )
          )
        )
      ),
      "xfn_f_rmv2@4: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
    ),
    al_list(
      "t2-neg-a64-raw-mv-tc232-copy",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump-v2"),
        "a64-t2",
        nullptr,
        sexp(
          al_sym("air-module"),
          "m",
          sexp(
            al_sym("func"),
            "f_rmv3",
            sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
            al_sym("->"),
            sexp(al_sym("val"), al_sym("val")),
            sexp(al_sym("attrs"), sexp(al_sym("conv"), al_sym("raw-mv"))),
            sexp(
              al_sym("block"),
              al_sym("entry"),
              sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
              sexp(al_sym("ret"), al_sym("x"), al_sym("y"))
            )
          )
        ),
        al_list(
          al_list(
            "xfn_f_rmv3",
            int64_t{0},
            int64_t{16},
            nullptr,
            sexp(
              sexp(al_sym("lbl"), "xfn_f_rmv3"),
              sexp(al_sym("add-i"), int64_t{5}, int64_t{28}, int64_t{232}),
              sexp(al_sym("stur-x"), int64_t{31}, int64_t{5}, int64_t{0}),
              sexp(al_sym("ret"))
            ),
            nullptr,
            sexp(
              al_sym("ev"),
              int64_t{1},
              sexp(
                al_sym("csp-v1"),
                int64_t{0},
                int64_t{-1},
                sexp(
                  al_sym("imap"),
                  sexp(al_sym("fn"), "f_rmv3"),
                  sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{4})
                ),
                sexp(
                  al_sym("def"),
                  sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("y", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1")
                ),
                sexp(al_sym("use")),
                sexp(al_sym("calls"))
              ),
              sexp(al_sym("air-fn"), "f_rmv3"),
              sexp(
                al_sym("tier2-v1"),
                sexp(
                  al_sym("sig"),
                  sexp(al_sym("params"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("rets"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("raw-mv"))
                ),
                sexp(
                  al_sym("layout"),
                  sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
                  sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
                ),
                int64_t{0},
                int64_t{0},
                sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
                sexp(al_sym("calls"))
              )
            )
          )
        )
      ),
      "xfn_f_rmv3@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 232]"
    ),
    al_list(
      "t2-neg-a64-raw-mv-tc240-strx-copy",
      nullptr,
      al_list(
        al_sym("xa-air-a64-mir-dump-v2"),
        "a64-t2",
        nullptr,
        sexp(
          al_sym("air-module"),
          "m",
          sexp(
            al_sym("func"),
            "f_rmv4",
            sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
            al_sym("->"),
            sexp(al_sym("val"), al_sym("val")),
            sexp(al_sym("attrs"), sexp(al_sym("conv"), al_sym("raw-mv"))),
            sexp(
              al_sym("block"),
              al_sym("entry"),
              sexp(sexp(al_sym("x"), al_sym("val")), sexp(al_sym("y"), al_sym("val"))),
              sexp(al_sym("ret"), al_sym("x"), al_sym("y"))
            )
          )
        ),
        al_list(
          al_list(
            "xfn_f_rmv4",
            int64_t{0},
            int64_t{16},
            nullptr,
            sexp(
              sexp(al_sym("lbl"), "xfn_f_rmv4"),
              sexp(al_sym("add-i"), int64_t{5}, int64_t{28}, int64_t{8}),
              sexp(al_sym("str-x"), int64_t{0}, int64_t{5}, int64_t{240}),
              sexp(al_sym("ret"))
            ),
            nullptr,
            sexp(
              al_sym("ev"),
              int64_t{1},
              sexp(
                al_sym("csp-v1"),
                int64_t{0},
                int64_t{-1},
                sexp(
                  al_sym("imap"),
                  sexp(al_sym("fn"), "f_rmv4"),
                  sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{4})
                ),
                sexp(
                  al_sym("def"),
                  sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
                  sexp("y", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1")
                ),
                sexp(al_sym("use")),
                sexp(al_sym("calls"))
              ),
              sexp(al_sym("air-fn"), "f_rmv4"),
              sexp(
                al_sym("tier2-v1"),
                sexp(
                  al_sym("sig"),
                  sexp(al_sym("params"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("rets"), al_sym("val"), al_sym("val")),
                  sexp(al_sym("raw-mv"))
                ),
                sexp(
                  al_sym("layout"),
                  sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
                  sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
                ),
                int64_t{0},
                int64_t{0},
                sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
                sexp(al_sym("calls"))
              )
            )
          )
        )
      ),
      "xfn_f_rmv4@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 248]"
    )
  ));
}

/// Build a 2-fn AIR-bound `-v2` dump where callee invokes `(call.rt (sym RT) a b)` and caller claims `sp=0` (NHR demotion).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_nhr_call_dump(std::string fname, std::string rt_nm) {
  const auto cnm = al_cat(fname, "_cal");
  const auto cins = al_list(
    al_list(al_sym("lbl"), cnm),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
    sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}),
    al_list(al_sym("bl"), rt_nm),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto mins = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
    sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}),
    al_list(al_sym("bl"), cnm),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-nhr",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(cnm),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
          al_list(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            al_list(
              al_sym("call.rt"),
              al_list(al_sym("sym"), al_sym(rt_nm)),
              al_sym("a"),
              al_sym("b")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
          al_list(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            al_list(al_sym("call"), al_list(al_sym("sym"), al_sym(cnm)), al_sym("a"), al_sym("b"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      )
    ),
    al_list(
      al_list(
        cnm,
        int64_t{0},
        int64_t{48},
        nullptr,
        cins,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), cnm),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{5}, int64_t{6}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{6}, int64_t{9})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("b", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{5}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{5},
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          al_list(al_sym("air-fn"), cnm),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        fname,
        int64_t{0},
        int64_t{48},
        nullptr,
        mins,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{5}, int64_t{6}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{6}, int64_t{9})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("b", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{5}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{5},
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Negative AArch64 NHR exclusion fixtures (`rt_w1d_has_nan_mmap`-reaching helpers reading `x27`) and `rt_b_bytes_byte` non-fixnum.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_nhr_excl_cases() {
  const auto sp_msg = "recorded safepoint bit 0 differs from the recomputed 1";
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-nhr-rt-b-equal",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n1", "rt_b_equal"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-equal-bool",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n2", "rt_equal_bool"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-get",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n3", "rt_b_map_get"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-has",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n4", "rt_b_map_has"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-get-raw",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n5", "rt_b_map_get_raw"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-has-raw",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n6", "rt_b_map_has_raw"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-get-sym-raw",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n7", "rt_b_map_get_sym_raw"),
      sp_msg
    ),
    al_list(
      "a64-csp-neg-nhr-rt-b-map-has-sym-raw",
      nullptr,
      xav_a64_csp_nhr_call_dump("xfn_nhr_n8", "rt_b_map_has_sym_raw"),
      sp_msg
    ),
    al_list(
      "a64-r14-neg-bytes-byte-not-fixnum",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_bbyte_n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_bbyte_n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{400}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_bytes_byte"),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons"
    ),
  };
}

/// Helper building a `-v1` AArch64 MIR dump with explicit `ngc` so `xav-a64-gc-r14-verify-mod` is exercised directly.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r14_v1(std::string fname, int64_t ngc, std::vector<AlVal> insts) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump"),
    "a64-test",
    nullptr,
    nullptr,
    al_list(al_list(fname, ngc, int64_t{64}, true, insts)),
  };
}

/// P9-2 AArch64 GC-root value-kind R1-R4 negative fault-injection fixtures (13 cases covering R1, R2, R3, R4).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_gc_r14_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-r1-uninit-slot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-raw-alu-slot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-raw-x19",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("sbfm"), int64_t{19}, int64_t{0}, int64_t{3}, int64_t{63}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-fmov-x20",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n4",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{20}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("fmov-xd"), int64_t{20}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x20"
    ),
    al_list(
      "a64-r14-neg-r1-raw-stack-smuggle",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n5",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r3-post-call-scratch",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n6",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r2-fp-in-gc-slot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n7",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("str-d"), int64_t{0}, int64_t{31}, int64_t{8}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R2 violation: unboxed float/narrow write"
    ),
    al_list(
      "a64-r14-neg-r2-simd-in-gc-slot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n8",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("str-q"), int64_t{0}, int64_t{31}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R2 violation: unboxed SIMD write"
    ),
    al_list(
      "a64-r14-neg-r2-narrow-in-gc-slot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n9",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n9"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("str-w"), int64_t{0}, int64_t{31}, int64_t{8}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R2 violation: unboxed float/narrow write"
    ),
    al_list(
      "a64-r14-neg-r3-corrupt-hdr",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n10",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n10"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{24}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R3/R4 violation: non-constant or invalid GC frame header"
    ),
    al_list(
      "a64-r14-neg-r4-missing-hdr",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n11",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n11"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R4 violation: GC-capable call rt_b_cons without counted frame header"
    ),
    al_list(
      "a64-r14-neg-r4-hdr-too-small",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n12",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n12"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R4 violation: GC frame header count N=1 < required 3"
    ),
    al_list(
      "a64-r14-neg-r4-csroot-in-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n13",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n13"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
    ),
    al_list(
      "a64-r14-neg-r1-unguarded-param-add",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n14",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n14"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-unrelated-cbz-tst",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n15",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n15"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{8}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cbz"), int64_t{1}, ".Ltaken"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ltaken"),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r2-unaligned-stur-gc",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n16",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n16"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-31}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R2/R3 violation: unaligned store (stur-x) overlaps GC-root or header slots"
    ),
    al_list(
      "a64-r14-neg-r4-uncounted-csroot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n17",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n17"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
    ),
    al_list(
      "a64-r14-neg-r2-movrr-fp-alias",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n18",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n18"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{8}, int64_t{29}),
          sexp(al_sym("stur-d"), int64_t{0}, int64_t{8}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R2 violation: unboxed float/narrow write"
    ),
  };
}

/// Extra P9-2 R1-R4 negative fixtures pinning strict pfix closure on ubfm/lslv/madd/and-r-lsl & killed mod-8 aliases.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_gc_r14_cases_b() {
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-r1-copied-fp-alias-kill",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n5b",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n5b"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{11}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{12}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{12}, int64_t{11}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{10}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{13}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ubfm"), int64_t{13}, int64_t{13}, int64_t{63}, int64_t{62}),
          sexp(al_sym("stur-x"), int64_t{13}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-cmprlsl-clobbers-tst",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r14n5c",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n5c"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{10}, int64_t{0}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{11}, int64_t{0}, int64_t{0}),
          sexp(al_sym("cmp-r-lsl"), int64_t{11}, int64_t{11}, int64_t{1}),
          sexp(al_sym("bcond"), "ne", int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{13}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ubfm"), int64_t{13}, int64_t{13}, int64_t{63}, int64_t{62}),
          sexp(al_sym("stur-x"), int64_t{13}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-ubfm-lsl1-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n17",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n17"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{63}, int64_t{62}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-lslv-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n18",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n18"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{3}, int64_t{0}),
          sexp(al_sym("lslv"), int64_t{8}, int64_t{8}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-madd-raw-acc",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n19",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n19"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{3}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("madd"), int64_t{8}, int64_t{1}, int64_t{2}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-and-r-lsl-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n20",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n20"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{5}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
          sexp(al_sym("and-r-lsl"), int64_t{8}, int64_t{8}, int64_t{1}, int64_t{2}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-mod8-alias-killed",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r14n21",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r14n21"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("add-i"), int64_t{3}, int64_t{0}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Ltrap"),
          sexp(al_sym("stur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Ltrap"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-csp-neg-lit-i64-drop-reload",
      nullptr,
      xav_a64_csp_lit_i64_dump("xfn_liti64_bad", int64_t{40}, false),
      "differs from the machine saves"
    ),
    al_list(
      "a64-r14-neg-air-phi-nonfix",
      nullptr,
      xav_a64_r14_phi_dump("xfn_phin1", al_sym("nonfix")),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-air-phi-handler",
      nullptr,
      xav_a64_r14_phi_dump("xfn_phin2", al_sym("handler")),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-air-entry-backedge",
      nullptr,
      xav_a64_r14_phi_dump("xfn_phin3", al_sym("entry")),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-air-switch-nonfix",
      nullptr,
      xav_a64_r14_phi_dump("xfn_phin4", al_sym("switch")),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-ubfiz-shift2-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r525n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{62}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-ubfx-61-61-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r525n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{8}, int64_t{1}, int64_t{0}),
          sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{61}, int64_t{61}),
          sexp(al_sym("stur-x"), int64_t{8}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r14-neg-r1-sbfm-clobbers-tag",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r525n3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{10}, int64_t{2}, int64_t{0}, int64_t{2}),
          sexp(al_sym("sbfm"), int64_t{10}, int64_t{3}, int64_t{3}, int64_t{63}),
          sexp(al_sym("cbnz"), int64_t{10}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{2}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csel-unverified-mv",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r525n4",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r525n4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{8}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{5}, int64_t{5}, int64_t{16}, "gt"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{5}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-ccmp-wrong-nzcv",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r581n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r581n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{19}, int64_t{0}, int64_t{2}),
          sexp(al_sym("ccmp-i"), int64_t{19}, int64_t{0}, int64_t{0}, "eq"),
          sexp(al_sym("bcond"), "le", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{19}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-ccmp-wrong-cond",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r581n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r581n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{19}, int64_t{0}, int64_t{2}),
          sexp(al_sym("ccmp-i"), int64_t{19}, int64_t{0}, int64_t{4}, "ne"),
          sexp(al_sym("bcond"), "le", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{19}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-x30-lr-fixnum-guard",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r581n3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r581n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{30}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{30}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
  };
}

/// Negative R1-R4 GC-root fixtures for `csinc`/`csinv`: reject invalid-tag constants (8+1=9, ~8=-9), non-constant r2,
/// and treating a `nil|1` `csinc` result as a fixnum (`pfix`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_gc_csop_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-r1-csinc-bad-tag",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csopn1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csopn1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{8}, int64_t{0}),
          sexp(al_sym("csinc"), int64_t{19}, int64_t{5}, int64_t{5}, "eq"),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csinv-bad-tag",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csopn2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csopn2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{8}, int64_t{0}),
          sexp(al_sym("csinv"), int64_t{19}, int64_t{5}, int64_t{5}, "eq"),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csinc-nonconst",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csopn3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csopn3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("csinc"), int64_t{19}, int64_t{0}, int64_t{0}, "eq"),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csinc-nil-not-pfix",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csopn4",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csopn4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("csinc"), int64_t{5}, int64_t{5}, int64_t{5}, "eq"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{5}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
  };
}

/// R672 negative soundness pins for stack-alias kill, wrong `csel` cc after `tst-bm`, and non-tag0 `orr-bm` in GC slot.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r672_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r672-neg-stk-store-kills-slot-alias",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r672n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{5}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r672-neg-csel-wrong-cc-raw",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r672n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{0}, int64_t{0}, int64_t{2}, "ne"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r672-neg-orrbm-tag7-gcslot",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r672n3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r672n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm"), int64_t{16}, int64_t{31}, int64_t{0}, int64_t{51}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "stur-x stores the raw constant 4503599627370495 into a GC slot"
    ),
    al_list(
      "a64-r14-neg-andbm-src-clobber",
      nullptr,
      xav_a64_r14_v1(
        "xfn_intp_n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_intp_n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{10}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
          sexp(al_sym("cbnz"), int64_t{10}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-cmpi-nonfixconst",
      nullptr,
      xav_a64_r14_v1(
        "xfn_fxc_n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_fxc_n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{7}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-cmpi-fixconst-wrong-pol",
      nullptr,
      xav_a64_r14_v1(
        "xfn_fxc_n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_fxc_n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{64}),
          sexp(al_sym("bcond"), "eq", ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
  };
}

/// Negative AArch64 GC-root & indirect-call fixtures for `orr-bm0`, fixnum-guarded `csel`, and static-closure `adr-lbl-add`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_gc_bm0_csel_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-r1-orrbm0-bad-tag",
      nullptr,
      xav_a64_r14_v1(
        "xfn_bm0n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_bm0n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{19}, int64_t{31}, int64_t{0}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csel-wrong-cc",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csfxn1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csfxn1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{31}, int64_t{0}, "eq"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{1}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-r1-csel-untested-reg",
      nullptr,
      xav_a64_r14_v1(
        "xfn_csfxn2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_csfxn2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{31}, int64_t{2}, "ne"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{1}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-neg-adr-lbl-add-nonclo-blr",
      nullptr,
      xav_a64_r14_v1(
        "xfn_adrcn1",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_adrcn1"),
          sexp(al_sym("adr-lbl-add"), int64_t{9}, "xstr_1", int64_t{4}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect call blr x16"
    ),
    al_list(
      "a64-neg-adr-lbl-add-wrong-tag-blr",
      nullptr,
      xav_a64_r14_v1(
        "xfn_adrcn2",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_adrcn2"),
          sexp(al_sym("adr-lbl-add"), int64_t{9}, "xclo_lam_1", int64_t{2}),
          sexp(al_sym("ldur-x"), int64_t{16}, int64_t{9}, int64_t{4}),
          sexp(al_sym("blr"), int64_t{16}),
          sexp(al_sym("ret"))
        )
      ),
      "unvalidated indirect call blr x16"
    ),
  };
}

/// R703 hostile negative soundness pins for N=0 bitmask masks, SP-adj tag-test clobber, store-skipping clobber,
/// quote-fixvec bounds/offset/cc/clobber attacks, and non-fixnum `raw-mv` lane across safepoint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r703_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-r703-neg-orrbm0-tag4-gcslot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r703n1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{31}, int64_t{30}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r703-neg-orrbm0-es4-s1-gcslot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r703n2",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{31}, int64_t{1}, int64_t{57}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r703-neg-orrbm0-es2-gcslot",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r703n3",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{31}, int64_t{1}, int64_t{60}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r703-neg-orrbm0-nonfix-src",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r703n4",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-bm0"), int64_t{16}, int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r703-neg-sp-adj-clob-src",
      nullptr,
      xav_a64_r14_v1(
        "xfn_r703n5",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("and-bm"), int64_t{12}, int64_t{0}, int64_t{0}, int64_t{2}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{5}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("cbnz"), int64_t{12}, ".Lskip"),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r703-neg-orr-movz-tstbm-mul",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_r703n6",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_r703n6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("orr-r"), int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{5}, int64_t{0}),
          sexp(al_sym("tst-bm"), int64_t{16}, int64_t{0}, int64_t{2}),
          sexp(al_sym("bcond"), "ne", ".Lskip"),
          sexp(al_sym("mul"), int64_t{16}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    al_list(
      "a64-r703-neg-fxv-unchecked-add",
      nullptr,
      xav_a64_r703_fxv_dump(
        "xfn_r703n7",
        sexp(
          sexp(al_sym("movn"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r703-neg-fxv-wrong-cc",
      nullptr,
      xav_a64_r703_fxv_dump(
        "xfn_r703n8",
        sexp(
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{3}),
          sexp(al_sym("movn"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("cmp-r-lsl"), int64_t{16}, int64_t{2}, int64_t{3}),
          sexp(al_sym("bcond"), "cc", ".Lskip"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r703-neg-fxv-wrong-off19",
      nullptr,
      xav_a64_r703_fxv_dump(
        "xfn_r703n9",
        sexp(
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{3}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
          sexp(al_sym("cmp-r-lsl"), int64_t{16}, int64_t{2}, int64_t{3}),
          sexp(al_sym("bcond"), "cs", ".Lskip"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{19}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r703-neg-fxv-movrr-kills-rv",
      nullptr,
      xav_a64_r703_fxv_dump(
        "xfn_r703n10",
        sexp(
          sexp(al_sym("ldur-x"), int64_t{2}, int64_t{0}, int64_t{3}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
          sexp(al_sym("cmp-r-lsl"), int64_t{16}, int64_t{0}, int64_t{3}),
          sexp(al_sym("bcond"), "cs", ".Lskip"),
          sexp(al_sym("add-r"), int64_t{16}, int64_t{0}, int64_t{16}),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("add-i"), int64_t{19}, int64_t{0}, int64_t{8}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r703-neg-rawmv-nonfix-x23",
      nullptr,
      xav_a64_r703_rawmv_dump("xfn_r703n11", true),
      "x23 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-r5ub-nonfix-stale",
      nullptr,
      xav_a64_csp_r5ub_dump("xfn_r5ub_n1", false, int64_t{8}, false),
      "x24 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-r5ub-step1-gcslot",
      nullptr,
      xav_a64_csp_r5ub_dump("xfn_r5ub_n2", true, int64_t{1}, true),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-c0-gcok-tag0-param",
      nullptr,
      xav_a64_csp_c0_gcok_dump("xfn_r5ub_n3"),
      "val tp live across a cold safepoint is in no root register or GC slot"
    ),
    al_list(
      "a64-csp-neg-andbm-gap-src-clob",
      nullptr,
      xav_a64_csp_andbm_gap_dump("xfn_abgap_n1", true),
      "x17 read after a safepoint left it stale"
    ),
  };
}

/// Build an A-CSP dump testing slot-scoped constant edge-rename: `x1` holds raw `i64` `l_1` refined to `(k . 7)` while
/// `x5` carries `h.const 7` for `val` param `mr`; when `bad-p`, `x5` omits `7` and only `x1` holds `7`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_r1074_const_ren_dump(std::string fname, bool bad_p) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r1074-cren",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("i64"))),
          sexp(
            al_sym("="),
            sexp(al_sym("c"), al_sym("b1")),
            sexp(al_sym("l.eq"), al_sym("x"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b2"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("k"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(al_sym("jump"), al_sym("j1"), al_sym("k"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(al_sym("jump"), al_sym("j1"), al_sym("a"))
        ),
        sexp(
          al_sym("block"),
          al_sym("j1"),
          sexp(sexp(al_sym("mr"), al_sym("val"))),
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("sh"), al_sym("i64")),
            sexp(al_sym("l.shl"), al_sym("x"), sexp(al_sym("i"), int64_t{3}))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("l.fix.word"), al_sym("sh")),
            sexp(al_sym("attr"), al_sym("tag0"), true)
          ),
          sexp(al_sym("ret"), al_sym("fv"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{48},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cmp-i"), int64_t{1}, int64_t{7}),
          sexp(al_sym("bcond"), "eq", ".Lb1"),
          sexp(al_sym("mov-rr"), int64_t{5}, int64_t{0}),
          sexp(al_sym("b"), ".Lj1"),
          sexp(al_sym("lbl"), ".Lb1"),
          al_if(bad_p, [&]() { return sexp(al_sym("movz"), int64_t{5}, int64_t{0}, int64_t{0}); }, [&]() { return sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}); }),
          sexp(al_sym("lbl"), ".Lj1"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ubfm"), int64_t{0}, int64_t{1}, int64_t{61}, int64_t{60}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{8}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{8}, int64_t{10}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{10}, int64_t{12}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{12}, int64_t{14}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{14}, int64_t{14}),
              sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{14}, int64_t{23}),
              sexp(int64_t{3}, int64_t{1}, al_sym("main"), int64_t{23}, int64_t{24}),
              sexp(int64_t{3}, int64_t{2}, al_sym("main"), int64_t{24}, int64_t{24}),
              sexp(int64_t{3}, int64_t{3}, al_sym("main"), int64_t{24}, int64_t{28})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("mr", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x5"),
              sexp("k", sexp(sexp(al_sym("main"), int64_t{13}, int64_t{0})), "x5"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{18}, int64_t{0})), "x0"),
              sexp("sh", sexp(sexp(al_sym("main"), int64_t{23}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=sh")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{18},
                sexp(al_sym("air"), int64_t{3}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("site"),
              int64_t{18},
              sexp(
                al_sym("plan"),
                sexp("x1", al_sym("raw"), int64_t{-32}),
                sexp("x5", al_sym("val"), int64_t{-24})
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("i64")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("i64"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an A-CSP dump testing empty-range `tj`-clamped watch: `bl rt_b_cons` followed by fused `cbnz 0 ".Lret"` inside
/// block 1's call range before merge label `.Lm` (also reached from block 0 skipping the call); `clob-p` clobbers `x0`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_r1074_tj_clamp_dump(std::string fname, bool clob_p) {
  const auto body = [&]() -> AlVal {
    if (clob_p) {
      return al_list(
        al_list(al_sym("lbl"), fname),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
        sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
        sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
        sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("cbnz"), int64_t{1}, ".Lm"),
        sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
        sexp(al_sym("bl"), "rt_b_cons"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
        sexp(al_sym("cbnz"), int64_t{0}, ".Lret"),
        sexp(al_sym("lbl"), ".Lm"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
        sexp(al_sym("lbl"), ".Lret"),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      );
    } else {
      return al_list(
        al_list(al_sym("lbl"), fname),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
        sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
        sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
        sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("cbnz"), int64_t{1}, ".Lm"),
        sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
        sexp(al_sym("bl"), "rt_b_cons"),
        sexp(al_sym("cbnz"), int64_t{0}, ".Lret"),
        sexp(al_sym("lbl"), ".Lm"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
        sexp(al_sym("lbl"), ".Lret"),
        sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      );
    }
  }();
  const auto me = (clob_p ? int64_t{13} : int64_t{12});
  const auto ee = (clob_p ? int64_t{20} : int64_t{19});
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r1074-tj",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("c"), al_sym("b1"))),
          sexp(al_sym("br"), al_sym("c"), al_sym("bm"), al_sym("b1"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("rb"), al_sym("i64")),
            sexp(al_sym("l.val.bits"), al_sym("r"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("rz"), al_sym("b1")),
            sexp(al_sym("l.eq"), al_sym("rb"), sexp(al_sym("i"), int64_t{0}))
          ),
          sexp(al_sym("br"), al_sym("rz"), al_sym("bm"), al_sym("bret"))
        ),
        sexp(al_sym("block"), al_sym("bret"), nullptr, sexp(al_sym("ret"), al_sym("r"))),
        sexp(
          al_sym("block"),
          al_sym("bm"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("z"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(al_sym("ret"), al_sym("z"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{32},
        true,
        body,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{9}),
              al_list(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{9}, me),
              al_list(int64_t{1}, int64_t{1}, al_sym("main"), me, me),
              al_list(int64_t{1}, int64_t{2}, al_sym("main"), me, me),
              al_list(int64_t{1}, int64_t{3}, al_sym("main"), me, me),
              al_list(int64_t{3}, int64_t{0}, al_sym("main"), me, al_fx_add(me, int64_t{2})),
              al_list(int64_t{3}, int64_t{1}, al_sym("main"), al_fx_add(me, int64_t{2}), ee),
              al_list(int64_t{2}, int64_t{0}, al_sym("main"), ee, ee)
            ),
            al_list(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{0})), "x0"),
              sexp("rb", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=r"),
              al_list(
                "z",
                al_list(al_list(al_sym("main"), al_fx_add(me, int64_t{1}), int64_t{0})),
                "x0"
              )
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{10},
                sexp(al_sym("air"), int64_t{1}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("b1"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an A-CSP negative twin of `xav-a64-csp-r1074-const-ren-dump`: when `x` is a `val` (not `i64`) saved in raw
/// slot `[x29-32]` across `bl rt_b_cons`, reading `x1` after the safepoint MUST still be rejected as stale.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_r1074_const_val_neg(std::string fname) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-r1074-cvaln",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("xb"), al_sym("i64")),
            sexp(al_sym("l.val.bits"), al_sym("x"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("c"), al_sym("b1")),
            sexp(al_sym("l.eq"), al_sym("xb"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b2"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("k"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("i"), int64_t{7}))
          ),
          sexp(al_sym("jump"), al_sym("j1"), al_sym("k"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(al_sym("jump"), al_sym("j1"), al_sym("a"))
        ),
        sexp(
          al_sym("block"),
          al_sym("j1"),
          sexp(sexp(al_sym("mr"), al_sym("val"))),
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{48},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cmp-i"), int64_t{1}, int64_t{7}),
          sexp(al_sym("bcond"), "eq", ".Lb1"),
          sexp(al_sym("mov-rr"), int64_t{5}, int64_t{0}),
          sexp(al_sym("b"), ".Lj1"),
          sexp(al_sym("lbl"), ".Lb1"),
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lj1"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{8}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{8}, int64_t{8}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{8}, int64_t{10}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{10}, int64_t{12}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{12}, int64_t{14}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{14}, int64_t{14}),
              sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{14}, int64_t{23}),
              sexp(int64_t{3}, int64_t{1}, al_sym("main"), int64_t{23}, int64_t{28})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("xb", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=x"),
              sexp("mr", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x5"),
              sexp("k", sexp(sexp(al_sym("main"), int64_t{13}, int64_t{0})), "x5"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{18}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{18},
                sexp(al_sym("air"), int64_t{3}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("site"),
              int64_t{18},
              sexp(
                al_sym("plan"),
                sexp("x1", al_sym("raw"), int64_t{-32}),
                sexp("x5", al_sym("val"), int64_t{-24})
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an A-CSP dump exercising direct constant `(l.load (type val) fv (i off))` on a 4-element all-fixnum vector,
/// keeping `ev` live as a `val` in raw slot `-32` across a cold safepoint (legal only when `l.load` proves `ev` is `tag0`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fixvec_ld_dump(std::string fname, int64_t off) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-fixvec-ld",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("data"),
        al_sym("vec_fv"),
        al_sym("vec"),
        std::vector<AlVal>{int64_t{1}, int64_t{2}, int64_t{3}, int64_t{4}}
      ),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          al_list(
            al_sym("="),
            sexp(al_sym("ev"), al_sym("val")),
            al_list(
              al_sym("l.load"),
              sexp(al_sym("type"), al_sym("val")),
              al_sym("fv"),
              al_list(al_sym("i"), off)
            )
          ),
          sexp(al_sym("jump"), al_sym("bcold"))
        ),
        sexp(
          al_sym("block"),
          al_sym("bcold"),
          nullptr,
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("ev"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{48},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("adr-ldr-x"), int64_t{2}, "xq_fv"),
          al_list(al_sym("ldur-x"), int64_t{0}, int64_t{2}, off),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{10}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{10}, int64_t{11}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{11}, int64_t{11}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{11}, int64_t{15}),
              sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{15}, int64_t{20})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{9}, int64_t{0})), "x2"),
              sexp("ev", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{0})), "x0"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{14}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{14},
                sexp(al_sym("air"), int64_t{1}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("site"),
              int64_t{14},
              sexp(al_sym("plan"), sexp("x0", al_sym("raw"), int64_t{-32}))
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build a 20-block backward AIR chain (`entry -> c19 -> ... -> c0` ending in `l.store`) exhausting the 16-sweep fixvec budget.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fv_chain20_blks(int64_t k, std::vector<AlVal> acc) {
  if (k < int64_t{0}) {
    return acc;
  } else {
    const auto nm = al_sym(al_cat("c", al_str(k)));
    const auto pn = al_sym(al_cat("p", al_str(k)));
    return xav_a64_csp_fv_chain20_blks(
      al_fx_sub(k, int64_t{1}),
      al_cons([&]() -> AlVal {
        if (k == int64_t{0}) {
          return al_list(
            al_sym("block"),
            nm,
            al_list(al_list(pn, al_sym("val"))),
            al_list(
              al_sym("l.store"),
              sexp(al_sym("type"), al_sym("val")),
              pn,
              sexp(al_sym("i"), int64_t{11}),
              al_sym("a")
            ),
            sexp(al_sym("ret"), al_sym("a"))
          );
        } else {
          return al_list(
            al_sym("block"),
            nm,
            al_list(al_list(pn, al_sym("val"))),
            al_list(al_sym("jump"), al_sym(al_cat("c", al_str(al_fx_sub(k, int64_t{1})))), pn)
          );
        }
      }(), acc)
    );
  }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (FPR v16..v31, sp-reload, ret-escape pins).
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_csp_fv_extras_c(AlSym mode) {
  if (al_eq(mode, al_sym("mir-v16-bl-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_v16_1"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(al_sym("call"), sexp(al_sym("sym"), al_sym("fv_v16_2")), al_sym("x"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_v16_2"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_v16_1",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v16_1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("fmov-dx"), int64_t{16}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "xfn_fv_v16_2"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v16_1"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{7}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{7}, int64_t{10})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x16"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{6}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{6},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_v16_1"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_v16_2",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v16_2"),
          sexp(al_sym("fmov-xd"), int64_t{16}, int64_t{16}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v16_2"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{5})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_v16_2"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-v20-tailb-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_v20_1"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("tailcall"), sexp(al_sym("sym"), al_sym("fv_v20_2")), al_sym("x"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_v20_2"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_v20_1",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v20_1"),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("fmov-dx"), int64_t{20}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("b"), "xfn_fv_v20_2")
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v20_1"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{2}, int64_t{5})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{1}, int64_t{0})), "x16")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_v20_1"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_v20_2",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v20_2"),
          sexp(al_sym("fmov-xd"), int64_t{16}, int64_t{20}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v20_2"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{5})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_v20_2"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-postcall-sp-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_sp_post1"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r0"), al_sym("val")),
            sexp(al_sym("call"), sexp(al_sym("sym"), al_sym("fv_sp_nop")), al_sym("x"))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("r0"),
              al_sym("r0")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_sp_nop"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_sp_post1",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_sp_post1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "xfn_fv_sp_nop"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_sp_post1"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{4}, int64_t{5}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{5}, int64_t{8}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{8}, int64_t{11}),
              sexp(int64_t{0}, int64_t{3}, al_sym("main"), int64_t{11}, int64_t{14})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{4}, int64_t{0})), "x16"),
              sexp("r0", sexp(sexp(al_sym("main"), int64_t{7}, int64_t{0})), "x0"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{10}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{7},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{0}
              ),
              sexp(
                int64_t{10},
                sexp(al_sym("air"), int64_t{0}, int64_t{2}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_sp_post1"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_sp_nop",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(sexp(al_sym("lbl"), "xfn_fv_sp_nop"), sexp(al_sym("ret"))),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_sp_nop"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_sp_nop"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-ret-escape"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_ret_g"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_ret_c"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(al_sym("call"), sexp(al_sym("sym"), al_sym("fv_ret_g")), al_sym("x"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_ret_g",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_ret_g"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_fv"),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_ret_g"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{2}, int64_t{3})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{1}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_ret_g"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_ret_c",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_ret_c"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("bl"), "xfn_fv_ret_g"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{0}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_ret_c"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{8})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{3},
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_ret_c"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else {
    return std::make_tuple({}, {});
  }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (HIGH-1 & MED-1 pins).
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_csp_fv_extras_b(AlSym mode) {
  if (al_eq(mode, al_sym("mir-nonx29-store"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_nonx29"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_nonx29",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_nonx29"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{0}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_nonx29"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{8})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x16")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_nonx29"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-cs-x19-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_cs1"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(al_sym("call"), sexp(al_sym("sym"), al_sym("fv_cs2")), al_sym("x"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_cs2"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_cs1",
        int64_t{2},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_cs1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("adr-ldr-x"), int64_t{19}, "xq_fv"),
          sexp(al_sym("bl"), "xfn_fv_cs2"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_cs1"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{9}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{9}, int64_t{10}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{10}, int64_t{14})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{8}, int64_t{0})), "x19"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{9}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{9},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_cs1"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_cs2",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_cs2"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{19}, int64_t{11}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_cs2"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{4})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_cs2"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-cs-v8-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_v8_1"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(al_sym("call"), sexp(al_sym("sym"), al_sym("fv_v8_2")), al_sym("x"))
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
      sexp(
        al_sym("func"),
        al_sym("fv_v8_2"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_v8_1",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v8_1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("fmov-dx"), int64_t{8}, int64_t{16}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "xfn_fv_v8_2"),
          sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v8_1"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{5}, int64_t{6}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{6}, int64_t{9}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{9}, int64_t{13})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{5}, int64_t{0})), "x16"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{8}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{8},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_v8_1"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
      al_list(
        "xfn_fv_v8_2",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_v8_2"),
          sexp(al_sym("fmov-xd"), int64_t{16}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{16}, int64_t{11}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_v8_2"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{5})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_v8_2"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-fp-src-taint"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_fpsrc"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_fpsrc",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_fpsrc"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-ldr-x"), int64_t{2}, "xq_fv"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
          sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
          sexp(al_sym("fmov-xd"), int64_t{6}, int64_t{0}),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
          sexp(al_sym("stur-x"), int64_t{6}, int64_t{0}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_fpsrc"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{12})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x2")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_fpsrc"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-x29-hi-pos"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_x29hi"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_x29hi",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_x29hi"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_fv"),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_x29hi"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{4}, int64_t{5}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{5}, int64_t{9})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{4}, int64_t{0})), "x16")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_x29hi"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("air-chain20"))) {
    return std::make_tuple(std::vector<AlVal>{
      al_append(sexp(
        al_sym("func"),
        al_sym("fv_chain20"),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("jump"), al_sym("c19"), al_sym("fv"))
        )
      ), xav_a64_csp_fv_chain20_blks(int64_t{19}, {})),
    }, {});
  } else {
    return xav_a64_csp_fv_extras_c(mode);
  }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` under `mode`.
// local
[[nodiscard]] std::tuple<std::vector<AlVal>, std::vector<AlVal>> xav_a64_csp_fv_extras(AlSym mode) {
  if (al_eq(mode, al_sym("ok-dead-get"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_dead_get"),
        nullptr,
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("v0"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("v0"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_dget",
        int64_t{0},
        int64_t{0},
        nullptr,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_dget"),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_fv"),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_dead_get"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{1}, int64_t{2}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{2}, int64_t{3})
            ),
            sexp(
              al_sym("def"),
              sexp("v0", sexp(sexp(al_sym("main"), int64_t{1}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_dead_get"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout")),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_leaker"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("x"),
              al_sym("x")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_leak",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_leak"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-ldr-x"), int64_t{0}, "xq_fv"),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_leaker"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{6}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{6}, int64_t{9})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x0"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{5}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{5},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_leaker"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-sturd-sp-leak"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_spleak"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(al_sym("ret"), al_sym("x"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_spleak",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_spleak"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("adr-ldr-x"), int64_t{2}, "xq_fv"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
          sexp(al_sym("stur-d"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_spleak"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{4}, int64_t{5}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{5}, int64_t{12})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{4}, int64_t{0})), "x2")
            ),
            sexp(al_sym("use")),
            sexp(al_sym("calls"))
          ),
          sexp(al_sym("air-fn"), "fv_spleak"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else if (al_eq(mode, al_sym("mir-jtbl-leak2"))) {
    return std::make_tuple(std::vector<AlVal>{
      sexp(
        al_sym("func"),
        al_sym("fv_jtleak"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("x"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("fv"), al_sym("val")),
            sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
            sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("x"),
              al_sym("x")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      ),
    }, std::vector<AlVal>{
      al_list(
        "xfn_fv_jtleak",
        int64_t{0},
        int64_t{32},
        true,
        sexp(
          sexp(al_sym("lbl"), "xfn_fv_jtleak"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("adr-ldr-x"), int64_t{2}, "xq_fv"),
          sexp(al_sym("and-bm"), int64_t{6}, int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("adr-lbl"), int64_t{7}, "xjtbl_fvl"),
          sexp(al_sym("ldr-rx"), int64_t{7}, int64_t{7}, int64_t{6}, int64_t{1}),
          sexp(al_sym("br"), int64_t{7}),
          sexp(al_sym("lbl"), ".Ljl0"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret")),
          sexp(al_sym("lbl"), ".Ljl1"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{2}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        sexp(sexp("xjtbl_fvl", ".Ljl0", ".Ljl1")),
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(
              al_sym("imap"),
              sexp(al_sym("fn"), "fv_jtleak"),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{3}, int64_t{4}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{4}, int64_t{17}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{17}, int64_t{20})
            ),
            sexp(
              al_sym("def"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("fv", sexp(sexp(al_sym("main"), int64_t{3}, int64_t{0})), "x2"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{16}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{16},
                sexp(al_sym("air"), int64_t{0}, int64_t{1}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          sexp(al_sym("air-fn"), "fv_jtleak"),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      ),
    });
  } else {
    return xav_a64_csp_fv_extras_b(mode);
  }
}

/// Return the entry-block AIR body of `xav-a64-csp-fixvec-dump` for `mode`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fv_entry_body(AlSym mode) {
  if (al_eq(mode, al_sym("ok-sc8"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("k"), sexp(al_sym("i"), int64_t{0}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i0"), al_sym("ln"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("air-lstore"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("l.store"),
        sexp(al_sym("type"), al_sym("val")),
        al_sym("fv"),
        sexp(al_sym("i"), int64_t{11}),
        al_sym("a")
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("air-escape"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("esc"), al_sym("val")),
        sexp(
          al_sym("call.rt"),
          sexp(al_sym("sym"), al_sym("rt_b_cons")),
          al_sym("fv"),
          al_sym("a")
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("diff-vec"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("fv2"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv2"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv2"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("nonfix-idx"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("k"), sexp(al_sym("i"), int64_t{1}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("unalign-x"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{4}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  } else if (al_eq(mode, al_sym("two-pred"))) {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("b2"))
    );
  } else {
    return sexp(
      sexp(
        al_sym("="),
        sexp(al_sym("fv"), al_sym("val")),
        sexp(al_sym("h.const"), sexp(al_sym("data"), al_sym("vec_fv"))),
        sexp(al_sym("facts"), sexp(al_sym("kind"), al_sym("vec")))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i0"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("k"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("i1"), al_sym("i64")),
        sexp(al_sym("l.add"), al_sym("i0"), sexp(al_sym("i"), int64_t{8}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("ln"), al_sym("i64")),
        sexp(
          al_sym("l.load"),
          sexp(al_sym("type"), al_sym("i64")),
          al_sym("fv"),
          sexp(al_sym("i"), int64_t{3})
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("lb"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("ln"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("c"), al_sym("b1")),
        sexp(al_sym("l.ult"), al_sym("i1"), al_sym("lb"))
      ),
      sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
    );
  }
}

/// Build an A-CSP dump exercising an immutable `(data fv vec ...)` diamond (`l.ult`-guarded `l.loadx` + cold
/// `rt_b_vec_ref` joined into `(v val (fix))`, unboxed via `l.val.bits` and spilled raw across a cold safepoint).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fixvec_dump(std::string fname, AlSym mode) {
  const auto [extra_air, extra_mir] = xav_a64_csp_fv_extras(mode);
  const auto dv = al_if(al_eq(mode, al_sym("mix")), [&]() { return std::vector<AlVal>{int64_t{1}, "heap", int64_t{3}, int64_t{4}}; }, [&]() { return std::vector<AlVal>{int64_t{1}, int64_t{2}, int64_t{3}, int64_t{4}}; });
  const auto lo = [&]() -> AlVal {
    if (al_eq(mode, al_sym("bad-off"))) {
      return int64_t{27};
    } else if (al_eq(mode, al_sym("ok-sc8"))) {
      return int64_t{11};
    } else if (al_eq(mode, al_sym("unalign-x"))) {
      return int64_t{15};
    } else {
      return int64_t{19};
    }
  }();
  const auto sc = (al_eq(mode, al_sym("ok-sc8")) ? int64_t{8} : int64_t{1});
  const auto datas = [&]() -> AlVal {
    if (al_eq(mode, al_sym("dup-data"))) {
      return al_list(
        sexp(al_sym("data"), al_sym("vec_fv"), al_sym("string"), "evil"),
        al_list(al_sym("data"), al_sym("vec_fv"), al_sym("vec"), dv)
      );
    } else if (al_eq(mode, al_sym("diff-vec"))) {
      return al_list(
        al_list(al_sym("data"), al_sym("vec_fv"), al_sym("vec"), dv),
        al_list(
          al_sym("data"),
          al_sym("vec_fv2"),
          al_sym("vec"),
          std::vector<AlVal>{
            int64_t{1},
            int64_t{2},
            int64_t{3},
            int64_t{4},
            int64_t{5},
            int64_t{6},
          }
        )
      );
    } else {
      return al_list(al_list(al_sym("data"), al_sym("vec_fv"), al_sym("vec"), dv));
    }
  }();
  const auto mid_blks = [&]() -> AlVal {
    if (al_eq(mode, al_sym("two-pred"))) {
      return al_list(
        al_list(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(al_sym("br"), al_sym("c"), al_sym("bfast"), al_sym("bcold"))
        )
      );
    } else {
      return nullptr;
    }
  }();
  const auto air_fn = al_append(al_append(al_list(
    al_sym("func"),
    al_sym(fname),
    sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("k"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs")),
    al_append(sexp(
      al_sym("block"),
      al_sym("entry"),
      sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("k"), al_sym("i64")))
    ), xav_a64_csp_fv_entry_body(mode))
  ), mid_blks), al_list(
    al_list(
      al_sym("block"),
      al_sym("bfast"),
      nullptr,
      al_list(
        al_sym("="),
        sexp(al_sym("e0"), al_sym("val")),
        al_list(
          al_sym("l.loadx"),
          sexp(al_sym("type"), al_sym("val")),
          al_sym("fv"),
          al_sym("i0"),
          al_list(al_sym("i"), sc),
          al_list(al_sym("i"), lo)
        )
      ),
      sexp(al_sym("jump"), al_sym("mrg"), al_sym("e0"))
    ),
    sexp(
      al_sym("block"),
      al_sym("bcold"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("cold")),
      sexp(
        al_sym("="),
        sexp(al_sym("kf"), al_sym("val")),
        sexp(al_sym("l.fix.word"), al_sym("i1")),
        sexp(al_sym("attr"), al_sym("tag0"), true)
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("e1"), al_sym("val")),
        sexp(
          al_sym("call.rt"),
          sexp(al_sym("sym"), al_sym("rt_b_vec_ref")),
          al_sym("fv"),
          al_sym("kf")
        )
      ),
      sexp(al_sym("jump"), al_sym("mrg"), al_sym("e1"))
    ),
    sexp(
      al_sym("block"),
      al_sym("mrg"),
      sexp(sexp(al_sym("ev"), al_sym("val"), sexp(al_sym("fix")))),
      sexp(al_sym("attrs"), al_sym("cold")),
      sexp(
        al_sym("="),
        sexp(al_sym("eb"), al_sym("i64")),
        sexp(al_sym("l.val.bits"), al_sym("ev"))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("r"), al_sym("val")),
        sexp(
          al_sym("call.rt"),
          sexp(al_sym("sym"), al_sym("rt_b_cons")),
          al_sym("a"),
          al_sym("a")
        )
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("sh"), al_sym("i64")),
        sexp(al_sym("l.shl"), al_sym("eb"), sexp(al_sym("i"), int64_t{3}))
      ),
      sexp(
        al_sym("="),
        sexp(al_sym("res"), al_sym("val")),
        sexp(al_sym("l.fix.word"), al_sym("sh")),
        sexp(al_sym("attr"), al_sym("tag0"), true)
      ),
      sexp(al_sym("ret"), al_sym("res"))
    )
  ));
  const auto mir_pre = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
    sexp(al_sym("adr-ldr-x"), int64_t{2}, "xq_fv")
  );
  const auto mir_mid = [&]() -> AlVal {
    if (al_eq(mode, al_sym("mir-sturx"))) {
      return sexp(
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{2}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-fmov-sturx"))) {
      return sexp(
        sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
        sexp(al_sym("fmov-xd"), int64_t{6}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-ubfm"))) {
      return sexp(
        sexp(al_sym("ubfm"), int64_t{6}, int64_t{2}, int64_t{0}, int64_t{63}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-eorbm"))) {
      return sexp(
        sexp(al_sym("eor-bm"), int64_t{6}, int64_t{2}, int64_t{0}, int64_t{0}),
        sexp(al_sym("eor-bm"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-mul"))) {
      return sexp(
        sexp(al_sym("movz"), int64_t{7}, int64_t{1}, int64_t{0}),
        sexp(al_sym("mul"), int64_t{6}, int64_t{2}, int64_t{7}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-vumovs"))) {
      return sexp(
        sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
        sexp(al_sym("v-umov-s"), int64_t{6}, int64_t{0}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-sturd-sp"))) {
      return sexp(
        sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{2}),
        sexp(al_sym("stur-d"), int64_t{0}, int64_t{31}, int64_t{0}),
        sexp(al_sym("ldur-x"), int64_t{6}, int64_t{31}, int64_t{0}),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{6}, int64_t{11}),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("mir-jtbl-slot2"))) {
      return sexp(
        sexp(al_sym("and-bm"), int64_t{6}, int64_t{1}, int64_t{0}, int64_t{0}),
        sexp(al_sym("adr-lbl"), int64_t{7}, "xjtbl_fv"),
        sexp(al_sym("ldr-rx"), int64_t{7}, int64_t{7}, int64_t{6}, int64_t{1}),
        sexp(al_sym("br"), int64_t{7}),
        sexp(al_sym("lbl"), ".Ljt0"),
        sexp(al_sym("b"), ".Ljt_ok"),
        sexp(al_sym("lbl"), ".Ljt1"),
        sexp(al_sym("stur-x"), int64_t{19}, int64_t{2}, int64_t{11}),
        sexp(al_sym("lbl"), ".Ljt_ok"),
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else if (al_eq(mode, al_sym("ok-sc8"))) {
      return sexp(
        sexp(al_sym("mov-rr"), int64_t{4}, int64_t{1}),
        sexp(al_sym("ubfm"), int64_t{3}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r"), int64_t{4}, int64_t{5}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    } else {
      return sexp(
        sexp(al_sym("ubfm"), int64_t{4}, int64_t{1}, int64_t{61}, int64_t{60}),
        sexp(al_sym("add-i"), int64_t{3}, int64_t{4}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{2}, int64_t{3}),
        sexp(al_sym("cmp-r-lsl"), int64_t{3}, int64_t{5}, int64_t{3}),
        sexp(al_sym("bcond"), "cs", ".Lcold")
      );
    }
  }();
  const auto jtbls = al_if(al_eq(mode, al_sym("mir-jtbl-slot2")), [&]() { return sexp(sexp("xjtbl_fv", ".Ljt0", ".Ljt1")); }, [&]() { return nullptr; });
  const auto mir_post = al_list(
    al_list(al_sym("add-i"), int64_t{16}, int64_t{2}, lo),
    al_list(
      al_sym("ldr-rx"),
      int64_t{0},
      int64_t{16},
      int64_t{4},
      (al_eq(mode, al_sym("ok-sc8")) ? int64_t{1} : int64_t{0})
    ),
    sexp(al_sym("b"), ".Lmrg"),
    sexp(al_sym("lbl"), ".Lcold"),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{2}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{3}),
    sexp(al_sym("bl"), "rt_b_vec_ref"),
    sexp(al_sym("lbl"), ".Lmrg"),
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
    sexp(al_sym("bl"), "rt_b_cons"),
    sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{61}, int64_t{60}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto insts = al_append(mir_pre, al_append(mir_mid, mir_post));
  const auto d = al_fx_sub(xav_list_len(mir_mid), int64_t{5});
  const auto c1 = al_fx_add(int64_t{21}, d);
  const auto c2 = al_fx_add(int64_t{26}, d);
  const auto eb_i = [&]() -> AlVal {
    if (al_eq(mode, al_sym("air-lstore")) ||
      al_eq(mode, al_sym("air-escape")) ||
      al_eq(mode, al_sym("diff-vec"))) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  }();
  const auto b0 = (al_eq(mode, al_sym("two-pred")) ? int64_t{2} : int64_t{1});
  const auto im = [&]() -> AlVal {
    if (al_eq(mode, al_sym("ok-sc8"))) {
      return al_list(
        al_sym("imap"),
        al_list(al_sym("fn"), fname),
        sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{10}),
        sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{10}, int64_t{11}),
        sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{11}, int64_t{12}),
        sexp(int64_t{0}, int64_t{3}, al_sym("main"), int64_t{12}, int64_t{13}),
        sexp(int64_t{0}, int64_t{4}, al_sym("main"), int64_t{13}, int64_t{14}),
        sexp(int64_t{0}, int64_t{5}, al_sym("main"), int64_t{14}, int64_t{15}),
        sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{15}, int64_t{17}),
        sexp(int64_t{1}, int64_t{1}, al_sym("main"), int64_t{17}, int64_t{18}),
        sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{18}, int64_t{19}),
        sexp(int64_t{2}, int64_t{1}, al_sym("main"), int64_t{19}, int64_t{22}),
        sexp(int64_t{2}, int64_t{2}, al_sym("main"), int64_t{22}, int64_t{22}),
        sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{22}, int64_t{23}),
        sexp(int64_t{3}, int64_t{1}, al_sym("main"), int64_t{23}, int64_t{28}),
        sexp(int64_t{3}, int64_t{2}, al_sym("main"), int64_t{28}, int64_t{29}),
        sexp(int64_t{3}, int64_t{3}, al_sym("main"), int64_t{29}, int64_t{29}),
        sexp(int64_t{3}, int64_t{4}, al_sym("main"), int64_t{29}, int64_t{33})
      );
    } else {
      return al_append(al_append(al_append(al_append(al_list(
        al_sym("imap"),
        al_list(al_sym("fn"), fname),
        al_list(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, al_fx_add(int64_t{10}, d))
      ), [&]() -> AlVal {
        if (eb_i == int64_t{1}) {
          return al_list(
            al_list(
              int64_t{0},
              int64_t{1},
              al_sym("main"),
              al_fx_add(int64_t{10}, d),
              al_fx_add(int64_t{10}, d)
            )
          );
        } else {
          return nullptr;
        }
      }()), al_list(
        al_list(
          int64_t{0},
          al_fx_add(int64_t{1}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{10}, d),
          al_fx_add(int64_t{11}, d)
        ),
        al_list(
          int64_t{0},
          al_fx_add(int64_t{2}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{11}, d),
          al_fx_add(int64_t{12}, d)
        ),
        al_list(
          int64_t{0},
          al_fx_add(int64_t{3}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{12}, d),
          al_fx_add(int64_t{13}, d)
        ),
        al_list(
          int64_t{0},
          al_fx_add(int64_t{4}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{13}, d),
          al_fx_add(int64_t{13}, d)
        ),
        al_list(
          int64_t{0},
          al_fx_add(int64_t{5}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{13}, d),
          al_fx_add(int64_t{14}, d)
        ),
        al_list(
          int64_t{0},
          al_fx_add(int64_t{6}, eb_i),
          al_sym("main"),
          al_fx_add(int64_t{14}, d),
          al_fx_add(int64_t{15}, d)
        )
      )), [&]() -> AlVal {
        if (al_eq(mode, al_sym("two-pred"))) {
          return al_list(
            al_list(
              int64_t{1},
              int64_t{0},
              al_sym("main"),
              al_fx_add(int64_t{15}, d),
              al_fx_add(int64_t{15}, d)
            )
          );
        } else {
          return nullptr;
        }
      }()), al_list(
        al_list(
          b0,
          int64_t{0},
          al_sym("main"),
          al_fx_add(int64_t{15}, d),
          al_fx_add(int64_t{17}, d)
        ),
        al_list(
          b0,
          int64_t{1},
          al_sym("main"),
          al_fx_add(int64_t{17}, d),
          al_fx_add(int64_t{18}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{1}),
          int64_t{0},
          al_sym("main"),
          al_fx_add(int64_t{18}, d),
          al_fx_add(int64_t{19}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{1}),
          int64_t{1},
          al_sym("main"),
          al_fx_add(int64_t{19}, d),
          al_fx_add(int64_t{22}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{1}),
          int64_t{2},
          al_sym("main"),
          al_fx_add(int64_t{22}, d),
          al_fx_add(int64_t{22}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{2}),
          int64_t{0},
          al_sym("main"),
          al_fx_add(int64_t{22}, d),
          al_fx_add(int64_t{23}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{2}),
          int64_t{1},
          al_sym("main"),
          al_fx_add(int64_t{23}, d),
          al_fx_add(int64_t{28}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{2}),
          int64_t{2},
          al_sym("main"),
          al_fx_add(int64_t{28}, d),
          al_fx_add(int64_t{29}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{2}),
          int64_t{3},
          al_sym("main"),
          al_fx_add(int64_t{29}, d),
          al_fx_add(int64_t{29}, d)
        ),
        al_list(
          al_fx_add(b0, int64_t{2}),
          int64_t{4},
          al_sym("main"),
          al_fx_add(int64_t{29}, d),
          al_fx_add(int64_t{33}, d)
        )
      ));
    }
  }();
  const auto main_mir = al_list(
    fname,
    int64_t{2},
    int64_t{48},
    true,
    insts,
    jtbls,
    al_list(
      al_sym("ev"),
      int64_t{1},
      al_list(
        al_sym("csp-v1"),
        int64_t{2},
        int64_t{7},
        im,
        al_list(
          al_sym("def"),
          sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
          sexp("k", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
          sexp("fv", sexp(sexp(al_sym("main"), int64_t{9}, int64_t{0})), "x2"),
          al_list(
            "i0",
            al_list(al_list(al_sym("main"), al_fx_add(int64_t{10}, d), int64_t{0})),
            "x4"
          ),
          al_list(
            "i1",
            al_list(al_list(al_sym("main"), al_fx_add(int64_t{11}, d), int64_t{0})),
            "x3"
          ),
          al_list(
            "ln",
            al_list(al_list(al_sym("main"), al_fx_add(int64_t{12}, d), int64_t{0})),
            "x5"
          ),
          al_list(
            "e0",
            al_list(al_list(al_sym("main"), al_fx_add(int64_t{16}, d), int64_t{0})),
            "x0"
          ),
          sexp("kf", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=i1"),
          al_list("e1", al_list(al_list(al_sym("main"), c1, int64_t{0})), "x0"),
          sexp("ev", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
          sexp("eb", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=ev"),
          al_list("r", al_list(al_list(al_sym("main"), c2, int64_t{0})), "x0"),
          al_list(
            "sh",
            al_list(al_list(al_sym("main"), al_fx_add(int64_t{28}, d), int64_t{0})),
            "x0"
          ),
          sexp("res", sexp(sexp(al_sym("main"), int64_t{-1}, int64_t{0})), "=sh")
        ),
        sexp(al_sym("use")),
        al_list(
          al_sym("calls"),
          al_list(
            c1,
            al_list(al_sym("air"), al_fx_add(b0, int64_t{1}), int64_t{1}, al_sym("main")),
            int64_t{1}
          ),
          al_list(
            c2,
            al_list(al_sym("air"), al_fx_add(b0, int64_t{2}), int64_t{1}, al_sym("main")),
            int64_t{1}
          )
        ),
        al_list(al_sym("site"), c1, sexp(al_sym("plan"))),
        al_list(
          al_sym("site"),
          c2,
          sexp(al_sym("plan"), sexp("x0", al_sym("raw"), int64_t{-32}))
        )
      ),
      al_list(al_sym("air-fn"), fname),
      sexp(
        al_sym("tier2-v1"),
        sexp(
          al_sym("sig"),
          sexp(al_sym("params"), al_sym("val"), al_sym("i64")),
          sexp(al_sym("rets"), al_sym("val")),
          al_sym("legacy")
        ),
        sexp(
          al_sym("layout"),
          sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
          sexp(int64_t{1}, al_sym("i64"), al_sym("gpr"), int64_t{1})
        ),
        int64_t{0},
        int64_t{0},
        sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
        sexp(al_sym("calls"))
      )
    )
  );
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-fixvec",
    nullptr,
    al_append(al_list(al_sym("air-module"), al_sym("m")), al_append(datas, al_append(extra_air, al_list(air_fn)))),
    al_if(al_eq(mode, al_sym("mir-x29-hi-pos")), [&]() { return al_cons(main_mir, extra_mir); }, [&]() { return al_append(extra_mir, al_list(main_mir)); }),
  };
}

/// Positive A-CSP fixtures (slot-scoped constant edge-rename, empty-range `tj`-clamped watches, and immutable fixvec loads).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_r1074_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-pos-r1074-const-ren-scoped",
      nullptr,
      xav_a64_csp_r1074_const_ren_dump("xfn_r1074crp", false)
    ),
    al_list(
      "a64-csp-pos-r1074-empty-use-tj-clamp",
      nullptr,
      xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjp", false)
    ),
    al_list(
      "a64-csp-pos-fixvec-diamond",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvp1", al_sym("ok"))
    ),
    al_list(
      "a64-csp-pos-fixvec-loadx-sc8",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvp2", al_sym("ok-sc8"))
    ),
    al_list(
      "a64-csp-pos-fixvec-dead-getter",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvp3", al_sym("ok-dead-get"))
    ),
    al_list(
      "a64-csp-pos-fixvec-load-elem0",
      nullptr,
      xav_a64_csp_fixvec_ld_dump("xfn_fvp4", int64_t{11})
    ),
    al_list(
      "a64-csp-pos-fixvec-load-elem3",
      nullptr,
      xav_a64_csp_fixvec_ld_dump("xfn_fvp5", int64_t{35})
    ),
  };
}

/// Negative A-CSP fixtures (val-in-raw-slot, clobbered `tj`-clamped watch, and fixvec mutability/guard/alignment pins).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_r1074_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-r1074-const-ren-val-stale",
      nullptr,
      xav_a64_csp_r1074_const_val_neg("xfn_r1074crn"),
      "val x live across a cold safepoint is in no root register or GC slot"
    ),
    al_list(
      "a64-csp-neg-r1074-empty-use-clob-tj",
      nullptr,
      xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjn", true),
      "no longer held anywhere"
    ),
    al_list(
      "a64-csp-neg-fixvec-mixed-data",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn1", al_sym("mix")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-unguarded-loadx",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn2", al_sym("bad-off")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-air-lstore",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn3", al_sym("air-lstore")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-air-escape",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn4", al_sym("air-escape")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-sturx",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn5", al_sym("mir-sturx")),
      "forbidden store through immutable static quote pointer x2"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-fmov-sturx",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn6", al_sym("mir-fmov-sturx")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-ubfm",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn16", al_sym("mir-ubfm")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-eorbm",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn17", al_sym("mir-eorbm")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-mul",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn18", al_sym("mir-mul")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-vumovs",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn19", al_sym("mir-vumovs")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-sturd-sp",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn20", al_sym("mir-sturd-sp")),
      "forbidden store through immutable static quote pointer x6"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-sturd-sp-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn21", al_sym("mir-sturd-sp-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-jtbl-slot2",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn22", al_sym("mir-jtbl-slot2")),
      "forbidden store through immutable static quote pointer x2"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-jtbl-leak-slot2",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn23", al_sym("mir-jtbl-leak2")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-leak-call",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn7", al_sym("mir-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-dup-data",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn8", al_sym("dup-data")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-diff-vec-guard",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn9", al_sym("diff-vec")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-two-pred-guard",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn10", al_sym("two-pred")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-loadx-unaligned",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn11", al_sym("unalign-x")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-loadx-nonfix-idx",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn12", al_sym("nonfix-idx")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-load-oob",
      nullptr,
      xav_a64_csp_fixvec_ld_dump("xfn_fvn13", int64_t{43}),
      "val ev live across a cold safepoint is in no root register or GC slot"
    ),
    al_list(
      "a64-csp-neg-fixvec-load-unaligned",
      nullptr,
      xav_a64_csp_fixvec_ld_dump("xfn_fvn14", int64_t{15}),
      "val ev live across a cold safepoint is in no root register or GC slot"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-nonx29-store",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn24", al_sym("mir-nonx29-store")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-cs-x19-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn25", al_sym("mir-cs-x19-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-cs-v8-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn26", al_sym("mir-cs-v8-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-fp-src-taint",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn27", al_sym("mir-fp-src-taint")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-x29-hi-pos",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn28", al_sym("mir-x29-hi-pos")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-air-chain20-exhaust",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn29", al_sym("air-chain20")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-gc-strict-esc",
      nullptr,
      xav_a64_r703_fxv_gc_esc_dump("xfn_fvn30"),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-v16-bl-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn31", al_sym("mir-v16-bl-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-v20-tailb-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn32", al_sym("mir-v20-tailb-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-postcall-sp-leak",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn33", al_sym("mir-postcall-sp-leak")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-fixvec-mir-ret-escape",
      nullptr,
      xav_a64_csp_fixvec_dump("xfn_fvn34", al_sym("mir-ret-escape")),
      "x0 read after a safepoint left it stale"
    ),
    al_list(
      "a64-csp-neg-xq-x29-sp-reload",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_xq_29sp",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_xq_29sp"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_s"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{31}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{10}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through immutable static quote pointer x10"
    ),
    al_list(
      "a64-csp-neg-xq-postcall-sp-reload",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_xq_pcsp",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_xq_pcsp"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_s"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{31}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{10}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through immutable static quote pointer x10"
    ),
    al_list(
      "a64-csp-neg-xq-sp-store-x29-reload",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_xq_sp29",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_xq_sp29"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("adr-ldr-x"), int64_t{16}, "xq_s"),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{31}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ldur-x"), int64_t{10}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{10}, int64_t{11}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "forbidden store through immutable static quote pointer x10"
    ),
    al_list(
      "a64-csp-neg-fixvec-load-hdr",
      nullptr,
      xav_a64_csp_fixvec_ld_dump("xfn_fvn15", int64_t{3}),
      "val ev live across a cold safepoint is in no root register or GC slot"
    ),
  };
}

/// Build an A-CSP dump testing `l.select` tag0 propagation and `f0` preservation across a loop phi merge: `w0`/`w1`/`w2`
/// are `(fix)` params (`w0` in `x19`), `brc` selects `w1`/`w2` (or an unproven heap `val` when `bad-p`), and a loop
/// back-edge passes `w0` into `mr` via `mov-rr 1 19` before a cold `rt_b_cons` safepoint.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tag0_sel_dump(std::string fname, bool bad_p) {
  const auto w2p = al_if(bad_p, [&]() { return sexp(al_sym("w2"), al_sym("val")); }, [&]() { return sexp(al_sym("w2"), al_sym("val"), sexp(al_sym("fix"))); });
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-tag0-sel",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        al_list(
          sexp(al_sym("w0"), al_sym("val"), sexp(al_sym("fix"))),
          sexp(al_sym("w1"), al_sym("val"), sexp(al_sym("fix"))),
          w2p,
          sexp(al_sym("c"), al_sym("b1"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          al_list(
            sexp(al_sym("w0"), al_sym("val"), sexp(al_sym("fix"))),
            sexp(al_sym("w1"), al_sym("val"), sexp(al_sym("fix"))),
            w2p,
            sexp(al_sym("c"), al_sym("b1"))
          ),
          sexp(al_sym("attrs"), al_sym("loop-header")),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("w0"),
              al_sym("w1")
            )
          ),
          sexp(al_sym("br"), al_sym("c"), al_sym("b1"), al_sym("b2"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b1"),
          nullptr,
          sexp(al_sym("jump"), al_sym("mrg"), al_sym("w0"))
        ),
        sexp(
          al_sym("block"),
          al_sym("b2"),
          nullptr,
          sexp(
            al_sym("="),
            sexp(al_sym("brc"), al_sym("val")),
            sexp(al_sym("l.select"), al_sym("c"), al_sym("w1"), al_sym("w2"))
          ),
          sexp(al_sym("jump"), al_sym("mrg"), al_sym("brc"))
        ),
        sexp(
          al_sym("block"),
          al_sym("mrg"),
          sexp(sexp(al_sym("mr"), al_sym("val"))),
          sexp(al_sym("attrs"), al_sym("cold")),
          sexp(
            al_sym("="),
            sexp(al_sym("r2"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("r"),
              al_sym("mr")
            )
          ),
          sexp(
            al_sym("br"),
            al_sym("c"),
            al_sym("done"),
            sexp(al_sym("entry"), al_sym("w0"), al_sym("w1"), al_sym("w2"), al_sym("c"))
          )
        ),
        sexp(al_sym("block"), al_sym("done"), nullptr, sexp(al_sym("ret"), al_sym("mr")))
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{4},
        int64_t{64},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{4}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("stp-off"), int64_t{21}, int64_t{20}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("stur-x"), int64_t{23}, int64_t{29}, int64_t{-48}),
          sexp(al_sym("mov-rr"), int64_t{19}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{20}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{21}, int64_t{2}),
          sexp(al_sym("mov-rr"), int64_t{23}, int64_t{3}),
          sexp(al_sym("lbl"), ".Lent"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{19}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{20}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("cbnz"), int64_t{23}, ".Lb1"),
          sexp(al_sym("cmp-i"), int64_t{23}, int64_t{0}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{20}, int64_t{21}, "eq"),
          sexp(al_sym("b"), ".Lmrg"),
          sexp(al_sym("lbl"), ".Lb1"),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{19}),
          sexp(al_sym("lbl"), ".Lmrg"),
          sexp(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("cbnz"), int64_t{23}, ".Ldone"),
          sexp(al_sym("b"), ".Lent"),
          sexp(al_sym("lbl"), ".Ldone"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
          sexp(al_sym("ldur-x"), int64_t{23}, int64_t{29}, int64_t{-48}),
          sexp(al_sym("ldp-off"), int64_t{21}, int64_t{20}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{4},
            int64_t{8},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{14}, int64_t{19}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{19}, int64_t{20}),
              sexp(int64_t{2}, int64_t{0}, al_sym("main"), int64_t{20}, int64_t{22}),
              sexp(int64_t{2}, int64_t{1}, al_sym("main"), int64_t{22}, int64_t{23}),
              sexp(int64_t{1}, int64_t{0}, al_sym("main"), int64_t{23}, int64_t{25}),
              sexp(int64_t{3}, int64_t{0}, al_sym("main"), int64_t{25}, int64_t{30}),
              sexp(int64_t{3}, int64_t{1}, al_sym("main"), int64_t{30}, int64_t{32}),
              sexp(int64_t{4}, int64_t{0}, al_sym("main"), int64_t{32}, int64_t{40})
            ),
            sexp(
              al_sym("def"),
              sexp("w0", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x19"),
              sexp("w1", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x20"),
              sexp("w2", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x21"),
              sexp("c", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x23"),
              sexp("mr", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{17}, int64_t{0})), "x0"),
              sexp("brc", sexp(sexp(al_sym("main"), int64_t{21}, int64_t{0})), "x1"),
              sexp("r2", sexp(sexp(al_sym("main"), int64_t{28}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{17},
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{1}
              ),
              sexp(
                int64_t{28},
                sexp(al_sym("air"), int64_t{3}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("site"),
              int64_t{28},
              sexp(al_sym("plan"), sexp("x1", al_sym("raw"), int64_t{-56}))
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("val"), al_sym("val"), al_sym("b1")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("val"), al_sym("gpr"), int64_t{1}),
              sexp(int64_t{2}, al_sym("val"), al_sym("gpr"), int64_t{2}),
              sexp(int64_t{3}, al_sym("b1"), al_sym("gpr"), int64_t{3})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an A-CSP dump testing `l.shl` of a `tag0` masked `i64` by 1 stored into a GC slot (positive), vs shifting an
/// unproven raw `i64` by 1 into a GC slot (negative when `bad-p`).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_tag0_shl_dump(std::string fname, bool bad_p) {
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-tag0-shl",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        al_list(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("x"), al_sym("i64"))),
          [&]() -> AlVal {
            if (bad_p) {
              return sexp(
                al_sym("="),
                sexp(al_sym("m"), al_sym("i64")),
                sexp(al_sym("l.and"), al_sym("x"), sexp(al_sym("i"), int64_t{2097145}))
              );
            } else {
              return sexp(
                al_sym("="),
                sexp(al_sym("m"), al_sym("i64")),
                sexp(al_sym("l.and"), al_sym("x"), sexp(al_sym("i"), int64_t{2097144}))
              );
            }
          }(),
          sexp(
            al_sym("="),
            sexp(al_sym("s"), al_sym("i64")),
            sexp(al_sym("l.shl"), al_sym("m"), sexp(al_sym("i"), int64_t{1}))
          ),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{32},
        true,
        al_list(
          al_list(al_sym("lbl"), fname),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          al_if(bad_p, [&]() { return sexp(al_sym("and-bm"), int64_t{2}, int64_t{1}, int64_t{0}, int64_t{10}); }, [&]() { return sexp(al_sym("and-bm"), int64_t{2}, int64_t{1}, int64_t{61}, int64_t{17}); }),
          sexp(al_sym("ubfm"), int64_t{2}, int64_t{2}, int64_t{63}, int64_t{62}),
          sexp(al_sym("stur-x"), int64_t{2}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              sexp(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, int64_t{9}),
              sexp(int64_t{0}, int64_t{1}, al_sym("main"), int64_t{9}, int64_t{11}),
              sexp(int64_t{0}, int64_t{2}, al_sym("main"), int64_t{11}, int64_t{13}),
              sexp(int64_t{0}, int64_t{3}, al_sym("main"), int64_t{13}, int64_t{17})
            ),
            sexp(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              sexp("x", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x1"),
              sexp("m", sexp(sexp(al_sym("main"), int64_t{8}, int64_t{0})), "x2"),
              sexp("s", sexp(sexp(al_sym("main"), int64_t{9}, int64_t{0})), "x2"),
              sexp("r", sexp(sexp(al_sym("main"), int64_t{12}, int64_t{0})), "x0")
            ),
            sexp(al_sym("use")),
            sexp(
              al_sym("calls"),
              sexp(
                int64_t{12},
                sexp(al_sym("air"), int64_t{0}, int64_t{2}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val"), al_sym("i64")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(
              al_sym("layout"),
              sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0}),
              sexp(int64_t{1}, al_sym("i64"), al_sym("gpr"), int64_t{1})
            ),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Positive A-CSP fixtures for `l.select`/`l.shl` tag0 propagation and `f0` preservation on loop-phi edge renames.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_tag0_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-pos-tag0-lselect-phi",
      nullptr,
      xav_a64_csp_tag0_sel_dump("xfn_t0sel_p", false)
    ),
    al_list(
      "a64-csp-pos-tag0-lshl-masked",
      nullptr,
      xav_a64_csp_tag0_shl_dump("xfn_t0shl_p", false)
    ),
  };
}

/// Negative A-CSP fixtures proving unproven `l.select` heap-val arms and unmasked `l.shl` raw i64s are still rejected.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_tag0_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-tag0-lselect-heap-arm",
      nullptr,
      xav_a64_csp_tag0_sel_dump("xfn_t0sel_n", true),
      "val mr live across a cold safepoint is in no root register or GC slot"
    ),
    al_list(
      "a64-csp-neg-tag0-lshl-raw-gcslot",
      nullptr,
      xav_a64_csp_tag0_shl_dump("xfn_t0shl_n", true),
      "stores the raw i64 value s into a GC slot"
    ),
  };
}

/// Positive A-CSP/GC fixture for legitimate 64-bit `hw = 3` tagged fixnum constants (`movz`/`movk`) in GC slots and roots.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_movw_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-pos-movw-hw3-64bit-fixnum",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_p1",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_p1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{57080}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{39612}, int64_t{1}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{22136}, int64_t{2}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{4660}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{32768}, int64_t{3}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      )
    ),
  };
}

/// Negative A-CSP/GC fixtures for Wave S1 `rt_b_str_eq`: enforces arity 2 (rejects dead `x1` and frame-pointer `x0`)
/// and treats `rt_b_str_eq` fail-closed as a GC safepoint (rejects an uninitialized GC-root slot).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_str_eq_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-rt-b-str-eq-clob-x1",
      true,
      xav_a64_csp_t_dump(
        "xfn_streq_a64n1",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_streq_a64n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str_eq"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "call-clobbered dead register passed in x1 to rt_b_str_eq"
    ),
    al_list(
      "a64-csp-neg-rt-b-str-eq-fp-x0",
      true,
      xav_a64_csp_t_dump(
        "xfn_streq_a64n2",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_streq_a64n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{16}, int64_t{16}, int64_t{29}, int64_t{-4}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str_eq"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "frame/stack/TC pointer passed in x0 to rt_b_str_eq"
    ),
    al_list(
      "a64-csp-neg-rt-b-str-eq-uninit-gc-root",
      true,
      xav_a64_csp_t_dump(
        "xfn_streq_a64n3",
        int64_t{3},
        sexp(
          sexp(al_sym("lbl"), "xfn_streq_a64n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_str_eq"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-24]"
    ),
  };
}

/// Negative A-CSP/GC fixtures proving `hw = 3` `movz`/`movn`/`movk` never wrap at 61 bits to forge GC headers or tag-3/7 roots.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_movw_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-movz-hw3-hdr-wrap",
      true,
      xav_a64_csp_v2(
        "xfn_movw_n1",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n1"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{0},
            int64_t{-1},
            sexp(al_sym("imap")),
            sexp(al_sym("def")),
            sexp(al_sym("use")),
            sexp(al_sym("calls"), sexp(int64_t{8}, sexp(al_sym("call"), "rt_b_cons"), int64_t{1}))
          )
        )
      ),
      "store to the count header [x29 - 8] outside the prologue"
    ),
    al_list(
      "a64-csp-neg-movk-hw3-hdr-nil-wrap",
      true,
      xav_a64_csp_v2(
        "xfn_movw_n2",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n2"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{16}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{17}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{1},
            int64_t{9},
            sexp(al_sym("imap")),
            sexp(al_sym("def")),
            sexp(al_sym("use")),
            sexp(al_sym("calls"), sexp(int64_t{12}, sexp(al_sym("call"), "rt_b_cons"), int64_t{1}))
          )
        )
      ),
      "differs from the prologue"
    ),
    al_list(
      "a64-csp-neg-movk-hw3-neon-nil-wrap",
      true,
      xav_a64_csp_v2(
        "xfn_movw_n3",
        int64_t{5},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{5}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{16}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{31}, int64_t{16}),
          sexp(al_sym("stp-q-off"), int64_t{31}, int64_t{31}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{5},
            int64_t{9},
            sexp(al_sym("imap")),
            sexp(al_sym("def")),
            sexp(al_sym("use")),
            sexp(al_sym("calls"), sexp(int64_t{10}, sexp(al_sym("call"), "rt_b_cons"), int64_t{1}))
          )
        )
      ),
      "differs from the prologue"
    ),
    al_list(
      "a64-r14-neg-movk-hw3-postpro-tag7",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_n4",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-r14-neg-movk-hw3-x19-tag3",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_n5",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{19}, int64_t{3}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{19}, int64_t{32768}, int64_t{3}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ),
    al_list(
      "a64-r14-neg-movn-movk-hw3-tag3",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_n6",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n6"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movn"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{3}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{0}, int64_t{1}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-r14-neg-movk-hw3-csinc-nil",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_n7",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{6}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{16}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
          sexp(al_sym("csinc"), int64_t{17}, int64_t{31}, int64_t{16}, "eq"),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-r14-neg-movk-hw3-hdr-neg-2p63",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_movw_n8",
            int64_t{1},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_movw_n8"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
              sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
              sexp(al_sym("movk"), int64_t{16}, int64_t{32768}, int64_t{3}),
              sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
              sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-16}),
              sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_b_cons"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "R4 violation: GC-capable call rt_b_cons without counted frame header [x29-8]"
    ),
    al_list(
      "a64-r14-neg-movk-hw3-postpro-tag15",
      true,
      xav_a64_csp_t_dump(
        "xfn_movw_n9",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_movw_n9"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{15}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{1}, int64_t{8192}, int64_t{3}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-neg-movz-hw3-alloc-clo-arity",
      true,
      al_list(
        al_sym("xa-air-a64-mir-dump"),
        "a64-test",
        nullptr,
        nullptr,
        al_list(
          al_list(
            "xfn_movw_n10",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_movw_n10"),
              sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
              sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
              sexp(al_sym("adr-lbl"), int64_t{0}, "xfn_lam_movw10"),
              sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{3}),
              sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}),
              sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
              sexp(al_sym("bl"), "rt_alloc_clo"),
              sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
              sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
              sexp(al_sym("ret"))
            )
          ),
          al_list(
            "xfn_lam_movw10",
            int64_t{0},
            int64_t{32},
            true,
            sexp(
              sexp(al_sym("lbl"), "xfn_lam_movw10"),
              sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}),
              sexp(al_sym("ret"))
            )
          )
        )
      ),
      "declares arity <no same-block constant> in x1, but its body reads 2"
    ),
  };
}

/// Negative AArch64 MIR and A-CSP fixtures sealing 61-bit fixnum wraparound in `tc`/`stk` pointer offsets,
/// `sub-ext` stack-frame sizing, and A-CSP `add-r-lsl`/`add-r`/`and-bm` constant folding.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_wrap_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-neg-subext-sp-140tb",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_sp",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_sp"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{32768}, int64_t{2}),
          sexp(al_sym("sub-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("add-ext"), int64_t{31}, int64_t{31}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "unaligned or out-of-range sp ext adjustment"
    ),
    al_list(
      "a64-neg-tc-add-k48-overflow",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_tc",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_tc"),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{65535}, int64_t{2}),
          sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{3}, int64_t{0}, int64_t{232}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-neg-stk-sub-k48-overflow",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_stk",
        int64_t{0},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_stk"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{65535}, int64_t{2}),
          sexp(al_sym("sub-r"), int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{3}, int64_t{0}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "store through unknown-offset frame/TC pointer x0"
    ),
    al_list(
      "a64-csp-neg-addrlsl-61bit-wrap-tag3",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_lsl3",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_lsl3"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{2}),
          sexp(al_sym("add-r-lsl"), int64_t{16}, int64_t{0}, int64_t{1}, int64_t{29}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-csp-neg-addrlsl-61bit-wrap-nil",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_lsl7",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_lsl7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{2}),
          sexp(al_sym("add-r-lsl"), int64_t{16}, int64_t{0}, int64_t{1}, int64_t{29}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-csp-neg-addr-dbl-61bit-wrap-nil",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_dbl7",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_dbl7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{32768}, int64_t{2}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{7}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
    al_list(
      "a64-csp-neg-andbm-imms59-wrap-nil",
      true,
      xav_a64_csp_t_dump(
        "xfn_wrap_bm7",
        int64_t{1},
        sexp(
          sexp(al_sym("lbl"), "xfn_wrap_bm7"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("orr-bm"), int64_t{1}, int64_t{1}, int64_t{0}, int64_t{59}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}),
          sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{7}),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
    ),
  };
}

/// Build an AIR-bound `-v2` dump running `pre` before `bl rt_b_cons`, `mid` before storing `x4` into `[x29-24]`, and `post` before epilogue.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neon_q2_dump(std::string fname, std::vector<AlVal> pre, std::vector<AlVal> mid, std::vector<AlVal> post) {
  const auto p = xav_list_len(pre);
  const auto pro = al_list(
    al_list(al_sym("lbl"), fname),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24})
  );
  const auto call_seq = sexp(sexp(al_sym("mov-rr"), int64_t{1}, int64_t{0}), sexp(al_sym("bl"), "rt_b_cons"));
  const auto ep = sexp(
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret"))
  );
  const auto insts = al_append(pro, al_append(pre, al_append(call_seq, al_append(mid, al_cons(sexp(al_sym("stur-x"), int64_t{4}, int64_t{29}, int64_t{-24}), al_append(post, ep))))));
  const auto n = xav_list_len(insts);
  return std::vector<AlVal>{
    al_sym("xa-air-a64-mir-dump-v2"),
    "a64-neon-q",
    nullptr,
    al_list(
      al_sym("air-module"),
      al_sym("m"),
      al_list(
        al_sym("func"),
        al_sym(fname),
        sexp(sexp(al_sym("a"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs")),
        sexp(
          al_sym("block"),
          al_sym("entry"),
          sexp(sexp(al_sym("a"), al_sym("val"))),
          sexp(
            al_sym("="),
            sexp(al_sym("r"), al_sym("val")),
            sexp(
              al_sym("call.rt"),
              sexp(al_sym("sym"), al_sym("rt_b_cons")),
              al_sym("a"),
              al_sym("a")
            )
          ),
          sexp(al_sym("ret"), al_sym("r"))
        )
      )
    ),
    al_list(
      al_list(
        fname,
        int64_t{2},
        int64_t{64},
        true,
        insts,
        nullptr,
        al_list(
          al_sym("ev"),
          int64_t{1},
          al_list(
            al_sym("csp-v1"),
            int64_t{2},
            int64_t{7},
            al_list(
              al_sym("imap"),
              al_list(al_sym("fn"), fname),
              al_list(int64_t{0}, int64_t{0}, al_sym("main"), int64_t{8}, al_fx_add(int64_t{10}, p)),
              al_list(int64_t{0}, int64_t{1}, al_sym("main"), al_fx_add(int64_t{10}, p), n)
            ),
            al_list(
              al_sym("def"),
              sexp("a", sexp(sexp(al_sym("main"), int64_t{-2}, int64_t{0})), "x0"),
              al_list(
                "r",
                al_list(al_list(al_sym("main"), al_fx_add(int64_t{9}, p), int64_t{0})),
                "x0"
              )
            ),
            sexp(al_sym("use")),
            al_list(
              al_sym("calls"),
              al_list(
                al_fx_add(int64_t{9}, p),
                sexp(al_sym("air"), int64_t{0}, int64_t{0}, al_sym("main")),
                int64_t{1}
              )
            )
          ),
          al_list(al_sym("air-fn"), fname),
          sexp(
            al_sym("tier2-v1"),
            sexp(
              al_sym("sig"),
              sexp(al_sym("params"), al_sym("val")),
              sexp(al_sym("rets"), al_sym("val")),
              al_sym("legacy")
            ),
            sexp(al_sym("layout"), sexp(int64_t{0}, al_sym("val"), al_sym("gpr"), int64_t{0})),
            int64_t{0},
            int64_t{0},
            sexp(al_sym("entry-copy"), int64_t{0}, int64_t{0}),
            sexp(al_sym("calls"))
          )
        )
      )
    ),
  };
}

/// Build an AIR-bound `-v2` dump executing `mid` after `bl rt_b_cons` and storing `x4` into GC slot `[x29-24]`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neon_q_dump(std::string fname, std::vector<AlVal> mid) {
  return xav_a64_csp_neon_q2_dump(fname, {}, mid, {});
}

/// Negative A-CSP fixtures: sub-64-bit `v-dup-gpr` forgery, scalar FP to 128-bit `stur-q` forgery, and `v8..v15` call-clobber.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_vdup_q_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-vdup-b16-nil-fmovxd",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n1",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("b16"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{0})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-b8-nil-fmovxd",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n2",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("b8"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{0})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-h8-nil-fmovxd",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n3",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("h8"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{0})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-s4-nil-fmovxd",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n4",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("s4"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{0})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-fmovdx-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n5",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{5}),
          sexp(al_sym("stur-q"), int64_t{0}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-fmovdd-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n6",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-dd"), int64_t{1}, int64_t{0}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-ldurd-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n7",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-48}),
          sexp(al_sym("ldur-d"), int64_t{0}, int64_t{29}, int64_t{-48}),
          sexp(al_sym("stur-q"), int64_t{0}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-pro-vdup-b16-nil",
      true,
      xav_a64_csp_v2(
        "xfn_vq_n8",
        int64_t{5},
        sexp(
          sexp(al_sym("lbl"), "xfn_vq_n8"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{5}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("b16"), int64_t{31}, int64_t{16}),
          sexp(al_sym("stp-q-off"), int64_t{31}, int64_t{31}, int64_t{29}, int64_t{-3}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        ),
        sexp(
          al_sym("ev"),
          int64_t{1},
          sexp(
            al_sym("csp-v1"),
            int64_t{5},
            int64_t{8},
            sexp(al_sym("imap")),
            sexp(al_sym("def")),
            sexp(al_sym("use")),
            sexp(al_sym("calls"), sexp(int64_t{9}, sexp(al_sym("call"), "rt_b_cons"), int64_t{1}))
          )
        )
      ),
      "differs from the prologue"
    ),
    al_list(
      "a64-csp-neg-vdup-s4-256-fmovxd",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n9",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{256}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("s4"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{4}, int64_t{0})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-call-v8-qk-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q2_dump(
        "xfn_vq_nc8",
        sexp(
          sexp(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{8}, int64_t{5})
        ),
        sexp(
          sexp(al_sym("stur-q"), int64_t{8}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        ),
        sexp(sexp(al_sym("ldur-d"), int64_t{8}, int64_t{29}, int64_t{-32}))
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-call-v15-qk-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q2_dump(
        "xfn_vq_nc15",
        sexp(
          sexp(al_sym("stur-d"), int64_t{15}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{15}, int64_t{5})
        ),
        sexp(
          sexp(al_sym("stur-q"), int64_t{15}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        ),
        sexp(sexp(al_sym("ldur-d"), int64_t{15}, int64_t{29}, int64_t{-32}))
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-fmovxd-fmovdx-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n10",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("fmov-xd"), int64_t{6}, int64_t{0}),
          sexp(al_sym("fmov-dx"), int64_t{1}, int64_t{6}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-sturd-ldurd-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n11",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("stur-d"), int64_t{0}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("ldur-d"), int64_t{1}, int64_t{29}, int64_t{-40}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-stpd-lane2-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n12",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("stp-d-off"), int64_t{0}, int64_t{0}, int64_t{29}, int64_t{-6}),
          sexp(al_sym("ldp-d-off"), int64_t{1}, int64_t{2}, int64_t{29}, int64_t{-6}),
          sexp(al_sym("stur-q"), int64_t{2}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-stpd-lane1-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n13",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("stp-d-off"), int64_t{0}, int64_t{0}, int64_t{29}, int64_t{-6}),
          sexp(al_sym("ldp-d-off"), int64_t{1}, int64_t{2}, int64_t{29}, int64_t{-6}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-tc-strd-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n14",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("str-d"), int64_t{0}, int64_t{28}, int64_t{520}),
          sexp(al_sym("ldr-d"), int64_t{1}, int64_t{28}, int64_t{520}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-tc-stpd-lane1-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n15",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("add-i"), int64_t{9}, int64_t{28}, int64_t{512}),
          sexp(al_sym("stp-d-off"), int64_t{0}, int64_t{0}, int64_t{9}, int64_t{1}),
          sexp(al_sym("ldp-d-off"), int64_t{1}, int64_t{2}, int64_t{9}, int64_t{1}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
    al_list(
      "a64-csp-neg-vdup-d2-tc-stpd-lane2-sturq-hi64-tag1",
      nullptr,
      xav_a64_csp_neon_q_dump(
        "xfn_vq_n16",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("v-dup-gpr"), al_sym("d2"), int64_t{0}, int64_t{5}),
          sexp(al_sym("add-i"), int64_t{9}, int64_t{28}, int64_t{512}),
          sexp(al_sym("stp-d-off"), int64_t{0}, int64_t{0}, int64_t{9}, int64_t{1}),
          sexp(al_sym("ldp-d-off"), int64_t{2}, int64_t{1}, int64_t{9}, int64_t{1}),
          sexp(al_sym("stur-q"), int64_t{1}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("ldur-x"), int64_t{4}, int64_t{29}, int64_t{-56}),
          sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1})
        )
      ),
      "stores a word of unproven type"
    ),
  };
}

/// Build an AArch64 framed fixture that calls `rt-nm`, adds 8 to `x0`, and stores `x0` in GC slot `[x29-24]` across `rt_b_cons`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_fx_cmp_dump(std::string fname, std::string rt_nm) {
  return xav_a64_csp_t_dump(
    fname,
    int64_t{2},
    std::vector<AlVal>{
      al_list(al_sym("lbl"), fname),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
      sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
      sexp(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-24}),
      al_list(al_sym("bl"), rt_nm),
      sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{8}),
      sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
      sexp(al_sym("bl"), "rt_b_cons"),
      sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret")),
    }
  );
}

/// Negative AArch64 GC-R14 fixtures: boolean `rt_b_fx_{eq,lt,gt,le,ge}` (nil/t) and `rt_b_bytes_byte` (cached 1-byte string) never return fixnums, so `add-i 0 0 8` is raw.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_fx_cmp_cases() {
  const auto msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons";
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-fx-eq-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n1", "rt_b_fx_eq"),
      msg
    ),
    al_list(
      "a64-r14-neg-fx-lt-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n2", "rt_b_fx_lt"),
      msg
    ),
    al_list(
      "a64-r14-neg-fx-gt-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n3", "rt_b_fx_gt"),
      msg
    ),
    al_list(
      "a64-r14-neg-fx-le-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n4", "rt_b_fx_le"),
      msg
    ),
    al_list(
      "a64-r14-neg-fx-ge-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n5", "rt_b_fx_ge"),
      msg
    ),
    al_list(
      "a64-r14-neg-bytes-byte-not-fixnum",
      nullptr,
      xav_a64_csp_fx_cmp_dump("xfn_fxc_n6", "rt_b_bytes_byte"),
      msg
    ),
  };
}

/// Build a counted-frame AArch64 GC-R14 dump exercising `(tst-bm 3 ...)` on stack slot `[x29-24]` followed by `mid`,
/// `br`, and a reload-plus-`add-i 8` store back into `[x29-24]` before `(bl "rt_b_cons")`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_gc_tstbm_slot_dump(std::string fname, std::vector<AlVal> pre, std::vector<AlVal> mid, std::vector<AlVal> br, std::vector<AlVal> post) {
  return xav_a64_csp_t_dump(
    fname,
    int64_t{2},
    al_append(al_list(
      al_list(al_sym("lbl"), fname),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
      sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
      sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2})
    ), al_append(pre, al_append(mid, al_append(br, al_append(post, sexp(
      sexp(al_sym("lbl"), ".Lskip"),
      sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    ))))))
  );
}

/// Positive AArch64 GC-R14 fixtures for `tst-bm rn 0 2` stack-slot `om[850]` and `cset eq/ne` `om[900+rd]`/`om[800+rd]`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_pos_tstbm_slot_cases() {
  const auto pre = sexp(
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{2})
  );
  const auto use = sexp(
    sexp(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("add-i"), int64_t{17}, int64_t{17}, int64_t{8}),
    sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
    sexp(al_sym("bl"), "rt_b_cons")
  );
  return std::vector<AlVal>{
    al_list(
      "a64-r14-pos-tstbm-cset-eq-slot-cbz",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_p1",
        pre,
        sexp(
          sexp(al_sym("cset"), int64_t{3}, "eq"),
          sexp(al_sym("movz"), int64_t{4}, int64_t{7}, int64_t{0})
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      )
    ),
    al_list(
      "a64-r14-pos-tstbm-cset-ne-slot-cbnz",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_p2",
        pre,
        sexp(sexp(al_sym("cset"), int64_t{3}, "ne")),
        sexp(sexp(al_sym("cbnz"), int64_t{3}, ".Lskip")),
        use
      )
    ),
    al_list(
      "a64-r14-pos-tstbm-cset-eq-slot-cbnz-taken",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_p3",
        pre,
        sexp(sexp(al_sym("cset"), int64_t{3}, "eq")),
        sexp(
          sexp(al_sym("cbnz"), int64_t{3}, ".Lfx"),
          sexp(al_sym("b"), ".Lskip"),
          sexp(al_sym("lbl"), ".Lfx")
        ),
        use
      )
    ),
    al_list(
      "a64-r14-pos-tstbm-clob-reg-bcond-slot",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_p4",
        pre,
        sexp(sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0})),
        sexp(sexp(al_sym("bcond"), "ne", ".Lskip")),
        use
      )
    ),
  };
}

/// Negative AArch64 GC-R14 fixtures pinning soundness of `tst-bm` `om[850]` and `cset` `om[900+rd]`/`om[800+rd]`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_tstbm_slot_cases() {
  const auto pre = sexp(
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{2})
  );
  const auto use = sexp(
    sexp(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("add-i"), int64_t{17}, int64_t{17}, int64_t{8}),
    sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
    sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
    sexp(al_sym("bl"), "rt_b_cons")
  );
  const auto msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons";
  return std::vector<AlVal>{
    al_list(
      "a64-r14-neg-tstbm-wrong-mask",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n1",
        sexp(
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{1})
        ),
        sexp(sexp(al_sym("cset"), int64_t{3}, "eq")),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-non-alias-reg",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n2",
        sexp(
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("mov-rr"), int64_t{3}, int64_t{1}),
          sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{2})
        ),
        sexp(sexp(al_sym("cset"), int64_t{3}, "eq")),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-store-before-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n3",
        pre,
        sexp(
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("cset"), int64_t{3}, "eq")
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-store-after-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n4",
        pre,
        sexp(
          sexp(al_sym("cset"), int64_t{3}, "eq"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{29}, int64_t{-24})
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-heap-store-after-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n5",
        pre,
        sexp(
          sexp(al_sym("cset"), int64_t{3}, "eq"),
          sexp(al_sym("stur-x"), int64_t{1}, int64_t{2}, int64_t{0})
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-reg-clob-after-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n6",
        pre,
        sexp(
          sexp(al_sym("cset"), int64_t{3}, "eq"),
          sexp(al_sym("movz"), int64_t{3}, int64_t{1}, int64_t{0})
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-flags-clob-before-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n7",
        pre,
        sexp(
          sexp(al_sym("cmp-i"), int64_t{1}, int64_t{0}),
          sexp(al_sym("cset"), int64_t{3}, "eq")
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-adds-xzr-clob-before-cset",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n8",
        pre,
        sexp(
          sexp(al_sym("adds-i"), int64_t{31}, int64_t{1}, int64_t{0}),
          sexp(al_sym("cset"), int64_t{3}, "eq")
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-second-tstbm-clears-850",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n15",
        pre,
        sexp(
          sexp(al_sym("tst-bm"), int64_t{1}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cset"), int64_t{3}, "eq")
        ),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-cset-wrong-cc",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n9",
        pre,
        sexp(sexp(al_sym("cset"), int64_t{3}, "gt")),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-cset-eq-wrong-pol",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n10",
        pre,
        sexp(sexp(al_sym("cset"), int64_t{3}, "eq")),
        sexp(sexp(al_sym("cbnz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-cset-ne-wrong-pol",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n11",
        pre,
        sexp(sexp(al_sym("cset"), int64_t{3}, "ne")),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-cset-eq-cmp0-inv",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n12",
        pre,
        sexp(
          sexp(al_sym("cset"), int64_t{3}, "eq"),
          sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0})
        ),
        sexp(sexp(al_sym("bcond"), "ne", ".Lskip")),
        use
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-call-kills-cset",
      nullptr,
      xav_a64_csp_t_dump(
        "xfn_tbm_n13",
        int64_t{2},
        sexp(
          sexp(al_sym("lbl"), "xfn_tbm_n13"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
          sexp(al_sym("stur-x"), int64_t{23}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("ldur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cset"), int64_t{23}, "eq"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("cbz"), int64_t{23}, ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("add-i"), int64_t{17}, int64_t{17}, int64_t{8}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons"),
          sexp(al_sym("lbl"), ".Lskip"),
          sexp(al_sym("ldur-x"), int64_t{23}, int64_t{29}, int64_t{-32}),
          sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      msg
    ),
    al_list(
      "a64-r14-neg-tstbm-raw-slot-not-upgraded",
      nullptr,
      xav_a64_gc_tstbm_slot_dump(
        "xfn_tbm_n14",
        sexp(
          sexp(al_sym("add-i"), int64_t{3}, int64_t{0}, int64_t{1}),
          sexp(al_sym("stur-x"), int64_t{3}, int64_t{29}, int64_t{-24}),
          sexp(al_sym("tst-bm"), int64_t{3}, int64_t{0}, int64_t{2})
        ),
        sexp(sexp(al_sym("cset"), int64_t{3}, "eq")),
        sexp(sexp(al_sym("cbz"), int64_t{3}, ".Lskip")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_cons")
        )
      ),
      msg
    ),
  };
}

/// Negative A-CSP fixture pinning `xav-a64-csp-tmap-join` against cross-join copy-ID collision (double-diamond):
/// Diamond 1 links `x23 == x24` under canonical id `cid = 201000323`; Diamond 2 keeps `x24 = cid` while merging
/// `(x23, x25)` from `(cid, x2)` (`min_k = 323` -> same `cid`). Guarding `x24` must never mark `x23` as `tag0`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_neg_tmap_cid_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-csp-neg-tmap-join-cid-collision",
      nullptr,
      xav_a64_csp_r1574_dump(
        "xfn_tmcol_n1",
        sexp(
          sexp(al_sym("cbnz"), int64_t{3}, ".Ld1b"),
          sexp(al_sym("mov-rr"), int64_t{23}, int64_t{0}),
          sexp(al_sym("mov-rr"), int64_t{24}, int64_t{0}),
          sexp(al_sym("b"), ".Lj1"),
          sexp(al_sym("lbl"), ".Ld1b"),
          sexp(al_sym("mov-rr"), int64_t{23}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{24}, int64_t{1}),
          sexp(al_sym("lbl"), ".Lj1"),
          sexp(al_sym("cbnz"), int64_t{4}, ".Ld2b"),
          sexp(al_sym("mov-rr"), int64_t{25}, int64_t{23}),
          sexp(al_sym("b"), ".Lj2"),
          sexp(al_sym("lbl"), ".Ld2b"),
          sexp(al_sym("mov-rr"), int64_t{23}, int64_t{2}),
          sexp(al_sym("mov-rr"), int64_t{25}, int64_t{2}),
          sexp(al_sym("lbl"), ".Lj2"),
          sexp(al_sym("and-bm"), int64_t{11}, int64_t{24}, int64_t{0}, int64_t{2}),
          sexp(al_sym("cbnz"), int64_t{11}, ".Ldone")
        )
      ),
      "x23 read after a safepoint left it stale"
    ),
  };
}

/// All machine-only csp-v1, P9-2 R1-R4 GC-root, and L2-Opus AIR-bound negative fixtures.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_csp_cases() {
  return al_append(xav_a64_neg_csp_cases_a(), al_append(xav_a64_neg_csp_cases_b(), al_append(xav_a64_neg_csp_cases_c(), al_append(xav_a64_neg_gc_r14_cases(), al_append(xav_a64_neg_gc_r14_cases_b(), al_append(xav_a64_neg_gc_csop_cases(), al_append(xav_a64_neg_r672_cases(), al_append(xav_a64_neg_gc_bm0_csel_cases(), al_append(xav_a64_neg_r703_cases(), al_append(xav_a64_neg_l2_cases(), al_append(xav_a64_csp_neg_r1074_cases(), al_append(xav_a64_csp_neg_tag0_cases(), al_append(xav_a64_csp_neg_movw_cases(), al_append(xav_a64_csp_neg_str_eq_cases(), al_append(xav_a64_csp_neg_vdup_q_cases(), al_append(xav_a64_csp_neg_fx_cmp_cases(), al_append(xav_a64_csp_neg_tstbm_slot_cases(), al_append(xav_a64_csp_neg_tmap_cid_cases(), al_append(xav_a64_neg_wrap_cases(), xav_a64_neg_x27_pin_cases())))))))))))))))))));
}

/// `xs` without its first `k` elements.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_drop_n(std::vector<AlVal> xs, int64_t k) {
  if ((k <= int64_t{0}) || al_list_empty(xs)) {
    return xs;
  } else {
    return xav_a64_csp_drop_n(al_tail(xs), al_fx_sub(k, int64_t{1}));
  }
}

/// Cold-call kernel compiled for the real-dump csp fixtures: `val` values live across cold `call.rt` slow paths.
// local
[[nodiscard]] std::string xav_a64_csp_real_src() {
  return al_cat("(def walk (xs k acc big)\n", "  (if (null xs) (list acc big k)\n", "    (let* ((s (car xs)) (b2 (+ big (* big 3))) (k2 (+ k (len s))))\n", "      (walk (cdr xs) k2 (+ acc (len s)) (if (> b2 100000000000000000000000000000) 7 b2)))))\n", "(def main () !io (print (walk (list \"a\" \"bb\") 0 0 4611686018427387000)) 0)\n(main)\n");
}

/// Far-offset kernel: 48 `val` values live across a cold `rt_mul2` call, so its save slots lie below `x29 - 256`; `usemv`
/// keeps two `val`s across the cold slow path of an argument and receives eight results of a branching `values` call.
// local
[[nodiscard]] std::string xav_a64_csp_far_src() {
  return al_cat("(def big (a b) (let* (", xav_a64_csp_far_binds(int64_t{0}, {}), " (s (+ b (* b 3)))) (list ", xav_a64_csp_far_uses(int64_t{0}, {}), " s)))\n", "(def mv8 (a) (if (> a 5) (values a 1 2 3 4 5 6 7) (values 7 6 5 4 3 2 1 a)))\n", "(def usemv (a b) (let* ((x (cons a b)) (y (cons b a)))\n", "  (bind (p0 p1 p2 p3 p4 p5 p6 p7) (mv8 (+ a (* b 4611686018427387000))) (list x y p0 p7))))\n", "(def main () !io (print (len (big 1 4611686018427387000))) (print (usemv 3 4)) 0)\n(main)\n");
}

/// Binding text `(v0 (cons a 0)) ...` of the far-offset kernel from `i` to 47.
// local
[[nodiscard]] std::string xav_a64_csp_far_binds(int64_t i, std::vector<AlVal> acc) {
  if (i >= int64_t{48}) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xav_a64_csp_far_binds(
      al_fx_add(i, int64_t{1}),
      al_cons(al_cat(" (v", al_str(i), " (cons a ", al_str(i), "))"), acc)
    );
  }
}

/// Use text `v0 v1 ...` of the far-offset kernel from `i` to 47.
// local
[[nodiscard]] std::string xav_a64_csp_far_uses(int64_t i, std::vector<AlVal> acc) {
  if (i >= int64_t{48}) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xav_a64_csp_far_uses(al_fx_add(i, int64_t{1}), al_cons(al_cat(" v", al_str(i)), acc));
  }
}

/// `(e k (REG CLASS OFF))` of the first site of `fents` with a plan entry below `x29 - 256`, or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_pick_far(std::vector<AlVal> fents, int64_t e) {
  if (al_list_empty(fents)) {
    return nullptr;
  } else {
    const auto hit = xav_list_fold(
      [=](auto acc, auto st) -> AlVal {
        if (!al_is_null(acc)) {
          return acc;
        } else {
          const auto p = xav_list_fold(
            [=](auto a, auto q) -> AlVal {
              if (al_is_null(a) && (al_nth(int64_t{2}, q) < int64_t{-256})) {
                return q;
              } else {
                return a;
              }
            },
            nullptr,
            al_tail(al_nth(int64_t{2}, st))
          );
          if (al_is_null(p)) {
            return nullptr;
          } else {
            return al_list(e, al_nth(int64_t{1}, st), p);
          }
        }
      },
      nullptr,
      xav_a64_csp_drop_n(al_nth(int64_t{2}, al_nth(int64_t{6}, al_head(fents))), int64_t{7})
    );
    if (al_is_null(hit)) {
      return xav_a64_csp_pick_far(al_tail(fents), al_fx_add(e, int64_t{1}));
    } else {
      return hit;
    }
  }
}

/// Far-offset real-dump cases of dump `form`: `(pos negs)`; the negatives drop the far nil scrub of one save slot and
/// reload one saved register from the neighbouring slot.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_far_muts(std::vector<AlVal> form, std::vector<AlVal> pick) {
  const auto e = al_nth(int64_t{0}, pick);
  const auto k = al_nth(int64_t{1}, pick);
  const auto ent = al_nth(int64_t{2}, pick);
  const auto v = al_vec_from_list(al_nth(int64_t{4}, al_nth(e, al_nth(int64_t{4}, form))));
  const auto r = xav_a64_csp_rnum(al_nth(int64_t{0}, ent));
  const auto no = al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ent));
  const auto ri = xav_a64_csp_find(
    v,
    al_fx_add(k, int64_t{1}),
    int64_t{1},
    [=](std::vector<AlVal> x) -> bool {
      return al_equal(x, al_list(al_sym("sub-i"), r, int64_t{29}, no));
    }
  );
  const auto sc = xav_a64_csp_find(
    v,
    al_fx_add(k, int64_t{1}),
    int64_t{1},
    [=](std::vector<AlVal> x) -> bool {
      return al_equal(x, al_list(al_sym("sub-i"), int64_t{17}, int64_t{29}, no));
    }
  );
  const auto ins_f = [=](std::function<std::vector<AlVal>(std::vector<AlVal>)> g) -> std::vector<AlVal> {
    return xav_a64_csp_upd_ent(
      form,
      e,
      [=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(x, int64_t{4}, g(al_nth(int64_t{4}, x)));
      }
    );
  };
  return std::vector<AlVal>{
    al_list(al_list("a64-csp-real-pos-far", nullptr, form)),
    [&]() -> AlVal {
      if ((ri < int64_t{0}) || (sc < int64_t{0})) {
        return al_list(
          al_list(
            "a64-csp-real-far-shape",
            nullptr,
            "far-offset kernel lacks its reload or scrub"
          )
        );
      } else {
        return al_list(
          al_list(
            "a64-csp-real-neg-far-drop-scrub",
            ins_f([=](std::vector<AlVal> xs) -> std::vector<AlVal> {
              return xav_a64_csp_set_nth(
                xav_a64_csp_set_nth(xs, sc, sexp(al_sym("nop"))),
                al_fx_add(sc, int64_t{1}),
                sexp(al_sym("nop"))
              );
            }),
            "without a nil scrub"
          ),
          al_list(
            "a64-csp-real-neg-far-wrong-reload",
            ins_f([=](std::vector<AlVal> xs) -> std::vector<AlVal> {
              return xav_a64_csp_set_nth(
                xs,
                ri,
                al_list(al_sym("sub-i"), r, int64_t{29}, al_fx_add(no, int64_t{8}))
              );
            }),
            "differs from the machine saves"
          )
        );
      }
    }(),
  };
}

/// `xs` with element `i` replaced by `x`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_set_nth(std::vector<AlVal> xs, int64_t i, auto x) {
  return xav_a64_csp_set_nth_acc(xs, i, x, {});
}

/// Tail loop of xav-a64-csp-set-nth.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_set_nth_acc(std::vector<AlVal> xs, int64_t i, auto x, std::vector<AlVal> acc) {
  if (al_list_empty(xs)) {
    return al_reverse(acc);
  } else if (i == int64_t{0}) {
    return al_append(al_reverse(acc), al_cons(x, al_tail(xs)));
  } else {
    return xav_a64_csp_set_nth_acc(
      al_tail(xs),
      al_fx_sub(i, int64_t{1}),
      x,
      al_cons(al_head(xs), acc)
    );
  }
}

/// `xs` with `x` inserted before element `i`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_ins_nth(std::vector<AlVal> xs, int64_t i, auto x) {
  return al_append(xav_a64_csp_take_n(xs, i), al_cons(x, xav_a64_csp_drop_n(xs, i)));
}

/// The first `k` elements of `xs`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_take_n(std::vector<AlVal> xs, int64_t k) {
  if ((k <= int64_t{0}) || al_list_empty(xs)) {
    return {};
  } else {
    return al_cons(al_head(xs), xav_a64_csp_take_n(al_tail(xs), al_fx_sub(k, int64_t{1})));
  }
}

/// Dump `form` with entry `e` transformed by `f`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_upd_ent(std::vector<AlVal> form, int64_t e, std::function<std::vector<AlVal>(std::vector<AlVal>)> f) {
  return xav_a64_csp_set_nth(
    form,
    int64_t{4},
    xav_a64_csp_set_nth(al_nth(int64_t{4}, form), e, f(al_nth(e, al_nth(int64_t{4}, form))))
  );
}

/// Entry `fe` with its csp-v1 section transformed by `f`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_upd_sec(std::vector<AlVal> fe, std::function<std::vector<AlVal>(std::vector<AlVal>)> f) {
  const auto ev = al_nth(int64_t{6}, fe);
  return xav_a64_csp_set_nth(
    fe,
    int64_t{6},
    xav_a64_csp_set_nth(ev, int64_t{2}, f(al_nth(int64_t{2}, ev)))
  );
}

/// Index `x` shifted for an instruction inserted before index `j`.
// local
[[nodiscard]] AlVal xav_a64_csp_sh(AlVal x, int64_t j) {
  if (al_truthy(fixnump(x)) && (x >= j)) {
    return al_fx_add(x, int64_t{1});
  } else {
    return x;
  }
}

/// csp-v1 section `s` with every machine index shifted for an instruction inserted before `j`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_shift_sec(std::vector<AlVal> s, int64_t j) {
  const auto im = al_nth(int64_t{3}, s);
  return al_append(al_list(
    al_nth(int64_t{0}, s),
    al_nth(int64_t{1}, s),
    al_nth(int64_t{2}, s),
    al_cons(al_sym("imap"), al_cons(al_nth(int64_t{1}, im), xav_a64_csp_lmap(
      [=](auto r) -> AlVal {
        return al_list(
          al_nth(int64_t{0}, r),
          al_nth(int64_t{1}, r),
          al_nth(int64_t{2}, r),
          al_if((al_nth(int64_t{3}, r) > j), [&]() { return al_fx_add(al_nth(int64_t{3}, r), int64_t{1}); }, [&]() { return al_nth(int64_t{3}, r); }),
          al_if((al_nth(int64_t{4}, r) > j), [&]() { return al_fx_add(al_nth(int64_t{4}, r), int64_t{1}); }, [&]() { return al_nth(int64_t{4}, r); })
        );
      },
      al_tail(al_tail(im))
    ))),
    al_cons(al_sym("def"), xav_a64_csp_lmap(
      [=](auto d) -> AlVal {
        return al_list(
          al_nth(int64_t{0}, d),
          xav_a64_csp_lmap(
            [=](auto a) -> AlVal {
              return al_list(
                al_nth(int64_t{0}, a),
                xav_a64_csp_sh(al_nth(int64_t{1}, a), j),
                al_nth(int64_t{2}, a)
              );
            },
            al_nth(int64_t{1}, d)
          ),
          al_nth(int64_t{2}, d)
        );
      },
      al_tail(al_nth(int64_t{4}, s))
    )),
    al_nth(int64_t{5}, s),
    al_cons(al_sym("calls"), xav_a64_csp_lmap(
      [=](auto r) -> AlVal {
        return al_cons(xav_a64_csp_sh(al_nth(int64_t{0}, r), j), al_tail(r));
      },
      al_tail(al_nth(int64_t{6}, s))
    ))
  ), xav_a64_csp_lmap(
    [=](auto x) -> AlVal {
      return al_list(al_sym("site"), xav_a64_csp_sh(al_nth(int64_t{1}, x), j), al_nth(int64_t{2}, x));
    },
    xav_a64_csp_drop_n(s, int64_t{7})
  ));
}

/// Entry `fe` with `ins` inserted before instruction `j` and its evidence shifted.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_insert(std::vector<AlVal> fe, int64_t j, std::vector<AlVal> ins) {
  return xav_a64_csp_upd_sec(
    xav_a64_csp_set_nth(fe, int64_t{4}, xav_a64_csp_ins_nth(al_nth(int64_t{4}, fe), j, ins)),
    [=](std::vector<AlVal> s) -> std::vector<AlVal> {
      return xav_a64_csp_shift_sec(s, j);
    }
  );
}

/// `(e k ent)` of the first entry with a site on an AIR-origin call whose plan holds the one `val` entry `ent` (a
/// single-register save, reload and scrub), or nil.
// local
[[nodiscard]] AlVal xav_a64_csp_pick_site(std::vector<AlVal> fents, int64_t e) {
  if (al_list_empty(fents)) {
    return nullptr;
  } else {
    const auto s = al_nth(int64_t{2}, al_nth(int64_t{6}, al_head(fents)));
    const auto calls = al_tail(al_nth(int64_t{6}, s));
    const auto hit = xav_list_fold(
      [=](auto acc, auto st) -> AlVal {
        if ((!al_is_null(acc)) ||
          al_is_null(al_tail(al_nth(int64_t{2}, st))) ||
          al_is_pair(al_tail(al_tail(al_nth(int64_t{2}, st))))) {
          return acc;
        } else {
          const auto rec = xav_list_fold(
            [=](auto a, auto r) -> AlVal {
              if (al_equal(al_nth(int64_t{0}, r), al_nth(int64_t{1}, st))) {
                return r;
              } else {
                return a;
              }
            },
            nullptr,
            calls
          );
          if (al_is_pair(rec) && al_equal(xav_a64_csp_head(al_nth(int64_t{1}, rec)), "air")) {
            return al_list(e, al_nth(int64_t{1}, st), al_head(al_tail(al_nth(int64_t{2}, st))));
          } else {
            return nullptr;
          }
        }
      },
      nullptr,
      xav_a64_csp_drop_n(s, int64_t{7})
    );
    if (al_is_null(hit)) {
      return xav_a64_csp_pick_site(al_tail(fents), al_fx_add(e, int64_t{1}));
    } else {
      return hit;
    }
  }
}

/// Index of the first instruction of `insts` from `i` satisfying `p`, or -1 (scanning toward `step`).
// local
[[nodiscard]] int64_t xav_a64_csp_find(std::vector<AlVal> v, int64_t i, int64_t step, std::function<bool(std::vector<AlVal>)> p) {
  if ((i < int64_t{0}) || (i >= al_len(v))) {
    return int64_t{-1};
  } else if (al_truthy(p(al_at(v, i)))) {
    return i;
  } else {
    return xav_a64_csp_find(v, al_fx_add(i, step), step, p);
  }
}

/// `f` applied to every element of `xs`, in order.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_lmap(std::function<AlVal(AlVal)> f, AlVal xs) {
  return al_reverse(xav_list_fold(
    [=](std::vector<AlVal> acc, auto x) -> std::vector<AlVal> {
      return al_cons(f(x), acc);
    },
    nullptr,
    al_if(al_is_pair(xs), [&]() { return xs; }, [&]() { return nullptr; })
  ));
}

/// Register number of a plan register name ("x3" -> 3).
// local
[[nodiscard]] int64_t xav_a64_csp_rnum(std::string s) {
  return al_int(al_sub(s, int64_t{1}, al_len(s)));
}

/// Real-dump mutations around the site `(e k (REG CLASS OFF))` of dump `form`: `(name dump want)` cases (nil when the
/// machine shape a mutation needs is absent).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_site_muts(std::vector<AlVal> form, std::vector<AlVal> pick) {
  const auto e = al_nth(int64_t{0}, pick);
  const auto k = al_nth(int64_t{1}, pick);
  const auto ent = al_nth(int64_t{2}, pick);
  const auto fe = al_nth(e, al_nth(int64_t{4}, form));
  const auto v = al_vec_from_list(al_nth(int64_t{4}, fe));
  const auto r = xav_a64_csp_rnum(al_nth(int64_t{0}, ent));
  const auto off = al_nth(int64_t{2}, ent);
  const auto si = xav_a64_csp_find(
    v,
    al_fx_sub(k, int64_t{1}),
    int64_t{-1},
    [=](std::vector<AlVal> x) -> bool {
      return al_equal(al_tail(x), al_list(r, int64_t{29}, off));
    }
  );
  const auto ri = xav_a64_csp_find(
    v,
    al_fx_add(k, int64_t{1}),
    int64_t{1},
    [=](std::vector<AlVal> x) -> bool {
      return (al_truthy(al_member(al_head(x), sexp(al_sym("ldur-x"), al_sym("ldr-x")))) &&
        al_equal(al_tail(x), al_list(r, int64_t{29}, off)));
    }
  );
  const auto sc = [&]() -> AlVal {
    if (ri < int64_t{0}) {
      return int64_t{-1};
    } else {
      return xav_a64_csp_find(
        v,
        al_fx_add(ri, int64_t{1}),
        int64_t{1},
        [=](std::vector<AlVal> x) -> bool {
          return al_equal(al_tail(x), al_list(int64_t{16}, int64_t{29}, off));
        }
      );
    }
  }();
  const auto sec_f = [=](std::function<std::vector<AlVal>(std::vector<AlVal>)> f) -> std::vector<AlVal> {
    return xav_a64_csp_upd_ent(
      form,
      e,
      [=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_upd_sec(x, f);
      }
    );
  };
  const auto ins_f = [=](std::function<std::vector<AlVal>(std::vector<AlVal>)> g) -> std::vector<AlVal> {
    return xav_a64_csp_upd_ent(
      form,
      e,
      [=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(x, int64_t{4}, g(al_nth(int64_t{4}, x)));
      }
    );
  };
  const auto nop3 = [=](std::vector<AlVal> xs) -> std::vector<AlVal> {
    return xav_a64_csp_set_nth(
      xav_a64_csp_set_nth(
        xav_a64_csp_set_nth(xs, si, sexp(al_sym("nop"))),
        ri,
        sexp(al_sym("nop"))
      ),
      sc,
      sexp(al_sym("nop"))
    );
  };
  const auto no_site = [=](std::vector<AlVal> s) -> std::vector<AlVal> {
    return xav_list_fold(
      [=](std::vector<AlVal> a, auto x) -> std::vector<AlVal> {
        if (al_is_pair(x) &&
          al_equal(xav_a64_csp_head(x), "site") &&
          al_equal(al_nth(int64_t{1}, x), k)) {
          return a;
        } else {
          return al_append(a, al_list(x));
        }
      },
      nullptr,
      s
    );
  };
  return al_append(al_list(
    al_list("a64-csp-real-neg-delete-site", sec_f(no_site), "has no site record"),
    al_list(
      "a64-csp-real-neg-sp-bit",
      sec_f([=](std::vector<AlVal> s) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(
          s,
          int64_t{6},
          al_cons(al_sym("calls"), xav_a64_csp_lmap(
            [=](auto c) -> AlVal {
              if (al_equal(al_nth(int64_t{0}, c), k)) {
                return al_list(k, al_nth(int64_t{1}, c), int64_t{0});
              } else {
                return c;
              }
            },
            al_tail(al_nth(int64_t{6}, s))
          ))
        );
      }),
      "recorded safepoint bit"
    ),
    al_list(
      "a64-csp-real-neg-relabel",
      sec_f([=](std::vector<AlVal> s) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(
          s,
          int64_t{6},
          al_cons(al_sym("calls"), xav_a64_csp_lmap(
            [=](auto c) -> AlVal {
              if (al_equal(al_nth(int64_t{0}, c), k)) {
                return al_list(k, al_list(al_sym("call"), al_nth(int64_t{1}, al_at(v, k))), int64_t{1});
              } else {
                return c;
              }
            },
            al_tail(al_nth(int64_t{6}, s))
          ))
        );
      }),
      "carries the backend origin"
    ),
    al_list(
      "a64-csp-real-neg-plan-class",
      sec_f([=](std::vector<AlVal> s) -> std::vector<AlVal> {
        return xav_a64_csp_lmap(
          [=](auto x) -> AlVal {
            if (al_is_pair(x) &&
              al_equal(xav_a64_csp_head(x), "site") &&
              al_equal(al_nth(int64_t{1}, x), k)) {
              return al_list(
                al_sym("site"),
                k,
                al_cons(al_sym("plan"), xav_a64_csp_lmap(
                  [=](auto p) -> AlVal {
                    if (al_equal(p, ent)) {
                      return al_list(al_nth(int64_t{0}, p), al_sym("raw"), al_nth(int64_t{2}, p));
                    } else {
                      return p;
                    }
                  },
                  al_tail(al_nth(int64_t{2}, x))
                ))
              );
            } else {
              return x;
            }
          },
          s
        );
      }),
      "differs from the machine saves"
    ),
    al_list(
      "a64-csp-real-neg-plan-delete",
      sec_f([=](std::vector<AlVal> s) -> std::vector<AlVal> {
        return xav_a64_csp_lmap(
          [=](auto x) -> AlVal {
            if (al_is_pair(x) &&
              al_equal(xav_a64_csp_head(x), "site") &&
              al_equal(al_nth(int64_t{1}, x), k)) {
              return al_list(
                al_sym("site"),
                k,
                al_cons(al_sym("plan"), xav_list_fold(
                  [=](std::vector<AlVal> a, auto p) -> std::vector<AlVal> {
                    if (al_equal(p, ent)) {
                      return a;
                    } else {
                      return al_append(a, al_list(p));
                    }
                  },
                  nullptr,
                  al_tail(al_nth(int64_t{2}, x))
                ))
              );
            } else {
              return x;
            }
          },
          s
        );
      }),
      "differs from the machine saves"
    )
  ), [&]() -> AlVal {
    if ((si < int64_t{0}) || (ri < int64_t{0}) || (sc < int64_t{0})) {
      return nullptr;
    } else {
      return al_list(
        al_list(
          "a64-csp-real-neg-clob-into-slot",
          xav_a64_csp_upd_ent(
            form,
            e,
            [=](std::vector<AlVal> x) -> std::vector<AlVal> {
              return xav_a64_csp_insert(
                x,
                al_fx_add(sc, int64_t{1}),
                std::vector<AlVal>{al_sym("stur-x"), int64_t{9}, int64_t{29}, off}
              );
            }
          ),
          "a clobbered register"
        ),
        al_list(
          "a64-csp-real-neg-x16-across-lbl",
          xav_a64_csp_upd_ent(
            form,
            e,
            [=](std::vector<AlVal> x) -> std::vector<AlVal> {
              const auto li = xav_a64_csp_find(
                v,
                al_fx_add(sc, int64_t{1}),
                int64_t{1},
                [=](std::vector<AlVal> y) -> bool {
                  return al_eq(al_head(y), al_sym("lbl"));
                }
              );
              return xav_a64_csp_insert(
                xav_a64_csp_insert(
                  x,
                  al_fx_add(li, int64_t{1}),
                  sexp(al_sym("mov-rr"), int64_t{16}, int64_t{16})
                ),
                li,
                sexp(al_sym("movz"), int64_t{16}, int64_t{9}, int64_t{0})
              );
            }
          ),
          "x16 read after a call clobbered it (live across the call or a label)"
        ),
        al_list(
          "a64-csp-real-neg-drop-scrub",
          ins_f([=](std::vector<AlVal> xs) -> std::vector<AlVal> {
            return xav_a64_csp_set_nth(xs, sc, sexp(al_sym("nop")));
          }),
          "without a nil scrub"
        ),
        al_list(
          "a64-csp-real-neg-delete-site-and-saves",
          xav_a64_csp_upd_ent(
            sec_f(no_site),
            e,
            [=](std::vector<AlVal> x) -> std::vector<AlVal> {
              return xav_a64_csp_set_nth(x, int64_t{4}, nop3(al_nth(int64_t{4}, x)));
            }
          ),
          "has no site record"
        ),
        al_list(
          "a64-csp-real-neg-wrong-reload-slot",
          ins_f([=](std::vector<AlVal> xs) -> std::vector<AlVal> {
            return xav_a64_csp_set_nth(
              xs,
              ri,
              al_list(al_head(al_at(v, ri)), r, int64_t{29}, al_fx_sub(off, int64_t{8}))
            );
          }),
          "differs from the machine saves"
        ),
        al_list(
          "a64-csp-real-neg-saved-reg-clobbered",
          xav_a64_csp_upd_ent(
            sec_f([=](std::vector<AlVal> s) -> std::vector<AlVal> {
              return xav_a64_csp_lmap(
                [=](auto x) -> AlVal {
                  if (al_is_pair(x) &&
                    al_equal(xav_a64_csp_head(x), "site") &&
                    al_equal(al_nth(int64_t{1}, x), k)) {
                    return al_list(
                      al_sym("site"),
                      k,
                      al_cons(al_sym("plan"), xav_a64_csp_lmap(
                        [=](auto p) -> AlVal {
                          if (al_equal(p, ent)) {
                            return al_list("x9", al_nth(int64_t{1}, p), al_nth(int64_t{2}, p));
                          } else {
                            return p;
                          }
                        },
                        al_tail(al_nth(int64_t{2}, x))
                      ))
                    );
                  } else {
                    return x;
                  }
                },
                s
              );
            }),
            e,
            [=](std::vector<AlVal> x) -> std::vector<AlVal> {
              return xav_a64_csp_insert(
                xav_a64_csp_set_nth(
                  x,
                  int64_t{4},
                  xav_a64_csp_set_nth(
                    xav_a64_csp_set_nth(
                      al_nth(int64_t{4}, x),
                      si,
                      al_list(al_head(al_at(v, si)), int64_t{9}, int64_t{29}, off)
                    ),
                    ri,
                    al_list(al_head(al_at(v, ri)), int64_t{9}, int64_t{29}, off)
                  )
                ),
                al_fx_add(k, int64_t{1}),
                sexp(al_sym("movz"), int64_t{9}, int64_t{0}, int64_t{0})
              );
            }
          ),
          "written between the call and its reload"
        )
      );
    }
  }());
}

/// The reload-before-capture mutation of the site `(e k ...)`: when `x0` is saved and the call's result is captured by
/// `mov Xd, x0` before the `x0` reload, the reload and the capture swap places (the result token is lost).
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_capture_mut(std::vector<AlVal> form, std::vector<AlVal> pick) {
  const auto e = al_nth(int64_t{0}, pick);
  const auto k = al_nth(int64_t{1}, pick);
  const auto fe = al_nth(e, al_nth(int64_t{4}, form));
  const auto v = al_vec_from_list(al_nth(int64_t{4}, fe));
  const auto site = xav_list_fold(
    [=](auto a, auto x) -> AlVal {
      if (al_is_pair(x) &&
        al_equal(xav_a64_csp_head(x), "site") &&
        al_equal(al_nth(int64_t{1}, x), k)) {
        return x;
      } else {
        return a;
      }
    },
    nullptr,
    xav_a64_csp_drop_n(al_nth(int64_t{2}, al_nth(int64_t{6}, fe)), int64_t{7})
  );
  const auto x0 = xav_list_fold(
    [=](auto a, auto p) -> AlVal {
      if (al_equal(al_nth(int64_t{0}, p), "x0")) {
        return p;
      } else {
        return a;
      }
    },
    nullptr,
    al_tail(al_nth(int64_t{2}, site))
  );
  const auto ri = [&]() -> AlVal {
    if (al_is_null(x0)) {
      return int64_t{-1};
    } else {
      return xav_a64_csp_find(
        v,
        al_fx_add(k, int64_t{1}),
        int64_t{1},
        [=](std::vector<AlVal> x) -> bool {
          return (al_truthy(al_member(al_head(x), sexp(al_sym("ldur-x"), al_sym("ldr-x")))) &&
            al_equal(al_tail(x), al_list(int64_t{0}, int64_t{29}, al_nth(int64_t{2}, x0))));
        }
      );
    }
  }();
  const auto ci = [&]() -> AlVal {
    if (ri < int64_t{0}) {
      return int64_t{-1};
    } else {
      return xav_a64_csp_find(
        v,
        al_fx_add(k, int64_t{1}),
        int64_t{1},
        [=](std::vector<AlVal> x) -> bool {
          return (al_eq(al_head(x), al_sym("mov-rr")) && al_equal(al_nth(int64_t{2}, x), int64_t{0}));
        }
      );
    }
  }();
  if ((ci < int64_t{0}) || (ci > ri)) {
    return {};
  } else {
    return std::vector<AlVal>{
      al_list(
        "a64-csp-real-neg-reload-before-capture",
        xav_a64_csp_upd_ent(
          form,
          e,
          [=](std::vector<AlVal> x) -> std::vector<AlVal> {
            return xav_a64_csp_set_nth(
              x,
              int64_t{4},
              xav_a64_csp_set_nth(
                xav_a64_csp_set_nth(al_nth(int64_t{4}, x), ci, al_at(v, ri)),
                ri,
                al_at(v, ci)
              )
            );
          }
        ),
        "no longer held anywhere"
      ),
    };
  }
}

/// Binding mutations of entry `e` of dump `form`: a deleted or shifted imap range, a def bound outside its range, an
/// unknown AIR function, a moved call origin.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_csp_bind_muts(std::vector<AlVal> form, int64_t e) {
  const auto fe = al_nth(e, al_nth(int64_t{4}, form));
  const auto s = al_nth(int64_t{2}, al_nth(int64_t{6}, fe));
  const auto rs = al_tail(al_tail(al_nth(int64_t{3}, s)));
  const auto sec_f = [=](std::function<std::vector<AlVal>(std::vector<AlVal>)> f) -> std::vector<AlVal> {
    return xav_a64_csp_upd_ent(
      form,
      e,
      [=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_upd_sec(x, f);
      }
    );
  };
  const auto ds = al_tail(al_nth(int64_t{4}, s));
  const auto d0 = xav_list_fold(
    [=](auto a, auto d) -> AlVal {
      if (al_is_null(a) && (!(al_truthy(xav_str_starts_with_p(al_nth(int64_t{2}, d), "="))))) {
        return d;
      } else {
        return a;
      }
    },
    nullptr,
    ds
  );
  const auto ds_2 = xav_list_fold(
    [=](std::vector<AlVal> a, auto d) -> std::vector<AlVal> {
      if (al_equal(d, d0)) {
        return a;
      } else {
        return al_append(a, al_list(d));
      }
    },
    nullptr,
    ds
  );
  const auto far = xav_list_fold(
    [=](auto a, auto r) -> AlVal {
      if (al_is_null(a) && (al_nth(int64_t{4}, r) < al_nth(int64_t{3}, al_head(rs)))) {
        return r;
      } else {
        return a;
      }
    },
    nullptr,
    al_reverse(rs)
  );
  return std::vector<AlVal>{
    al_list(
      "a64-csp-real-neg-imap-delete",
      sec_f([=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(
          x,
          int64_t{3},
          al_cons(al_sym("imap"), al_cons(al_nth(int64_t{1}, al_nth(int64_t{3}, x)), al_tail(rs)))
        );
      }),
      "imap"
    ),
    al_list(
      "a64-csp-real-neg-imap-shift",
      sec_f([=](std::vector<AlVal> x) -> std::vector<AlVal> {
        const auto r0 = al_head(rs);
        return xav_a64_csp_set_nth(
          x,
          int64_t{3},
          al_cons(al_sym("imap"), al_cons(al_nth(int64_t{1}, al_nth(int64_t{3}, x)), al_cons(al_list(
            al_nth(int64_t{0}, r0),
            al_nth(int64_t{1}, r0),
            al_nth(int64_t{2}, r0),
            al_nth(int64_t{3}, r0),
            al_fx_add(al_nth(int64_t{4}, r0), int64_t{1})
          ), al_tail(rs))))
        );
      }),
      "imap"
    ),
    al_list(
      "a64-csp-real-neg-imap-fn",
      sec_f([=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(
          x,
          int64_t{3},
          al_cons(al_sym("imap"), al_cons(sexp(al_sym("fn"), "no_such_fn"), rs))
        );
      }),
      "names no AIR-L function"
    ),
    al_list(
      "a64-csp-real-neg-def-anchor",
      sec_f([=](std::vector<AlVal> x) -> std::vector<AlVal> {
        return xav_a64_csp_set_nth(
          x,
          int64_t{4},
          al_cons(al_sym("def"), al_cons(al_list(
            al_nth(int64_t{0}, d0),
            al_list(
              al_list(
                al_sym("main"),
                al_fx_add(al_nth(int64_t{1}, al_head(al_nth(int64_t{1}, d0))), int64_t{1}),
                int64_t{0}
              )
            ),
            al_nth(int64_t{2}, d0)
          ), al_tail(ds_2)))
        );
      }),
      "def"
    ),
  };
}

/// Kernel exercising -O2 PTW cold range traps (`rt_err_i32_rng`, `rt_err_u8_rng`) and nogc `u8-vec-u16-at` under [A-CSP].
// local
[[nodiscard]] std::string xav_a64_csp_ptw_rng_src() {
  return al_cat("(def noinl-id ((x i64)) -> i64 (if (fx= x 999999999) (fx+ x 1) x))\n", "(def i32-fill ((v !i32-vec) (i i64) (n i64) (b i64)) -> !i32-vec\n", "  (if (fx>= i n) v (i32-fill (i32-vec-set v i (fx- b (fx* i 17))) (fx+ i 1) n b)))\n", "(def u8-fill ((v !u8-vec) (i i64) (n i64) (b i64)) -> !u8-vec\n", "  (if (fx>= i n) v (u8-fill (u8-vec-set v i (fx+ b i)) (fx+ i 1) n b)))\n", "(def main () -> i64\n", "  (let ((a (i32-fill (i32-vec-make 8 0) 0 8 (noinl-id 77)))\n", "        (u (u8-fill (u8-vec-make 8 0) 0 8 (noinl-id 7))))\n", "    (fx+ (i32-vec-ref a 0) (u8-vec-u16-at u 0))))\n", "(main)\n");
}

/// Kernel exercising -O2 R5-unboxed `(fix)` loop IV (`_r5ub_0` in `x24`) across a cold `rt_fbip_i32_vec_set` safepoint.
// local
[[nodiscard]] std::string xav_a64_csp_r5ub_shift_src() {
  return al_cat("(def- shift-loop ((a !i32-vec) (ub i64) (j i64) (key i64) (ks i64)) -> !i32-vec\n", "  (if (and (fx>= j 0) (fx> (i32-vec-ref a (fx+ ub j)) ks))\n", "    (let ((uj (i32-vec-ref a (fx+ ub j))))\n", "      (shift-loop (i32-vec-set a (fx+ ub (fx+ j 1)) uj) ub (fx- j 1) key ks))\n", "    (i32-vec-set a (fx+ ub (fx+ j 1)) key)))\n", "(def main () -> i64\n", "  (let* (((a !i32-vec) (i32-vec-make 16 5))\n", "         ((b !i32-vec) (shift-loop a 0 10 1 2)))\n", "    (i32-vec-ref b 0)))\n", "(main)\n");
}

/// Kernel exercising back-to-back fused `l.<cmp>` + `l.select` chains reusing `x0` under [A-CSP] (`xa-be-a64-ev-anchor`).
// local
[[nodiscard]] std::string xav_a64_csp_fused_sel_chain_src() {
  return al_cat("(def sink (ok a b) (if ok (len a) (len b)))\n", "(def probe ((s str) (n i64)) -> i64 (if (fx= n 999999999) 0 (fx+ (len s) n)))\n", "(def check-chain ((s str) b0 b1 b2)\n", "  (let* ((m (if (fx>= (len s) 4) (probe s (fx- (len s) 4)) -1))\n", "         (a8 (and (fx>= m 0) (fx= (fxand m 7) 0))))\n", "    (sink (and b0 b1 b2 a8) (cat \"x=\" (str m)) (cat (str b0) (str b1) (str b2) (str m)))))\n", "(def main () (check-chain \"0123456789\" t t t))\n", "(main)\n");
}

/// Kernel exercising an SLP-vectorized function (`has-simd = t`, `ldur-q` + `v-dup-d`) whose `f64` call result is saved
/// into a callee-saved FPR via `v-mov` across a second call and used afterwards under [A-CSP].
// local
[[nodiscard]] std::string xav_a64_csp_simd_vmov_src() {
  return al_cat("(struct Pose (x f64) (y f64) (th f64))\n", "(def fcos-w (x)\n", "  (if (f64> x 100.0) (fcos-w (f64- x 1.0)) (f64- 1.0 (f64* 0.5 (f64* x x)))))\n", "(def fsin-w (x)\n", "  (if (f64> x 100.0) (fsin-w (f64- x 1.0)) (f64- x (f64* 0.16666666666666666 (f64* x (f64* x x))))))\n", "(def- wrap ((x f64)) -> f64 (if (f64> x 3.14) (wrap (f64- x 6.28)) x))\n", "(def- compose ((a Pose) (b Pose)) -> Pose\n", "  (let* ((u (wrap (Pose-th a))) (v (wrap (Pose-th b)))\n", "         (c (fcos-w u)) (s (fsin-w u)) (x (Pose-x b)) (y (Pose-y b)))\n", "    (make-Pose (f64+ (Pose-x a) (f64- (f64* c x) (f64* s y)))\n", "               (f64+ (Pose-y a) (f64+ (f64* s x) (f64* c y))) (wrap (f64+ u v)))))\n", "(def se2-compose ((a Pose) (b Pose)) -> Pose (compose a b))\n", "(def main () -> i64\n", "  (let* ((r1 (se2-compose (make-Pose 1.5 -2.0 0.25) (make-Pose 3.0 4.0 0.5)))\n", "         (r2 (se2-compose r1 (make-Pose -1.0 2.5 -0.3))))\n", "    (if (f64> (Pose-x r2) 0.0) 1 0)))\n", "(main)\n");
}

/// Kernel exercising -O2 multi-bridge shrink-wrapping (`(pro)` prologue bridges + leaf exit stub + cold
/// `rt_b_i64_vec_ref` safepoints in a 4-wide OR-accumulation loop) under [A-CSP] `--strict-binding`.
// local
[[nodiscard]] std::string xav_a64_csp_sw_lanes_src() {
  return al_cat("(def- lanes-ok? ((v i64-vec) (i i64) (n i64) (acc i64)) -> bool\n", "  (if (fx>= i n)\n", "    (fx= (fxand acc -4294967296) 0)\n", "    (let ((x0 (i64-vec-ref v i)) (x1 (i64-vec-ref v (fx+ i 1)))\n", "          (x2 (i64-vec-ref v (fx+ i 2))) (x3 (i64-vec-ref v (fx+ i 3))))\n", "      (if (and (fixnump x0) (fixnump x1) (fixnump x2) (fixnump x3))\n", "        (lanes-ok? v (fx+ i 4) n (fxor acc (fxor (fxor x0 x1) (fxor x2 x3))))\n", "        nil))))\n", "(def check-lanes-a ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 1 0))\n", "(def check-lanes-b ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 2 0))\n", "(def main () -> i64 (let ((v (i64-vec-make 64 7))) (fx+ (check-lanes-a v 2) (check-lanes-b v 2))))\n", "(main)\n");
}

/// Kernel exercising a real `case` jump table (`xjtbl_*`) combined with a quoted `#(...)` fixnum vector under [A-CSP].
// local
[[nodiscard]] std::string xav_a64_csp_jtbl_fixvec_src() {
  return al_cat("(def- lut () '#(11 23 37 53 71 89 101 127))\n", "(def dispatch ((k i64) (i i64)) -> i64\n", "  (let ((v (lut)))\n", "    (case k\n", "      (0 (fx+ (vec-ref v i) 1))\n", "      (1 (fx+ (vec-ref v (fxand (fx+ i 1) 7)) 2))\n", "      (2 (fx+ (vec-ref v (fxand (fx+ i 2) 7)) 3))\n", "      (3 (fx+ (vec-ref v (fxand (fx+ i 3) 7)) 5))\n", "      (4 (fx+ (vec-ref v (fxand (fx+ i 4) 7)) 7))\n", "      (5 (fx+ (vec-ref v (fxand (fx+ i 5) 7)) 11))\n", "      (else (vec-ref v (fxand i 7))))))\n", "(def main () -> i64 (fx+ (dispatch 0 1) (dispatch 4 2)))\n", "(main)\n");
}

/// Real-dump csp fixtures: `(pos negs strict-negs)` built from compiled `-v2` dumps, or a diagnostic string.
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xav_a64_csp_real_cases(std::string comp, std::string td) {
  const auto fa = xav_a64_csp_real_dump(comp, td, "a64_csp_real", xav_a64_csp_real_src(), false);
  const auto fb = xav_a64_csp_real_dump(comp, td, "a64_csp_far", xav_a64_csp_far_src(), false);
  const auto fc = xav_a64_csp_real_dump(comp, td, "a64_csp_ptw_rng", xav_a64_csp_ptw_rng_src(), true);
  const auto fd = xav_a64_csp_real_dump(
    comp,
    td,
    "a64_csp_r5ub_shift",
    xav_a64_csp_r5ub_shift_src(),
    true
  );
  const auto fe = xav_a64_csp_real_dump(
    comp,
    td,
    "a64_csp_fused_sel",
    xav_a64_csp_fused_sel_chain_src(),
    true
  );
  const auto ff = xav_a64_csp_real_dump(comp, td, "a64_csp_simd_vmov", xav_a64_csp_simd_vmov_src(), true);
  const auto fg = xav_a64_csp_real_dump(comp, td, "a64_csp_sw_lanes", xav_a64_csp_sw_lanes_src(), true);
  const auto fh = xav_a64_csp_real_dump(comp, td, "a64_csp_jtbl_fv", xav_a64_csp_jtbl_fixvec_src(), true);
  if (al_is_str(fa)) {
    return fa;
  } else if (al_is_str(fb)) {
    return fb;
  } else if (al_is_str(fc)) {
    return fc;
  } else if (al_is_str(fd)) {
    return fd;
  } else if (al_is_str(fe)) {
    return fe;
  } else if (al_is_str(ff)) {
    return ff;
  } else if (al_is_str(fg)) {
    return fg;
  } else if (al_is_str(fh)) {
    return fh;
  } else {
    const auto pick = xav_a64_csp_pick_site(al_nth(int64_t{4}, fa), int64_t{0});
    const auto pfar = xav_a64_csp_pick_far(al_nth(int64_t{4}, fb), int64_t{0});
    if (al_is_null(pick)) {
      return "real csp dump has no val cold-safepoint site";
    } else if (al_is_null(pfar)) {
      return "far-offset csp dump has no save slot below x29 - 256";
    } else {
      const auto far = xav_a64_csp_far_muts(fb, pfar);
      return al_list(
        al_cons(al_list("a64-csp-real-pos", nullptr, fa), al_cons(al_list("a64-csp-real-ptw-rng-o2", nullptr, fc), al_cons(al_list("a64-csp-real-r5ub-shift-o2", nullptr, fd), al_cons(al_list("a64-csp-real-fused-sel-chain-o2", nullptr, fe), al_cons(al_list("a64-csp-real-simd-vmov-o2", nullptr, ff), al_cons(al_list("a64-csp-real-sw-lanes-o2", nullptr, fg), al_cons(al_list("a64-csp-real-jtbl-fixvec-o2", nullptr, fh), al_nth(int64_t{0}, far)))))))),
        al_append(xav_a64_csp_site_muts(fa, pick), al_append(xav_a64_csp_capture_mut(fa, pick), al_append(xav_a64_csp_bind_muts(fa, al_nth(int64_t{0}, pick)), al_nth(int64_t{1}, far)))),
        al_list(
          al_list(
            "a64-csp-real-neg-v1-root",
            al_cons(al_sym("xa-air-a64-mir-dump"), al_tail(xav_a64_csp_take_n(fa, int64_t{5}))),
            "requires --legacy-dump"
          )
        )
      );
    }
  }
}

/// Parsed `-v2` dump form of the kernel `src` compiled under the name `nm` in `td` (`o2` selects `-O2`), or a diagnostic.
// local
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xav_a64_csp_real_dump(std::string comp, std::string td, std::string nm, std::string src, bool o2) {
  const auto sp = xav_path_join(td, al_cat(nm, ".aln"));
  const auto dp = xav_path_join(td, al_cat(nm, ".a64dump"));
  [[maybe_unused]] const auto _w = al_write_file(sp, src);
  const auto fn = (o2 ? "xa-dump-air-a64-mir-o2-to" : "xa-dump-air-a64-mir-to");
  const auto [ok, msg] = xav_run_cmd(
    al_list(comp, "--call", fn, "--aln-file-arg", sp, "--arg", dp),
    al_cat("dump-a64 ", nm)
  );
  if (!al_truthy(ok)) {
    return msg;
  } else {
    return al_head(al_parse_lisp(al_read_file(dp)));
  }
}

/// Run the real-dump csp fixtures (xav-a64-csp-real-cases) under Tier A with `--strict-binding` and without
/// `--legacy-dump` (the -v1 root case): the number of cases, or the first failure.
// local
// effects: (!fs !exec !try)
[[nodiscard]] AlVal xav_a64_csp_run_real(std::string comp, std::string td, std::vector<AlVal> rt_a) {
  const auto rc = xav_a64_csp_real_cases(comp, td);
  if (al_is_str(rc)) {
    return al_cat("A64 csp real-dump fixtures: ", rc);
  } else {
    const auto [okp, np, errp] = xav_a64_run_pos_loop(
      al_nth(int64_t{0}, rc),
      xav_a64_csp_strict_tbls(rt_a),
      rt_a,
      int64_t{0}
    );
    if (al_is_null(okp)) {
      return errp;
    } else {
      const auto [okn, nn, errn] = xav_a64_run_neg_loop(
        xav_a64_csp_lmap(
          [=](auto c) -> AlVal {
            return al_list(al_nth(int64_t{0}, c), nullptr, al_nth(int64_t{1}, c), al_nth(int64_t{2}, c));
          },
          al_append(al_nth(int64_t{1}, rc), al_nth(int64_t{2}, rc))
        ),
        xav_a64_csp_strict_tbls(rt_a),
        rt_a,
        int64_t{0}
      );
      if (al_is_null(okn)) {
        return errn;
      } else {
        return al_fx_add(np, nn);
      }
    }
  }
}

