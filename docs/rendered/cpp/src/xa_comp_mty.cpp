// [Alien pure view (cpp) | 87 fns, 0 structs | 0 effectful]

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
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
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
template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_mty_nt_classes(auto n, auto st0);
[[nodiscard]] AlVal xa_mty_atoms_of(auto cs, auto i, auto acc);
[[nodiscard]] AlVal xa_mty_holes_p(auto stk, auto subst, auto n);
[[nodiscard]] AlVal xa_mty_field_types(auto fs, auto rem);
[[nodiscard]] AlVal xa_mty_str_may_p(auto tm, auto m, auto cls, auto cx);
[[nodiscard]] AlVal xa_mty_lacks_req_p(auto fs, auto fv);
[[nodiscard]] AlVal xa_mty_sing_clash_p(auto as, auto bs, auto subst);
[[nodiscard]] AlVal xa_mty_omits_req_p(auto rfs, auto fs);
[[nodiscard]] AlVal xa_mty_pat_key_clash_p(auto fs, auto fv, auto cx);
[[nodiscard]] AlVal xa_mty_err(auto cx, auto msg);
[[nodiscard]] AlVal xa_mty_sum_may_p(auto s, auto m, auto cls, auto cx);
[[nodiscard]] AlVal xa_mty_sum_covers_p(auto s, auto m, auto cls, auto cx);
[[nodiscard]] AlVal xa_mty_ty_covers_all_p(auto rawt, auto d, auto cx);
[[nodiscard]] AlVal xa_mty_covers_atoms_p(auto atoms, auto ms, auto tms, auto ex, auto cx);
[[nodiscard]] AlVal xa_mty_rec_covers_p(auto closed, auto fs, auto m, auto cls, auto cx);
[[nodiscard]] AlVal xa_mty_adm_loop(auto res, auto tms, auto term, auto ex, auto rawt, auto ms, auto st, auto cx);
[[nodiscard]] AlVal xa_mty_chk_rec_opt_only(auto fs, auto r, auto cx);
[[nodiscard]] AlVal xa_mty_drop_nil(auto ts, auto acc);
[[nodiscard]] AlVal xa_mty_join_raw(auto ts, auto dflt, auto dyn);
[[nodiscard]] AlVal xa_mty_same_adt_p(auto m, auto term, auto cx);
[[nodiscard]] AlVal xa_mty_open_adt(auto term, auto cx);
[[nodiscard]] AlVal xa_mty_no_eff_params_p(auto ps);
[[nodiscard]] AlVal xa_mty_nils(auto n, auto acc);

/// Marker spec heads the checker types itself.
[[nodiscard]] AlVal xa_mty_spec_p(auto q) {
  return al_and(
    al_is_pair(q),
    [&]() -> AlVal {
      return al_and(
        al_is_sym(al_head(q)),
        [&]() -> AlVal {
          return al_and(
            (!al_is_null(al_head(q))),
            [&]() -> AlVal {
              return xa_str_in(
                al_str(al_head(q)),
                "__xa_many",
                "__xa_mty",
                "__xa_msrc",
                "__xa_mexh",
                "__xa_nn",
                "__xa_mdflt",
                "__xa_mfld",
                "__xa_mchk"
              );
            }
          );
        }
      );
    }
  );
}

/// Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil.
[[nodiscard]] AlVal xa_mty_marker_spec(auto args) {
  if (al_is_pair(args) &&
    al_is_null(al_head(args)) &&
    al_is_pair(al_tail(args)) &&
    al_is_pair(al_tail(al_tail(args))) &&
    al_is_null(al_nth(int64_t{2}, args)) &&
    al_is_pair(al_tail(al_tail(al_tail(args)))) &&
    al_is_null(al_tail(al_tail(al_tail(al_tail(args)))))) {
    const auto q = al_nth(int64_t{3}, args);
    if (al_is_pair(q) &&
      al_equal(al_head(q), al_sym("quote")) &&
      al_is_pair(al_tail(q)) &&
      al_truthy(xa_mty_spec_p(al_nth(int64_t{1}, q)))) {
      return al_nth(int64_t{1}, q);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
/// default); the other markers wrap compiler reads the legacy pass leaves unknown.
[[nodiscard]] AlVal xa_mty_legacy_inner_p(auto args) {
  const auto spec = xa_mty_marker_spec(args);
  return al_and(
    al_is_pair(spec),
    [&]() -> AlVal {
      return xa_str_in(al_str(al_head(spec)), "__xa_mexh", "__xa_mdflt");
    }
  );
}

/// Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil.
[[nodiscard]] AlVal xa_mty_members_loop(auto stk, auto subst, auto acc) {
  if (al_is_null(stk)) {
    return al_reverse(acc);
  } else {
    const auto d = xa_gtyp_deref(al_head(stk), subst);
    const auto rem = al_tail(stk);
    if (al_is_pair(d) && al_equal(al_head(d), "?")) {
      return xa_mty_members_loop(al_cons(al_nth(int64_t{1}, d), al_cons("nil", rem)), subst, acc);
    } else if (al_is_pair(d) && al_equal(al_head(d), "or") && al_is_pair(al_nth(int64_t{1}, d))) {
      return xa_mty_members_loop(xa_append_fast(al_nth(int64_t{1}, d), rem), subst, acc);
    } else if (al_truthy(xa_gtyp_or_member_p(d, acc))) {
      return xa_mty_members_loop(rem, subst, acc);
    } else {
      return xa_mty_members_loop(rem, subst, al_cons(d, acc));
    }
  }
}

/// Members of type `t0`.
[[nodiscard]] AlVal xa_mty_members(auto t0, auto subst) {
  return xa_mty_members_loop(al_list(t0), subst, nullptr);
}

/// Nominal (struct or ADT) name a member denotes, else nil.
[[nodiscard]] AlVal xa_mty_nom(auto m) {
  if (al_is_str(m) && al_truthy(xa_typ_is_struct_p(m))) {
    return al_sub(m, int64_t{7}, al_len(m));
  } else if (al_is_pair(m) &&
    al_equal(al_head(m), "g") &&
    al_is_str(al_nth(int64_t{1}, m)) &&
    al_is_null(xa_gtrec_name_p(al_nth(int64_t{1}, m))) &&
    al_is_null(xa_str_in(
      al_nth(int64_t{1}, m),
      "vec",
      "list",
      "pvec",
      "map",
      "pair",
      "tuple",
      "pid",
      "future"
    ))) {
    return al_nth(int64_t{1}, m);
  } else {
    return nullptr;
  }
}

/// Variant classes `"D:<variant>"` of an ADT's raw variant list.
[[nodiscard]] AlVal xa_mty_var_classes(auto rawvars, auto acc) {
  if (al_is_null(rawvars)) {
    return al_reverse(acc);
  } else {
    const auto v = al_head(rawvars);
    return xa_mty_var_classes(
      al_tail(rawvars),
      al_cons(al_cat("D:", al_string_downcase(al_str(al_if(al_is_pair(v), [&]() { return al_head(v); }, [&]() { return v; })))), acc)
    );
  }
}

/// Classes of a nominal: one per variant for an ADT, `"S"` for a struct.
[[nodiscard]] AlVal xa_mty_nom_classes(auto nm, auto st0) {
  const auto tm = xa_sb_get_val(al_cat(" ?typmeta:", nm), st0);
  if (al_is_pair(tm) && al_truthy(al_nth(int64_t{3}, tm))) {
    return xa_mty_var_classes(al_nth(int64_t{2}, tm), nullptr);
  } else {
    return al_list("S");
  }
}

/// Classes a base-type string occupies.
[[nodiscard]] AlVal xa_mty_base_classes(auto m, auto st0) {
  if (al_truthy(xa_nt_code_p(m))) {
    return xa_mty_nt_classes(xa_nt_code_name(m), st0);
  } else if (al_truthy(xa_str_in(m, "i64", "fixnum"))) {
    return al_list("FIX");
  } else if (al_truthy(xa_str_in(m, "int", "integer"))) {
    return al_list("FIX", "BIG");
  } else if (al_truthy(xa_str_in(m, "num", "number"))) {
    return al_list("FIX", "BIG", "F64");
  } else if (al_equal(m, "f64")) {
    return al_list("F64");
  } else if (al_equal(m, "str")) {
    return al_list("STR");
  } else if (al_equal(m, "sym")) {
    return al_list("SYM", "T");
  } else if (al_truthy(xa_sym_lit_p(m))) {
    return al_list(al_cat("SYM:", xa_sym_lit_name(m)));
  } else if (al_equal(m, "bool")) {
    return al_list("T", "NIL");
  } else if (al_equal(m, "nil")) {
    return al_list("NIL");
  } else if (al_equal(m, "list")) {
    return al_list("NIL", "PAIR");
  } else if (al_equal(m, "pair")) {
    return al_list("PAIR");
  } else if (al_truthy(xa_str_in(m, "vec", "tuple"))) {
    return al_list("VEC");
  } else if (al_equal(m, "pvec")) {
    return al_list("PVEC");
  } else if (al_equal(m, "map")) {
    return al_list("MAP");
  } else if (al_truthy(xa_typ_is_struct_p(m))) {
    return xa_mty_nom_classes(al_sub(m, int64_t{7}, al_len(m)), st0);
  } else {
    return al_list(al_cat("K:", m));
  }
}

/// Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own).
[[nodiscard]] AlVal xa_mty_nt_classes(auto n, auto st0) {
  const auto c = xa_nte_name_code(n, st0);
  if (al_equal(c, int64_t{0})) {
    return al_list("ANY");
  } else if (al_equal(c, int64_t{1})) {
    return xa_mty_base_classes("i64", st0);
  } else if (al_is_str(c)) {
    return xa_mty_base_classes(c, st0);
  } else {
    return al_list("ANY");
  }
}

/// Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does.
[[nodiscard]] AlVal xa_mty_nt_may_p(auto n, auto m, auto cls, auto cx) {
  const auto c = xa_nte_name_code(n, al_nth(int64_t{1}, cx));
  if (al_equal(c, int64_t{0})) {
    return true;
  } else if (al_equal(c, int64_t{1})) {
    return xa_mty_str_may_p("i64", m, cls, cx);
  } else if (al_is_str(c)) {
    return xa_mty_str_may_p(c, m, cls, cx);
  } else {
    return true;
  }
}

/// Runtime classes of one member; unknown and parametric members are `"ANY"`.
[[nodiscard]] AlVal xa_mty_classes(auto m, auto st0) {
  if (al_is_null(m)) {
    return al_list("ANY");
  } else if (al_is_str(m)) {
    return xa_mty_base_classes(m, st0);
  } else if (al_is_pair(m) && al_equal(al_head(m), "g")) {
    const auto nm = al_nth(int64_t{1}, m);
    if (!(al_is_null(xa_nt_rep(nm, st0)))) {
      return xa_mty_nt_classes(nm, st0);
    } else if (al_truthy(xa_gtrec_name_p(nm))) {
      return al_list("R");
    } else if (al_equal(nm, "list")) {
      return al_list("NIL", "PAIR");
    } else if (al_equal(nm, "pair")) {
      return al_list("PAIR");
    } else if (al_truthy(xa_str_in(nm, "vec", "tuple"))) {
      return al_list("VEC");
    } else if (al_equal(nm, "pvec")) {
      return al_list("PVEC");
    } else if (al_equal(nm, "map")) {
      return al_list("MAP");
    } else if (al_truthy(xa_str_in(nm, "pid", "future"))) {
      return al_list(al_cat("K:", nm));
    } else {
      return xa_mty_nom_classes(nm, st0);
    }
  } else if (al_is_pair(m) && al_equal(al_head(m), "h")) {
    if (al_equal(al_nth(int64_t{1}, m), "vec")) {
      return al_list("VEC");
    } else {
      return al_list("NIL", "PAIR");
    }
  } else if (al_is_pair(m) && al_equal(al_head(m), "fn")) {
    return al_list("K:fn");
  } else {
    return al_list("ANY");
  }
}

/// Atoms `(index . class)` of members `ms`.
[[nodiscard]] AlVal xa_mty_atoms(auto ms, auto i, auto st0, auto acc) {
  if (al_is_null(ms)) {
    return al_reverse(acc);
  } else {
    return xa_mty_atoms(
      al_tail(ms),
      (i + int64_t{1}),
      st0,
      xa_mty_atoms_of(xa_mty_classes(al_head(ms), st0), i, acc)
    );
  }
}

/// Prepends one member's atoms.
[[nodiscard]] AlVal xa_mty_atoms_of(auto cs, auto i, auto acc) {
  if (al_is_null(cs)) {
    return acc;
  } else {
    return xa_mty_atoms_of(al_tail(cs), i, al_cons(al_cons(i, al_head(cs)), acc));
  }
}

/// True when an atom list holds an `"ANY"` atom.
[[nodiscard]] AlVal xa_mty_has_any_p(auto atoms) {
  if (al_is_null(atoms)) {
    return nullptr;
  } else if (al_equal(al_tail(al_head(atoms)), "ANY")) {
    return true;
  } else {
    return xa_mty_has_any_p(al_tail(atoms));
  }
}

/// True when string `s` starts with `pfx`.
[[nodiscard]] AlVal xa_mty_pfx_p(auto s, auto pfx) {
  return (al_is_str(s) && (al_len(s) >= al_len(pfx)) && al_string_eq_at(s, int64_t{0}, pfx));
}

/// Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
/// `(__xa_refined T)` because refinement aliases are erased to their base before this point.
[[nodiscard]] AlVal xa_mty_ty_term(auto rawt, auto cx) {
  if (al_equal(xa_mpat_hn(rawt), "__xa_refined")) {
    return al_cons(xa_gtyp_raw_eval(
      al_nth(int64_t{1}, rawt),
      al_nth(int64_t{2}, cx),
      al_nth(int64_t{1}, cx),
      nullptr
    ), true);
  } else {
    return al_cons(xa_gtyp_raw_eval(rawt, al_nth(int64_t{2}, cx), al_nth(int64_t{1}, cx), nullptr), nullptr);
  }
}

/// True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
/// member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
/// it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
[[nodiscard]] AlVal xa_mty_sub_p(auto m, auto tm, auto cx) {
  if (al_is_null(tm)) {
    return true;
  } else if (al_is_null(m)) {
    return nullptr;
  } else if (al_equal(m, tm)) {
    return true;
  } else if (al_truthy(xa_mty_holes_p(al_list(m), al_nth(int64_t{0}, cx), int64_t{0}))) {
    return nullptr;
  } else {
    return (!(al_is_null(al_head(xa_gtyp_unify_one(m, tm, al_nth(int64_t{3}, cx))))));
  }
}

/// True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
/// (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
[[nodiscard]] AlVal xa_mty_holes_p(auto stk, auto subst, auto n) {
  if (al_is_null(stk) || (n > int64_t{4096})) {
    return nullptr;
  } else {
    const auto d = xa_gtyp_deref(al_head(stk), subst);
    const auto rem = al_tail(stk);
    if (al_is_pair(d) &&
      al_truthy(xa_str_in(al_head(d), "g", "h")) &&
      al_is_pair(al_tail(d)) &&
      al_is_pair(al_tail(al_tail(d)))) {
      if (al_truthy(xa_mpat_member_equal_p(nullptr, al_nth(int64_t{2}, d)))) {
        return true;
      } else {
        return xa_mty_holes_p(xa_append_fast(al_nth(int64_t{2}, d), rem), subst, (n + int64_t{1}));
      }
    } else if (al_is_pair(d) && al_equal(al_head(d), "fn")) {
      if (al_truthy(xa_mpat_member_equal_p(nullptr, al_nth(int64_t{1}, d))) ||
        al_is_null(al_nth(int64_t{2}, d))) {
        return true;
      } else {
        return xa_mty_holes_p(
          al_cons(al_nth(int64_t{2}, d), xa_append_fast(al_nth(int64_t{1}, d), rem)),
          subst,
          (n + int64_t{1})
        );
      }
    } else if (al_is_pair(d) && al_truthy(xa_str_in(al_head(d), "?", "or"))) {
      return xa_mty_holes_p(xa_append_fast(xa_mty_members(d, subst), rem), subst, (n + int64_t{1}));
    } else if (al_is_pair(d) && al_equal(al_head(d), "uv")) {
      return true;
    } else if (al_is_str(d) &&
      al_truthy(xa_str_in(d, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future"))) {
      return true;
    } else {
      return xa_mty_holes_p(rem, subst, (n + int64_t{1}));
    }
  }
}

/// True when a type carries an effect claim of either polarity (what a runtime test cannot check).
[[nodiscard]] AlVal xa_mty_claim_p(auto t0, auto subst) {
  return al_or(
    xa_gtyp_eff_claim_pol_p(al_list(al_cons(t0, true)), subst, int64_t{0}),
    [&]() -> AlVal {
      return xa_gtyp_eff_claim_pol_p(al_list(al_cons(t0, nullptr)), subst, int64_t{0});
    }
  );
}

/// Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
/// `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
/// with exact fields; parameterized types and row-variable records are not.
[[nodiscard]] AlVal xa_mty_exact_loop(auto stk, auto cx) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto d = xa_gtyp_deref(al_head(stk), al_nth(int64_t{0}, cx));
    const auto rem = al_tail(stk);
    if (al_is_null(d)) {
      return xa_mty_exact_loop(rem, cx);
    } else if (al_is_pair(d) && (al_equal(al_head(d), "?") || al_equal(al_head(d), "or"))) {
      return xa_mty_exact_loop(xa_append_fast(xa_mty_members(d, al_nth(int64_t{0}, cx)), rem), cx);
    } else if (al_truthy(xa_nt_code_p(d))) {
      return nullptr;
    } else if (al_is_pair(d) &&
      al_equal(al_head(d), "g") &&
      (!(al_is_null(xa_nt_rep(al_nth(int64_t{1}, d), al_nth(int64_t{1}, cx)))))) {
      return nullptr;
    } else if (al_is_str(d)) {
      if (al_truthy(xa_typ_is_struct_p(d))) {
        const auto tm = xa_sb_get_val(
          al_cat(" ?typmeta:", al_sub(d, int64_t{7}, al_len(d))),
          al_nth(int64_t{1}, cx)
        );
        if (al_is_null(tm) || al_equal(al_nth(int64_t{0}, tm), int64_t{0})) {
          return xa_mty_exact_loop(rem, cx);
        } else {
          return nullptr;
        }
      } else {
        return xa_mty_exact_loop(rem, cx);
      }
    } else if (al_is_pair(d) &&
      al_equal(al_head(d), "g") &&
      al_truthy(xa_gtrec_name_p(al_nth(int64_t{1}, d)))) {
      const auto fv = xa_gtrec_flat(d, al_nth(int64_t{0}, cx));
      if (al_is_null(xa_gtrec_f_row(fv))) {
        return xa_mty_exact_loop(xa_mty_field_types(xa_gtrec_f_fields(fv), rem), cx);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Pushes the types of record fields onto a worklist.
[[nodiscard]] AlVal xa_mty_field_types(auto fs, auto rem) {
  if (al_is_null(fs)) {
    return rem;
  } else {
    return xa_mty_field_types(al_tail(fs), al_cons(al_nth(int64_t{2}, al_head(fs)), rem));
  }
}

/// Exactness of a pattern type term (claims make any type inexact).
[[nodiscard]] AlVal xa_mty_exact_p(auto tm, auto refined, auto cx) {
  return al_and(
    al_is_null(refined),
    [&]() -> AlVal {
      return al_and(
        al_is_null(xa_mty_claim_p(tm, al_nth(int64_t{0}, cx))),
        [&]() -> AlVal {
          return xa_mty_exact_loop(al_list(tm), cx);
        }
      );
    }
  );
}

/// Classes the plain-vector predicate `vecp` passes.
[[nodiscard]] AlVal xa_mty_vecp_cls_p(auto cls) {
  return al_or(
    al_equal(cls, "VEC"),
    [&]() -> AlVal {
      return al_or(
        al_equal(cls, "S"),
        [&]() -> AlVal {
          return al_or(al_equal(cls, "PVEC"), [&]() -> AlVal { return xa_mty_pfx_p(cls, "D:"); });
        }
      );
    }
  );
}

/// True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
/// forged nominal value may hide in it.
[[nodiscard]] AlVal xa_mty_vec_sym_p(auto m, auto subst) {
  if (al_is_str(m)) {
    return true;
  } else if (al_is_pair(m) && al_equal(al_head(m), "g") && al_is_pair(al_nth(int64_t{2}, m))) {
    const auto e = xa_gtyp_deref(al_head(al_nth(int64_t{2}, m)), subst);
    return al_or(
      al_is_null(e),
      [&]() -> AlVal {
        return al_or(
          xa_str_in(e, "sym", "i64", "fixnum", "int", "integer", "num", "number"),
          [&]() -> AlVal {
            return al_or(
              xa_sym_lit_p(e),
              [&]() -> AlVal {
                return al_and(
                  al_is_pair(e),
                  [&]() -> AlVal {
                    return xa_str_in(al_head(e), "or", "?", "tp", "uv");
                  }
                );
              }
            );
          }
        );
      }
    );
  } else {
    return true;
  }
}

/// Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries).
[[nodiscard]] AlVal xa_mty_nom_may_p(auto nm, auto m, auto cls, auto cx) {
  return al_or(
    al_and(
      al_equal(cls, "VEC"),
      [&]() -> AlVal {
        return xa_mty_vec_sym_p(m, al_nth(int64_t{0}, cx));
      }
    ),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_mty_nom(m), nm),
        [&]() -> AlVal {
          return al_or(al_equal(cls, "S"), [&]() -> AlVal { return xa_mty_pfx_p(cls, "D:"); });
        }
      );
    }
  );
}

/// Predicate inclusion for a base-type string member `tm` of a pattern type.
[[nodiscard]] AlVal xa_mty_str_may_p(auto tm, auto m, auto cls, auto cx) {
  if (al_truthy(xa_nt_code_p(tm))) {
    return xa_mty_nt_may_p(xa_nt_code_name(tm), m, cls, cx);
  } else if (al_truthy(xa_str_in(tm, "i64", "fixnum"))) {
    return al_equal(cls, "FIX");
  } else if (al_truthy(xa_str_in(tm, "int", "integer"))) {
    return xa_str_in(cls, "FIX", "BIG");
  } else if (al_truthy(xa_str_in(tm, "num", "number"))) {
    return xa_str_in(cls, "FIX", "BIG", "F64");
  } else if (al_equal(tm, "f64")) {
    return al_equal(cls, "F64");
  } else if (al_equal(tm, "str")) {
    return al_equal(cls, "STR");
  } else if (al_equal(tm, "sym")) {
    return al_or(
      al_equal(cls, "SYM"),
      [&]() -> AlVal {
        return al_or(al_equal(cls, "T"), [&]() -> AlVal { return xa_mty_pfx_p(cls, "SYM:"); });
      }
    );
  } else if (al_truthy(xa_sym_lit_p(tm))) {
    return (al_equal(cls, "SYM") || al_equal(cls, al_cat("SYM:", xa_sym_lit_name(tm))));
  } else if (al_equal(tm, "bool")) {
    return xa_str_in(cls, "T", "NIL");
  } else if (al_equal(tm, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(tm, "list")) {
    return xa_str_in(cls, "NIL", "PAIR");
  } else if (al_equal(tm, "pair")) {
    return al_equal(cls, "PAIR");
  } else if (al_truthy(xa_str_in(tm, "vec", "tuple"))) {
    return xa_mty_vecp_cls_p(cls);
  } else if (al_equal(tm, "pvec")) {
    return al_equal(cls, "PVEC");
  } else if (al_equal(tm, "map")) {
    return xa_str_in(cls, "MAP", "R");
  } else if (al_truthy(xa_typ_is_struct_p(tm))) {
    return xa_mty_nom_may_p(al_sub(tm, int64_t{7}, al_len(tm)), m, cls, cx);
  } else {
    return al_equal(cls, al_cat("K:", tm));
  }
}

/// True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
/// other requires, or a shared key carries two different singleton symbol types.
[[nodiscard]] AlVal xa_mty_recs_disjoint_p(auto tm, auto m, auto cx) {
  const auto a = xa_gtrec_flat(tm, al_nth(int64_t{0}, cx));
  const auto b = xa_gtrec_flat(m, al_nth(int64_t{0}, cx));
  return al_or(
    xa_mty_lacks_req_p(xa_gtrec_f_fields(a), b),
    [&]() -> AlVal {
      return al_or(
        xa_mty_lacks_req_p(xa_gtrec_f_fields(b), a),
        [&]() -> AlVal {
          return xa_mty_sing_clash_p(xa_gtrec_f_fields(a), xa_gtrec_f_fields(b), al_nth(int64_t{0}, cx));
        }
      );
    }
  );
}

/// True when closed record view `fv` lacks a key that field list `fs` requires.
[[nodiscard]] AlVal xa_mty_lacks_req_p(auto fs, auto fv) {
  if (al_truthy(xa_gtrec_f_open(fv))) {
    return nullptr;
  } else if (al_is_null(fs)) {
    return nullptr;
  } else if (al_truthy(al_nth(int64_t{1}, al_head(fs))) &&
    al_is_null(xa_gtrec_field(xa_gtrec_f_fields(fv), al_head(al_head(fs))))) {
    return true;
  } else {
    return xa_mty_lacks_req_p(al_tail(fs), fv);
  }
}

/// True when some key of `as` and `bs` has two different singleton symbol types.
[[nodiscard]] AlVal xa_mty_sing_clash_p(auto as, auto bs, auto subst) {
  if (al_is_null(as)) {
    return nullptr;
  } else {
    const auto f = al_head(as);
    const auto g = xa_gtrec_field(bs, al_head(f));
    const auto x = xa_gtyp_deref(al_nth(int64_t{2}, f), subst);
    const auto y = al_if(al_is_null(g), [&]() { return nullptr; }, [&]() { return xa_gtyp_deref(al_nth(int64_t{2}, g), subst); });
    if (al_truthy(xa_sym_lit_p(x)) && al_truthy(xa_sym_lit_p(y)) && (!(al_equal(x, y)))) {
      return true;
    } else {
      return xa_mty_sing_clash_p(al_tail(as), bs, subst);
    }
  }
}

/// Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`.
[[nodiscard]] AlVal xa_mty_tm_may_p(auto tm, auto m, auto cls, auto cx) {
  if (al_truthy(xa_trdyn_mty_opaque_p(tm, m))) {
    return xa_mty_err(
      cx,
      al_cat("dyn values are opaque; call a trait method of ", xa_trdyn_mty_trait(m))
    );
  } else if (al_is_null(tm)) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return true;
  } else if (al_is_str(tm)) {
    return xa_mty_str_may_p(tm, m, cls, cx);
  } else if (al_is_pair(tm) && al_equal(al_head(tm), "g")) {
    const auto nm = al_nth(int64_t{1}, tm);
    if (al_truthy(xa_gtrec_name_p(nm))) {
      return (al_equal(cls, "MAP") ||
        (al_equal(cls, "R") && al_is_null(xa_mty_recs_disjoint_p(tm, m, cx))));
    } else if (al_equal(nm, "list")) {
      return xa_str_in(cls, "NIL", "PAIR");
    } else if (al_equal(nm, "pair")) {
      return al_equal(cls, "PAIR");
    } else if (al_truthy(xa_str_in(nm, "vec", "tuple"))) {
      return xa_mty_vecp_cls_p(cls);
    } else if (al_equal(nm, "pvec")) {
      return al_equal(cls, "PVEC");
    } else if (al_equal(nm, "map")) {
      return xa_str_in(cls, "MAP", "R");
    } else if (al_truthy(xa_str_in(nm, "pid", "future"))) {
      return al_equal(cls, al_cat("K:", nm));
    } else if (!(al_is_null(xa_nt_rep(nm, al_nth(int64_t{1}, cx))))) {
      return xa_mty_nt_may_p(nm, m, cls, cx);
    } else {
      return xa_mty_nom_may_p(nm, m, cls, cx);
    }
  } else if (al_is_pair(tm) && al_equal(al_head(tm), "fn")) {
    return al_equal(cls, "K:fn");
  } else {
    return true;
  }
}

/// True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
/// pattern type is exact).
[[nodiscard]] AlVal xa_mty_tm_covers_p(auto tm, auto m, auto cls, auto ex, auto cx) {
  if (al_is_null(tm)) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return nullptr;
  } else if (al_is_null(xa_mty_tm_may_p(tm, m, cls, cx))) {
    return nullptr;
  } else if (al_equal(cls, "R")) {
    return xa_mty_sub_p(m, tm, cx);
  } else if (al_equal(cls, "VEC") && (!al_is_null(xa_mty_nom(tm)))) {
    return nullptr;
  } else if (al_equal(cls, "MAP") &&
    al_is_pair(tm) &&
    al_equal(al_head(tm), "g") &&
    al_truthy(xa_gtrec_name_p(al_nth(int64_t{1}, tm)))) {
    return nullptr;
  } else {
    return al_or(ex, [&]() -> AlVal { return xa_mty_sub_p(m, tm, cx); });
  }
}

/// True when some member of `tms` satisfies `xa-mty-tm-may-p`.
[[nodiscard]] AlVal xa_mty_tms_may_p(auto tms, auto m, auto cls, auto cx) {
  if (al_is_null(tms)) {
    return nullptr;
  } else if (al_truthy(xa_mty_tm_may_p(al_head(tms), m, cls, cx))) {
    return true;
  } else {
    return xa_mty_tms_may_p(al_tail(tms), m, cls, cx);
  }
}

/// True when some member of `tms` covers the atom.
[[nodiscard]] AlVal xa_mty_tms_covers_p(auto tms, auto m, auto cls, auto ex, auto cx) {
  if (al_is_null(tms)) {
    return nullptr;
  } else if (al_truthy(xa_mty_tm_covers_p(al_head(tms), m, cls, ex, cx))) {
    return true;
  } else {
    return xa_mty_tms_covers_p(al_tail(tms), m, cls, ex, cx);
  }
}

/// `(members . exact-p)` of a raw pattern type.
[[nodiscard]] AlVal xa_mty_ty_info(auto rawt, auto cx) {
  const auto tr = xa_mty_ty_term(rawt, cx);
  return al_cons(xa_mty_members(al_head(tr), al_nth(int64_t{0}, cx)), xa_mty_exact_p(al_head(tr), al_tail(tr), cx));
}

/// True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`.
[[nodiscard]] AlVal xa_mty_pat_rec_disjoint_p(auto closed, auto fs, auto m, auto cx) {
  const auto fv = xa_gtrec_flat(m, al_nth(int64_t{0}, cx));
  return al_or(
    al_and(closed, [&]() -> AlVal { return xa_mty_omits_req_p(xa_gtrec_f_fields(fv), fs); }),
    [&]() -> AlVal {
      return xa_mty_pat_key_clash_p(fs, fv, cx);
    }
  );
}

/// True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`.
[[nodiscard]] AlVal xa_mty_omits_req_p(auto rfs, auto fs) {
  if (al_is_null(rfs)) {
    return nullptr;
  } else if (al_truthy(al_nth(int64_t{1}, al_head(rfs))) &&
    al_is_null(al_assoc(al_head(al_head(rfs)), fs))) {
    return true;
  } else {
    return xa_mty_omits_req_p(al_tail(rfs), fs);
  }
}

/// True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
/// different singleton field type.
[[nodiscard]] AlVal xa_mty_pat_key_clash_p(auto fs, auto fv, auto cx) {
  if (al_is_null(fs)) {
    return nullptr;
  } else {
    const auto pf = al_head(fs);
    const auto rf = xa_gtrec_field(xa_gtrec_f_fields(fv), al_head(pf));
    const auto sub = al_nth(int64_t{2}, pf);
    const auto ft = al_if(al_is_null(rf), [&]() { return nullptr; }, [&]() { return xa_gtyp_deref(al_nth(int64_t{2}, rf), al_nth(int64_t{0}, cx)); });
    if (al_is_null(rf) &&
      al_is_null(xa_gtrec_f_open(fv)) &&
      al_equal(al_nth(int64_t{1}, pf), "req")) {
      return true;
    } else if (al_equal(al_head(sub), "sym") &&
      al_truthy(xa_sym_lit_p(ft)) &&
      (!(al_equal(ft, al_cat("sym:", al_nth(int64_t{1}, sub)))))) {
      return true;
    } else {
      return xa_mty_pat_key_clash_p(al_tail(fs), fv, cx);
    }
  }
}

/// Raises a checker diagnostic in the current function.
[[nodiscard]] AlVal xa_mty_err(auto cx, auto msg) {
  throw std::runtime_error(al_str(al_cat("Type error in ", al_cat(al_nth(int64_t{4}, cx), al_cat(": ", msg)))));
}

/// Display of a raw pattern type (a refined alias shows its own name).
[[nodiscard]] AlVal xa_mty_raw_disp(auto rawt) {
  if (al_equal(xa_mpat_hn(rawt), "__xa_refined") &&
    al_is_pair(al_tail(al_tail(rawt))) &&
    al_is_str(al_nth(int64_t{2}, rawt))) {
    return al_nth(int64_t{2}, rawt);
  } else {
    return al_format_sexp(rawt);
  }
}

/// Display of a checker type term.
[[nodiscard]] AlVal xa_mty_fmt(auto t0, auto cx) {
  if (al_is_null(t0)) {
    return "any";
  } else {
    return xa_gtyp_fmt_eval(t0, al_nth(int64_t{0}, cx), nullptr);
  }
}

/// Predicate inclusion for a literal pattern of kind `k`.
[[nodiscard]] AlVal xa_mty_lit_may_p(auto k, auto cls) {
  if (al_equal(k, "str")) {
    return al_equal(cls, "STR");
  } else if (al_equal(k, "fix")) {
    return al_equal(cls, "FIX");
  } else if (al_equal(k, "big")) {
    return al_equal(cls, "BIG");
  } else if (al_equal(k, "f64")) {
    return al_equal(cls, "F64");
  } else if (al_equal(k, "vec")) {
    return xa_mty_vecp_cls_p(cls);
  } else {
    return true;
  }
}

/// True when some summary of `ss` may match the atom.
[[nodiscard]] AlVal xa_mty_sums_may_p(auto ss, auto m, auto cls, auto cx) {
  if (al_is_null(ss)) {
    return nullptr;
  } else if (al_truthy(xa_mty_sum_may_p(al_head(ss), m, cls, cx))) {
    return true;
  } else {
    return xa_mty_sums_may_p(al_tail(ss), m, cls, cx);
  }
}

/// True when a value of atom `(m . cls)` may match an arm with summary `s`.
[[nodiscard]] AlVal xa_mty_sum_may_p(auto s, auto m, auto cls, auto cx) {
  const auto k = al_head(s);
  if (al_equal(k, "or")) {
    return xa_mty_sums_may_p(al_nth(int64_t{1}, s), m, cls, cx);
  } else if (al_equal(k, "w")) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return true;
  } else if (al_equal(k, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(k, "t")) {
    return al_equal(cls, "T");
  } else if (al_equal(k, "sym")) {
    return (al_equal(cls, "SYM") || al_equal(cls, al_cat("SYM:", al_nth(int64_t{1}, s))));
  } else if (al_equal(k, "lit")) {
    return xa_mty_lit_may_p(al_nth(int64_t{1}, s), cls);
  } else if (al_equal(k, "pair")) {
    return al_equal(cls, "PAIR");
  } else if (al_equal(k, "vec")) {
    return xa_mty_vecp_cls_p(cls);
  } else if (al_equal(k, "ty")) {
    return xa_mty_tms_may_p(al_head(xa_mty_ty_info(al_nth(int64_t{1}, s), cx)), m, cls, cx);
  } else if (al_equal(k, "rec")) {
    return (al_equal(cls, "MAP") ||
      (al_equal(cls, "R") &&
        al_is_null(xa_mty_pat_rec_disjoint_p(al_nth(int64_t{1}, s), al_nth(int64_t{2}, s), m, cx))));
  } else if (al_equal(k, "var")) {
    return al_or(
      al_and(
        al_equal(cls, "VEC"),
        [&]() -> AlVal {
          return xa_mty_vec_sym_p(m, al_nth(int64_t{0}, cx));
        }
      ),
      [&]() -> AlVal {
        return (al_equal(cls, al_cat("D:", al_nth(int64_t{2}, s))) &&
          al_equal(xa_mty_nom(m), al_nth(int64_t{1}, s)));
      }
    );
  } else if (al_equal(k, "struct")) {
    return al_or(
      al_and(
        al_equal(cls, "VEC"),
        [&]() -> AlVal {
          return xa_mty_vec_sym_p(m, al_nth(int64_t{0}, cx));
        }
      ),
      [&]() -> AlVal {
        return (al_equal(cls, "S") && al_equal(xa_mty_nom(m), al_nth(int64_t{1}, s)));
      }
    );
  } else {
    return true;
  }
}

/// True when some summary of `ss` covers the atom.
[[nodiscard]] AlVal xa_mty_sums_covers_p(auto ss, auto m, auto cls, auto cx) {
  if (al_is_null(ss)) {
    return nullptr;
  } else if (al_truthy(xa_mty_sum_covers_p(al_head(ss), m, cls, cx))) {
    return true;
  } else {
    return xa_mty_sums_covers_p(al_tail(ss), m, cls, cx);
  }
}

/// True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`.
[[nodiscard]] AlVal xa_mty_sum_covers_p(auto s, auto m, auto cls, auto cx) {
  const auto k = al_head(s);
  if (al_equal(k, "or")) {
    return xa_mty_sums_covers_p(al_nth(int64_t{1}, s), m, cls, cx);
  } else if (al_equal(k, "w")) {
    return true;
  } else if (al_equal(k, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(k, "t")) {
    return al_equal(cls, "T");
  } else if (al_equal(k, "sym")) {
    return al_equal(cls, al_cat("SYM:", al_nth(int64_t{1}, s)));
  } else if (al_equal(k, "pair")) {
    return al_and(al_nth(int64_t{1}, s), [&]() -> AlVal { return al_equal(cls, "PAIR"); });
  } else if (al_equal(k, "ty")) {
    return al_and(
      al_nth(int64_t{2}, s),
      [&]() -> AlVal {
        return [&]() -> AlVal {
          const auto ti = xa_mty_ty_info(al_nth(int64_t{1}, s), cx);
          return xa_mty_tms_covers_p(al_head(ti), m, cls, al_tail(ti), cx);
        }();
      }
    );
  } else if (al_equal(k, "rec")) {
    return xa_mty_rec_covers_p(al_nth(int64_t{1}, s), al_nth(int64_t{2}, s), m, cls, cx);
  } else if (al_equal(k, "var")) {
    return al_and(
      al_nth(int64_t{3}, s),
      [&]() -> AlVal {
        return (al_equal(cls, al_cat("D:", al_nth(int64_t{2}, s))) &&
          al_equal(xa_mty_nom(m), al_nth(int64_t{1}, s)));
      }
    );
  } else if (al_equal(k, "struct")) {
    return al_and(
      al_nth(int64_t{2}, s),
      [&]() -> AlVal {
        return (al_equal(cls, "S") && al_equal(xa_mty_nom(m), al_nth(int64_t{1}, s)));
      }
    );
  } else {
    return nullptr;
  }
}

/// True when a record field sub-pattern summary accepts every value of field type `ft`.
[[nodiscard]] AlVal xa_mty_sub_ok_p(auto sub, auto ft, auto cx) {
  const auto d = xa_gtyp_deref(ft, al_nth(int64_t{0}, cx));
  if (al_equal(al_head(sub), "w")) {
    return true;
  } else if (al_equal(al_head(sub), "sym")) {
    return al_equal(d, al_cat("sym:", al_nth(int64_t{1}, sub)));
  } else if (al_equal(al_head(sub), "nil")) {
    return al_equal(d, "nil");
  } else if (al_equal(al_head(sub), "rec")) {
    return al_and(
      xa_gtrec_term_p(d),
      [&]() -> AlVal {
        return xa_mty_rec_covers_p(al_nth(int64_t{1}, sub), al_nth(int64_t{2}, sub), d, "R", cx);
      }
    );
  } else if (al_equal(al_head(sub), "ty")) {
    return al_and(
      al_nth(int64_t{2}, sub),
      [&]() -> AlVal {
        return xa_mty_ty_covers_all_p(al_nth(int64_t{1}, sub), d, cx);
      }
    );
  } else {
    return nullptr;
  }
}

/// True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field).
[[nodiscard]] AlVal xa_mty_ty_covers_all_p(auto rawt, auto d, auto cx) {
  const auto ti = xa_mty_ty_info(rawt, cx);
  const auto ms = xa_mty_members(d, al_nth(int64_t{0}, cx));
  return xa_mty_covers_atoms_p(
    xa_mty_atoms(ms, int64_t{0}, al_nth(int64_t{1}, cx), nullptr),
    ms,
    al_head(ti),
    al_tail(ti),
    cx
  );
}

/// True when every atom is covered by some member of `tms`.
[[nodiscard]] AlVal xa_mty_covers_atoms_p(auto atoms, auto ms, auto tms, auto ex, auto cx) {
  if (al_is_null(atoms)) {
    return true;
  } else if (al_truthy(xa_mty_tms_covers_p(
    tms,
    al_nth(al_head(al_head(atoms)), ms),
    al_tail(al_head(atoms)),
    ex,
    cx
  ))) {
    return xa_mty_covers_atoms_p(al_tail(atoms), ms, tms, ex, cx);
  } else {
    return nullptr;
  }
}

/// True when every pattern field summary matches every value of record view `fv`.
[[nodiscard]] AlVal xa_mty_rec_fields_ok_p(auto fs, auto fv, auto cx) {
  if (al_is_null(fs)) {
    return true;
  } else {
    const auto pf = al_head(fs);
    const auto mode = al_nth(int64_t{1}, pf);
    const auto rf = xa_gtrec_field(xa_gtrec_f_fields(fv), al_head(pf));
    const auto ok = [&]() -> AlVal {
      if (al_is_null(rf)) {
        return (al_equal(mode, "dflt") ||
          (al_equal(mode, "opt") &&
            (al_equal(al_head(al_nth(int64_t{2}, pf)), "w") ||
              (al_equal(al_head(al_nth(int64_t{2}, pf)), "nil") && al_is_null(xa_gtrec_f_open(fv))))));
      } else if (al_truthy(al_nth(int64_t{1}, rf))) {
        return xa_mty_sub_ok_p(al_nth(int64_t{2}, pf), al_nth(int64_t{2}, rf), cx);
      } else if (al_equal(mode, "req")) {
        return nullptr;
      } else if (al_equal(mode, "dflt")) {
        return true;
      } else {
        return (al_equal(al_head(al_nth(int64_t{2}, pf)), "w") && true);
      }
    }();
    return al_and(ok, [&]() -> AlVal { return xa_mty_rec_fields_ok_p(al_tail(fs), fv, cx); });
  }
}

/// True when every key of record fields `rfs` is listed in pattern fields `fs`.
[[nodiscard]] AlVal xa_mty_all_listed_p(auto rfs, auto fs) {
  if (al_is_null(rfs)) {
    return true;
  } else if (al_is_null(al_assoc(al_head(al_head(rfs)), fs))) {
    return nullptr;
  } else {
    return xa_mty_all_listed_p(al_tail(rfs), fs);
  }
}

/// Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
/// keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
[[nodiscard]] AlVal xa_mty_rec_covers_p(auto closed, auto fs, auto m, auto cls, auto cx) {
  if (al_equal(cls, "MAP")) {
    return ((!al_truthy(closed)) && al_is_null(fs));
  } else if (al_equal(cls, "R")) {
    const auto fv = xa_gtrec_flat(m, al_nth(int64_t{0}, cx));
    return al_and(
      al_or(
        (!al_truthy(closed)),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xa_gtrec_f_open(fv)),
            [&]() -> AlVal {
              return xa_mty_all_listed_p(xa_gtrec_f_fields(fv), fs);
            }
          );
        }
      ),
      [&]() -> AlVal {
        return xa_mty_rec_fields_ok_p(fs, fv, cx);
      }
    );
  } else {
    return nullptr;
  }
}

/// Atoms of `atoms` not covered by any summary of `sums`.
[[nodiscard]] AlVal xa_mty_uncovered(auto atoms, auto sums, auto ms, auto cx, auto acc) {
  if (al_is_null(atoms)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(atoms);
    return xa_mty_uncovered(
      al_tail(atoms),
      sums,
      ms,
      cx,
      al_if(al_truthy(xa_mty_sums_covers_p(sums, al_nth(al_head(a), ms), al_tail(a), cx)), [&]() { return acc; }, [&]() { return al_cons(a, acc); })
    );
  }
}

/// True when summary `s` may match some atom of `atoms`.
[[nodiscard]] AlVal xa_mty_any_may_p(auto s, auto atoms, auto ms, auto cx) {
  if (al_is_null(atoms)) {
    return nullptr;
  } else if (al_truthy(xa_mty_sum_may_p(s, al_nth(al_head(al_head(atoms)), ms), al_tail(al_head(atoms)), cx))) {
    return true;
  } else {
    return xa_mty_any_may_p(s, al_tail(atoms), ms, cx);
  }
}

/// Display of an atom for the exhaustiveness diagnostic.
[[nodiscard]] AlVal xa_mty_atom_disp(auto a, auto ms, auto cx) {
  const auto cls = al_tail(a);
  const auto m = al_nth(al_head(a), ms);
  if (al_equal(cls, "FIX")) {
    return "i64";
  } else if (al_equal(cls, "BIG")) {
    return "int outside i64";
  } else if (al_equal(cls, "F64")) {
    return "f64";
  } else if (al_equal(cls, "STR")) {
    return "str";
  } else if (al_equal(cls, "SYM")) {
    return "sym";
  } else if (al_equal(cls, "T")) {
    return "t";
  } else if (al_equal(cls, "NIL")) {
    return "nil";
  } else if (al_equal(cls, "PAIR")) {
    return "non-empty list";
  } else if (al_truthy(xa_mty_pfx_p(cls, "SYM:"))) {
    return al_cat("'", al_sub(cls, int64_t{4}, al_len(cls)));
  } else if (al_truthy(xa_mty_pfx_p(cls, "D:"))) {
    return al_cat("variant ", al_cat(al_sub(cls, int64_t{2}, al_len(cls)), al_cat(" of ", xa_mty_fmt(m, cx))));
  } else {
    return xa_mty_fmt(m, cx);
  }
}

/// Admissibility (rule 2) of a top-level type pattern against the residual atoms.
[[nodiscard]] AlVal xa_mty_chk_admissible(auto s, auto res, auto ms, auto st, auto cx) {
  const auto tr = xa_mty_ty_term(al_nth(int64_t{1}, s), cx);
  const auto tms = xa_mty_members(al_head(tr), al_nth(int64_t{0}, cx));
  const auto ex = xa_mty_exact_p(al_head(tr), al_tail(tr), cx);
  return xa_mty_adm_loop(res, tms, al_head(tr), ex, al_nth(int64_t{1}, s), ms, st, cx);
}

/// Walks the residual atoms for `xa-mty-chk-admissible`.
[[nodiscard]] AlVal xa_mty_adm_loop(auto res, auto tms, auto term, auto ex, auto rawt, auto ms, auto st, auto cx) {
  if (al_is_null(res)) {
    return true;
  } else {
    const auto a = al_head(res);
    const auto m = al_nth(al_head(a), ms);
    const auto cls = al_tail(a);
    if (al_truthy(xa_mty_tms_may_p(tms, m, cls, cx)) &&
      al_is_null(ex) &&
      (al_equal(cls, "ANY") || al_is_null(xa_mty_sub_p(m, term, cx)))) {
      return xa_mty_err(
        cx,
        al_cat("type pattern ", al_cat(xa_mty_raw_disp(rawt), al_cat(" cannot be decided against ", al_cat(xa_mty_fmt(st, cx), al_cat(": ", al_cat(xa_mty_fmt(m, cx), al_cat(" passes the same runtime test (match ", al_cat(xa_mty_fmt(m, cx), " first or test the elements)"))))))))
      );
    } else {
      return xa_mty_adm_loop(al_tail(res), tms, term, ex, rawt, ms, st, cx);
    }
  }
}

/// Record members of `ms`.
[[nodiscard]] AlVal xa_mty_rec_members(auto ms, auto acc) {
  if (al_is_null(ms)) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(ms)) &&
    al_equal(al_head(al_head(ms)), "g") &&
    al_truthy(xa_gtrec_name_p(al_nth(int64_t{1}, al_head(ms))))) {
    return xa_mty_rec_members(al_tail(ms), al_cons(al_head(ms), acc));
  } else {
    return xa_mty_rec_members(al_tail(ms), acc);
  }
}

/// Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
/// `:opt` on a required key.
[[nodiscard]] AlVal xa_mty_chk_rec_single(auto fs, auto r, auto cx) {
  if (al_is_null(fs)) {
    return true;
  } else {
    const auto pf = al_head(fs);
    const auto fv = xa_gtrec_flat(r, al_nth(int64_t{0}, cx));
    const auto rf = xa_gtrec_field(xa_gtrec_f_fields(fv), al_head(pf));
    if (al_is_null(rf) && al_is_null(xa_gtrec_f_open(fv))) {
      return xa_mty_err(
        cx,
        al_cat("record pattern key ", al_cat(al_head(pf), al_cat(" is not a key of ", xa_mty_fmt(r, cx))))
      );
    } else if ((!al_is_null(rf)) &&
      al_truthy(al_nth(int64_t{1}, rf)) &&
      (!(al_equal(al_nth(int64_t{1}, pf), "req")))) {
      return xa_mty_err(
        cx,
        al_cat("key ", al_cat(al_head(pf), al_cat(" is required in ", al_cat(xa_mty_fmt(r, cx), "; drop :opt"))))
      );
    } else {
      return xa_mty_chk_rec_single(al_tail(fs), r, cx);
    }
  }
}

/// Rule 5 for a top-level record arm `i`.
[[nodiscard]] AlVal xa_mty_chk_rec_arm(auto s, [[maybe_unused]] auto pat, [[maybe_unused]] auto i, auto atoms, auto ms, [[maybe_unused]] auto st, auto cx) {
  const auto rms = xa_mty_rec_members(ms, nullptr);
  if (al_is_pair(rms) &&
    al_is_null(al_tail(rms)) &&
    al_is_null(xa_mty_has_any_p(atoms)) &&
    al_equal(xa_list_len(ms), int64_t{1})) {
    return xa_mty_chk_rec_single(al_nth(int64_t{2}, s), al_head(rms), cx);
  } else if (al_is_pair(rms) && al_is_null(al_tail(rms))) {
    return xa_mty_chk_rec_opt_only(al_nth(int64_t{2}, s), al_head(rms), cx);
  } else {
    return true;
  }
}

