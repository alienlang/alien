// [Alien pure view (cpp) | 24 fns, 0 structs | 0 effectful]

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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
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

namespace macros {

// export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*, let-result, let-some, do-with

[[nodiscard]] AlVal adt_let_success_arm(auto ctor, auto var, auto scrutinee, auto rest);

/// Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists.
// local
[[nodiscard]] AlVal proper_list_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs)) {
    return proper_list_p(al_tail(xs));
  } else {
    return nullptr;
  }
}

/// Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
/// compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
// local
[[nodiscard]] AlVal valid_sym_p(auto s) {
  if (al_is_null(al_is_sym(s)) || al_is_null(s) || al_eq(s, true)) {
    return nullptr;
  } else {
    const auto low = al_string_downcase(al_str(s));
    const auto n = al_len(low);
    if (n == int64_t{0}) {
      return nullptr;
    } else if (al_equal(low, "nil")) {
      return nullptr;
    } else if (al_equal(low, "t")) {
      return nullptr;
    } else if (al_at_c<0>(low) == int64_t{58}) {
      return nullptr;
    } else if (al_at_c<0>(low) == int64_t{33}) {
      return nullptr;
    } else if (al_equal(low, "&rest")) {
      return nullptr;
    } else if (al_equal(low, "quote")) {
      return nullptr;
    } else if (al_equal(low, "quasiquote")) {
      return nullptr;
    } else if (al_equal(low, "unquote")) {
      return nullptr;
    } else if (al_equal(low, "unquote-splicing")) {
      return nullptr;
    } else if (al_string_eq_at(low, int64_t{0}, "__xa_")) {
      return nullptr;
    } else if (al_string_eq_at(low, int64_t{0}, "__xam_")) {
      return nullptr;
    } else if (al_string_eq_at(low, int64_t{0}, "xa-std-")) {
      return nullptr;
    } else {
      return true;
    }
  }
}

/// Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
// local
[[nodiscard]] AlVal valid_binder_p(auto s) {
  return al_and(
    valid_sym_p(s),
    [&]() -> AlVal {
      return (al_string_find(al_str(s), "/", int64_t{0}) < int64_t{0});
    }
  );
}

/// Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal.
// local
[[nodiscard]] AlVal seq_body(auto body) {
  if (al_is_null(body)) {
    return nullptr;
  } else if (al_is_null(al_tail(body))) {
    return al_head(body);
  } else {
    return al_cons(al_sym("progn"), body);
  }
}

/// Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
// local
[[nodiscard]] AlVal check_binding_pair(auto bnd, auto who) {
  if (al_is_pair(bnd) &&
    al_is_pair(al_tail(bnd)) &&
    al_is_null(al_tail(al_tail(bnd))) &&
    al_truthy(valid_binder_p(al_head(bnd)))) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat(who, ": expected binding (var expr) with a valid variable symbol")));
  }
}

/// Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps.
// local
[[nodiscard]] AlVal valid_step_head_sym_p(auto s) {
  return valid_sym_p(s);
}

/// Inserts the threaded accumulator as the first argument of a bare symbol or call list step.
// local
[[nodiscard]] AlVal thread_step(auto acc, auto step, auto who) {
  if (al_is_sym(step)) {
    if (al_truthy(valid_step_head_sym_p(step))) {
      return al_list(step, acc);
    } else {
      throw std::runtime_error(al_str(al_cat(who, al_cat(": invalid step ", al_format_sexp(step)))));
    }
  } else if (al_is_pair(step) && al_truthy(proper_list_p(step))) {
    const auto hd = al_head(step);
    if (al_is_pair(hd) || al_truthy(valid_step_head_sym_p(hd))) {
      return al_cons(hd, al_cons(acc, al_tail(step)));
    } else {
      throw std::runtime_error(al_str(al_cat(who, al_cat(": invalid step head in ", al_format_sexp(step)))));
    }
  } else {
    throw std::runtime_error(al_str(al_cat(who, al_cat(": invalid step ", al_format_sexp(step)))));
  }
}

