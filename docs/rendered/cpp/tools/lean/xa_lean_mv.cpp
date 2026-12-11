// [Alien pure view (cpp) | 46 fns, 0 structs | 1 effectful]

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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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
inline AlVal al_print(const AlVal&) { return nullptr; }

[[nodiscard]] bool xal_mv_all_i64_p(auto tys);
[[nodiscard]] AlVal xal_mv_drop(auto n, auto xs);
[[nodiscard]] AlVal xal_mv_last_ok(auto body, auto s, auto tys);
[[nodiscard]] AlVal xal_mv_cond_ok(auto cls, auto s, auto tys);
[[nodiscard]] AlVal xal_mv_hit(auto acc, auto x);
[[nodiscard]] AlVal xal_mv_walk(auto e, auto s, auto own, auto tail, auto acc);
[[nodiscard]] AlVal xal_mv_assoc(auto tys, auto tab);
[[nodiscard]] AlVal xal_mv_fields(auto tys, auto i, auto acc);
[[nodiscard]] AlVal xal_mv_rw(auto e, auto ctx, auto tail, auto d);

/// Lowercased name of a non-nil symbol, or "" for anything else.
// local
[[nodiscard]] std::string xal_mv_nm(auto x) {
  if (al_is_sym(x) && (!al_is_null(x))) {
    return al_string_downcase(al_str(x));
  } else {
    return "";
  }
}

/// True when a symbol spells the reserved boxing prefix in any letter case.
// local
[[nodiscard]] bool xal_mv_reserved_p(auto x) {
  const auto s = xal_mv_nm(x);
  return (al_truthy(xal_str_starts_with_p(s, "xal-mv")) ||
    al_truthy(xal_str_starts_with_p(s, "xalmv")));
}

/// Worklist scan of every atom (quoted data included) for a reserved boxing name.
// local
[[nodiscard]] bool xal_mv_any_reserved(auto stk) {
  if (al_is_null(stk)) {
    return false;
  } else if (al_is_pair(al_head(stk))) {
    return xal_mv_any_reserved(al_cons(al_head(al_head(stk)), al_cons(al_tail(al_head(stk)), al_tail(stk))));
  } else if (al_is_vec(al_head(stk))) {
    return xal_mv_any_reserved(al_append(xal_vec_to_list(al_head(stk)), al_tail(stk)));
  } else if (xal_mv_reserved_p(al_head(stk))) {
    return true;
  } else {
    return xal_mv_any_reserved(al_tail(stk));
  }
}

/// Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program.
// local
[[nodiscard]] AlVal xal_mv_count_syms(auto stk, auto acc) {
  if (al_is_null(stk)) {
    return acc;
  } else if (al_is_pair(al_head(stk))) {
    return xal_mv_count_syms(
      al_cons(al_head(al_head(stk)), al_cons(al_tail(al_head(stk)), al_tail(stk))),
      acc
    );
  } else if (al_is_vec(al_head(stk))) {
    return xal_mv_count_syms(al_append(xal_vec_to_list(al_head(stk)), al_tail(stk)), acc);
  } else if (al_is_sym(al_head(stk)) && (!al_is_null(al_head(stk)))) {
    const auto k = xal_mv_nm(al_head(stk));
    return xal_mv_count_syms(
      al_tail(stk),
      al_put(acc, k, al_fx_add(int64_t{1}, al_map_get_or(acc, k, int64_t{0})))
    );
  } else {
    return xal_mv_count_syms(al_tail(stk), acc);
  }
}

/// Component types of a homogeneous fixnum product with at least two slots, or nil.
// local
[[nodiscard]] AlVal xal_mv_ret_types(auto ty) {
  if (al_is_pair(ty) &&
    al_equal(xal_mv_nm(al_head(ty)), "values") &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(al_tail(ty)) >= int64_t{2}) &&
    (xal_proper_list_len(al_tail(ty)) <= int64_t{8}) &&
    xal_mv_all_i64_p(al_tail(ty))) {
    return al_tail(ty);
  } else {
    return nullptr;
  }
}

/// Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic.
// local
[[nodiscard]] bool xal_mv_all_i64_p(auto tys) {
  return (al_is_null(tys) || (al_eq(al_head(tys), al_sym("i64")) && xal_mv_all_i64_p(al_tail(tys))));
}