/// `:opt` on a key the single record member requires.
[[nodiscard]] AlVal xa_mty_chk_rec_opt_only(auto fs, auto r, auto cx) {
  if (al_is_null(fs)) {
    return true;
  } else {
    const auto pf = al_head(fs);
    const auto rf = xa_gtrec_field(xa_gtrec_f_fields(xa_gtrec_flat(r, al_nth(int64_t{0}, cx))), al_head(pf));
    if ((!al_is_null(rf)) &&
      al_truthy(al_nth(int64_t{1}, rf)) &&
      (!(al_equal(al_nth(int64_t{1}, pf), "req")))) {
      return xa_mty_err(
        cx,
        al_cat("key ", al_cat(al_head(pf), al_cat(" is required in ", al_cat(xa_mty_fmt(r, cx), "; drop :opt"))))
      );
    } else {
      return xa_mty_chk_rec_opt_only(al_tail(fs), r, cx);
    }
  }
}

/// Reachability (rule 8) and the never-matching arm diagnostic (rule 5).
[[nodiscard]] AlVal xa_mty_chk_reach(auto s, auto pat, auto i, auto res, auto atoms, auto ms, auto st, auto cx) {
  if (al_truthy(xa_mty_any_may_p(s, res, ms, cx))) {
    return true;
  } else if (al_is_null(xa_mty_any_may_p(s, atoms, ms, cx))) {
    return xa_mty_err(
      cx,
      al_cat("match arm ", al_cat(al_str(i), al_cat(" (", al_cat(al_format_sexp(pat), al_cat(") can never match ", xa_mty_fmt(st, cx))))))
    );
  } else {
    return xa_mty_err(
      cx,
      al_cat("unreachable match arm ", al_cat(al_str(i), al_cat(" (", al_cat(al_format_sexp(pat), "): every value it matches is matched by an earlier arm"))))
    );
  }
}

/// Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry.
[[nodiscard]] AlVal xa_mty_info_missing(auto d, auto info) {
  if (al_is_null(info)) {
    return al_sym("all");
  } else if (al_equal(al_head(al_head(info)), d)) {
    return al_nth(int64_t{2}, al_head(info));
  } else {
    return xa_mty_info_missing(d, al_tail(info));
  }
}

/// Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists.
[[nodiscard]] AlVal xa_mty_chk_exhaust(auto res, auto atoms, auto ms, auto st, auto info, auto cx) {
  if (al_truthy(xa_mty_has_any_p(atoms))) {
    return true;
  } else if (al_is_null(res)) {
    return true;
  } else {
    const auto a = al_head(res);
    const auto cls = al_tail(a);
    const auto miss = al_if(al_truthy(xa_mty_pfx_p(cls, "D:")), [&]() { return xa_mty_info_missing(xa_mty_nom(al_nth(al_head(a), ms)), info); }, [&]() { return al_sym("all"); });
    if ((!(al_eq(miss, al_sym("all")))) &&
      al_is_null(xa_mpat_member_equal_p(al_sub(cls, int64_t{2}, al_len(cls)), miss))) {
      return xa_mty_chk_exhaust(al_tail(res), atoms, ms, st, info, cx);
    } else {
      return xa_mty_err(
        cx,
        al_cat("non-exhaustive match on ", al_cat(xa_mty_fmt(st, cx), al_cat(": missing ", xa_mty_atom_disp(a, ms, cx))))
      );
    }
  }
}

/// Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness.
[[nodiscard]] AlVal xa_mty_arm_loop(auto arms, auto i, auto res, auto atoms, auto ms, auto st, auto info, auto cx) {
  if (al_is_null(arms)) {
    return xa_mty_chk_exhaust(res, atoms, ms, st, info, cx);
  } else {
    const auto a = al_head(arms);
    const auto pat = al_nth(int64_t{0}, a);
    const auto s = al_nth(int64_t{1}, a);
    [[maybe_unused]] const auto _adm = al_if(al_equal(al_head(s), "ty"), [&]() { return xa_mty_chk_admissible(s, res, ms, st, cx); }, [&]() { return true; });
    [[maybe_unused]] const auto _rec = al_if(al_equal(al_head(s), "rec"), [&]() { return xa_mty_chk_rec_arm(s, pat, i, atoms, ms, st, cx); }, [&]() { return true; });
    [[maybe_unused]] const auto _reach = al_if(al_truthy(al_nth(int64_t{3}, a)), [&]() { return true; }, [&]() { return xa_mty_chk_reach(s, pat, i, res, atoms, ms, st, cx); });
    const auto nres = al_if(al_truthy(al_nth(int64_t{2}, a)), [&]() { return res; }, [&]() { return xa_mty_uncovered(res, al_list(s), ms, cx, nullptr); });
    return xa_mty_arm_loop(al_tail(arms), (i + int64_t{1}), nres, atoms, ms, st, info, cx);
  }
}