/// Left-folds threading steps via thread-step to build the nested expansion of ->.
// local
[[nodiscard]] AlVal thread_first_loop(auto acc, auto steps) {
  if (al_is_null(steps)) {
    return acc;
  } else {
    return thread_first_loop(thread_step(acc, al_head(steps), "->"), al_tail(steps));
  }
}

/// Prepends the reversed steps to the final target form in a single pass.
// local
[[nodiscard]] AlVal doto_body(auto rev, auto tail) {
  if (al_is_null(rev)) {
    return tail;
  } else {
    return doto_body(al_tail(rev), al_cons(al_head(rev), tail));
  }
}

/// Rewrites each doto step in source order, then builds the body ending in the shared target.
// local
[[nodiscard]] AlVal doto_steps(auto vsym, auto steps, auto acc) {
  if (al_is_null(steps)) {
    return doto_body(acc, al_list(vsym));
  } else {
    return doto_steps(
      vsym,
      al_tail(steps),
      al_cons(thread_step(vsym, al_head(steps), "doto"), acc)
    );
  }
}

/// Classifies each legacy result once, preserving the original error and evaluating each initializer once.
// local
[[nodiscard]] AlVal expand_let_ok(auto bnds, auto body, auto rgs, auto vgs, auto idx) {
  if (al_is_null(bnds)) {
    return seq_body(body);
  } else {
    const auto b = al_head(bnds);
    const auto rsym = al_sym(al_cat(al_str(rgs), "_", al_str(idx)));
    const auto rest = expand_let_ok(al_tail(bnds), body, rgs, vgs, (idx + int64_t{1}));
    return al_list(
      al_sym("let"),
      al_list(al_list(rsym, al_head(al_tail(b)))),
      al_list(
        al_sym("match"),
        rsym,
        al_list(
          al_list(
            al_sym("or"),
            al_list(al_sym("cons"), sexp(al_sym("quote"), al_sym("ok")), vgs),
            al_list(al_sym("cons"), true, vgs),
            al_list(al_sym("vec"), sexp(al_sym("quote"), al_sym("ok")), vgs)
          ),
          al_list(al_sym("let"), al_list(al_list(al_head(b), vgs)), rest)
        ),
        al_list(
          sexp(
            al_sym("or"),
            sexp(al_sym("cons"), sexp(al_sym("quote"), al_sym("err")), al_sym("_")),
            sexp(al_sym("cons"), nullptr, al_sym("_")),
            sexp(al_sym("vec"), sexp(al_sym("quote"), al_sym("err")), al_sym("_"))
          ),
          rsym
        ),
        al_list(
          al_sym("_"),
          al_quasiquote(sexp(al_sym("error"), "let-ok: expected ok/err result"))
        )
      )
    );
  }
}

/// Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
/// and returning the tested value directly when a clause has no body forms.
// local
[[nodiscard]] AlVal expand_cond_let(auto clauses, auto tgs, auto idx) {
  if (al_is_null(clauses)) {
    return nullptr;
  } else {
    const auto cl = al_head(clauses);
    const auto rem = al_tail(clauses);
    if (al_is_null(al_is_pair(cl)) || al_is_null(proper_list_p(cl))) {
      throw std::runtime_error(al_str(al_cat("cond-let: invalid clause ", al_format_sexp(cl))));
    } else if (al_is_sym(al_head(cl)) && al_equal(al_string_downcase(al_str(al_head(cl))), "else")) {
      if (!al_is_null(rem)) {
        throw std::runtime_error(al_str("cond-let: else clause must be last"));
      } else {
        return seq_body(al_tail(cl));
      }
    } else if (al_is_null(al_is_pair(al_tail(cl)))) {
      throw std::runtime_error(al_str(al_cat("cond-let: clause must be (var expr body...) or (else ...): ", al_format_sexp(cl))));
    } else {
      const auto var = al_head(cl);
      const auto expr = al_nth(int64_t{1}, cl);
      const auto body = al_tail(al_tail(cl));
      if (al_is_null(valid_binder_p(var))) {
        throw std::runtime_error(al_str(al_cat("cond-let: invalid binding variable ", al_format_sexp(var))));
      } else {
        const auto tsym = al_sym(al_cat(al_str(tgs), al_cat("_", al_str(idx))));
        const auto then_expr = al_if(al_is_null(body), [&]() { return tsym; }, [&]() { return al_list(al_sym("let"), al_list(al_list(var, tsym)), seq_body(body)); });
        const auto else_expr = expand_cond_let(rem, tgs, (idx + int64_t{1}));
        return al_list(
          al_sym("let"),
          al_list(al_list(tsym, expr)),
          al_list(al_sym("if"), tsym, then_expr, else_expr)
        );
      }
    }
  }
}

/// Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate.
// local
[[nodiscard]] AlVal expand_some_thread(auto x, auto forms, auto sgs, auto idx) {
  if (al_is_null(forms)) {
    return x;
  } else {
    const auto ssym = al_sym(al_cat(al_str(sgs), al_cat("_", al_str(idx))));
    const auto step_expr = thread_step(ssym, al_head(forms), "some->");
    const auto rest = al_tail(forms);
    const auto next_expr = al_if(al_is_null(rest), [&]() { return step_expr; }, [&]() { return expand_some_thread(step_expr, rest, sgs, (idx + int64_t{1})); });
    return al_list(
      al_sym("let"),
      al_list(al_list(ssym, x)),
      al_list(al_sym("if"), ssym, next_expr, nullptr)
    );
  }
}

/// Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol.
// local
[[nodiscard]] AlVal as_thread_bindings(auto name, auto forms) {
  if (al_is_null(forms)) {
    return nullptr;
  } else {
    return al_cons(al_list(name, al_head(forms)), as_thread_bindings(name, al_tail(forms)));
  }
}

/// Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts.
// local
[[nodiscard]] AlVal expand_cond_thread(auto acc, auto clauses, auto vgs, auto idx) {
  if (al_is_null(clauses)) {
    return acc;
  } else if (al_is_null(al_tail(clauses))) {
    throw std::runtime_error(al_str("cond->: expected an even number of test/form clauses"));
  } else {
    const auto test = al_head(clauses);
    const auto step = al_head(al_tail(clauses));
    const auto rest = al_tail(al_tail(clauses));
    const auto step_expr = thread_step(acc, step, "cond->");
    const auto branch = al_list(al_sym("if"), test, step_expr, acc);
    if (al_is_null(rest)) {
      return branch;
    } else {
      const auto vsym = al_sym(al_cat(al_str(vgs), al_cat("_", al_str(idx))));
      return al_list(
        al_sym("let"),
        al_list(al_list(vsym, branch)),
        expand_cond_thread(vsym, rest, vgs, (idx + int64_t{1}))
      );
    }
  }
}

/// Pre-validates every (var expr) entry in a binding list for a named macro before expansion.
// local
[[nodiscard]] AlVal check_bnds_for(auto bnds, auto who) {
  if (al_is_null(bnds)) {
    return true;
  } else {
    [[maybe_unused]] const auto _b = check_binding_pair(al_head(bnds), who);
    return check_bnds_for(al_tail(bnds), who);
  }
}

/// Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors.
// local
[[nodiscard]] AlVal valid_fn_sym_p(auto s) {
  if (al_is_null(valid_sym_p(s))) {
    return nullptr;
  } else {
    const auto low = al_string_downcase(al_str(s));
    return ((!(al_equal(low, "_"))) &&
      ((al_string_find(low, "|", int64_t{0}) >= int64_t{0}) ||
        (al_string_find("|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/do-with|", al_cat("|", al_cat(low, "|")), int64_t{0}) < int64_t{0})));
  }
}

/// Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
/// validating constructor symbols, proper-list bindings, and non-empty body.
// local
[[nodiscard]] AlVal parse_adt_let(auto arg1, auto rest, auto def_c1, auto def_c2, auto who) {
  const auto hc = (al_is_pair(arg1) &&
    al_is_sym(al_head(arg1)) &&
    al_is_pair(al_tail(arg1)) &&
    al_is_sym(al_nth(int64_t{1}, arg1)) &&
    al_is_null(al_tail(al_tail(arg1))));
  const auto c1 = al_if(al_truthy(hc), [&]() { return al_head(arg1); }, [&]() { return al_sym(def_c1); });
  const auto c2 = al_if(al_truthy(hc), [&]() { return al_nth(int64_t{1}, arg1); }, [&]() { return al_sym(def_c2); });
  const auto bnds = [&]() -> AlVal {
    if (al_truthy(hc)) {
      if (al_is_pair(rest)) {
        return al_head(rest);
      } else {
        throw std::runtime_error(al_str(al_cat(who, ": expected bindings and body")));
      }
    } else {
      return arg1;
    }
  }();
  const auto body = al_if(al_truthy(hc), [&]() { return al_tail(rest); }, [&]() { return rest; });
  if (al_truthy(hc) && (!(al_truthy(valid_fn_sym_p(c1)) && al_truthy(valid_fn_sym_p(c2))))) {
    throw std::runtime_error(al_str(al_cat(who, ": invalid constructor pair ", al_format_sexp(arg1))));
  } else if (al_truthy(hc) && al_equal(al_string_downcase(al_str(c1)), al_string_downcase(al_str(c2)))) {
    throw std::runtime_error(al_str(al_cat(who, ": constructor pair must be distinct ", al_format_sexp(arg1))));
  } else if (al_is_null(proper_list_p(bnds))) {
    throw std::runtime_error(al_str(al_cat(who, ": bindings must be a proper list")));
  } else if (al_is_null(proper_list_p(body))) {
    throw std::runtime_error(al_str(al_cat(who, ": body must be a proper list")));
  } else if (al_is_null(body)) {
    throw std::runtime_error(al_str(al_cat(who, ": expected body")));
  } else {
    [[maybe_unused]] const auto _ok = check_bnds_for(bnds, who);
    return al_list(c1, c2, bnds, body);
  }
}

/// Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor.
// local
[[nodiscard]] AlVal expand_let_result(auto bnds, auto body, auto rgs, auto idx, auto ok_ctor, auto err_ctor) {
  if (al_is_null(bnds)) {
    return seq_body(body);
  } else {
    const auto b = al_head(bnds);
    const auto var = al_head(b);
    const auto expr = al_nth(int64_t{1}, b);
    const auto rsym = al_sym(al_cat(al_str(rgs), al_cat("_", al_str(idx))));
    const auto rest = expand_let_result(al_tail(bnds), body, rgs, (idx + int64_t{1}), ok_ctor, err_ctor);
    return al_list(
      al_sym("let"),
      al_list(al_list(rsym, expr)),
      al_list(
        al_sym("match"),
        rsym,
        al_list(al_list(err_ctor, al_sym("_")), rsym),
        adt_let_success_arm(ok_ctor, var, rsym, rest)
      )
    );
  }
}

/// Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor.
// local
[[nodiscard]] AlVal expand_let_some(auto bnds, auto body, auto ogs, auto idx, auto some_ctor, auto none_ctor) {
  if (al_is_null(bnds)) {
    return seq_body(body);
  } else {
    const auto b = al_head(bnds);
    const auto var = al_head(b);
    const auto expr = al_nth(int64_t{1}, b);
    const auto osym = al_sym(al_cat(al_str(ogs), al_cat("_", al_str(idx))));
    const auto rest = expand_let_some(al_tail(bnds), body, ogs, (idx + int64_t{1}), some_ctor, none_ctor);
    return al_list(
      al_sym("let"),
      al_list(al_list(osym, expr)),
      al_list(
        al_sym("match"),
        osym,
        al_list(al_list(none_ctor), osym),
        adt_let_success_arm(some_ctor, var, osym, rest)
      )
    );
  }
}