/// Do not box before declarations that can change name resolution or produce more code.
// local
[[nodiscard]] bool xal_mv_expanded_top_p(auto forms) {
  return (al_is_null(forms) ||
    (al_is_pair(al_head(forms)) &&
      (al_eq(al_head(al_head(forms)), al_sym("def")) ||
        al_eq(al_head(al_head(forms)), al_sym("def-"))) &&
      xal_mv_expanded_top_p(al_tail(forms))));
}

/// Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil.
// local
[[nodiscard]] AlVal xal_mv_candidate(auto f) {
  if (al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    (xal_proper_list_len(f) == int64_t{6}) &&
    (al_eq(al_head(f), al_sym("def")) || al_eq(al_head(f), al_sym("def-"))) &&
    al_is_sym(al_nth(int64_t{1}, f)) &&
    (!(al_is_null(al_nth(int64_t{1}, f)))) &&
    al_equal(xal_mv_nm(al_nth(int64_t{3}, f)), "->")) {
    const auto tys = xal_mv_ret_types(al_nth(int64_t{4}, f));
    if (al_is_null(tys)) {
      return nullptr;
    } else {
      return al_cons(al_nth(int64_t{1}, f), tys);
    }
  } else {
    return nullptr;
  }
}

/// Counts the top-level definitions of each lowercased name.
// local
[[nodiscard]] AlVal xal_mv_def_counts(auto forms, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto nm = xal_roots_def_name(al_head(forms));
    return xal_mv_def_counts(
      al_tail(forms),
      al_if(al_is_null(nm), [&]() { return acc; }, [&]() { return xal_mv_hit(acc, nm); })
    );
  }
}

/// Initial candidate map: lowercased name -> component types, for names defined exactly once.
// local
[[nodiscard]] AlVal xal_mv_candidates(auto forms, auto defs, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto c = xal_mv_candidate(al_head(forms));
    return xal_mv_candidates(
      al_tail(forms),
      defs,
      al_if(((!al_is_null(c)) && (al_map_get_or(defs, xal_mv_nm(al_head(c)), int64_t{0}) == int64_t{1})), [&]() { return al_put(acc, xal_mv_nm(al_head(c)), al_tail(c)); }, [&]() { return acc; })
    );
  }
}

/// Whether symbol x names a member of the candidate map s.
// local
[[nodiscard]] AlVal xal_mv_mem(auto s, auto x) {
  return (al_is_sym(x) && (!al_is_null(x)) && al_has(s, xal_mv_nm(x)));
}

/// Body forms of a let-like form after its header (or nil when malformed).
// local
[[nodiscard]] AlVal xal_mv_tail_of(auto e, auto skip) {
  if (al_truthy(xal_proper_list_p(e)) && (xal_proper_list_len(e) > skip)) {
    return xal_mv_drop(skip, e);
  } else {
    return nullptr;
  }
}

/// Drops the first n elements of a list.
// local
[[nodiscard]] AlVal xal_mv_drop(auto n, auto xs) {
  if ((n <= int64_t{0}) || (!al_is_pair(xs))) {
    return xs;
  } else {
    return xal_mv_drop(al_fx_sub(n, int64_t{1}), al_tail(xs));
  }
}

/// Last element of a non-empty list.
// local
[[nodiscard]] AlVal xal_mv_last(auto xs) {
  if (al_is_pair(al_tail(xs))) {
    return xal_mv_last(al_tail(xs));
  } else {
    return al_head(xs);
  }
}

/// True when e, in tail position of a boxed definition with types tys, always yields the n boxed values.
// local
[[nodiscard]] AlVal xal_mv_tail_ok(auto e, auto s, auto tys) {
  if (!(al_is_pair(e) && al_truthy(xal_proper_list_p(e)))) {
    return nullptr;
  } else {
    const auto h = xal_mv_nm(al_head(e));
    if (al_equal(h, "values")) {
      return (xal_proper_list_len(al_tail(e)) == xal_proper_list_len(tys));
    } else if (al_truthy(xal_mv_mem(s, al_head(e)))) {
      return al_equal(al_get(s, xal_mv_nm(al_head(e))), tys);
    } else if (al_equal(h, "if")) {
      return al_and(
        (xal_proper_list_len(e) == int64_t{4}),
        [&]() -> AlVal {
          return al_and(
            xal_mv_tail_ok(al_nth(int64_t{2}, e), s, tys),
            [&]() -> AlVal {
              return xal_mv_tail_ok(al_nth(int64_t{3}, e), s, tys);
            }
          );
        }
      );
    } else if (al_equal(h, "cond")) {
      return xal_mv_cond_ok(al_tail(e), s, tys);
    } else if (al_equal(h, "let") || al_equal(h, "let*")) {
      return xal_mv_last_ok(xal_mv_tail_of(e, int64_t{2}), s, tys);
    } else if (al_equal(h, "bind") || al_equal(h, "mv-let")) {
      return xal_mv_last_ok(xal_mv_tail_of(e, int64_t{3}), s, tys);
    } else if (al_equal(h, "progn")) {
      return xal_mv_last_ok(al_tail(e), s, tys);
    } else {
      return nullptr;
    }
  }
}