/// Analysis of a typed match over scrutinee type `st`.
[[nodiscard]] AlVal xa_mty_analyze(auto st, auto arms, auto info, auto cx) {
  const auto ms = xa_mty_members(st, al_nth(int64_t{0}, cx));
  const auto atoms = xa_mty_atoms(ms, int64_t{0}, al_nth(int64_t{1}, cx), nullptr);
  return xa_mty_arm_loop(arms, int64_t{1}, atoms, atoms, ms, st, info, cx);
}

/// Analysis context from the checker state and the current `dyn`.
[[nodiscard]] AlVal xa_mty_cx(auto state, auto dyn) {
  return al_list(al_head(dyn), al_at_c<3>(state), al_at_c<7>(state), dyn, al_at_c<0>(state));
}

/// Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate).
[[nodiscard]] AlVal xa_mty_res_idx(auto atoms, auto ms, auto tms, auto cx, auto acc) {
  if (al_is_null(atoms)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(atoms);
    return xa_mty_res_idx(
      al_tail(atoms),
      ms,
      tms,
      cx,
      [&]() -> AlVal {
        if (al_is_null(xa_mpat_member_equal_p(al_head(a), acc)) &&
          al_truthy(xa_mty_tms_may_p(tms, al_nth(al_head(a), ms), al_tail(a), cx))) {
          return al_cons(al_head(a), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
/// rather than leaving it to the gradual join.
[[nodiscard]] AlVal xa_mty_join_all(auto ts, auto dflt, auto dyn) {
  if (al_truthy(xa_mpat_member_equal_p("nil", ts))) {
    const auto r = xa_mty_join_raw(xa_mty_drop_nil(ts, nullptr), "nil", dyn);
    return al_cons(al_if(al_equal(al_head(r), "nil"), [&]() { return "nil"; }, [&]() { return xa_gtyp_mk_opt(al_head(r)); }), al_tail(r));
  } else {
    return xa_mty_join_raw(ts, dflt, dyn);
  }
}

/// Candidates other than `nil`.
[[nodiscard]] AlVal xa_mty_drop_nil(auto ts, auto acc) {
  if (al_is_null(ts)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(ts), "nil")) {
    return xa_mty_drop_nil(al_tail(ts), acc);
  } else {
    return xa_mty_drop_nil(al_tail(ts), al_cons(al_head(ts), acc));
  }
}

/// Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`.
[[nodiscard]] AlVal xa_mty_join_raw(auto ts, auto dflt, auto dyn) {
  if (al_is_null(ts)) {
    return al_cons(dflt, dyn);
  } else if (al_is_null(al_tail(ts))) {
    return al_cons(al_head(ts), dyn);
  } else {
    const auto r = xa_gtyp_join2(al_head(ts), al_nth(int64_t{1}, ts), dyn);
    return xa_mty_join_raw(al_cons(al_head(r), al_tail(al_tail(ts))), dflt, al_tail(r));
  }
}

/// Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type.
[[nodiscard]] AlVal xa_mty_clip(auto idxs, auto ms, auto term, auto cx, auto acc) {
  if (al_is_null(idxs)) {
    return al_reverse(acc);
  } else {
    const auto m = al_nth(al_head(idxs), ms);
    return xa_mty_clip(
      al_tail(idxs),
      ms,
      term,
      cx,
      al_cons(al_if((al_truthy(xa_mty_sub_p(m, term, cx)) || al_truthy(xa_mty_same_adt_p(m, term, cx))), [&]() { return m; }, [&]() { return term; }), acc)
    );
  }
}

/// True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
/// arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
[[nodiscard]] AlVal xa_mty_same_adt_p(auto m, auto term, auto cx) {
  const auto d = xa_gtyp_deref(m, al_nth(int64_t{0}, cx));
  return (al_is_str(term) &&
    al_is_pair(d) &&
    al_equal(al_head(d), "g") &&
    al_is_pair(al_tail(d)) &&
    al_is_str(al_nth(int64_t{1}, d)) &&
    al_equal(term, al_cat("struct:", al_nth(int64_t{1}, d))));
}

/// Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`.
[[nodiscard]] AlVal xa_mty_residual(auto st, auto pri, auto cx) {
  const auto ms = xa_mty_members(st, al_nth(int64_t{0}, cx));
  const auto atoms = xa_mty_atoms(ms, int64_t{0}, al_nth(int64_t{1}, cx), nullptr);
  return al_cons(al_if(al_is_null(pri), [&]() { return atoms; }, [&]() { return xa_mty_uncovered(atoms, pri, ms, cx, nullptr); }), ms);
}

/// Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
/// after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
/// element and are exempt, since their arm's header test decides them.
[[nodiscard]] AlVal xa_mty_chk_adm_at(auto st, auto spec, auto cx) {
  const auto rs = xa_mty_residual(st, al_nth(int64_t{2}, spec), cx);
  return xa_mty_chk_admissible(
    al_list("ty", al_nth(int64_t{1}, spec), true),
    al_head(rs),
    al_tail(rs),
    st,
    cx
  );
}

/// Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
/// `T`; returns `(type . dyn)`.
[[nodiscard]] AlVal xa_mty_binder_type(auto st, auto rawt, auto pri, auto cx) {
  const auto tr = xa_mty_ty_term(rawt, cx);
  const auto term = xa_mty_open_adt(al_head(tr), cx);
  const auto rs = xa_mty_residual(st, pri, cx);
  const auto tms = xa_mty_members(term, al_nth(int64_t{0}, cx));
  const auto idxs = xa_mty_res_idx(al_head(rs), al_tail(rs), tms, cx, nullptr);
  return xa_mty_join_all(
    xa_mty_clip(idxs, al_tail(rs), term, cx, nullptr),
    term,
    al_nth(int64_t{3}, cx)
  );
}

/// A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
/// clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
[[nodiscard]] AlVal xa_mty_open_adt(auto term, auto cx) {
  const auto n = [&]() -> AlVal {
    if (al_is_str(term) &&
      (al_len(term) > int64_t{7}) &&
      al_equal(al_sub(term, int64_t{0}, int64_t{7}), "struct:")) {
      return al_sub(term, int64_t{7}, al_len(term));
    } else {
      return "";
    }
  }();
  const auto tm = al_if(al_equal(n, ""), [&]() { return nullptr; }, [&]() { return xa_sb_get_val(al_cat(" ?typmeta:", n), al_nth(int64_t{1}, cx)); });
  if (al_is_pair(tm) &&
    (al_nth(int64_t{0}, tm) > int64_t{0}) &&
    al_truthy(xa_mty_no_eff_params_p(al_nth(int64_t{1}, tm)))) {
    return al_list("g", n, xa_mty_nils(al_nth(int64_t{0}, tm), nullptr));
  } else {
    return term;
  }
}

/// True when no declared parameter name carries the effect `!` prefix.
[[nodiscard]] AlVal xa_mty_no_eff_params_p(auto ps) {
  if (al_is_null(ps)) {
    return true;
  } else if (al_is_str(al_head(ps)) &&
    (al_len(al_head(ps)) > int64_t{0}) &&
    al_equal(al_at_c<0>(al_head(ps)), int64_t{33})) {
    return nullptr;
  } else {
    return xa_mty_no_eff_params_p(al_tail(ps));
  }
}

/// A list of `n` gradual (`nil`) type arguments.
[[nodiscard]] AlVal xa_mty_nils(auto n, auto acc) {
  if (n > int64_t{0}) {
    return xa_mty_nils((n - int64_t{1}), al_cons(nullptr, acc));
  } else {
    return acc;
  }
}

/// Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
/// nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
/// contributes `nil`, the value an absent key binds.
[[nodiscard]] AlVal xa_mty_member_field(auto m, auto k, auto mode, auto cx) {
  if (al_is_null(m)) {
    return nullptr;
  } else if (al_is_pair(m) &&
    al_equal(al_head(m), "g") &&
    al_truthy(xa_gtrec_name_p(al_nth(int64_t{1}, m)))) {
    const auto fv = xa_gtrec_flat(m, al_nth(int64_t{0}, cx));
    const auto rf = xa_gtrec_field(xa_gtrec_f_fields(fv), k);
    if (al_is_null(rf)) {
      if (al_truthy(xa_gtrec_f_open(fv))) {
        return nullptr;
      } else if (al_equal(mode, "opt")) {
        return "nil";
      } else {
        return al_sym("none");
      }
    } else if (al_equal(mode, "opt") && al_is_null(al_nth(int64_t{1}, rf))) {
      return xa_gtyp_mk_opt(al_nth(int64_t{2}, rf));
    } else {
      return al_nth(int64_t{2}, rf);
    }
  } else if (al_is_pair(m) &&
    al_equal(al_head(m), "g") &&
    al_equal(al_nth(int64_t{1}, m), "map") &&
    al_is_pair(al_tail(al_nth(int64_t{2}, m)))) {
    const auto v = al_nth(int64_t{1}, al_nth(int64_t{2}, m));
    if (al_equal(mode, "opt")) {
      return xa_gtyp_mk_opt(v);
    } else {
      return v;
    }
  } else if (al_equal(m, "map")) {
    return nullptr;
  } else {
    return al_sym("none");
  }
}

/// Field types of the residual members (distinct indices) of a record position.
[[nodiscard]] AlVal xa_mty_field_cands(auto atoms, auto ms, auto k, auto mode, auto cx, auto seen, auto acc) {
  if (al_is_null(atoms)) {
    return al_reverse(acc);
  } else {
    const auto i = al_head(al_head(atoms));
    if (al_truthy(xa_mpat_member_equal_p(i, seen))) {
      return xa_mty_field_cands(al_tail(atoms), ms, k, mode, cx, seen, acc);
    } else {
      const auto ft = xa_mty_member_field(al_nth(i, ms), k, mode, cx);
      return xa_mty_field_cands(
        al_tail(atoms),
        ms,
        k,
        mode,
        cx,
        al_cons(i, seen),
        al_if(al_eq(ft, al_sym("none")), [&]() { return acc; }, [&]() { return al_cons(ft, acc); })
      );
    }
  }
}

/// Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`.
[[nodiscard]] AlVal xa_mty_field_type(auto st, auto k, auto mode, auto pri, auto cx) {
  const auto rs = xa_mty_residual(st, pri, cx);
  return xa_mty_join_all(
    xa_mty_field_cands(
      al_head(rs),
      al_tail(rs),
      al_str(k),
      al_string_downcase(al_str(mode)),
      cx,
      nullptr,
      nullptr
    ),
    nullptr,
    al_nth(int64_t{3}, cx)
  );
}

/// Non-`nil` part of a type (for `__xa_nn`).
[[nodiscard]] AlVal xa_mty_nonnil(auto t0, auto subst) {
  const auto d = xa_gtyp_deref(t0, subst);
  if (al_is_pair(d) && al_equal(al_head(d), "?")) {
    return al_nth(int64_t{1}, d);
  } else {
    return d;
  }
}

/// Synchronously types expression `e` in `env`; returns `(type . dyn)`.
[[nodiscard]] AlVal xa_mty_sync(auto e, auto env, auto state, auto dyn) {
  return xa_gtyp_eval(e, env, nullptr, state, dyn);
}

/// Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`.
[[nodiscard]] AlVal xa_mty_msrc(auto sdxs, auto env, auto state, auto dyn, auto acc) {
  if (al_is_null(sdxs)) {
    return xa_mty_join_all(al_reverse(acc), nullptr, dyn);
  } else {
    const auto r = xa_mty_sync(al_head(sdxs), env, state, dyn);
    return xa_mty_msrc(al_tail(sdxs), env, state, al_tail(r), al_cons(al_head(r), acc));
  }
}

/// Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`.
[[nodiscard]] AlVal xa_mty_eval_dflt(auto spec, auto e, auto env, auto state, auto dyn) {
  const auto mr = xa_mty_sync(al_nth(int64_t{1}, spec), env, state, dyn);
  const auto fr = xa_mty_field_type(
    al_head(mr),
    al_nth(int64_t{2}, spec),
    al_sym("dflt"),
    al_nth(int64_t{3}, spec),
    xa_mty_cx(state, al_tail(mr))
  );
  const auto exp_ = al_head(fr);
  const auto dr = xa_mty_sync(e, env, state, al_tail(fr));
  if (al_is_null(exp_)) {
    return dr;
  } else if (al_truthy(al_head(xa_gtyp_unify_one(al_head(dr), exp_, al_tail(dr))))) {
    return al_cons(exp_, al_tail(dr));
  } else {
    return xa_mty_err(
      xa_mty_cx(state, al_tail(dr)),
      al_cat("record pattern default for ", al_cat(al_str(al_nth(int64_t{2}, spec)), al_cat(" expected ", al_cat(xa_mty_fmt(exp_, xa_mty_cx(state, al_tail(dr))), al_cat(", got ", xa_mty_fmt(al_head(dr), xa_mty_cx(state, al_tail(dr))))))))
    );
  }
}

/// Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
/// marker): binder types come from the spec, never from the wrapped probe read.
[[nodiscard]] AlVal xa_mty_eval(auto spec, auto args, auto env, auto kstk, auto state, auto dyn) {
  const auto hd = al_str(al_head(spec));
  const auto e = al_nth(int64_t{1}, args);
  if (al_equal(hd, "__xa_many")) {
    return xa_gtyp_cont(nullptr, env, kstk, state, dyn);
  } else if (al_equal(hd, "__xa_nn")) {
    const auto r = xa_mty_sync(e, env, state, dyn);
    return xa_gtyp_cont(
      xa_mty_nonnil(al_head(r), al_head(al_tail(r))),
      env,
      kstk,
      state,
      al_tail(r)
    );
  } else if (al_equal(hd, "__xa_mty")) {
    const auto r = xa_mty_sync(e, env, state, dyn);
    const auto cx = xa_mty_cx(state, al_tail(r));
    [[maybe_unused]] const auto _adm = al_if(al_is_pair(al_tail(al_tail(al_tail(spec)))), [&]() { return true; }, [&]() { return xa_mty_chk_adm_at(al_head(r), spec, cx); });
    const auto bt = xa_mty_binder_type(al_head(r), al_nth(int64_t{1}, spec), al_nth(int64_t{2}, spec), cx);
    return xa_gtyp_cont(al_head(bt), env, kstk, state, al_tail(bt));
  } else if (al_equal(hd, "__xa_msrc")) {
    const auto r = xa_mty_msrc(al_tail(spec), env, state, dyn, nullptr);
    return xa_gtyp_cont(al_head(r), env, kstk, state, al_tail(r));
  } else if (al_equal(hd, "__xa_mfld")) {
    const auto r = xa_mty_sync(al_nth(int64_t{1}, spec), env, state, dyn);
    const auto ft = xa_mty_field_type(
      al_head(r),
      al_nth(int64_t{2}, spec),
      al_nth(int64_t{3}, spec),
      al_nth(int64_t{4}, spec),
      xa_mty_cx(state, al_tail(r))
    );
    return xa_gtyp_cont(al_head(ft), env, kstk, state, al_tail(ft));
  } else if (al_equal(hd, "__xa_mdflt")) {
    const auto r = xa_mty_eval_dflt(spec, e, env, state, dyn);
    return xa_gtyp_cont(al_head(r), env, kstk, state, al_tail(r));
  } else if (al_equal(hd, "__xa_mchk")) {
    const auto r = xa_mty_sync(al_nth(int64_t{1}, spec), env, state, dyn);
    return xa_gtyp_cont("bool", env, kstk, state, al_tail(r));
  } else {
    const auto r = xa_mty_sync(al_nth(int64_t{1}, spec), env, state, dyn);
    [[maybe_unused]] const auto _a = xa_mty_analyze(
      al_head(r),
      al_nth(int64_t{2}, spec),
      al_nth(int64_t{3}, spec),
      xa_mty_cx(state, al_tail(r))
    );
    return xa_gtyp_eval(e, env, kstk, state, al_tail(r));
  }
}