/// Expands only the required short-circuit checks. A user binding can be the test itself because nil is
/// returned unconditionally on failure. A final body-less initializer is already the result.
// local
[[nodiscard]] AlVal expand_and_let(auto bnds, auto body) {
  if (al_is_null(bnds)) {
    if (al_is_null(body)) {
      return al_list(al_sym("quote"), true);
    } else {
      return seq_body(body);
    }
  } else {
    const auto b = al_head(bnds);
    const auto rem = al_tail(bnds);
    const auto var = al_head(b);
    if (al_is_null(rem) && al_is_null(body)) {
      return al_head(al_tail(b));
    } else {
      return al_list(
        al_sym("let"),
        al_list(b),
        al_list(al_sym("if"), var, expand_and_let(rem, body), nullptr)
      );
    }
  }
}

/// Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely.
// local
[[nodiscard]] AlVal do_with_shadowed_p(auto bf_low, auto bnds) {
  if (al_is_null(bnds) || al_is_null(al_tail(bnds))) {
    return nullptr;
  } else {
    return al_or(
      al_equal(al_string_downcase(al_str(al_head(al_head(bnds)))), bf_low),
      [&]() -> AlVal {
        return do_with_shadowed_p(bf_low, al_tail(bnds));
      }
    );
  }
}

/// Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards.
// local
[[nodiscard]] AlVal expand_do_with(auto bf, auto bnds, auto body, auto dgs, auto idx) {
  if (al_is_null(bnds)) {
    return seq_body(body);
  } else {
    const auto b = al_head(bnds);
    const auto var = al_head(b);
    const auto p = al_if(al_equal(al_str(var), "_"), [&]() { return al_sym(al_cat(al_str(dgs), al_cat("_", al_str(idx)))); }, [&]() { return var; });
    const auto k = al_list(
      al_sym("lambda"),
      al_list(p),
      expand_do_with(bf, al_tail(bnds), body, dgs, (idx + int64_t{1}))
    );
    return al_list(bf, al_nth(int64_t{1}, b), k);
  }
}

/// Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
// macro
[[nodiscard]] AlVal when(auto cond, const std::vector<AlVal>& body) {
  return al_list(al_sym("if"), cond, seq_body(body), nullptr);
}

/// Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
// macro
[[nodiscard]] AlVal unless(auto cond, const std::vector<AlVal>& body) {
  return al_list(al_sym("if"), cond, nullptr, seq_body(body));
}

/// Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
/// or evaluates the optional single else expression (default nil) otherwise.
// macro
[[nodiscard]] AlVal if_let(auto bnd, auto then, const std::vector<AlVal>& else_) {
  [[maybe_unused]] const auto _ok = check_binding_pair(bnd, "if-let");
  if (al_is_pair(else_) && al_is_pair(al_tail(else_))) {
    throw std::runtime_error(al_str("if-let: expected at most 1 else expression"));
  } else {
    const auto else_expr = al_if(al_list_empty(else_), [&]() { return nullptr; }, [&]() { return al_head(else_); });
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("val#"), al_unquote(al_nth(int64_t{1}, bnd)))),
      sexp(
        al_sym("if"),
        al_sym("val#"),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(al_head(bnd)), al_sym("val#"))),
          al_unquote(then)
        ),
        al_unquote(else_expr)
      )
    ));
  }
}

/// Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
// macro
[[nodiscard]] AlVal when_let(auto bnd, const std::vector<AlVal>& body) {
  [[maybe_unused]] const auto _ok = check_binding_pair(bnd, "when-let");
  const auto val = al_quasiquote(al_sym("val#"));
  const auto then = al_if(al_list_empty(body), [&]() { return nullptr; }, [&]() { return al_list(al_sym("let"), al_list(al_list(al_head(bnd), val)), seq_body(body)); });
  return al_list(
    al_sym("let"),
    al_list(al_list(val, al_head(al_tail(bnd)))),
    al_list(al_sym("if"), val, then, nullptr)
  );
}

/// Thread-first macro: pipes x as the first argument through each successive step form or symbol.
// macro
[[nodiscard]] AlVal _to_(auto x, const std::vector<AlVal>& steps) {
  return thread_first_loop(x, steps);
}

/// Evaluates expr once, threads it as the first argument into each step, and returns that original value.
// macro
[[nodiscard]] AlVal doto(auto expr, const std::vector<AlVal>& steps) {
  if (al_list_empty(steps)) {
    return expr;
  } else {
    const auto vs = al_quasiquote(al_sym("v#"));
    const auto forms = doto_steps(vs, steps, nullptr);
    return al_cons(al_sym("let"), al_cons(al_list(al_list(vs, expr)), forms));
  }
}

/// Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
// macro
[[nodiscard]] AlVal let_ok(auto bnds, const std::vector<AlVal>& body) {
  if (al_is_null(proper_list_p(bnds))) {
    throw std::runtime_error(al_str("let-ok: bindings must be a proper list"));
  } else {
    [[maybe_unused]] const auto _ok = check_bnds_for(bnds, "let-ok");
    return expand_let_ok(
      bnds,
      body,
      al_quasiquote(al_sym("r#")),
      al_quasiquote(al_sym("v#")),
      int64_t{0}
    );
  }
}

/// Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
// macro
[[nodiscard]] AlVal cond_let(const std::vector<AlVal>& clauses) {
  return expand_cond_let(clauses, al_quasiquote(al_sym("t#")), int64_t{0});
}

/// Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
// macro
[[nodiscard]] AlVal some_to_(auto x, const std::vector<AlVal>& forms) {
  if (al_is_null(proper_list_p(forms))) {
    throw std::runtime_error(al_str("some->: steps must be a proper list"));
  } else {
    return expand_some_thread(x, forms, al_quasiquote(al_sym("s#")), int64_t{0});
  }
}

/// Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
// macro
[[nodiscard]] AlVal as_to_(auto expr, auto name, const std::vector<AlVal>& forms) {
  if (al_is_null(valid_binder_p(name))) {
    throw std::runtime_error(al_str(al_cat("as->: invalid binding variable ", al_format_sexp(name))));
  } else if (al_is_null(proper_list_p(forms))) {
    throw std::runtime_error(al_str("as->: forms must be a proper list"));
  } else if (al_list_empty(forms)) {
    return expr;
  } else {
    return al_quasiquote(sexp(
      al_sym("let*"),
      sexp(
        sexp(al_unquote(name), al_unquote(expr)),
        al_unquote_splice(as_thread_bindings(name, forms))
      ),
      al_unquote(name)
    ));
  }
}

/// Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
// macro
[[nodiscard]] AlVal cond_to_(auto expr, const std::vector<AlVal>& clauses) {
  if (al_is_null(proper_list_p(clauses))) {
    throw std::runtime_error(al_str("cond->: clauses must be a proper list"));
  } else if (al_list_empty(clauses)) {
    return expr;
  } else {
    const auto vgs = al_quasiquote(al_sym("v#"));
    const auto v0 = al_sym(al_cat(al_str(vgs), "_0"));
    return al_list(
      al_sym("let"),
      al_list(al_list(v0, expr)),
      expand_cond_thread(v0, clauses, vgs, int64_t{1})
    );
  }
}