/// The last form of a non-empty body is tail-ok.
// local
[[nodiscard]] AlVal xal_mv_last_ok(auto body, auto s, auto tys) {
  return al_and(
    al_is_pair(body),
    [&]() -> AlVal {
      return xal_mv_tail_ok(xal_mv_last(body), s, tys);
    }
  );
}

/// Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default.
// local
[[nodiscard]] AlVal xal_mv_cond_ok(auto cls, auto s, auto tys) {
  if (!al_is_pair(cls)) {
    return nullptr;
  } else if (!(al_is_pair(al_head(cls)) &&
    al_truthy(xal_proper_list_p(al_head(cls))) &&
    al_is_pair(al_tail(al_head(cls))))) {
    return nullptr;
  } else if (!(al_truthy(xal_mv_last_ok(al_tail(al_head(cls)), s, tys)))) {
    return nullptr;
  } else if (al_is_null(al_tail(cls))) {
    return (al_eq(al_head(al_head(cls)), true) || al_equal(xal_mv_nm(al_head(al_head(cls))), "else"));
  } else {
    return xal_mv_cond_ok(al_tail(cls), s, tys);
  }
}

/// Adds one recognized use of name x to the counter map.
// local
[[nodiscard]] AlVal xal_mv_hit(auto acc, auto x) {
  const auto k = xal_mv_nm(x);
  return al_put(acc, k, al_fx_add(int64_t{1}, al_map_get_or(acc, k, int64_t{0})));
}

/// Walks a list of forms in non-tail position.
// local
[[nodiscard]] AlVal xal_mv_walk_all(auto es, auto s, auto own, auto acc) {
  if (!al_is_pair(es)) {
    return acc;
  } else {
    return xal_mv_walk_all(al_tail(es), s, own, xal_mv_walk(al_head(es), s, own, nullptr, acc));
  }
}

/// Walks a body: every form but the last in non-tail position, the last with the given tail flag.
// local
[[nodiscard]] AlVal xal_mv_walk_body(auto es, auto s, auto own, auto tail, auto acc) {
  if (!al_is_pair(es)) {
    return acc;
  } else if (al_is_null(al_tail(es))) {
    return xal_mv_walk(al_head(es), s, own, tail, acc);
  } else {
    return xal_mv_walk_body(
      al_tail(es),
      s,
      own,
      tail,
      xal_mv_walk(al_head(es), s, own, nullptr, acc)
    );
  }
}

/// Walks the values of a let header in non-tail position.
// local
[[nodiscard]] AlVal xal_mv_walk_binds(auto bs, auto s, auto own, auto acc) {
  if (!al_is_pair(bs)) {
    return acc;
  } else {
    return xal_mv_walk_binds(
      al_tail(bs),
      s,
      own,
      al_if((al_is_pair(al_head(bs)) && al_is_pair(al_tail(al_head(bs)))), [&]() { return xal_mv_walk(al_head(al_tail(al_head(bs))), s, own, nullptr, acc); }, [&]() { return acc; })
    );
  }
}

/// Walks cond clauses: tests in non-tail position, clause bodies with the tail flag.
// local
[[nodiscard]] AlVal xal_mv_walk_cond(auto cls, auto s, auto own, auto tail, auto acc) {
  if (!al_is_pair(cls)) {
    return acc;
  } else {
    return xal_mv_walk_cond(
      al_tail(cls),
      s,
      own,
      tail,
      [&]() -> AlVal {
        if (al_is_pair(al_head(cls))) {
          return xal_mv_walk_body(
            al_tail(al_head(cls)),
            s,
            own,
            tail,
            xal_mv_walk(al_head(al_head(cls)), s, own, nullptr, acc)
          );
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Only typed scalar binders are within the fixnum boxing bridge.
// local
[[nodiscard]] bool xal_mv_i64_binders_p(auto bs) {
  return (al_is_null(bs) ||
    al_truthy([&]() -> AlVal {
      const auto b = al_head(bs);
      return (al_is_pair(b) &&
        al_is_sym(al_head(b)) &&
        (!al_is_null(al_head(b))) &&
        al_equal(al_tail(b), sexp(al_sym("i64"))) &&
        xal_mv_i64_binders_p(al_tail(bs)));
    }()));
}

/// A direct bind with an i64 binder for each boxed result, preserving its original annotation.
// local
[[nodiscard]] AlVal xal_mv_boxed_bind_p(auto e, auto s) {
  return al_and(
    xal_proper_list_p(e),
    [&]() -> AlVal {
      return al_and(
        (xal_proper_list_len(e) >= int64_t{4}),
        [&]() -> AlVal {
          return al_and(
            (al_eq(al_head(e), al_sym("bind")) || al_eq(al_head(e), al_sym("mv-let"))),
            [&]() -> AlVal {
              return al_and(
                xal_proper_list_p(al_nth(int64_t{1}, e)),
                [&]() -> AlVal {
                  return al_and(
                    xal_mv_i64_binders_p(al_nth(int64_t{1}, e)),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_pair(al_nth(int64_t{2}, e)),
                        [&]() -> AlVal {
                          return al_and(
                            xal_proper_list_p(al_nth(int64_t{2}, e)),
                            [&]() -> AlVal {
                              return al_and(
                                xal_mv_mem(s, al_head(al_nth(int64_t{2}, e))),
                                [&]() -> AlVal {
                                  return (xal_proper_list_len(al_nth(int64_t{1}, e)) == xal_proper_list_len(al_get(s, xal_mv_nm(al_head(al_nth(int64_t{2}, e))))));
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

/// Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil).
// local
[[nodiscard]] AlVal xal_mv_walk(auto e, auto s, auto own, auto tail, auto acc) {
  if (!al_is_pair(e)) {
    return acc;
  } else {
    const auto h = al_head(e);
    if (al_eq(h, al_sym("quote"))) {
      return acc;
    } else if (!al_truthy(xal_proper_list_p(e))) {
      return xal_mv_walk_all(al_list(al_head(e), al_tail(e)), s, own, acc);
    } else if (al_truthy(xal_mv_boxed_bind_p(e, s))) {
      return xal_mv_walk_body(
        xal_mv_drop(int64_t{3}, e),
        s,
        own,
        tail,
        xal_mv_walk_all(
          al_tail(al_nth(int64_t{2}, e)),
          s,
          own,
          xal_mv_hit(acc, al_head(al_nth(int64_t{2}, e)))
        )
      );
    } else if ((al_eq(h, al_sym("bind")) || al_eq(h, al_sym("mv-let"))) &&
      (xal_proper_list_len(e) >= int64_t{4})) {
      return xal_mv_walk_body(
        xal_mv_drop(int64_t{3}, e),
        s,
        own,
        tail,
        xal_mv_walk(al_nth(int64_t{2}, e), s, own, nullptr, acc)
      );
    } else if ((al_eq(h, al_sym("let")) || al_eq(h, al_sym("let*"))) &&
      (xal_proper_list_len(e) >= int64_t{3})) {
      return xal_mv_walk_body(
        xal_mv_drop(int64_t{2}, e),
        s,
        own,
        tail,
        xal_mv_walk_binds(al_nth(int64_t{1}, e), s, own, acc)
      );
    } else if (al_eq(h, al_sym("if")) && (xal_proper_list_len(e) == int64_t{4})) {
      return xal_mv_walk(
        al_nth(int64_t{3}, e),
        s,
        own,
        tail,
        xal_mv_walk(
          al_nth(int64_t{2}, e),
          s,
          own,
          tail,
          xal_mv_walk(al_nth(int64_t{1}, e), s, own, nullptr, acc)
        )
      );
    } else if (al_eq(h, al_sym("cond"))) {
      return xal_mv_walk_cond(al_tail(e), s, own, tail, acc);
    } else if (al_eq(h, al_sym("progn"))) {
      return xal_mv_walk_body(al_tail(e), s, own, tail, acc);
    } else if (al_truthy(tail) &&
      (!al_is_null(own)) &&
      al_truthy(xal_mv_mem(s, h)) &&
      al_equal(al_get(s, xal_mv_nm(h)), own)) {
      return xal_mv_walk_all(al_tail(e), s, own, xal_mv_hit(acc, h));
    } else if (al_is_sym(h)) {
      return xal_mv_walk_all(al_tail(e), s, own, acc);
    } else {
      return xal_mv_walk_all(e, s, own, acc);
    }
  }
}

/// Counts recognized uses across all top-level definitions; the walk only enters the body of a definition.
// local
[[nodiscard]] AlVal xal_mv_walk_forms(auto forms, auto s, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    const auto c = xal_mv_candidate(f);
    const auto own = al_if(((!al_is_null(c)) && al_truthy(xal_mv_mem(s, al_head(c)))), [&]() { return al_tail(c); }, [&]() { return nullptr; });
    const auto acc2 = [&]() -> AlVal {
      if (al_is_pair(f) && al_truthy(xal_proper_list_p(f)) && (!al_is_null(xal_roots_def_name(f)))) {
        if (al_is_null(own)) {
          return xal_mv_walk_all(al_tail(al_tail(f)), s, nullptr, acc);
        } else {
          return xal_mv_walk(al_nth(int64_t{5}, f), s, own, true, acc);
        }
      } else {
        return xal_mv_walk_all(al_list(f), s, nullptr, acc);
      }
    }();
    return xal_mv_walk_forms(al_tail(forms), s, acc2);
  }
}

/// Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use.
// local
[[nodiscard]] AlVal xal_mv_keep(auto forms, auto s, auto counts, auto hits, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto c = xal_mv_candidate(al_head(forms));
    const auto k = al_if(al_is_null(c), [&]() { return ""; }, [&]() { return xal_mv_nm(al_head(c)); });
    const auto ok = al_and(
      (!al_is_null(c)),
      [&]() -> AlVal {
        return al_and(
          al_has(s, k),
          [&]() -> AlVal {
            return al_and(
              xal_mv_tail_ok(al_nth(int64_t{5}, al_head(forms)), s, al_tail(c)),
              [&]() -> AlVal {
                return (al_map_get_or(counts, k, int64_t{0}) == al_fx_add(int64_t{1}, al_map_get_or(hits, k, int64_t{0})));
              }
            );
          }
        );
      }
    );
    return xal_mv_keep(
      al_tail(forms),
      s,
      counts,
      hits,
      al_if(al_truthy(ok), [&]() { return al_put(acc, k, al_tail(c)); }, [&]() { return acc; })
    );
  }
}

/// Shrinks the candidate set to its greatest fixed point.
// local
[[nodiscard]] AlVal xal_mv_fix(auto forms, auto s, auto counts) {
  const auto s2 = xal_mv_keep(forms, s, counts, xal_mv_walk_forms(forms, s, AlMap{}), AlMap{});
  if (al_len(al_map_keys(s2)) == al_len(al_map_keys(s))) {
    return s;
  } else {
    return xal_mv_fix(forms, s2, counts);
  }
}

/// Assigns one struct index per distinct component type list in source order: list of (types . index).
// local
[[nodiscard]] AlVal xal_mv_structs(auto forms, auto s, auto acc) {
  if (al_is_null(forms)) {
    return al_reverse(acc);
  } else {
    const auto c = xal_mv_candidate(al_head(forms));
    const auto tys = al_if(((!al_is_null(c)) && al_truthy(xal_mv_mem(s, al_head(c)))), [&]() { return al_tail(c); }, [&]() { return nullptr; });
    return xal_mv_structs(
      al_tail(forms),
      s,
      al_if((al_is_null(tys) || (!(al_is_null(xal_mv_assoc(tys, acc))))), [&]() { return acc; }, [&]() { return al_cons(al_cons(tys, al_fx_add(int64_t{1}, al_len(acc))), acc); })
    );
  }
}

/// Struct index of a component type list.
// local
[[nodiscard]] AlVal xal_mv_assoc(auto tys, auto tab) {
  if (al_is_null(tab)) {
    return nullptr;
  } else if (al_equal(al_head(al_head(tab)), tys)) {
    return al_tail(al_head(tab));
  } else {
    return xal_mv_assoc(tys, al_tail(tab));
  }
}

/// Generated symbols: struct name, constructor, accessor and the depth-indexed temporary.
// local
[[nodiscard]] AlVal xal_mv_sname(auto k) {
  return al_sym(al_cat("XalMv", al_str(k)));
}

// local
[[nodiscard]] AlVal xal_mv_make(auto k) {
  return al_sym(al_cat("make-xalmv", al_str(k)));
}

// local
[[nodiscard]] AlVal xal_mv_acc(auto k, auto i) {
  return al_sym(al_cat("xalmv", al_str(k), "-v", al_str(i)));
}

// local
[[nodiscard]] AlVal xal_mv_tmp(auto d) {
  return al_sym(al_cat("xal-mv-t", al_str(d)));
}

/// `(struct XalMvK (v0 T1) ...)` declarations for the struct table.
// local
[[nodiscard]] AlVal xal_mv_struct_forms(auto tab, auto acc) {
  if (al_is_null(tab)) {
    return al_reverse(acc);
  } else {
    return xal_mv_struct_forms(
      al_tail(tab),
      al_cons(al_cons(al_sym("struct"), al_cons(xal_mv_sname(al_tail(al_head(tab))), xal_mv_fields(al_head(al_head(tab)), int64_t{0}, nullptr))), acc)
    );
  }
}

/// Field list `(v0 T1) (v1 T2) ...`.
// local
[[nodiscard]] AlVal xal_mv_fields(auto tys, auto i, auto acc) {
  if (al_is_null(tys)) {
    return al_reverse(acc);
  } else {
    return xal_mv_fields(
      al_tail(tys),
      al_fx_add(i, int64_t{1}),
      al_cons(al_list(al_sym(al_cat("v", al_str(i))), al_head(tys)), acc)
    );
  }
}

/// Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation.
// local
[[nodiscard]] AlVal xal_mv_acc_binds(auto bs, auto k, auto i, auto tmp, auto acc) {
  if (al_is_null(bs)) {
    return al_reverse(acc);
  } else {
    return xal_mv_acc_binds(
      al_tail(bs),
      k,
      al_fx_add(i, int64_t{1}),
      tmp,
      al_cons(al_list(al_head(bs), al_list(xal_mv_acc(k, i), tmp)), acc)
    );
  }
}

/// Rewrites a list of forms in non-tail position.
// local
[[nodiscard]] AlVal xal_mv_rw_all(auto es, auto ctx, auto d) {
  if (!al_is_pair(es)) {
    return es;
  } else {
    return al_cons(xal_mv_rw(al_head(es), ctx, nullptr, d), xal_mv_rw_all(al_tail(es), ctx, d));
  }
}

/// Rewrites a body: the last form keeps the tail flag.
// local
[[nodiscard]] AlVal xal_mv_rw_body(auto es, auto ctx, auto tail, auto d) {
  if (!al_is_pair(es)) {
    return es;
  } else if (al_is_null(al_tail(es))) {
    return al_list(xal_mv_rw(al_head(es), ctx, tail, d));
  } else {
    return al_cons(xal_mv_rw(al_head(es), ctx, nullptr, d), xal_mv_rw_body(al_tail(es), ctx, tail, d));
  }
}

/// Rewrites the values of a let header.
// local
[[nodiscard]] AlVal xal_mv_rw_binds(auto bs, auto ctx, auto d) {
  if (!al_is_pair(bs)) {
    return bs;
  } else {
    return al_cons(al_if((al_is_pair(al_head(bs)) && al_is_pair(al_tail(al_head(bs)))), [&]() { return al_list(al_head(al_head(bs)), xal_mv_rw(al_head(al_tail(al_head(bs))), ctx, nullptr, d)); }, [&]() { return al_head(bs); }), xal_mv_rw_binds(al_tail(bs), ctx, d));
  }
}

/// Rewrites cond clauses.
// local
[[nodiscard]] AlVal xal_mv_rw_cond(auto cls, auto ctx, auto tail, auto d) {
  if (!al_is_pair(cls)) {
    return cls;
  } else {
    return al_cons(al_if(al_is_pair(al_head(cls)), [&]() { return al_cons(xal_mv_rw(al_head(al_head(cls)), ctx, nullptr, d), xal_mv_rw_body(al_tail(al_head(cls)), ctx, tail, d)); }, [&]() { return al_head(cls); }), xal_mv_rw_cond(al_tail(cls), ctx, tail, d));
  }
}

/// Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`.
// local
[[nodiscard]] AlVal xal_mv_rw_bind(auto e, auto ctx, auto tail, auto d) {
  const auto s = al_at_c<0>(ctx);
  const auto k = xal_mv_assoc(al_get(s, xal_mv_nm(al_head(al_nth(int64_t{2}, e)))), al_at_c<1>(ctx));
  const auto tmp = xal_mv_tmp(d);
  const auto call = al_cons(al_head(al_nth(int64_t{2}, e)), xal_mv_rw_all(al_tail(al_nth(int64_t{2}, e)), ctx, d));
  return al_list(
    al_sym("let"),
    al_list(al_list(al_list(tmp, xal_mv_sname(k)), call)),
    al_cons(al_sym("let*"), al_cons(xal_mv_acc_binds(al_nth(int64_t{1}, e), k, int64_t{0}, tmp, nullptr), xal_mv_rw_body(xal_mv_drop(int64_t{3}, e), ctx, tail, al_fx_add(d, int64_t{1}))))
  );
}

/// Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position.
// local
[[nodiscard]] AlVal xal_mv_rw(auto e, auto ctx, auto tail, auto d) {
  if (!(al_is_pair(e) && al_truthy(xal_proper_list_p(e)))) {
    return e;
  } else {
    const auto h = al_head(e);
    if (al_eq(h, al_sym("quote"))) {
      return e;
    } else if (al_truthy(xal_mv_boxed_bind_p(e, al_at_c<0>(ctx)))) {
      return xal_mv_rw_bind(e, ctx, tail, d);
    } else if ((al_eq(h, al_sym("bind")) || al_eq(h, al_sym("mv-let"))) &&
      (xal_proper_list_len(e) >= int64_t{4})) {
      return al_cons(h, al_cons(al_nth(int64_t{1}, e), al_cons(xal_mv_rw(al_nth(int64_t{2}, e), ctx, nullptr, d), xal_mv_rw_body(xal_mv_drop(int64_t{3}, e), ctx, tail, d))));
    } else if ((al_eq(h, al_sym("let")) || al_eq(h, al_sym("let*"))) &&
      (xal_proper_list_len(e) >= int64_t{3})) {
      return al_cons(h, al_cons(xal_mv_rw_binds(al_nth(int64_t{1}, e), ctx, d), xal_mv_rw_body(xal_mv_drop(int64_t{2}, e), ctx, tail, d)));
    } else if (al_eq(h, al_sym("if")) && (xal_proper_list_len(e) == int64_t{4})) {
      return al_list(
        al_sym("if"),
        xal_mv_rw(al_nth(int64_t{1}, e), ctx, nullptr, d),
        xal_mv_rw(al_nth(int64_t{2}, e), ctx, tail, d),
        xal_mv_rw(al_nth(int64_t{3}, e), ctx, tail, d)
      );
    } else if (al_eq(h, al_sym("cond"))) {
      return al_cons(al_sym("cond"), xal_mv_rw_cond(al_tail(e), ctx, tail, d));
    } else if (al_eq(h, al_sym("progn"))) {
      return al_cons(al_sym("progn"), xal_mv_rw_body(al_tail(e), ctx, tail, d));
    } else if (al_truthy(tail) && (!al_is_null(al_at_c<2>(ctx))) && al_equal(xal_mv_nm(h), "values")) {
      return al_cons(xal_mv_make(al_at_c<2>(ctx)), xal_mv_rw_all(al_tail(e), ctx, d));
    } else if (al_is_sym(h)) {
      return al_cons(h, xal_mv_rw_all(al_tail(e), ctx, d));
    } else {
      return xal_mv_rw_all(e, ctx, d);
    }
  }
}

/// Rewrites one top-level form: boxed definitions get the struct return type and boxed tails.
// local
[[nodiscard]] AlVal xal_mv_rw_form(auto f, auto s, auto tab) {
  const auto c = xal_mv_candidate(f);
  const auto k = al_if(((!al_is_null(c)) && al_truthy(xal_mv_mem(s, al_head(c)))), [&]() { return xal_mv_assoc(al_tail(c), tab); }, [&]() { return nullptr; });
  if (!al_is_null(k)) {
    return al_list(
      al_nth(int64_t{0}, f),
      al_nth(int64_t{1}, f),
      al_nth(int64_t{2}, f),
      al_nth(int64_t{3}, f),
      xal_mv_sname(k),
      xal_mv_rw(al_nth(int64_t{5}, f), std::vector<AlVal>{s, tab, k}, true, int64_t{0})
    );
  } else if (al_is_pair(f) && al_truthy(xal_proper_list_p(f)) && (!al_is_null(xal_roots_def_name(f)))) {
    return al_cons(al_head(f), al_cons(al_head(al_tail(f)), xal_mv_rw_all(al_tail(al_tail(f)), std::vector<AlVal>{s, tab, nullptr}, int64_t{0})));
  } else {
    return f;
  }
}

/// Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled.
[[nodiscard]] AlVal xal_mv_box_forms(auto forms) {
  if ((!al_truthy(xal_proper_list_p(forms))) ||
    (!xal_mv_expanded_top_p(forms)) ||
    xal_mv_any_reserved(al_list(forms))) {
    return forms;
  } else {
    const auto s0 = xal_mv_candidates(forms, xal_mv_def_counts(forms, AlMap{}), AlMap{});
    const auto s = al_if(al_list_empty(al_map_keys(s0)), [&]() { return s0; }, [&]() { return xal_mv_fix(forms, s0, xal_mv_count_syms(al_list(forms), AlMap{})); });
    if (al_list_empty(al_map_keys(s))) {
      return forms;
    } else {
      const auto tab = xal_mv_structs(forms, s, nullptr);
      return al_append(xal_mv_struct_forms(tab, nullptr), xal_list_map(
        [=](auto f) -> AlVal {
          return xal_mv_rw_form(f, s, tab);
        },
        forms
      ));
    }
  }
}

/// Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer.
// effects: !io
[[nodiscard]] bool xal_st_mv_boxing() {
  const auto producer = sexp(
    al_sym("def-"),
    al_sym("limb-pair"),
    sexp(sexp(al_sym("x"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("values"), al_sym("i64"), al_sym("i64")),
    sexp(al_sym("values"), al_sym("x"), sexp(al_sym("fx+"), al_sym("x"), int64_t{1}))
  );
  const auto tailer = sexp(
    al_sym("def-"),
    al_sym("limb-copy"),
    sexp(sexp(al_sym("x"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("values"), al_sym("i64"), al_sym("i64")),
    sexp(al_sym("limb-pair"), al_sym("x"))
  );
  const auto consumer = sexp(
    al_sym("def"),
    al_sym("limb-sum"),
    sexp(sexp(al_sym("x"), al_sym("i64"))),
    al_sym("->"),
    al_sym("i64"),
    sexp(
      al_sym("bind"),
      sexp(sexp(al_sym("a"), al_sym("i64")), sexp(al_sym("b"), al_sym("i64"))),
      sexp(al_sym("limb-copy"), al_sym("x")),
      sexp(al_sym("fx+"), al_sym("a"), al_sym("b"))
    )
  );
  const auto ok = al_list(producer, tailer, consumer);
  const auto scalar = al_list(
    producer,
    sexp(
      al_sym("def"),
      al_sym("limb-first"),
      sexp(sexp(al_sym("x"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      sexp(al_sym("limb-pair"), al_sym("x"))
    )
  );
  const auto shadow = al_list(
    producer,
    sexp(
      al_sym("def"),
      al_sym("limb-shadow"),
      sexp(sexp(al_sym("limb-pair"), al_sym("i64"))),
      al_sym("->"),
      al_sym("i64"),
      al_sym("limb-pair")
    )
  );
  const auto [yes, code, _n, _lines] = xal_translate_program_roots(ok, "BoxedLimbPair", nullptr, nullptr);
  const auto [bad, _msg, _n2, _lines2] = xal_translate_program_roots(scalar, "UnboxedLimbPair", nullptr, nullptr);
  const auto pass = al_and(
    yes,
    [&]() -> AlVal {
      return al_and(
        xal_str_contains_p(code, "structure Xalmv1 where"),
        [&]() -> AlVal {
          return ((!al_truthy(bad)) && al_equal(xal_mv_box_forms(shadow), shadow));
        }
      );
    }
  );
  (void)(al_print(al_cat((al_truthy(pass) ? "[PASS]" : "[FAIL]"), " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing")));
  return al_truthy(pass);
}