/// SRFI-2 style short-circuiting sequential let*.
/// Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
/// immediately without evaluating remaining bindings or body.
/// When all bindings are truthy:
///   - non-empty body -> evaluates (progn ,@body)
///   - empty body, non-empty bindings -> returns the last bound var's value
///   - empty bindings and empty body -> returns t
// macro
[[nodiscard]] AlVal and_let_star_(auto bindings, const std::vector<AlVal>& body) {
  if (al_is_null(proper_list_p(bindings))) {
    throw std::runtime_error(al_str("and-let*: bindings must be a proper list"));
  } else if (al_is_null(proper_list_p(body))) {
    throw std::runtime_error(al_str("and-let*: body must be a proper list"));
  } else {
    [[maybe_unused]] const auto _ok = check_bnds_for(bindings, "and-let*");
    return expand_and_let(bindings, body);
  }
}

/// Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
/// or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
// macro
[[nodiscard]] AlVal let_result(auto arg1, const std::vector<AlVal>& rest) {
  const auto p = parse_adt_let(arg1, rest, "result/Ok", "result/Err", "let-result");
  return expand_let_result(
    al_nth(int64_t{2}, p),
    al_nth(int64_t{3}, p),
    al_quasiquote(al_sym("r#")),
    int64_t{0},
    al_nth(int64_t{0}, p),
    al_nth(int64_t{1}, p)
  );
}

/// Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
/// or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
// macro
[[nodiscard]] AlVal let_some(auto arg1, const std::vector<AlVal>& rest) {
  const auto p = parse_adt_let(arg1, rest, "result/Some", "result/None", "let-some");
  return expand_let_some(
    al_nth(int64_t{2}, p),
    al_nth(int64_t{3}, p),
    al_quasiquote(al_sym("o#")),
    int64_t{0},
    al_nth(int64_t{0}, p),
    al_nth(int64_t{1}, p)
  );
}

/// Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
/// direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
// macro
[[nodiscard]] AlVal do_with(auto bind_fn, auto bindings, const std::vector<AlVal>& body) {
  if (!(al_truthy(valid_fn_sym_p(bind_fn)) ||
    (al_is_pair(bind_fn) && al_truthy(proper_list_p(bind_fn))))) {
    throw std::runtime_error(al_str(al_cat("do-with: invalid bind function ", al_format_sexp(bind_fn))));
  } else if (al_is_null(proper_list_p(bindings))) {
    throw std::runtime_error(al_str("do-with: bindings must be a proper list"));
  } else if (al_is_null(proper_list_p(body))) {
    throw std::runtime_error(al_str("do-with: body must be a proper list"));
  } else if (al_list_empty(body)) {
    throw std::runtime_error(al_str("do-with: expected body"));
  } else {
    [[maybe_unused]] const auto _bs = check_bnds_for(bindings, "do-with");
    if (al_is_null(bindings)) {
      return al_list(
        al_sym("let"),
        al_list(al_list(al_quasiquote(al_sym("bf#")), bind_fn)),
        seq_body(body)
      );
    } else if (al_is_sym(bind_fn) &&
      al_is_null(do_with_shadowed_p(al_string_downcase(al_str(bind_fn)), bindings))) {
      return expand_do_with(bind_fn, bindings, body, al_quasiquote(al_sym("d#")), int64_t{0});
    } else {
      const auto bfsym = al_quasiquote(al_sym("bf#"));
      return al_list(
        al_sym("let"),
        al_list(al_list(bfsym, bind_fn)),
        expand_do_with(bfsym, bindings, body, al_quasiquote(al_sym("d#")), int64_t{0})
      );
    }
  }
}

/// Emits the success arm, binding '_' lexically instead of treating it as a match wildcard.
// local
[[nodiscard]] AlVal adt_let_success_arm(auto ctor, auto var, auto scrutinee, auto rest) {
  if (al_eq(var, al_sym("_"))) {
    const auto payload = al_sym(al_cat(al_str(scrutinee), "_value"));
    return al_list(
      al_list(ctor, payload),
      al_list(al_sym("let"), al_list(al_list(var, payload)), rest)
    );
  } else {
    return al_list(al_list(ctor, var), rest);
  }
}

}  // namespace macros

