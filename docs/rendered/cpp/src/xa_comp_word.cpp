// [Alien pure view (cpp) | 78 fns, 0 structs | 0 effectful]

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
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_word_strbuf_rt_p(auto rtn);
[[nodiscard]] AlVal xa_word_push_rt_width(auto rtn);
[[nodiscard]] AlVal xa_word_pushf_rt_width(auto rtn);
[[nodiscard]] AlVal xa_air_h2l_word_pushf_p(auto cname, auto args, auto valtbl, auto dst);
[[nodiscard]] AlVal xa_air_h2l_word_emit_mulhi(auto a_op, auto b_op, auto a_fix, auto b_fix, auto a_const, auto b_const, auto dst, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_emit_push(auto args, auto k, auto kf, auto float_, auto ksb, auto dst, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_push_val(auto x_op, auto float_, auto kf, auto fail, auto src, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_push_raw(auto x_op, auto fk, auto fv, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_push_cold(auto args, auto uv, auto st);
[[nodiscard]] AlVal xa_air_h2l_emit_str_word(auto s_op, auto idx_op, auto is_i64_idx, auto known_str, auto known_fix_idx, auto const_k, auto ty, auto rtn, auto dst, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_emit_wide(auto ty, auto raw, auto sh, auto s_op, auto idx_op, auto is_i64_idx, auto rtn, auto dst, auto src, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_bounds_tr(auto ui_op, auto n, auto span, auto rebase, auto tblk, auto src, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_guard_trap(auto skip, auto gblk, auto s_op, auto idx_op, auto is_i64_idx, auto rtn, auto src, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_raw_idx(auto idx_op, auto is_i64_idx, auto const_k, auto st);
[[nodiscard]] AlVal xa_air_h2l_word_emit_u8load(auto v_op, auto idx_op, auto known_v, auto known_fix, auto const_k, auto width, auto rtn, auto dst, auto st);

/// Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
/// entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
[[nodiscard]] AlVal xa_word_builtin_info(auto name) {
  if (al_equal(name, "bytes-u16-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at");
  } else if (al_equal(name, "bytes-u56-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at");
  } else if (al_equal(name, "bytes-u16be-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at");
  } else if (al_equal(name, "bytes-u32be-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at");
  } else if (al_equal(name, "fxmulhi")) {
    return al_list(int64_t{2}, "rt_b_fxmulhi", "rt_clo_fxmulhi");
  } else if (al_equal(name, "strbuf-push-u16!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16");
  } else if (al_equal(name, "strbuf-push-u32!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32");
  } else if (al_equal(name, "strbuf-push-u56!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56");
  } else if (al_equal(name, "strbuf-push-u64!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64");
  } else if (al_equal(name, "bytes-f64-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at");
  } else if (al_equal(name, "bytes-f32-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at");
  } else if (al_equal(name, "bytes-f64be-at")) {
    return al_list(int64_t{2}, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at");
  } else if (al_equal(name, "f64-vec-make")) {
    return al_list(int64_t{2}, "rt_b_f64_vec_make", "rt_clo_f64_vec_make");
  } else if (al_equal(name, "vec-make")) {
    return al_list(int64_t{2}, "rt_b_vec_make", "rt_clo_vec_make");
  } else if (al_equal(name, "bytes-ascii-upcase")) {
    return al_list(int64_t{1}, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase");
  } else if (al_equal(name, "bytes-ascii-downcase")) {
    return al_list(int64_t{1}, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase");
  } else if (al_equal(name, "bytes-xxh32")) {
    return al_list(int64_t{4}, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32");
  } else if (al_equal(name, "bytes-xxh64")) {
    return al_list(int64_t{4}, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64");
  } else if (al_equal(name, "bytes-xxh64-low")) {
    return al_list(int64_t{4}, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low");
  } else if (al_equal(name, "strbuf-push-f64!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64");
  } else if (al_equal(name, "strbuf-push-f32!")) {
    return al_list(int64_t{2}, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32");
  } else if (al_equal(name, "bytes-aes128-ecb-block")) {
    return al_list(int64_t{2}, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block");
  } else if (al_equal(name, "bytes-aes128-gcm-seal")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal");
  } else if (al_equal(name, "bytes-aes128-gcm-open")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open");
  } else if (al_equal(name, "bytes-aes256-gcm-seal")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal");
  } else if (al_equal(name, "bytes-aes256-gcm-open")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open");
  } else if (al_equal(name, "bytes-aes128-gcm-seal-iv")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv");
  } else if (al_equal(name, "bytes-aes128-gcm-open-iv")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv");
  } else if (al_equal(name, "bytes-aes256-gcm-seal-iv")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv");
  } else if (al_equal(name, "bytes-aes256-gcm-open-iv")) {
    return al_list(int64_t{4}, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv");
  } else if (al_equal(name, "bytes-chacha20-poly1305-seal")) {
    return al_list(
      int64_t{4},
      "rt_b_bytes_chacha20_poly1305_seal",
      "rt_clo_bytes_chacha20_poly1305_seal"
    );
  } else if (al_equal(name, "bytes-chacha20-poly1305-open")) {
    return al_list(
      int64_t{4},
      "rt_b_bytes_chacha20_poly1305_open",
      "rt_clo_bytes_chacha20_poly1305_open"
    );
  } else if (al_equal(name, "bytes-aes256-gcm-siv-seal")) {
    return al_list(
      int64_t{4},
      "rt_b_bytes_aes256_gcm_siv_seal",
      "rt_clo_bytes_aes256_gcm_siv_seal"
    );
  } else if (al_equal(name, "bytes-aes256-gcm-siv-open")) {
    return al_list(
      int64_t{4},
      "rt_b_bytes_aes256_gcm_siv_open",
      "rt_clo_bytes_aes256_gcm_siv_open"
    );
  } else if (al_equal(name, "secret-slot-from-bytes")) {
    return al_list(int64_t{1}, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes");
  } else if (al_equal(name, "secret-slot-random")) {
    return al_list(int64_t{1}, "rt_b_secret_slot_random", "rt_clo_secret_slot_random");
  } else if (al_equal(name, "secret-slot-len")) {
    return al_list(int64_t{1}, "rt_b_secret_slot_len", "rt_clo_secret_slot_len");
  } else if (al_equal(name, "secret-slot-live-p")) {
    return al_list(int64_t{1}, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p");
  } else if (al_equal(name, "secret-slot-slice")) {
    return al_list(int64_t{3}, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice");
  } else if (al_equal(name, "secret-slot-concat")) {
    return al_list(int64_t{2}, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat");
  } else if (al_equal(name, "secret-slot-wipe!")) {
    return al_list(int64_t{1}, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe");
  } else if (al_equal(name, "secret-slot-aead-seal")) {
    return al_list(int64_t{5}, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal");
  } else if (al_equal(name, "secret-slot-aead-open")) {
    return al_list(int64_t{5}, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open");
  } else if (al_equal(name, "secret-slot-aead-seal-into")) {
    return al_list(
      int64_t{7},
      "rt_b_secret_slot_aead_seal_into",
      "rt_clo_secret_slot_aead_seal_into"
    );
  } else if (al_equal(name, "secret-slot-aead-open-into")) {
    return al_list(
      int64_t{7},
      "rt_b_secret_slot_aead_open_into",
      "rt_clo_secret_slot_aead_open_into"
    );
  } else if (al_equal(name, "secret-slot-hmac-into")) {
    return al_list(int64_t{3}, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into");
  } else if (al_equal(name, "secret-slot-hkdf-expand")) {
    return al_list(int64_t{4}, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand");
  } else if (al_equal(name, "secret-slot-hkdf-iv12")) {
    return al_list(int64_t{3}, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12");
  } else if (al_equal(name, "secret-slot-aes128-ecb")) {
    return al_list(int64_t{2}, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb");
  } else if (al_equal(name, "secret-slot-ct-eq")) {
    return al_list(int64_t{2}, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq");
  } else if (al_equal(name, "bytes-keccak-f1600")) {
    return al_list(int64_t{1}, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600");
  } else if (al_equal(name, "bytes-sha512")) {
    return al_list(int64_t{1}, "rt_b_bytes_sha512", "rt_clo_bytes_sha512");
  } else if (al_equal(name, "bytes-sha384")) {
    return al_list(int64_t{1}, "rt_b_bytes_sha384", "rt_clo_bytes_sha384");
  } else if (al_equal(name, "bytes-sha1")) {
    return al_list(int64_t{1}, "rt_b_bytes_sha1", "rt_clo_bytes_sha1");
  } else if (al_equal(name, "bytes-hmac-sha1")) {
    return al_list(int64_t{2}, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1");
  } else if (al_equal(name, "bytes-hmac-sha256-init")) {
    return al_list(int64_t{1}, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init");
  } else if (al_equal(name, "bytes-hmac-sha256-mac")) {
    return al_list(int64_t{2}, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac");
  } else if (al_equal(name, "bytes-blake2b")) {
    return al_list(int64_t{3}, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b");
  } else if (al_equal(name, "bytes-blake2b-param")) {
    return al_list(int64_t{5}, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param");
  } else if (al_equal(name, "bytes-modexp-ct")) {
    return al_list(int64_t{3}, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct");
  } else if (al_equal(name, "bytes-keccak-absorb")) {
    return al_list(int64_t{3}, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb");
  } else if (al_equal(name, "bytes-keccak-sponge")) {
    return al_list(int64_t{4}, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge");
  } else if (al_equal(name, "bytes-keccak-f1600-4x")) {
    return al_list(int64_t{1}, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x");
  } else if (al_equal(name, "bytes-keccak-xof4x")) {
    return al_list(int64_t{4}, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x");
  } else if (al_equal(name, "f64->bits")) {
    return al_list(int64_t{1}, "rt_b_f64_to_bits", "rt_clo_f64_to_bits");
  } else if (al_equal(name, "bits->f64")) {
    return al_list(int64_t{1}, "rt_b_bits_to_f64", "rt_clo_bits_to_f64");
  } else if (al_equal(name, "f16-bits->f32")) {
    return al_list(int64_t{1}, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32");
  } else if (al_equal(name, "f32->f16-bits")) {
    return al_list(int64_t{1}, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits");
  } else if (al_equal(name, "i64-popcnt")) {
    return al_list(int64_t{1}, "rt_b_i64_popcnt", "rt_clo_i64_popcnt");
  } else if (al_equal(name, "i64-ctz")) {
    return al_list(int64_t{1}, "rt_b_i64_ctz", "rt_clo_i64_ctz");
  } else if (al_equal(name, "i64-clz")) {
    return al_list(int64_t{1}, "rt_b_i64_clz", "rt_clo_i64_clz");
  } else if (al_equal(name, "crc32-ieee-str")) {
    return al_list(int64_t{4}, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str");
  } else if (al_equal(name, "crc32-ieee-u8-vec")) {
    return al_list(int64_t{4}, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec");
  } else if (al_equal(name, "adler32-update")) {
    return al_list(int64_t{4}, "rt_b_adler32_update", "rt_clo_adler32_update");
  } else if (al_equal(name, "adler32-combine")) {
    return al_list(int64_t{3}, "rt_b_adler32_combine", "rt_clo_adler32_combine");
  } else {
    return nullptr;
  }
}

/// The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
[[nodiscard]] AlVal xa_word_push_p(auto hn) {
  return xa_str_in(
    hn,
    "strbuf-push-u16!",
    "strbuf-push-u32!",
    "strbuf-push-u56!",
    "strbuf-push-u64!"
  );
}

/// The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
/// single rounding.
[[nodiscard]] AlVal xa_word_pushf_p(auto hn) {
  return xa_str_in(hn, "strbuf-push-f64!", "strbuf-push-f32!");
}

/// Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
/// fixnum (static type `i64`).
[[nodiscard]] AlVal xa_word_pure2_p(auto hn) {
  return xa_str_in(
    hn,
    "bytes-u16-at",
    "bytes-u32-at",
    "bytes-u56-at",
    "bytes-u16be-at",
    "bytes-u32be-at",
    "fxmulhi",
    "u8-vec-u16-at",
    "u8-vec-u32-at",
    "u8-vec-u56-at"
  );
}

/// The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
[[nodiscard]] AlVal xa_word_f64load_p(auto hn) {
  return xa_str_in(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at");
}

/// The ASCII case maps, each returning its argument itself when no byte changes.
[[nodiscard]] AlVal xa_word_case_p(auto hn) {
  return xa_str_in(hn, "bytes-ascii-upcase", "bytes-ascii-downcase");
}

/// The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64.
[[nodiscard]] AlVal xa_word_xxh_p(auto hn) {
  return xa_str_in(hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low");
}

/// The 4-argument AEAD seal/open builtins `(key nonce aad data)`.
[[nodiscard]] AlVal xa_word_aead4_p(auto hn) {
  return xa_str_in(
    hn,
    "bytes-aes128-gcm-seal",
    "bytes-aes128-gcm-open",
    "bytes-aes256-gcm-seal",
    "bytes-aes256-gcm-open",
    "bytes-aes128-gcm-seal-iv",
    "bytes-aes128-gcm-open-iv",
    "bytes-aes256-gcm-seal-iv",
    "bytes-aes256-gcm-open-iv",
    "bytes-chacha20-poly1305-seal",
    "bytes-chacha20-poly1305-open",
    "bytes-aes256-gcm-siv-seal",
    "bytes-aes256-gcm-siv-open"
  );
}

/// The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
/// `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
/// `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
[[nodiscard]] AlVal xa_word_keccak_p(auto hn, auto argc) {
  if (al_equal(hn, "bytes-keccak-f1600")) {
    return al_equal(argc, int64_t{1});
  } else if (al_equal(hn, "bytes-keccak-absorb")) {
    return al_equal(argc, int64_t{3});
  } else if (al_equal(hn, "bytes-keccak-sponge")) {
    return al_equal(argc, int64_t{4});
  } else if (al_equal(hn, "bytes-keccak-f1600-4x")) {
    return al_equal(argc, int64_t{1});
  } else if (al_equal(hn, "bytes-keccak-xof4x")) {
    return al_equal(argc, int64_t{4});
  } else {
    return nullptr;
  }
}

/// The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`.
[[nodiscard]] AlVal xa_word_sha512_p(auto hn) {
  return xa_str_in(hn, "bytes-sha512", "bytes-sha384");
}

/// The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`.
[[nodiscard]] AlVal xa_word_blake2b_p(auto hn, auto argc) {
  if (al_equal(hn, "bytes-blake2b")) {
    return al_equal(argc, int64_t{3});
  } else if (al_equal(hn, "bytes-blake2b-param")) {
    return al_equal(argc, int64_t{5});
  } else {
    return nullptr;
  }
}

/// The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`.
[[nodiscard]] AlVal xa_word_sha1_p(auto hn, auto argc) {
  if (al_equal(hn, "bytes-sha1")) {
    return al_equal(argc, int64_t{1});
  } else if (al_equal(hn, "bytes-hmac-sha1")) {
    return al_equal(argc, int64_t{2});
  } else {
    return nullptr;
  }
}

/// The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`.
[[nodiscard]] AlVal xa_word_hmac_keyed_p(auto hn, auto argc) {
  if (al_equal(hn, "bytes-hmac-sha256-init")) {
    return al_equal(argc, int64_t{1});
  } else if (al_equal(hn, "bytes-hmac-sha256-mac")) {
    return al_equal(argc, int64_t{2});
  } else {
    return nullptr;
  }
}

/// The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
[[nodiscard]] AlVal xa_word_modexp_p(auto hn, auto argc) {
  return (al_equal(hn, "bytes-modexp-ct") && al_equal(argc, int64_t{3}));
}

/// Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
/// f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
/// XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
/// f64 (`bits->f64`).
[[nodiscard]] AlVal xa_word_ret_type(auto hn, auto argc) {
  if (al_equal(argc, int64_t{2}) && al_truthy(xa_word_f64load_p(hn))) {
    return "f64";
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "f64-vec-make")) {
    return "f64-vec";
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "vec-make")) {
    return "vec";
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "bytes-aes128-ecb-block")) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_word_case_p(hn))) {
    return "str";
  } else if (al_equal(argc, int64_t{4}) && al_truthy(xa_word_xxh_p(hn))) {
    if (al_equal(hn, "bytes-xxh64")) {
      return "int";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) &&
    al_truthy(xa_str_in(
      hn,
      "bytes-aes128-gcm-seal",
      "bytes-aes256-gcm-seal",
      "bytes-aes128-gcm-seal-iv",
      "bytes-aes256-gcm-seal-iv",
      "bytes-chacha20-poly1305-seal",
      "bytes-aes256-gcm-siv-seal"
    ))) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) &&
    al_truthy(xa_str_in(hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len"))) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "secret-slot-concat")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{3}) && al_equal(hn, "secret-slot-slice")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{5}) && al_equal(hn, "secret-slot-aead-seal")) {
    return "str";
  } else if (al_equal(argc, int64_t{7}) && al_equal(hn, "secret-slot-aead-seal-into")) {
    return "u8-vec";
  } else if (al_equal(argc, int64_t{7}) && al_equal(hn, "secret-slot-aead-open-into")) {
    return "opt:u8-vec";
  } else if (al_equal(argc, int64_t{7}) && al_equal(hn, "i32-vec-argon2-fill-block")) {
    return "i32-vec";
  } else if (al_equal(argc, int64_t{3}) && al_equal(hn, "secret-slot-hmac-into")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "secret-slot-hkdf-expand")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{3}) && al_equal(hn, "secret-slot-hkdf-iv12")) {
    return "str";
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "secret-slot-aes128-ecb")) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) && al_equal(hn, "f64->bits")) {
    return "int";
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_str_in(hn, "bits->f64", "f16-bits->f32"))) {
    return "f64";
  } else if (al_equal(argc, int64_t{1}) && al_equal(hn, "f32->f16-bits")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{3}) && al_truthy(xa_str_in(hn, "f64-fma", "f32-fma"))) {
    return "f64";
  } else if (al_truthy(xa_word_keccak_p(hn, argc))) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_word_sha512_p(hn))) {
    return "str";
  } else if (al_truthy(xa_word_blake2b_p(hn, argc))) {
    return "str";
  } else if (al_truthy(xa_word_sha1_p(hn, argc))) {
    return "str";
  } else if (al_truthy(xa_word_hmac_keyed_p(hn, argc))) {
    return "str";
  } else if (al_truthy(xa_word_modexp_p(hn, argc))) {
    return "str";
  } else if (al_equal(argc, int64_t{4}) &&
    al_truthy(xa_str_in(hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"))) {
    return "i64-vec";
  } else if ((al_equal(argc, int64_t{4}) &&
      al_truthy(xa_str_in(hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update"))) ||
    (al_equal(argc, int64_t{3}) && al_equal(hn, "adler32-combine"))) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
/// offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
/// and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
/// `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
[[nodiscard]] AlVal xa_word_arg_type(auto hn, auto argc, auto idx) {
  if (al_equal(argc, int64_t{2}) && al_truthy(xa_word_f64load_p(hn))) {
    if (al_equal(idx, int64_t{0})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{2}) && al_truthy(xa_str_in(hn, "f64-vec-make", "vec-make"))) {
    if (al_equal(idx, int64_t{0})) {
      return int64_t{1};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "bytes-aes128-ecb-block")) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_word_case_p(hn))) {
    return "str";
  } else if (al_equal(argc, int64_t{4}) && al_truthy(xa_word_xxh_p(hn))) {
    if (al_equal(idx, int64_t{0})) {
      return "str";
    } else if (al_equal(idx, int64_t{3})) {
      return "int";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_truthy(xa_word_aead4_p(hn))) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) && al_equal(hn, "secret-slot-from-bytes")) {
    return "str";
  } else if (al_equal(argc, int64_t{1}) &&
    al_truthy(xa_str_in(
      hn,
      "secret-slot-random",
      "secret-slot-len",
      "secret-slot-live-p",
      "secret-slot-wipe!"
    ))) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "secret-slot-concat")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{3}) && al_equal(hn, "secret-slot-slice")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{5}) &&
    al_truthy(xa_str_in(hn, "secret-slot-aead-seal", "secret-slot-aead-open"))) {
    if (idx < int64_t{2}) {
      return int64_t{1};
    } else {
      return "str";
    }
  } else if (al_equal(argc, int64_t{7}) &&
    al_truthy(xa_str_in(hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into"))) {
    if (al_equal(idx, int64_t{0}) || al_equal(idx, int64_t{5})) {
      return "u8-vec";
    } else if (al_equal(idx, int64_t{3}) || al_equal(idx, int64_t{4})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{7}) && al_equal(hn, "i32-vec-argon2-fill-block")) {
    if (al_equal(idx, int64_t{0})) {
      return "i32-vec";
    } else if (al_equal(idx, int64_t{2}) || al_equal(idx, int64_t{4})) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{3}) &&
    al_truthy(xa_str_in(hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12"))) {
    if (idx < int64_t{2}) {
      return int64_t{1};
    } else {
      return "str";
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "secret-slot-hkdf-expand")) {
    if (al_equal(idx, int64_t{2})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "secret-slot-aes128-ecb")) {
    if (al_equal(idx, int64_t{0})) {
      return int64_t{1};
    } else {
      return "str";
    }
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "secret-slot-ct-eq")) {
    return int64_t{1};
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_str_in(hn, "bits->f64", "f16-bits->f32"))) {
    return "int";
  } else if (al_truthy(xa_word_keccak_p(hn, argc))) {
    if (al_equal(idx, int64_t{0})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{1}) && al_truthy(xa_word_sha512_p(hn))) {
    return "str";
  } else if (al_truthy(xa_word_blake2b_p(hn, argc))) {
    if (al_equal(idx, int64_t{1})) {
      return int64_t{1};
    } else {
      return "str";
    }
  } else if (al_truthy(xa_word_sha1_p(hn, argc))) {
    return "str";
  } else if (al_truthy(xa_word_hmac_keyed_p(hn, argc))) {
    return "str";
  } else if (al_truthy(xa_word_modexp_p(hn, argc))) {
    return "str";
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "i64-vec-ntt")) {
    if (al_equal(idx, int64_t{0})) {
      return "i64-vec";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "i64-vec-pqmul")) {
    if (idx < int64_t{3}) {
      return "i64-vec";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "i64-vec-ecc")) {
    if (al_equal(idx, int64_t{0})) {
      return "i64-vec";
    } else if (al_equal(idx, int64_t{1})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "crc32-ieee-str")) {
    if (al_equal(idx, int64_t{1})) {
      return "str";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "crc32-ieee-u8-vec")) {
    if (al_equal(idx, int64_t{1})) {
      return "u8-vec";
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{4}) && al_equal(hn, "adler32-update")) {
    if (al_equal(idx, int64_t{1})) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  } else if (al_equal(argc, int64_t{3}) && al_equal(hn, "adler32-combine")) {
    return int64_t{1};
  } else {
    return int64_t{0};
  }
}

/// Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
[[nodiscard]] AlVal xa_word_rt_f64_p(auto rtn) {
  return xa_str_in(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at");
}

/// Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`).
[[nodiscard]] AlVal xa_word_rt_bitop_p(auto rtn) {
  return xa_str_in(rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz");
}

/// AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil.
[[nodiscard]] AlVal xa_word_bitop_lop(auto rtn) {
  if (al_equal(rtn, "rt_b_i64_popcnt")) {
    return "l.popcnt";
  } else if (al_equal(rtn, "rt_b_i64_ctz")) {
    return "l.ctz";
  } else if (al_equal(rtn, "rt_b_i64_clz")) {
    return "l.clz";
  } else {
    return nullptr;
  }
}

/// Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64).
[[nodiscard]] AlVal xa_word_rt_bits_p(auto rtn) {
  return xa_str_in(rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64");
}

/// Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
/// (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
/// routine returns a builder or raises).
[[nodiscard]] AlVal xa_word_rt_kind(auto rtn) {
  if (al_truthy(xa_word_rt_f64_p(rtn)) || al_equal(rtn, "rt_b_bits_to_f64")) {
    return "f64";
  } else if (al_equal(rtn, "rt_b_f64_vec_make")) {
    return "f64-vec";
  } else if (al_equal(rtn, "rt_b_vec_make") || al_equal(rtn, "rt_b_list_to_vec")) {
    return "vec";
  } else if (al_truthy(xa_str_in(
    rtn,
    "rt_b_bytes_ascii_upcase",
    "rt_b_bytes_ascii_downcase",
    "rt_b_bytes_aes128_ecb_block",
    "rt_b_bytes_aes128_gcm_seal",
    "rt_b_bytes_aes256_gcm_seal",
    "rt_b_bytes_aes128_gcm_seal_iv",
    "rt_b_bytes_aes256_gcm_seal_iv",
    "rt_b_bytes_chacha20_poly1305_seal",
    "rt_b_bytes_aes256_gcm_siv_seal",
    "rt_b_secret_slot_aead_seal",
    "rt_b_secret_slot_aes128_ecb",
    "rt_b_secret_slot_hkdf_iv12",
    "rt_b_strbuf_to_str",
    "rt_fbip_strbuf_to_str",
    "rt_b_bytes_keccak_f1600",
    "rt_b_bytes_keccak_absorb",
    "rt_b_bytes_keccak_sponge",
    "rt_b_bytes_sha512",
    "rt_b_bytes_sha384",
    "rt_b_bytes_sha1",
    "rt_b_bytes_hmac_sha1",
    "rt_b_bytes_hmac_sha256_init",
    "rt_b_bytes_hmac_sha256_mac",
    "rt_b_bytes_blake2b",
    "rt_b_bytes_blake2b_param",
    "rt_b_bytes_modexp_ct",
    "rt_b_bytes_keccak_f1600_4x",
    "rt_b_bytes_keccak_xof4x"
  ))) {
    return "string";
  } else if (al_truthy(xa_word_rt_bitop_p(rtn)) ||
    al_truthy(xa_str_in(
      rtn,
      "rt_b_bytes_xxh32",
      "rt_b_bytes_xxh64_low",
      "rt_b_crc32_ieee_str",
      "rt_b_crc32_ieee_u8_vec",
      "rt_b_adler32_update",
      "rt_b_adler32_combine",
      "rt_b_secret_slot_from_bytes",
      "rt_b_secret_slot_random",
      "rt_b_secret_slot_len",
      "rt_b_secret_slot_slice",
      "rt_b_secret_slot_concat",
      "rt_b_secret_slot_hmac_into",
      "rt_b_secret_slot_hkdf_expand"
    ))) {
    return "fix";
  } else if (al_truthy(xa_str_in(
    rtn,
    "rt_b_u8_vec_set_u16",
    "rt_fbip_u8_vec_set_u16",
    "rt_b_u8_vec_set_u32",
    "rt_fbip_u8_vec_set_u32",
    "rt_b_u8_vec_set_u56",
    "rt_fbip_u8_vec_set_u56",
    "rt_b_u8_vec_copy",
    "rt_fbip_u8_vec_copy",
    "rt_b_u8_vec_fill",
    "rt_fbip_u8_vec_fill",
    "rt_b_secret_slot_aead_seal_into",
    "rt_fbip_secret_slot_aead_seal_into",
    "rt_b_u8_vec_byte_op",
    "rt_fbip_u8_vec_byte_op",
    "rt_b_u8_vec_lut256",
    "rt_fbip_u8_vec_lut256",
    "rt_b_u8_vec_swizzle4",
    "rt_fbip_u8_vec_swizzle4",
    "rt_b_u8_vec_deinterleave",
    "rt_fbip_u8_vec_deinterleave",
    "rt_b_u8_vec_interleave",
    "rt_fbip_u8_vec_interleave",
    "rt_b_u8_vec_macc_u8",
    "rt_fbip_u8_vec_macc_u8",
    "rt_b_u8_vec_resample_v16",
    "rt_fbip_u8_vec_resample_v16"
  ))) {
    return "u8-vec";
  } else if (al_truthy(xa_str_in(
    rtn,
    "rt_b_u8_vec_resample_h",
    "rt_fbip_u8_vec_resample_h",
    "rt_b_i32_vec_argon2_fill_block",
    "rt_fbip_i32_vec_argon2_fill_block"
  ))) {
    return "i32-vec";
  } else if (al_truthy(xa_word_strbuf_rt_p(rtn))) {
    return "strbuf";
  } else {
    return nullptr;
  }
}

/// Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
/// clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
[[nodiscard]] AlVal xa_word_strbuf_rt_p(auto rtn) {
  return al_and(
    al_is_str(rtn),
    [&]() -> AlVal {
      return al_or(
        al_string_eq_at(rtn, int64_t{0}, "rt_b_strbuf_push_"),
        [&]() -> AlVal {
          return al_or(
            al_string_eq_at(rtn, int64_t{0}, "rt_fbip_strbuf_push_"),
            [&]() -> AlVal {
              return xa_str_in(rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear");
            }
          );
        }
      );
    }
  );
}

/// AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
/// fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
[[nodiscard]] AlVal xa_word_rt_kind_fact(auto rtn) {
  const auto k = xa_word_rt_kind(rtn);
  if (al_equal(k, "vec") ||
    al_equal(k, "strbuf") ||
    al_equal(k, "u8-vec") ||
    al_equal(k, "i32-vec")) {
    return al_list("kind", k);
  } else {
    return nullptr;
  }
}

/// Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
[[nodiscard]] AlVal xa_word_rt_fix_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at"
  );
}

/// Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
/// labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
[[nodiscard]] AlVal xa_word_rt_fixres_p(auto rtn) {
  return al_or(
    xa_word_rt_fix_p(rtn),
    [&]() -> AlVal {
      return al_equal(xa_word_rt_kind(rtn), "fix");
    }
  );
}

/// Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
/// 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
[[nodiscard]] AlVal xa_word_rt_nogc_p(auto rtn) {
  return al_or(
    xa_word_rt_fix_p(rtn),
    [&]() -> AlVal {
      return al_or(
        xa_word_rt_bitop_p(rtn),
        [&]() -> AlVal {
          return al_or(
            al_equal(rtn, "rt_b_i64_bit_raw"),
            [&]() -> AlVal {
              return xa_str_in(
                rtn,
                "rt_w1d_strbuf_writable",
                "rt_aead_hw_probe",
                "rt_aead_aes128_ecb_hw",
                "rt_aead_aes128_gcm_hw",
                "rt_aead_aes256_gcm_hw",
                "rt_aead_chacha20_avx2",
                "rt_aead_chacha20_avx512",
                "rt_aead_aes256_gcm_siv_hw",
                "rt_argon2_fill_block_avx512",
                "rt_argon2_fill_block_avx2",
                "rt_media_hw_probe",
                "rt_crc32_ieee_hw",
                "rt_adler32_hw",
                "rt_r4_byte_op_hw",
                "rt_r4_swizzle4_hw",
                "rt_r4_deinterleave_hw",
                "rt_r4_interleave_hw",
                "rt_r4_macc_u8_hw",
                "rt_r4_resample_h_hw",
                "rt_r4_resample_v16_hw",
                "rt_b_crc32_ieee_str",
                "rt_b_crc32_ieee_u8_vec",
                "rt_b_adler32_update",
                "rt_b_adler32_combine",
                "rt_ext_bytes_len",
                "rt_ext_bytes_u8_at",
                "rt_ext_bytes_u16_at",
                "rt_ext_bytes_u32_at",
                "rt_ext_bytes_eq",
                "rt_ext_bytes_eq_str_at",
                "rt_ext_bytes_cmp_str_range",
                "rt_ext_bytes_crc32c"
              );
            }
          );
        }
      );
    }
  );
}

/// Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
/// AES-ECB, all of fixed arity two (backend ABI descriptors).
[[nodiscard]] AlVal xa_word_rt_arity2_p(auto rtn) {
  return al_or(
    xa_word_rt_fix_p(rtn),
    [&]() -> AlVal {
      return al_or(
        (xa_word_push_rt_width(rtn) > int64_t{0}),
        [&]() -> AlVal {
          return al_or(
            (xa_word_pushf_rt_width(rtn) > int64_t{0}),
            [&]() -> AlVal {
              return al_or(
                xa_word_rt_f64_p(rtn),
                [&]() -> AlVal {
                  return al_or(
                    xa_str_in(
                      rtn,
                      "rt_b_f64_vec_make",
                      "rt_b_vec_make",
                      "rt_b_bytes_aes128_ecb_block",
                      "rt_b_bytes_hmac_sha1",
                      "rt_b_bytes_hmac_sha256_mac",
                      "rt_b_secret_slot_aes128_ecb",
                      "rt_b_secret_slot_ct_eq",
                      "rt_b_secret_slot_concat",
                      "rt_ext_bytes_u8_at",
                      "rt_ext_bytes_u16_at",
                      "rt_ext_bytes_u32_at",
                      "rt_ext_bytes_i64_at",
                      "rt_ext_bytes_u64_at",
                      "rt_ext_bytes_eq"
                    ),
                    [&]() -> AlVal {
                      return (al_equal(rtn, "rt_keccak4x_hw") ||
                        al_equal(rtn, "rt_keccak1x_hw") ||
                        al_equal(rtn, "rt_keccak1x_avx512"));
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

/// Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
/// casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
/// and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
[[nodiscard]] AlVal xa_word_rt_arity1_p(auto rtn) {
  return al_or(
    xa_word_rt_bits_p(rtn),
    [&]() -> AlVal {
      return al_or(
        xa_word_rt_bitop_p(rtn),
        [&]() -> AlVal {
          return al_or(
            al_equal(rtn, "rt_b_i64_bit_raw"),
            [&]() -> AlVal {
              return xa_str_in(
                rtn,
                "rt_b_bytes_ascii_upcase",
                "rt_b_bytes_ascii_downcase",
                "rt_b_list_to_vec",
                "rt_w1d_strbuf_writable",
                "rt_w1d_vec_writable",
                "rt_w1d_in_nursery",
                "rt_aead_hw_probe",
                "rt_aead_aes128_ecb_hw",
                "rt_aead_aes128_gcm_hw",
                "rt_aead_aes256_gcm_hw",
                "rt_aead_chacha20_avx2",
                "rt_aead_chacha20_avx512",
                "rt_aead_aes256_gcm_siv_hw",
                "rt_b_bytes_keccak_f1600",
                "rt_b_bytes_sha512",
                "rt_b_bytes_sha384",
                "rt_b_bytes_sha1",
                "rt_b_bytes_hmac_sha256_init",
                "rt_sha512_hw_probe",
                "rt_b_bytes_keccak_f1600_4x",
                "rt_pqc_hw_probe",
                "rt_media_hw_probe",
                "rt_ext_bytes_from_str",
                "rt_ext_bytes_len",
                "rt_ffi_ext_bytes_wrap",
                "rt_b_secret_slot_from_bytes",
                "rt_b_secret_slot_random",
                "rt_b_secret_slot_len",
                "rt_b_secret_slot_live_p",
                "rt_b_secret_slot_wipe"
              );
            }
          );
        }
      );
    }
  );
}

/// The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
/// forms, each returning an i64-vec or raising.
[[nodiscard]] AlVal xa_word_ntt_rt_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_i64_vec_ntt",
    "rt_fbip_i64_vec_ntt",
    "rt_b_i64_vec_pqmul",
    "rt_fbip_i64_vec_pqmul",
    "rt_b_i64_vec_ecc",
    "rt_fbip_i64_vec_ecc"
  );
}

/// Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
/// SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
[[nodiscard]] AlVal xa_word_rt_arity3_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_bytes_keccak_absorb",
    "rt_b_bytes_blake2b",
    "rt_b_bytes_modexp_ct",
    "rt_b_adler32_combine",
    "rt_crc32_ieee_hw",
    "rt_b_secret_slot_hmac_into",
    "rt_b_secret_slot_hkdf_iv12",
    "rt_b_secret_slot_slice",
    "rt_b_u8_vec_set_u16",
    "rt_fbip_u8_vec_set_u16",
    "rt_b_u8_vec_set_u32",
    "rt_fbip_u8_vec_set_u32",
    "rt_b_u8_vec_set_u56",
    "rt_fbip_u8_vec_set_u56",
    "rt_ext_bytes_slice",
    "rt_ext_bytes_to_str",
    "rt_ext_bytes_eq_str_at"
  );
}

/// Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
/// u8-vec-copy, and R4 5-arg hardware leaves.
[[nodiscard]] AlVal xa_word_rt_arity5_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_bytes_blake2b_param",
    "rt_b_secret_slot_aead_seal",
    "rt_b_secret_slot_aead_open",
    "rt_b_u8_vec_copy",
    "rt_fbip_u8_vec_copy",
    "rt_b_u8_vec_eq_range",
    "rt_keccak1x_absorb_avx512",
    "rt_r4_swizzle4_hw",
    "rt_r4_macc_u8_hw"
  );
}

/// Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves.
[[nodiscard]] AlVal xa_word_rt_arity6_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_u8_vec_lut256",
    "rt_fbip_u8_vec_lut256",
    "rt_b_u8_vec_swizzle4",
    "rt_fbip_u8_vec_swizzle4",
    "rt_r4_byte_op_hw",
    "rt_r4_deinterleave_hw",
    "rt_r4_interleave_hw",
    "rt_r4_resample_h_hw",
    "rt_r4_resample_v16_hw"
  );
}

/// Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave.
[[nodiscard]] AlVal xa_word_rt_arity7_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_u8_vec_deinterleave",
    "rt_fbip_u8_vec_deinterleave",
    "rt_b_u8_vec_interleave",
    "rt_fbip_u8_vec_interleave",
    "rt_b_i32_vec_argon2_fill_block",
    "rt_fbip_i32_vec_argon2_fill_block"
  );
}

/// Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins.
[[nodiscard]] AlVal xa_word_rt_arity8_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_u8_vec_byte_op",
    "rt_fbip_u8_vec_byte_op",
    "rt_b_u8_vec_macc_u8",
    "rt_fbip_u8_vec_macc_u8",
    "rt_b_u8_vec_resample_h",
    "rt_fbip_u8_vec_resample_h",
    "rt_b_u8_vec_resample_v16",
    "rt_fbip_u8_vec_resample_v16"
  );
}

/// Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
/// Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
[[nodiscard]] AlVal xa_word_rt_arity4_p(auto rtn) {
  return xa_str_in(
    rtn,
    "rt_b_bytes_xxh32",
    "rt_b_bytes_xxh64",
    "rt_b_bytes_xxh64_low",
    "rt_b_bytes_aes128_gcm_seal",
    "rt_b_bytes_aes128_gcm_open",
    "rt_b_bytes_aes256_gcm_seal",
    "rt_b_bytes_aes256_gcm_open",
    "rt_b_bytes_aes128_gcm_seal_iv",
    "rt_b_bytes_aes128_gcm_open_iv",
    "rt_b_bytes_aes256_gcm_seal_iv",
    "rt_b_bytes_aes256_gcm_open_iv",
    "rt_b_bytes_chacha20_poly1305_seal",
    "rt_b_bytes_chacha20_poly1305_open",
    "rt_b_bytes_aes256_gcm_siv_seal",
    "rt_b_bytes_aes256_gcm_siv_open",
    "rt_ext_bytes_crc32c",
    "rt_ext_bytes_cmp_str_range",
    "rt_b_secret_slot_hkdf_expand",
    "rt_b_bytes_keccak_sponge",
    "rt_b_i64_vec_ntt",
    "rt_fbip_i64_vec_ntt",
    "rt_sha512_blocks_hw",
    "rt_sha512_blocks_avx512",
    "rt_argon2_fill_block_avx512",
    "rt_argon2_fill_block_avx2",
    "rt_b_bytes_keccak_xof4x",
    "rt_ntt_avx2",
    "rt_b_i64_vec_pqmul",
    "rt_fbip_i64_vec_pqmul",
    "rt_b_i64_vec_ecc",
    "rt_fbip_i64_vec_ecc",
    "rt_b_crc32_ieee_str",
    "rt_b_crc32_ieee_u8_vec",
    "rt_b_adler32_update",
    "rt_adler32_hw",
    "rt_b_u8_vec_fill",
    "rt_fbip_u8_vec_fill"
  );
}

/// True when both backend kits give runtime label `rtn` the fixed arity `n`.
[[nodiscard]] AlVal xa_word_abi_arity_ok_p(auto rtn, auto n) {
  return ((xa_be_x64_rt_fixed_arity_1(rtn) == n) && (xa_be_a64_rt_fixed_arity_1(rtn) == n));
}

/// Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
/// appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
[[nodiscard]] AlVal xa_word_abi_selftest() {
  if (al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh32", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64_low", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_strbuf_push_f64", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_strbuf_push_f32", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_f64_to_bits", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bits_to_f64", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_popcnt", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_ctz", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_clz", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_bit_raw", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b_param", int64_t{5})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_sha1", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha1", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_init", int64_t{1})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_mac", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_modexp_ct", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_str", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_u8_vec", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_update", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_combine", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u16_at", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u32_at", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u56_at", int64_t{2})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u16", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u16", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u32", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u32", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u56", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u56", int64_t{3})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_copy", int64_t{5})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_copy", int64_t{5})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_fill", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_fill", int64_t{4})) &&
    al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_eq_range", int64_t{5}))) {
    return true;
  } else {
    throw std::runtime_error(al_str("x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)"));
  }
}

/// Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
[[nodiscard]] AlVal xa_word_push_rt_width(auto rtn) {
  if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16"))) {
    return int64_t{2};
  } else if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32"))) {
    return int64_t{4};
  } else if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56"))) {
    return int64_t{7};
  } else if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64"))) {
    return int64_t{8};
  } else {
    return int64_t{0};
  }
}

/// Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label.
[[nodiscard]] AlVal xa_word_pushf_rt_width(auto rtn) {
  if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64"))) {
    return int64_t{8};
  } else if (al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32"))) {
    return int64_t{4};
  } else {
    return int64_t{0};
  }
}

/// Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0.
[[nodiscard]] AlVal xa_word_u8load_width(auto rtn) {
  if (al_equal(rtn, "rt_b_u8_vec_u16_at")) {
    return int64_t{2};
  } else if (al_equal(rtn, "rt_b_u8_vec_u32_at")) {
    return int64_t{4};
  } else if (al_equal(rtn, "rt_b_u8_vec_u56_at")) {
    return int64_t{7};
  } else {
    return int64_t{0};
  }
}

/// Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0.
[[nodiscard]] AlVal xa_word_u8set_width(auto rtn) {
  if (al_equal(rtn, "rt_fbip_u8_vec_set_u16")) {
    return int64_t{2};
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u32")) {
    return int64_t{4};
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u56")) {
    return int64_t{7};
  } else {
    return int64_t{0};
  }
}

/// Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
/// loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
[[nodiscard]] AlVal xa_word_load_rt_kind(auto rtn) {
  if (al_equal(rtn, "rt_b_bytes_u32_at")) {
    return "i32";
  } else if (al_equal(rtn, "rt_b_bytes_u16_at")) {
    return "i16";
  } else if (al_equal(rtn, "rt_b_bytes_u56_at")) {
    return "u56";
  } else if (al_equal(rtn, "rt_b_bytes_u16be_at")) {
    return "be16";
  } else if (al_equal(rtn, "rt_b_bytes_u32be_at")) {
    return "be32";
  } else if (al_equal(rtn, "rt_b_bytes_i64_at")) {
    return "i64s";
  } else if (al_equal(rtn, "rt_b_bytes_u64_at")) {
    return "u64";
  } else {
    return nullptr;
  }
}

/// Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
/// a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
/// each with two tagged `val` arguments.
[[nodiscard]] AlVal xa_air_h2l_word_p(auto cname, auto args, auto orig_args, auto ak1, auto kmap, auto valtbl, auto dst) {
  return al_and(
    (xa_list_len(args) == int64_t{3}),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val"),
        [&]() -> AlVal {
          return al_and(
            al_equal(xa_air_v_op_type(al_nth(int64_t{2}, args), valtbl), "val"),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                if (!al_is_null(xa_word_load_rt_kind(cname))) {
                  return xa_air_h2l_arg_kind_p(int64_t{1}, ak1, orig_args, args, kmap, "string");
                } else if (xa_word_u8load_width(cname) > int64_t{0}) {
                  return ((!al_is_null(dst)) && al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")));
                } else if (al_equal(cname, "rt_b_fxmulhi")) {
                  return (!al_is_null(dst));
                } else if (xa_word_push_rt_width(cname) > int64_t{0}) {
                  return (al_string_eq_at(cname, int64_t{0}, "rt_fbip_") &&
                    (!al_is_null(dst)) &&
                    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")));
                } else if (xa_word_pushf_rt_width(cname) > int64_t{0}) {
                  return xa_air_h2l_word_pushf_p(cname, args, valtbl, dst);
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

/// Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
/// tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
/// its value from `f64-unbox-map` when the producer's box was elided.
[[nodiscard]] AlVal xa_air_h2l_word_pushf_p(auto cname, auto args, auto valtbl, auto dst) {
  return (al_string_eq_at(cname, int64_t{0}, "rt_fbip_") &&
    (xa_word_pushf_rt_width(cname) > int64_t{0}) &&
    (xa_list_len(args) == int64_t{3}) &&
    (!al_is_null(dst)) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")) &&
    al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val") &&
    al_equal(xa_air_v_op_type(al_nth(int64_t{2}, args), valtbl), "val"));
}

/// Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
[[nodiscard]] AlVal xa_air_h2l_word_emit(auto cname, auto args, auto orig_args, auto ak1, auto ak2, auto kmap, auto valtbl, auto blocks, auto dst, auto st) {
  const auto a1 = al_nth(int64_t{1}, args);
  const auto a2 = al_nth(int64_t{2}, args);
  const auto c2 = xa_air_h2l_const_fixnum(a2, valtbl, blocks);
  const auto kf2 = al_or(
    al_equal(ak2, "fix"),
    [&]() -> AlVal {
      return al_or(
        xa_air_h2l_op_is_kind_p(a2, kmap, "fix"),
        [&]() -> AlVal {
          return xa_air_h2l_op_known_fix_p(a2, valtbl, blocks);
        }
      );
    }
  );
  const auto lk = xa_word_load_rt_kind(cname);
  const auto u8w = xa_word_u8load_width(cname);
  if (!al_is_null(lk)) {
    const auto ck = xa_air_h2l_const_nonneg_idx(a2, nullptr, c2, int64_t{268435450});
    return xa_air_h2l_emit_str_word(a1, a2, nullptr, true, kf2, ck, lk, cname, dst, st);
  } else if (u8w > int64_t{0}) {
    const auto ck = xa_air_h2l_const_nonneg_idx(a2, nullptr, c2, int64_t{268435450});
    const auto kv = xa_air_h2l_arg_kind_p(int64_t{1}, ak1, orig_args, args, kmap, "u8-vec");
    return xa_air_h2l_word_emit_u8load(a1, a2, kv, kf2, ck, u8w, cname, dst, st);
  } else if (al_equal(cname, "rt_b_fxmulhi")) {
    const auto c1 = xa_air_h2l_const_fixnum(a1, valtbl, blocks);
    return xa_air_h2l_word_emit_mulhi(
      a1,
      a2,
      al_or(
        (!al_is_null(c1)),
        [&]() -> AlVal {
          return xa_air_h2l_arg_fix_p(int64_t{1}, ak1, orig_args, args, kmap, valtbl, blocks);
        }
      ),
      al_or((!al_is_null(c2)), [&]() -> AlVal { return kf2; }),
      c1,
      c2,
      dst,
      st
    );
  } else if (xa_word_pushf_rt_width(cname) > int64_t{0}) {
    return xa_air_h2l_word_emit_push(
      args,
      xa_word_pushf_rt_width(cname),
      xa_air_h2l_arg_kind_p(int64_t{2}, ak2, orig_args, args, kmap, "f64"),
      true,
      xa_air_h2l_arg_kind_p(int64_t{1}, ak1, orig_args, args, kmap, "strbuf"),
      dst,
      st
    );
  } else {
    return xa_air_h2l_word_emit_push(
      args,
      xa_word_push_rt_width(cname),
      kf2,
      nullptr,
      xa_air_h2l_arg_kind_p(int64_t{1}, ak1, orig_args, args, kmap, "strbuf"),
      dst,
      st
    );
  }
}

/// `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
/// three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
/// equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
[[nodiscard]] AlVal xa_air_h2l_word_emit_mulhi(auto a_op, auto b_op, auto a_fix, auto b_fix, auto a_const, auto b_const, auto dst, auto st) {
  const auto gr = xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st);
  const auto hr = xa_air_h2l_emit_fresh(
    "i64",
    "l.mulh",
    al_list(al_nth(int64_t{0}, gr), al_nth(int64_t{1}, gr)),
    al_nth(int64_t{2}, gr)
  );
  const auto sr = xa_air_h2l_emit_fresh(
    "i64",
    "l.shl",
    al_list(al_list(al_sym("var"), al_head(hr)), al_list(al_sym("imm-i"), int64_t{1})),
    al_tail(hr)
  );
  const auto mr = xa_air_h2l_emit_fresh(
    "i64",
    "l.and",
    al_list(al_list(al_sym("var"), al_head(sr)), al_list(al_sym("imm-i"), int64_t{-8})),
    al_tail(sr)
  );
  return xa_air_h2l_emit_dst(
    dst,
    "val",
    "l.fix.word",
    al_list(al_list(al_sym("var"), al_head(mr))),
    al_list(al_list("tag0", true)),
    al_tail(mr)
  );
}

/// Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
[[nodiscard]] AlVal xa_air_h2l_word_guard(auto cmp, auto args, auto fail, auto src, auto st) {
  const auto test = xa_air_h2l_emit_fresh("b1", cmp, args, st);
  const auto next = xa_air_h2l_fresh_blk(al_tail(test));
  [[maybe_unused]] const auto _x_th_1 = al_tail(next);
  [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_close_blk(
    xa_air_h2l_br_term(al_head(test), al_head(next), nullptr, fail, nullptr, src),
    _x_th_1
  );
  return xa_air_h2l_open_blk(al_head(next), nullptr, nullptr, _x_th_2);
}

/// In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
/// packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
/// arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
/// `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
/// the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
/// branches to `fail`.
[[nodiscard]] AlVal xa_air_h2l_word_owner_guard(auto v_op, auto fail, auto src, auto st) {
  const auto vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(v_op), st);
  const auto obj = xa_air_h2l_emit_fresh(
    "i64",
    "l.sub",
    al_list(al_list(al_sym("var"), al_head(vw)), al_list(al_sym("imm-i"), int64_t{5})),
    al_tail(vw)
  );
  const auto own = xa_air_h2l_emit_fresh(
    "i64",
    "call.rt",
    al_list(
      al_list(al_sym("imm-sym"), "rt_w1d_vec_writable"),
      al_list(al_sym("var"), al_head(obj))
    ),
    al_tail(obj)
  );
  return xa_air_h2l_word_guard(
    "l.ne",
    al_list(al_list(al_sym("var"), al_head(own)), al_list(al_sym("imm-i"), int64_t{0})),
    fail,
    src,
    al_tail(own)
  );
}

/// Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
/// one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
[[nodiscard]] AlVal xa_air_h2l_word_push_store(auto sb_op, auto n_op, auto raw_op, auto k, auto st) {
  const auto sty = [&]() -> AlVal {
    if (k == int64_t{2}) {
      return "i16";
    } else if (k == int64_t{4}) {
      return "i32";
    } else {
      return "i64";
    }
  }();
  const auto vr = [&]() -> AlVal {
    if (al_equal(sty, "i64")) {
      return al_cons(raw_op, st);
    } else {
      const auto tr = xa_air_h2l_emit_fresh(
        sty,
        "l.trunc",
        al_list(al_list(al_sym("imm-type"), sty), raw_op),
        st
      );
      return al_cons(al_list(al_sym("var"), al_head(tr)), al_tail(tr));
    }
  }();
  return xa_air_h2l_emit_facts(
    nullptr,
    "l.storex",
    al_list(
      al_list(al_sym("imm-type"), sty),
      sb_op,
      n_op,
      al_list(al_sym("imm-i"), int64_t{1}),
      al_list(al_sym("imm-i"), int64_t{19}),
      al_head(vr)
    ),
    nullptr,
    nullptr,
    al_tail(vr)
  );
}

/// Inline an affine strbuf integer or float append into a writable builder with room for the store
/// (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
/// inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
/// builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
/// an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
/// those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
/// subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
/// pass (xa-air-opt-pwf-fn) elides.
[[nodiscard]] AlVal xa_air_h2l_word_emit_push(auto args, auto k, auto kf, auto float_, auto ksb, auto dst, auto st) {
  const auto sb_op = al_nth(int64_t{1}, args);
  const auto x_op = al_nth(int64_t{2}, args);
  const auto uv = al_if(al_truthy(float_), [&]() { return xa_air_h2l_lookup_unboxed_f64(x_op, st); }, [&]() { return nullptr; });
  const auto src = xa_air_h2l_st_src(st);
  const auto slow = xa_air_h2l_fresh_blk(st);
  const auto fail = al_head(slow);
  const auto join = xa_air_h2l_fresh_blk(al_tail(slow));
  const auto xr = xa_air_h2l_word_push_val(x_op, float_, kf, fail, src, al_tail(join));
  const auto sbm = xa_air_h2l_emit_fresh(
    "i64",
    "l.tc.load",
    al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("imm-sym"), "sandbox")),
    al_tail(xr)
  );
  const auto s0 = xa_air_h2l_word_guard(
    "l.ne",
    al_list(al_list(al_sym("var"), al_head(sbm)), al_list(al_sym("imm-i"), int64_t{2})),
    fail,
    src,
    al_tail(sbm)
  );
  const auto s1 = al_if(al_truthy(ksb), [&]() { return s0; }, [&]() { return xa_air_h2l_emit_subtag_guard(sb_op, int64_t{208}, fail, src, s0); });
  const auto s3 = xa_air_h2l_word_owner_guard(sb_op, fail, src, s1);
  const auto nr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), sb_op, al_list(al_sym("imm-i"), int64_t{3})),
    s3
  );
  const auto capr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      sb_op,
      al_list(al_sym("imm-i"), int64_t{11})
    ),
    al_tail(nr)
  );
  const auto endr = xa_air_h2l_emit_fresh(
    "i64",
    "l.add",
    al_list(
      al_list(al_sym("var"), al_head(nr)),
      al_list(
        al_sym("imm-i"),
        al_if((k == int64_t{7}), [&]() { return int64_t{8}; }, [&]() { return k; })
      )
    ),
    al_tail(capr)
  );
  const auto s4 = xa_air_h2l_word_guard(
    "l.ule",
    al_list(al_list(al_sym("var"), al_head(endr)), al_list(al_sym("var"), al_head(capr))),
    fail,
    src,
    al_tail(endr)
  );
  const auto rw = xa_air_h2l_word_push_raw(
    x_op,
    al_if(al_truthy(float_), [&]() { return k; }, [&]() { return int64_t{0}; }),
    al_head(xr),
    s4
  );
  const auto s5 = xa_air_h2l_word_push_store(
    sb_op,
    al_list(al_sym("var"), al_head(nr)),
    al_head(rw),
    k,
    al_tail(rw)
  );
  const auto n1 = xa_air_h2l_emit_fresh(
    "i64",
    "l.add",
    al_list(al_list(al_sym("var"), al_head(nr)), al_list(al_sym("imm-i"), k)),
    s5
  );
  const auto s6 = xa_air_h2l_emit_facts(
    nullptr,
    "l.store",
    al_list(
      al_list(al_sym("imm-type"), "i64"),
      sb_op,
      al_list(al_sym("imm-i"), int64_t{3}),
      al_list(al_sym("var"), al_head(n1))
    ),
    nullptr,
    nullptr,
    al_tail(n1)
  );
  const auto s7 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(al_head(join), al_list(xa_air_v_op_arg1(sb_op)), src),
    s6
  );
  const auto s8 = xa_air_h2l_open_blk(fail, nullptr, al_list("cold"), s7);
  const auto ret = xa_air_h2l_word_push_cold(args, uv, s8);
  const auto s9 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(al_head(join), al_list(al_head(ret)), src),
    al_tail(ret)
  );
  return xa_air_h2l_open_blk(al_head(join), al_list(al_list(dst, "val", nullptr)), nullptr, s9);
}

/// Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
/// `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
/// checked f64 box; anything else, an integer included, branches to `fail`).
[[nodiscard]] AlVal xa_air_h2l_word_push_val(auto x_op, auto float_, auto kf, auto fail, auto src, auto st) {
  if (al_truthy(float_)) {
    return xa_air_h2l_unbox_f64_chk(x_op, kf, fail, src, st);
  } else if (al_truthy(kf)) {
    return al_cons(nullptr, st);
  } else {
    return al_cons(nullptr, xa_air_h2l_emit_fix_guard(x_op, fail, src, st));
  }
}

/// Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
/// bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
[[nodiscard]] AlVal xa_air_h2l_word_push_raw(auto x_op, auto fk, auto fv, auto st) {
  if (fk == int64_t{8}) {
    const auto b = xa_air_h2l_emit_fresh(
      "i64",
      "l.bitcast",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), fv)),
      st
    );
    return al_cons(al_list(al_sym("var"), al_head(b)), al_tail(b));
  } else if (fk == int64_t{4}) {
    const auto c = xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", al_list(al_list(al_sym("var"), fv)), st);
    const auto b = xa_air_h2l_emit_fresh(
      "i32",
      "l.bitcast",
      al_list(al_list(al_sym("imm-type"), "i32"), al_list(al_sym("var"), al_head(c))),
      al_tail(c)
    );
    const auto z = xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(b))),
      al_tail(b)
    );
    return al_cons(al_list(al_sym("var"), al_head(z)), al_tail(z));
  } else {
    const auto xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(x_op), st);
    const auto raw = xa_air_h2l_emit_fresh(
      "i64",
      "l.sar",
      al_list(al_list(al_sym("var"), al_head(xw)), al_list(al_sym("imm-i"), int64_t{3})),
      al_tail(xw)
    );
    return al_cons(al_list(al_sym("var"), al_head(raw)), al_tail(raw));
  }
}

/// Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
/// `uv` (nil when the operand is an ordinary tagged value).
[[nodiscard]] AlVal xa_air_h2l_word_push_cold(auto args, auto uv, auto st) {
  if (al_is_null(uv)) {
    return xa_air_h2l_emit_fresh("val", "call.rt", args, st);
  } else {
    const auto bx = xa_air_h2l_box_f64_to(uv, nullptr, nullptr, nullptr, st);
    return xa_air_h2l_emit_fresh(
      "val",
      "call.rt",
      al_list(
        al_nth(int64_t{0}, args),
        al_nth(int64_t{1}, args),
        al_list(al_sym("var"), al_head(bx))
      ),
      al_tail(bx)
    );
  }
}

/// Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
[[nodiscard]] AlVal xa_air_h2l_word_span(auto ty) {
  if (al_equal(ty, "i8")) {
    return int64_t{1};
  } else if (al_truthy(xa_str_in(ty, "i16", "be16"))) {
    return int64_t{2};
  } else if (al_equal(ty, "u56")) {
    return int64_t{7};
  } else if (al_truthy(xa_str_in(ty, "i64s", "u64"))) {
    return int64_t{8};
  } else {
    return int64_t{4};
  }
}

/// `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
/// pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
/// neither touches a byte past the string (both stay inside the length word at offset 0).
[[nodiscard]] AlVal xa_air_h2l_word_mem(auto ty) {
  if (al_equal(ty, "u56")) {
    return al_cons("i64", int64_t{13});
  } else if (al_equal(ty, "be16")) {
    return al_cons("i32", int64_t{12});
  } else if (al_equal(ty, "be32")) {
    return al_cons("i32", int64_t{14});
  } else if (al_truthy(xa_str_in(ty, "i64s", "u64"))) {
    return al_cons("i64", int64_t{14});
  } else {
    return al_cons(ty, int64_t{14});
  }
}

/// Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
/// the whole word): `(var . state)`.
[[nodiscard]] AlVal xa_air_h2l_word_value(auto ty, auto mty, auto wv, auto st) {
  if (al_truthy(xa_str_in(ty, "i64s", "u64"))) {
    return al_cons(wv, st);
  } else if (al_equal(ty, "u56")) {
    return xa_air_h2l_emit_fresh(
      "i64",
      "l.shr",
      al_list(al_list(al_sym("var"), wv), al_list(al_sym("imm-i"), int64_t{8})),
      st
    );
  } else if (al_truthy(xa_str_in(ty, "be16", "be32"))) {
    const auto sw = xa_air_h2l_emit_fresh(mty, "l.bswap", al_list(al_list(al_sym("var"), wv)), st);
    const auto zr = xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(sw))),
      al_tail(sw)
    );
    if (al_equal(ty, "be32")) {
      return zr;
    } else {
      return xa_air_h2l_emit_fresh(
        "i64",
        "l.and",
        al_list(al_list(al_sym("var"), al_head(zr)), al_list(al_sym("imm-i"), int64_t{65535})),
        al_tail(zr)
      );
    }
  } else {
    return xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), wv)),
      st
    );
  }
}

/// Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
/// positioned in the block where both passed; a failed check branches to `sblk`.
[[nodiscard]] AlVal xa_air_h2l_word_str_guards(auto s_op, auto idx_op, auto known_str, auto idx_known, auto sblk, auto src, auto st1) {
  if (al_truthy(known_str) && al_truthy(idx_known)) {
    return st1;
  } else if (al_truthy(known_str)) {
    const auto brl = xa_air_h2l_fresh_blk(st1);
    const auto lblk = al_head(brl);
    const auto wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(idx_op), al_tail(brl));
    const auto itr = xa_air_h2l_emit_fresh(
      "i64",
      "l.and",
      al_list(al_list(al_sym("var"), al_head(wir)), al_list(al_sym("imm-i"), int64_t{7})),
      al_tail(wir)
    );
    const auto ifr = xa_air_h2l_emit_fresh(
      "b1",
      "l.eq",
      al_list(al_list(al_sym("var"), al_head(itr)), al_list(al_sym("imm-i"), int64_t{0})),
      al_tail(itr)
    );
    const auto s0 = xa_air_h2l_close_blk(
      xa_air_h2l_br_term(al_head(ifr), lblk, nullptr, sblk, nullptr, src),
      al_tail(ifr)
    );
    return xa_air_h2l_open_blk(lblk, nullptr, nullptr, s0);
  } else {
    const auto brl = xa_air_h2l_fresh_blk(st1);
    const auto lblk = al_head(brl);
    const auto wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(s_op), al_tail(brl));
    const auto tgr = xa_air_h2l_emit_fresh(
      "i64",
      "l.and",
      al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{7})),
      al_tail(wr)
    );
    const auto i2r = xa_air_h2l_emit_fresh(
      "b1",
      "l.eq",
      al_list(al_list(al_sym("var"), al_head(tgr)), al_list(al_sym("imm-i"), int64_t{2})),
      al_tail(tgr)
    );
    const auto s0 = [&]() -> AlVal {
      if (al_truthy(idx_known)) {
        return xa_air_h2l_close_blk(
          xa_air_h2l_br_term(al_head(i2r), lblk, nullptr, sblk, nullptr, src),
          al_tail(i2r)
        );
      } else {
        const auto brix = xa_air_h2l_fresh_blk(al_tail(i2r));
        const auto ixblk = al_head(brix);
        const auto s0a = xa_air_h2l_close_blk(
          xa_air_h2l_br_term(al_head(i2r), ixblk, nullptr, sblk, nullptr, src),
          al_tail(brix)
        );
        const auto s0b = xa_air_h2l_open_blk(ixblk, nullptr, nullptr, s0a);
        const auto wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(idx_op), s0b);
        const auto itr = xa_air_h2l_emit_fresh(
          "i64",
          "l.and",
          al_list(al_list(al_sym("var"), al_head(wir)), al_list(al_sym("imm-i"), int64_t{7})),
          al_tail(wir)
        );
        const auto ifr = xa_air_h2l_emit_fresh(
          "b1",
          "l.eq",
          al_list(al_list(al_sym("var"), al_head(itr)), al_list(al_sym("imm-i"), int64_t{0})),
          al_tail(itr)
        );
        return xa_air_h2l_close_blk(
          xa_air_h2l_br_term(al_head(ifr), lblk, nullptr, sblk, nullptr, src),
          al_tail(ifr)
        );
      }
    }();
    return xa_air_h2l_open_blk(lblk, nullptr, nullptr, s0);
  }
}

/// The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
/// `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
/// word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
[[nodiscard]] AlVal xa_air_h2l_word_fix_check(auto ty, auto raw, auto sh, auto sblk, auto src, auto st) {
  if (al_equal(ty, "i64s")) {
    const auto back = xa_air_h2l_emit_fresh(
      "i64",
      "l.sar",
      al_list(al_list(al_sym("var"), sh), al_list(al_sym("imm-i"), int64_t{3})),
      st
    );
    return xa_air_h2l_word_guard(
      "l.eq",
      al_list(al_list(al_sym("var"), al_head(back)), al_list(al_sym("var"), raw)),
      sblk,
      src,
      al_tail(back)
    );
  } else if (al_equal(ty, "u64")) {
    const auto top = xa_air_h2l_emit_fresh(
      "i64",
      "l.shr",
      al_list(al_list(al_sym("var"), raw), al_list(al_sym("imm-i"), int64_t{60})),
      st
    );
    return xa_air_h2l_word_guard(
      "l.eq",
      al_list(al_list(al_sym("var"), al_head(top)), al_list(al_sym("imm-i"), int64_t{0})),
      sblk,
      src,
      al_tail(top)
    );
  } else {
    return st;
  }
}

/// Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
/// reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
/// 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
[[nodiscard]] AlVal xa_air_h2l_emit_str_word(auto s_op, auto idx_op, auto is_i64_idx, auto known_str, auto known_fix_idx, auto const_k, auto ty, auto rtn, auto dst, auto st) {
  const auto src = xa_air_h2l_st_src(st);
  const auto has_const_k = (!al_is_null(const_k));
  const auto span = xa_air_h2l_word_span(ty);
  const auto mem = xa_air_h2l_word_mem(ty);
  const auto idx_known = al_or(
    is_i64_idx,
    [&]() -> AlVal {
      return al_or(known_fix_idx, [&]() -> AlVal { return has_const_k; });
    }
  );
  const auto brg = xa_air_h2l_fresh_blk(st);
  const auto brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, al_tail(brg));
  const auto st4 = xa_air_h2l_word_str_guards(
    s_op,
    idx_op,
    known_str,
    idx_known,
    al_head(brg),
    src,
    al_tail(brt)
  );
  const auto uir = xa_air_h2l_word_raw_idx(idx_op, is_i64_idx, const_k, st4);
  const auto lr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), s_op, al_list(al_sym("imm-i"), int64_t{6})),
    al_tail(uir)
  );
  const auto cr = xa_air_h2l_word_bounds_tr(
    al_head(uir),
    al_head(lr),
    span,
    ((span == int64_t{1}) && (!al_truthy(has_const_k))),
    al_head(brt),
    src,
    al_tail(lr)
  );
  const auto st5 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_tail(al_tail(cr));
    [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_finish_local_trap_blk("bounds", al_head(brt), src, _x_th_1);
    return xa_air_h2l_word_guard_trap(
      al_and(known_str, [&]() -> AlVal { return idx_known; }),
      al_head(brg),
      s_op,
      idx_op,
      is_i64_idx,
      rtn,
      src,
      _x_th_2
    );
  }();
  const auto st6 = xa_air_h2l_open_blk(
    al_head(cr),
    al_if(al_is_null(al_nth(int64_t{1}, cr)), [&]() { return nullptr; }, [&]() { return al_list(al_list(al_nth(int64_t{1}, cr), "i64", nullptr)); }),
    nullptr,
    st5
  );
  const auto ui_op = al_if(al_is_null(al_nth(int64_t{1}, cr)), [&]() { return al_head(uir); }, [&]() { return al_list(al_sym("var"), al_nth(int64_t{1}, cr)); });
  const auto b8r = [&]() -> AlVal {
    if (al_truthy(has_const_k)) {
      return xa_air_h2l_emit_fresh(
        al_head(mem),
        "l.load",
        al_list(
          al_list(al_sym("imm-type"), al_head(mem)),
          s_op,
          al_list(al_sym("imm-i"), (al_tail(mem) + const_k))
        ),
        st6
      );
    } else {
      return xa_air_h2l_emit_fresh(
        al_head(mem),
        "l.loadx",
        al_list(
          al_list(al_sym("imm-type"), al_head(mem)),
          s_op,
          ui_op,
          al_list(al_sym("imm-i"), int64_t{1}),
          al_list(al_sym("imm-i"), al_tail(mem))
        ),
        st6
      );
    }
  }();
  const auto zr = xa_air_h2l_word_value(ty, al_head(mem), al_head(b8r), al_tail(b8r));
  const auto shr = xa_air_h2l_emit_fresh(
    "i64",
    "l.shl",
    al_list(al_list(al_sym("var"), al_head(zr)), al_list(al_sym("imm-i"), int64_t{3})),
    al_tail(zr)
  );
  if (al_truthy(xa_str_in(ty, "i64s", "u64"))) {
    return xa_air_h2l_word_emit_wide(
      ty,
      al_head(zr),
      al_head(shr),
      s_op,
      idx_op,
      is_i64_idx,
      rtn,
      dst,
      src,
      al_tail(shr)
    );
  } else {
    return xa_air_h2l_emit_dst(
      dst,
      "val",
      "l.fix.word",
      al_list(al_list(al_sym("var"), al_head(shr))),
      al_list(al_list("tag0", true)),
      al_tail(shr)
    );
  }
}

/// Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
/// other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
[[nodiscard]] AlVal xa_air_h2l_word_emit_wide(auto ty, auto raw, auto sh, auto s_op, auto idx_op, auto is_i64_idx, auto rtn, auto dst, auto src, auto st) {
  const auto brs = xa_air_h2l_fresh_blk(st);
  const auto sblk = al_head(brs);
  const auto brj = xa_air_h2l_fresh_blk(al_tail(brs));
  const auto jblk = al_head(brj);
  const auto stf = xa_air_h2l_word_fix_check(ty, raw, sh, sblk, src, al_tail(brj));
  const auto fwr = xa_air_h2l_emit_fresh_attrs(
    "val",
    "l.fix.word",
    al_list(al_list(al_sym("var"), sh)),
    al_list(al_list("tag0", true)),
    stf
  );
  const auto st7 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(jblk, al_list(al_head(fwr)), src),
    al_tail(fwr)
  );
  const auto st8 = xa_air_h2l_open_blk(sblk, nullptr, al_list("cold"), st7);
  const auto boxr = al_if(al_truthy(is_i64_idx), [&]() { return xa_air_h2l_box_i64_idx(idx_op, st8); }, [&]() { return al_cons(idx_op, st8); });
  const auto svr = xa_air_h2l_emit_fresh(
    "val",
    "call.rt",
    al_list(al_list(al_sym("imm-sym"), rtn), s_op, al_head(boxr)),
    al_tail(boxr)
  );
  const auto st9 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(jblk, al_list(al_head(svr)), src),
    al_tail(svr)
  );
  return xa_air_h2l_open_blk(jblk, al_list(al_list(dst, "val", nullptr)), nullptr, st9);
}

/// Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
/// `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
[[nodiscard]] AlVal xa_air_h2l_word_bounds_tr(auto ui_op, auto n, auto span, auto rebase, auto tblk, auto src, auto st) {
  const auto brl = xa_air_h2l_fresh_blk(st);
  const auto pr = al_if(al_truthy(rebase), [&]() { return xa_air_h2l_fresh_val(al_tail(brl)); }, [&]() { return al_cons(nullptr, al_tail(brl)); });
  const auto st1 = [&]() -> AlVal {
    if (al_truthy(rebase) && (!(al_eq(xa_air_v_op_tag(ui_op), al_sym("var"))))) {
      const auto ar = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        al_list(al_list(al_sym("var"), n), ui_op),
        al_tail(pr)
      );
      const auto c2 = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(al_list(al_sym("var"), al_head(ar)), al_list(al_sym("var"), n)),
        al_tail(ar)
      );
      return xa_air_h2l_close_blk(
        xa_air_h2l_br_term(al_head(c2), al_head(brl), al_list(al_head(ar)), tblk, nullptr, src),
        al_tail(c2)
      );
    } else if (al_truthy(rebase)) {
      const auto c1 = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(ui_op, al_list(al_sym("var"), n)),
        al_tail(pr)
      );
      const auto brn = xa_air_h2l_fresh_blk(al_tail(c1));
      const auto s0 = [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = al_tail(brn);
        [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_close_blk(
          xa_air_h2l_br_term(
            al_head(c1),
            al_head(brl),
            al_list(xa_air_v_op_arg1(ui_op)),
            al_head(brn),
            nullptr,
            src
          ),
          _x_th_1
        );
        return xa_air_h2l_open_blk(al_head(brn), nullptr, al_list("cold"), _x_th_2);
      }();
      const auto ar = xa_air_h2l_emit_fresh("i64", "l.add", al_list(ui_op, al_list(al_sym("var"), n)), s0);
      const auto c2 = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(al_list(al_sym("var"), al_head(ar)), al_list(al_sym("var"), n)),
        al_tail(ar)
      );
      return xa_air_h2l_close_blk(
        xa_air_h2l_br_term(al_head(c2), al_head(brl), al_list(al_head(ar)), tblk, nullptr, src),
        al_tail(c2)
      );
    } else {
      const auto c1 = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(ui_op, al_list(al_sym("var"), n)),
        al_tail(pr)
      );
      const auto more = xa_air_h2l_fresh_blk(al_tail(c1));
      const auto c2 = [&]() -> AlVal {
        if (span == int64_t{1}) {
          return al_cons(al_head(c1), al_tail(more));
        } else {
          const auto s0 = [&]() -> AlVal {
            [[maybe_unused]] const auto _x_th_1 = al_tail(more);
            [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_close_blk(
              xa_air_h2l_br_term(al_head(c1), al_head(more), nullptr, tblk, nullptr, src),
              _x_th_1
            );
            return xa_air_h2l_open_blk(al_head(more), nullptr, nullptr, _x_th_2);
          }();
          const auto last = xa_air_h2l_emit_fresh(
            "i64",
            "l.add",
            al_list(ui_op, al_list(al_sym("imm-i"), al_fx_sub(span, int64_t{1}))),
            s0
          );
          return xa_air_h2l_emit_fresh(
            "b1",
            "l.ult",
            al_list(al_list(al_sym("var"), al_head(last)), al_list(al_sym("var"), n)),
            al_tail(last)
          );
        }
      }();
      return xa_air_h2l_close_blk(
        xa_air_h2l_br_term(al_head(c2), al_head(brl), nullptr, tblk, nullptr, src),
        al_tail(c2)
      );
    }
  }();
  return al_cons(al_head(brl), al_cons(al_head(pr), st1));
}

/// Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
/// i64 index boxed, saturating) raises the exact error.
[[nodiscard]] AlVal xa_air_h2l_word_guard_trap(auto skip, auto gblk, auto s_op, auto idx_op, auto is_i64_idx, auto rtn, auto src, auto st) {
  if (al_truthy(skip)) {
    return st;
  } else {
    const auto st1 = xa_air_h2l_open_blk(gblk, nullptr, al_list("cold"), st);
    const auto boxr = al_if(al_truthy(is_i64_idx), [&]() { return xa_air_h2l_box_i64_idx(idx_op, st1); }, [&]() { return al_cons(idx_op, st1); });
    return xa_air_h2l_close_trap_call(rtn, s_op, al_head(boxr), src, al_tail(boxr));
  }
}

/// Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
/// index, as `(operand . state)`.
[[nodiscard]] AlVal xa_air_h2l_word_raw_idx(auto idx_op, auto is_i64_idx, auto const_k, auto st) {
  if (!al_is_null(const_k)) {
    return al_cons(al_list(al_sym("imm-i"), const_k), st);
  } else if (al_truthy(is_i64_idx)) {
    return al_cons(idx_op, st);
  } else {
    const auto wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(idx_op), st);
    const auto sr = xa_air_h2l_emit_fresh(
      "i64",
      "l.sar",
      al_list(al_list(al_sym("var"), al_head(wir)), al_list(al_sym("imm-i"), int64_t{3})),
      al_tail(wir)
    );
    return al_cons(al_list(al_sym("var"), al_head(sr)), al_tail(sr));
  }
}

/// Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
/// then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
/// opened in `fblk`, where both held; a failure branches to `sblk`.
[[nodiscard]] AlVal xa_air_h2l_word_bounds(auto s_op, auto ui_op, auto span, auto fblk, auto sblk, auto src, auto st) {
  const auto lr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), s_op, al_list(al_sym("imm-i"), int64_t{6})),
    st
  );
  const auto bndr = [&]() -> AlVal {
    if (span == int64_t{1}) {
      return xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(ui_op, al_list(al_sym("var"), al_head(lr))),
        al_tail(lr)
      );
    } else {
      const auto first = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(ui_op, al_list(al_sym("var"), al_head(lr))),
        al_tail(lr)
      );
      const auto more = xa_air_h2l_fresh_blk(al_tail(first));
      const auto sb = [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = al_tail(more);
        [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_close_blk(
          xa_air_h2l_br_term(al_head(first), al_head(more), nullptr, sblk, nullptr, src),
          _x_th_1
        );
        return xa_air_h2l_open_blk(al_head(more), nullptr, nullptr, _x_th_2);
      }();
      const auto last = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        al_list(ui_op, al_list(al_sym("imm-i"), al_fx_sub(span, int64_t{1}))),
        sb
      );
      return xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(al_list(al_sym("var"), al_head(last)), al_list(al_sym("var"), al_head(lr))),
        al_tail(last)
      );
    }
  }();
  [[maybe_unused]] const auto _x_th_1 = al_tail(bndr);
  [[maybe_unused]] const auto _x_th_2 = xa_air_h2l_close_blk(
    xa_air_h2l_br_term(al_head(bndr), fblk, nullptr, sblk, nullptr, src),
    _x_th_1
  );
  return xa_air_h2l_open_blk(fblk, nullptr, nullptr, _x_th_2);
}

/// Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
/// the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
[[nodiscard]] AlVal xa_air_h2l_word_f64_p(auto cname, auto args, auto valtbl) {
  return al_and(
    xa_word_rt_f64_p(cname),
    [&]() -> AlVal {
      return ((xa_list_len(args) == int64_t{3}) &&
        al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val") &&
        al_equal(xa_air_v_op_type(al_nth(int64_t{2}, args), valtbl), "val"));
    }
  );
}

/// Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
/// an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
[[nodiscard]] AlVal xa_air_h2l_word_f64_load(auto cname, auto s_op, auto ui_op, auto ck, auto st) {
  const auto mty = [&]() -> AlVal {
    if (al_equal(cname, "rt_b_bytes_f64_at")) {
      return "f64";
    } else if (al_equal(cname, "rt_b_bytes_f32_at")) {
      return "f32";
    } else {
      return "i64";
    }
  }();
  const auto lr = [&]() -> AlVal {
    if (al_is_null(ck)) {
      return xa_air_h2l_emit_fresh(
        mty,
        "l.loadx",
        al_list(
          al_list(al_sym("imm-type"), mty),
          s_op,
          ui_op,
          al_list(al_sym("imm-i"), int64_t{1}),
          al_list(al_sym("imm-i"), int64_t{14})
        ),
        st
      );
    } else {
      return xa_air_h2l_emit_fresh(
        mty,
        "l.load",
        al_list(
          al_list(al_sym("imm-type"), mty),
          s_op,
          al_list(al_sym("imm-i"), (int64_t{14} + ck))
        ),
        st
      );
    }
  }();
  if (al_equal(mty, "f64")) {
    return lr;
  } else if (al_equal(mty, "f32")) {
    return xa_air_h2l_emit_fresh(
      "f64",
      "l.cvt.f64.f32",
      al_list(al_list(al_sym("var"), al_head(lr))),
      al_tail(lr)
    );
  } else {
    const auto sw = xa_air_h2l_emit_fresh(
      "i64",
      "l.bswap",
      al_list(al_list(al_sym("var"), al_head(lr))),
      al_tail(lr)
    );
    return xa_air_h2l_emit_fresh(
      "f64",
      "l.bitcast",
      al_list(al_list(al_sym("imm-type"), "f64"), al_list(al_sym("var"), al_head(sw))),
      al_tail(sw)
    );
  }
}

/// Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
/// bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
/// calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
[[nodiscard]] AlVal xa_air_h2l_word_emit_f64(auto cname, auto args, auto orig_args, auto ak1, auto ak2, auto kmap, auto valtbl, auto blocks, auto dst, auto facts, auto attrs, auto st) {
  const auto s_op = al_nth(int64_t{1}, args);
  const auto idx_op = al_nth(int64_t{2}, args);
  const auto ck = xa_air_h2l_const_nonneg_idx(
    idx_op,
    nullptr,
    xa_air_h2l_const_fixnum(idx_op, valtbl, blocks),
    int64_t{268435450}
  );
  const auto kf = al_or(
    (!al_is_null(ck)),
    [&]() -> AlVal {
      return al_or(
        al_equal(ak2, "fix"),
        [&]() -> AlVal {
          return al_or(
            xa_air_h2l_op_is_kind_p(idx_op, kmap, "fix"),
            [&]() -> AlVal {
              return xa_air_h2l_op_known_fix_p(idx_op, valtbl, blocks);
            }
          );
        }
      );
    }
  );
  const auto src = xa_air_h2l_st_src(st);
  const auto brf = xa_air_h2l_fresh_blk(st);
  const auto brs = xa_air_h2l_fresh_blk(al_tail(brf));
  const auto sblk = al_head(brs);
  const auto brj = xa_air_h2l_fresh_blk(al_tail(brs));
  const auto jblk = al_head(brj);
  const auto st4 = xa_air_h2l_word_str_guards(
    s_op,
    idx_op,
    xa_air_h2l_arg_kind_p(int64_t{1}, ak1, orig_args, args, kmap, "string"),
    kf,
    sblk,
    src,
    al_tail(brj)
  );
  const auto uir = xa_air_h2l_word_raw_idx(idx_op, nullptr, ck, st4);
  const auto st6 = xa_air_h2l_word_bounds(
    s_op,
    al_head(uir),
    (al_equal(cname, "rt_b_bytes_f32_at") ? int64_t{4} : int64_t{8}),
    al_head(brf),
    sblk,
    src,
    al_tail(uir)
  );
  const auto fr = xa_air_h2l_word_f64_load(cname, s_op, al_head(uir), ck, st6);
  const auto st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, al_list(al_head(fr)), src), al_tail(fr));
  const auto st8 = xa_air_h2l_open_blk(sblk, nullptr, al_list("cold"), st7);
  const auto svr = xa_air_h2l_emit_fresh(
    "val",
    "call.rt",
    al_list(al_list(al_sym("imm-sym"), cname), s_op, idx_op),
    st8
  );
  const auto uvr = xa_air_h2l_emit_fresh(
    "f64",
    "call.rt",
    al_list(
      al_list(al_sym("imm-sym"), "rt_f64_unbox"),
      al_list(al_sym("var"), al_head(svr))
    ),
    al_tail(svr)
  );
  const auto st9 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(jblk, al_list(al_head(uvr)), src),
    al_tail(uvr)
  );
  const auto fvr = xa_air_h2l_fresh_val(st9);
  const auto st10 = xa_air_h2l_open_blk(
    jblk,
    al_list(al_list(al_head(fvr), "f64", nullptr)),
    nullptr,
    al_tail(fvr)
  );
  return al_tail(xa_air_h2l_box_f64_to(al_head(fvr), dst, facts, attrs, st10));
}

/// Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
/// box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
/// producer's box was elided.
[[nodiscard]] AlVal xa_air_h2l_word_f2b_p(auto cname, auto args, auto valtbl, auto dst) {
  return (al_equal(cname, "rt_b_f64_to_bits") &&
    (xa_list_len(args) == int64_t{2}) &&
    (!al_is_null(dst)) &&
    al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val"));
}

/// Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
/// its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
/// raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
/// call, which re-boxes an elided operand.
[[nodiscard]] AlVal xa_air_h2l_word_emit_f2b(auto x_op, auto kf, auto dst, auto st) {
  const auto uv = xa_air_h2l_lookup_unboxed_f64(x_op, st);
  const auto src = xa_air_h2l_st_src(st);
  const auto brs = xa_air_h2l_fresh_blk(st);
  const auto sblk = al_head(brs);
  const auto brj = xa_air_h2l_fresh_blk(al_tail(brs));
  const auto jblk = al_head(brj);
  const auto fr = xa_air_h2l_unbox_f64_chk(x_op, kf, sblk, src, al_tail(brj));
  const auto br = xa_air_h2l_emit_fresh(
    "i64",
    "l.bitcast",
    al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(fr))),
    al_tail(fr)
  );
  const auto st1 = xa_air_h2l_word_fix_check("u64", al_head(br), nullptr, sblk, src, al_tail(br));
  const auto shr = xa_air_h2l_emit_fresh(
    "i64",
    "l.shl",
    al_list(al_list(al_sym("var"), al_head(br)), al_list(al_sym("imm-i"), int64_t{3})),
    st1
  );
  const auto fwr = xa_air_h2l_emit_fresh_attrs(
    "val",
    "l.fix.word",
    al_list(al_list(al_sym("var"), al_head(shr))),
    al_list(al_list("tag0", true)),
    al_tail(shr)
  );
  const auto st2 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(jblk, al_list(al_head(fwr)), src),
    al_tail(fwr)
  );
  const auto st3 = xa_air_h2l_open_blk(sblk, nullptr, al_list("cold"), st2);
  const auto ar = [&]() -> AlVal {
    if (al_is_null(uv)) {
      return al_cons(x_op, st3);
    } else {
      const auto bx = xa_air_h2l_box_f64_to(uv, nullptr, nullptr, nullptr, st3);
      return al_cons(al_list(al_sym("var"), al_head(bx)), al_tail(bx));
    }
  }();
  const auto cr = xa_air_h2l_emit_fresh(
    "val",
    "call.rt",
    al_list(al_list(al_sym("imm-sym"), "rt_b_f64_to_bits"), al_head(ar)),
    al_tail(ar)
  );
  const auto st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, al_list(al_head(cr)), src), al_tail(cr));
  return xa_air_h2l_open_blk(jblk, al_list(al_list(dst, "val", nullptr)), nullptr, st4);
}

/// Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
/// same test, since every such site joins an unboxed f64 under its (elidable) box.
[[nodiscard]] AlVal xa_air_h2l_word_b2f_p(auto cname, auto args, auto valtbl) {
  return (al_equal(cname, "rt_b_bits_to_f64") &&
    (xa_list_len(args) == int64_t{2}) &&
    al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val"));
}

/// The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
/// canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
/// branches to `sblk`. Returns `(f64-var . state)`.
[[nodiscard]] AlVal xa_air_h2l_word_b2f_big(auto x_op, auto w, auto sblk, auto src, auto st) {
  const auto tg = xa_air_h2l_emit_fresh(
    "i64",
    "l.and",
    al_list(al_list(al_sym("var"), w), al_list(al_sym("imm-i"), int64_t{7})),
    st
  );
  const auto st1 = xa_air_h2l_word_guard(
    "l.eq",
    al_list(al_list(al_sym("var"), al_head(tg)), al_list(al_sym("imm-i"), int64_t{6})),
    sblk,
    src,
    al_tail(tg)
  );
  const auto nl = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), x_op, al_list(al_sym("imm-i"), int64_t{10})),
    st1
  );
  const auto st2 = xa_air_h2l_word_guard(
    "l.eq",
    al_list(al_list(al_sym("var"), al_head(nl)), al_list(al_sym("imm-i"), int64_t{2})),
    sblk,
    src,
    al_tail(nl)
  );
  const auto sg = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), x_op, al_list(al_sym("imm-i"), int64_t{2})),
    st2
  );
  const auto sh = xa_air_h2l_emit_fresh(
    "i64",
    "l.shr",
    al_list(al_list(al_sym("var"), al_head(sg)), al_list(al_sym("imm-i"), int64_t{63})),
    al_tail(sg)
  );
  const auto st3 = xa_air_h2l_word_guard(
    "l.eq",
    al_list(al_list(al_sym("var"), al_head(sh)), al_list(al_sym("imm-i"), int64_t{0})),
    sblk,
    src,
    al_tail(sh)
  );
  const auto lr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), x_op, al_list(al_sym("imm-i"), int64_t{18})),
    st3
  );
  return xa_air_h2l_emit_fresh(
    "f64",
    "l.bitcast",
    al_list(al_list(al_sym("imm-type"), "f64"), al_list(al_sym("var"), al_head(lr))),
    al_tail(lr)
  );
}

/// Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
/// proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
/// to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
/// the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
[[nodiscard]] AlVal xa_air_h2l_word_emit_b2f(auto x_op, auto kf, auto dst, auto facts, auto attrs, auto st) {
  const auto src = xa_air_h2l_st_src(st);
  const auto brs = xa_air_h2l_fresh_blk(st);
  const auto sblk = al_head(brs);
  const auto brb = al_if(al_truthy(kf), [&]() { return al_cons(sblk, al_tail(brs)); }, [&]() { return xa_air_h2l_fresh_blk(al_tail(brs)); });
  const auto bblk = al_head(brb);
  const auto brj = xa_air_h2l_fresh_blk(al_tail(brb));
  const auto jblk = al_head(brj);
  const auto wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(x_op), al_tail(brj));
  const auto sg = xa_air_h2l_emit_fresh(
    "i64",
    "l.shr",
    al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{63})),
    al_tail(wr)
  );
  const auto tr = [&]() -> AlVal {
    if (al_truthy(kf)) {
      return al_cons(al_head(sg), al_tail(sg));
    } else {
      const auto tg = xa_air_h2l_emit_fresh(
        "i64",
        "l.and",
        al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{7})),
        al_tail(sg)
      );
      return xa_air_h2l_emit_fresh(
        "i64",
        "l.or",
        al_list(al_list(al_sym("var"), al_head(tg)), al_list(al_sym("var"), al_head(sg))),
        al_tail(tg)
      );
    }
  }();
  const auto st1 = xa_air_h2l_word_guard(
    "l.eq",
    al_list(al_list(al_sym("var"), al_head(tr)), al_list(al_sym("imm-i"), int64_t{0})),
    bblk,
    src,
    al_tail(tr)
  );
  const auto rr = xa_air_h2l_emit_fresh(
    "i64",
    "l.sar",
    al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{3})),
    st1
  );
  const auto fr = xa_air_h2l_emit_fresh(
    "f64",
    "l.bitcast",
    al_list(al_list(al_sym("imm-type"), "f64"), al_list(al_sym("var"), al_head(rr))),
    al_tail(rr)
  );
  const auto st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, al_list(al_head(fr)), src), al_tail(fr));
  const auto st3 = [&]() -> AlVal {
    if (al_truthy(kf)) {
      return st2;
    } else {
      const auto gr = xa_air_h2l_word_b2f_big(
        x_op,
        al_head(wr),
        sblk,
        src,
        xa_air_h2l_open_blk(bblk, nullptr, nullptr, st2)
      );
      return xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, al_list(al_head(gr)), src), al_tail(gr));
    }
  }();
  const auto st4 = xa_air_h2l_open_blk(sblk, nullptr, al_list("cold"), st3);
  const auto svr = xa_air_h2l_emit_fresh(
    "val",
    "call.rt",
    al_list(al_list(al_sym("imm-sym"), "rt_b_bits_to_f64"), x_op),
    st4
  );
  const auto uvr = xa_air_h2l_emit_fresh(
    "f64",
    "call.rt",
    al_list(
      al_list(al_sym("imm-sym"), "rt_f64_unbox"),
      al_list(al_sym("var"), al_head(svr))
    ),
    al_tail(svr)
  );
  const auto st5 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(jblk, al_list(al_head(uvr)), src),
    al_tail(uvr)
  );
  const auto fvr = xa_air_h2l_fresh_val(st5);
  const auto st6 = xa_air_h2l_open_blk(
    jblk,
    al_list(al_list(al_head(fvr), "f64", nullptr)),
    nullptr,
    al_tail(fvr)
  );
  return al_tail(xa_air_h2l_box_f64_to(al_head(fvr), dst, facts, attrs, st6));
}

/// Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination).
[[nodiscard]] AlVal xa_air_h2l_word_bitop_p(auto cname, auto args, auto valtbl, auto dst) {
  return al_and(
    xa_word_rt_bitop_p(cname),
    [&]() -> AlVal {
      return ((xa_list_len(args) == int64_t{2}) &&
        (!al_is_null(dst)) &&
        al_equal(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl), "val"));
    }
  );
}

/// Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
/// Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
[[nodiscard]] AlVal xa_air_h2l_word_emit_bitop(auto cname, auto x_op, auto kf, auto dst, auto st) {
  const auto lop = xa_word_bitop_lop(cname);
  if (al_truthy(kf)) {
    const auto wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(x_op), st);
    const auto ur = xa_air_h2l_emit_fresh(
      "i64",
      "l.sar",
      al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{3})),
      al_tail(wr)
    );
    const auto br = xa_air_h2l_emit_fresh(
      "i64",
      lop,
      al_list(al_list(al_sym("var"), al_head(ur))),
      al_tail(ur)
    );
    const auto sr = xa_air_h2l_emit_fresh(
      "i64",
      "l.shl",
      al_list(al_list(al_sym("var"), al_head(br)), al_list(al_sym("imm-i"), int64_t{3})),
      al_tail(br)
    );
    return xa_air_h2l_emit_dst(
      dst,
      "val",
      "l.fix.word",
      al_list(al_list(al_sym("var"), al_head(sr))),
      al_list(al_list("tag0", true)),
      al_tail(sr)
    );
  } else {
    const auto src = xa_air_h2l_st_src(st);
    const auto brs = xa_air_h2l_fresh_blk(st);
    const auto sblk = al_head(brs);
    const auto brj = xa_air_h2l_fresh_blk(al_tail(brs));
    const auto jblk = al_head(brj);
    const auto wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(x_op), al_tail(brj));
    const auto tg = xa_air_h2l_emit_fresh(
      "i64",
      "l.and",
      al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{7})),
      al_tail(wr)
    );
    const auto st1 = xa_air_h2l_word_guard(
      "l.eq",
      al_list(al_list(al_sym("var"), al_head(tg)), al_list(al_sym("imm-i"), int64_t{0})),
      sblk,
      src,
      al_tail(tg)
    );
    const auto ur = xa_air_h2l_emit_fresh(
      "i64",
      "l.sar",
      al_list(al_list(al_sym("var"), al_head(wr)), al_list(al_sym("imm-i"), int64_t{3})),
      st1
    );
    const auto br = xa_air_h2l_emit_fresh(
      "i64",
      lop,
      al_list(al_list(al_sym("var"), al_head(ur))),
      al_tail(ur)
    );
    const auto sr = xa_air_h2l_emit_fresh(
      "i64",
      "l.shl",
      al_list(al_list(al_sym("var"), al_head(br)), al_list(al_sym("imm-i"), int64_t{3})),
      al_tail(br)
    );
    const auto fwr = xa_air_h2l_emit_fresh_attrs(
      "val",
      "l.fix.word",
      al_list(al_list(al_sym("var"), al_head(sr))),
      al_list(al_list("tag0", true)),
      al_tail(sr)
    );
    const auto st2 = xa_air_h2l_close_blk(
      xa_air_h2l_jump_term(jblk, al_list(al_head(fwr)), src),
      al_tail(fwr)
    );
    const auto st3 = xa_air_h2l_open_blk(sblk, nullptr, al_list("cold"), st2);
    const auto cr = xa_air_h2l_emit_fresh(
      "val",
      "call.rt",
      al_list(al_list(al_sym("imm-sym"), cname), x_op),
      st3
    );
    const auto st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, al_list(al_head(cr)), src), al_tail(cr));
    return xa_air_h2l_open_blk(jblk, al_list(al_list(dst, "val", nullptr)), nullptr, st4);
  }
}

/// Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
/// `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
[[nodiscard]] AlVal xa_air_h2l_word_u8load_raw(auto v_op, auto ui_op, auto const_k, auto width, auto st) {
  const auto has_ck = (!al_is_null(const_k));
  if (width == int64_t{2}) {
    const auto lr = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_fresh(
          "i16",
          "l.load",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{11} + const_k))
          ),
          st
        );
      } else {
        return xa_air_h2l_emit_fresh(
          "i16",
          "l.loadx",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{11})
          ),
          st
        );
      }
    }();
    return xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(lr))),
      al_tail(lr)
    );
  } else if (width == int64_t{4}) {
    const auto lr = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_fresh(
          "i32",
          "l.load",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{11} + const_k))
          ),
          st
        );
      } else {
        return xa_air_h2l_emit_fresh(
          "i32",
          "l.loadx",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{11})
          ),
          st
        );
      }
    }();
    return xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(lr))),
      al_tail(lr)
    );
  } else {
    const auto l0 = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_fresh(
          "i32",
          "l.load",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{11} + const_k))
          ),
          st
        );
      } else {
        return xa_air_h2l_emit_fresh(
          "i32",
          "l.loadx",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{11})
          ),
          st
        );
      }
    }();
    const auto z0 = xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(l0))),
      al_tail(l0)
    );
    const auto l1 = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_fresh(
          "i16",
          "l.load",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{15} + const_k))
          ),
          al_tail(z0)
        );
      } else {
        return xa_air_h2l_emit_fresh(
          "i16",
          "l.loadx",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{15})
          ),
          al_tail(z0)
        );
      }
    }();
    const auto z1 = xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(l1))),
      al_tail(l1)
    );
    const auto s1 = xa_air_h2l_emit_fresh(
      "i64",
      "l.shl",
      al_list(al_list(al_sym("var"), al_head(z1)), al_list(al_sym("imm-i"), int64_t{32})),
      al_tail(z1)
    );
    const auto o1 = xa_air_h2l_emit_fresh(
      "i64",
      "l.or",
      al_list(al_list(al_sym("var"), al_head(z0)), al_list(al_sym("var"), al_head(s1))),
      al_tail(s1)
    );
    const auto l2 = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_fresh(
          "i8",
          "l.load",
          al_list(
            al_list(al_sym("imm-type"), "i8"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{17} + const_k))
          ),
          al_tail(o1)
        );
      } else {
        return xa_air_h2l_emit_fresh(
          "i8",
          "l.loadx",
          al_list(
            al_list(al_sym("imm-type"), "i8"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{17})
          ),
          al_tail(o1)
        );
      }
    }();
    const auto z2 = xa_air_h2l_emit_fresh(
      "i64",
      "l.zext",
      al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("var"), al_head(l2))),
      al_tail(l2)
    );
    const auto s2 = xa_air_h2l_emit_fresh(
      "i64",
      "l.shl",
      al_list(al_list(al_sym("var"), al_head(z2)), al_list(al_sym("imm-i"), int64_t{48})),
      al_tail(z2)
    );
    return xa_air_h2l_emit_fresh(
      "i64",
      "l.or",
      al_list(al_list(al_sym("var"), al_head(o1)), al_list(al_sym("var"), al_head(s2))),
      al_tail(s2)
    );
  }
}

/// Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
/// shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
[[nodiscard]] AlVal xa_air_h2l_word_emit_u8load(auto v_op, auto idx_op, auto known_v, auto known_fix, auto const_k, auto width, auto rtn, auto dst, auto st) {
  const auto src = xa_air_h2l_st_src(st);
  const auto has_ck = (!al_is_null(const_k));
  const auto brg = al_if(al_truthy(known_v), [&]() { return al_cons(nullptr, st); }, [&]() { return xa_air_h2l_fresh_blk(st); });
  const auto brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, al_tail(brg));
  const auto tblk = al_head(brt);
  const auto st1 = al_if(al_truthy(known_v), [&]() { return al_tail(brt); }, [&]() { return xa_air_h2l_emit_subtag_guard(v_op, int64_t{248}, al_head(brg), src, al_tail(brt)); });
  const auto st2 = al_if((al_truthy(has_ck) || al_truthy(known_fix)), [&]() { return st1; }, [&]() { return xa_air_h2l_emit_fix_guard(idx_op, tblk, src, st1); });
  const auto uir = xa_air_h2l_word_raw_idx(idx_op, nullptr, const_k, st2);
  const auto lr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), v_op, al_list(al_sym("imm-i"), int64_t{3})),
    al_tail(uir)
  );
  const auto cr = [&]() -> AlVal {
    if (al_truthy(has_ck)) {
      const auto c1 = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        al_list(
          al_list(al_sym("imm-i"), (const_k + (width - int64_t{1}))),
          al_list(al_sym("var"), al_head(lr))
        ),
        al_tail(lr)
      );
      const auto brl = xa_air_h2l_fresh_blk(al_tail(c1));
      return al_cons(al_head(brl), al_cons(nullptr, xa_air_h2l_close_blk(
        xa_air_h2l_br_term(al_head(c1), al_head(brl), nullptr, tblk, nullptr, src),
        al_tail(brl)
      )));
    } else {
      return xa_air_h2l_word_bounds_tr(
        al_head(uir),
        al_head(lr),
        width,
        nullptr,
        tblk,
        src,
        al_tail(lr)
      );
    }
  }();
  const auto st5 = xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, al_tail(al_tail(cr)));
  const auto st6 = [&]() -> AlVal {
    if (al_truthy(known_v)) {
      return st5;
    } else {
      return xa_air_h2l_close_trap_call(
        rtn,
        v_op,
        idx_op,
        src,
        xa_air_h2l_open_blk(al_head(brg), nullptr, al_list("cold"), st5)
      );
    }
  }();
  const auto st7 = xa_air_h2l_open_blk(al_head(cr), nullptr, nullptr, st6);
  const auto zr = xa_air_h2l_word_u8load_raw(v_op, al_head(uir), const_k, width, st7);
  const auto shr = xa_air_h2l_emit_fresh(
    "i64",
    "l.shl",
    al_list(al_list(al_sym("var"), al_head(zr)), al_list(al_sym("imm-i"), int64_t{3})),
    al_tail(zr)
  );
  return xa_air_h2l_emit_dst(
    dst,
    "val",
    "l.fix.word",
    al_list(al_list(al_sym("var"), al_head(shr))),
    al_list(al_list("tag0", true)),
    al_tail(shr)
  );
}

/// Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
/// `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
[[nodiscard]] AlVal xa_air_h2l_word_u8set_store(auto v_op, auto ui_op, auto const_k, auto raw_op, auto width, auto st) {
  const auto has_ck = (!al_is_null(const_k));
  if (width == int64_t{2}) {
    const auto t16 = xa_air_h2l_emit_fresh(
      "i16",
      "l.trunc",
      al_list(al_list(al_sym("imm-type"), "i16"), raw_op),
      st
    );
    if (al_truthy(has_ck)) {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.store",
        al_list(
          al_list(al_sym("imm-type"), "i16"),
          v_op,
          al_list(al_sym("imm-i"), (int64_t{11} + const_k)),
          al_list(al_sym("var"), al_head(t16))
        ),
        nullptr,
        nullptr,
        al_tail(t16)
      );
    } else {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.storex",
        al_list(
          al_list(al_sym("imm-type"), "i16"),
          v_op,
          ui_op,
          al_list(al_sym("imm-i"), int64_t{1}),
          al_list(al_sym("imm-i"), int64_t{11}),
          al_list(al_sym("var"), al_head(t16))
        ),
        nullptr,
        nullptr,
        al_tail(t16)
      );
    }
  } else if (width == int64_t{4}) {
    const auto t32 = xa_air_h2l_emit_fresh(
      "i32",
      "l.trunc",
      al_list(al_list(al_sym("imm-type"), "i32"), raw_op),
      st
    );
    if (al_truthy(has_ck)) {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.store",
        al_list(
          al_list(al_sym("imm-type"), "i32"),
          v_op,
          al_list(al_sym("imm-i"), (int64_t{11} + const_k)),
          al_list(al_sym("var"), al_head(t32))
        ),
        nullptr,
        nullptr,
        al_tail(t32)
      );
    } else {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.storex",
        al_list(
          al_list(al_sym("imm-type"), "i32"),
          v_op,
          ui_op,
          al_list(al_sym("imm-i"), int64_t{1}),
          al_list(al_sym("imm-i"), int64_t{11}),
          al_list(al_sym("var"), al_head(t32))
        ),
        nullptr,
        nullptr,
        al_tail(t32)
      );
    }
  } else {
    const auto t32 = xa_air_h2l_emit_fresh(
      "i32",
      "l.trunc",
      al_list(al_list(al_sym("imm-type"), "i32"), raw_op),
      st
    );
    const auto s1 = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_facts(
          nullptr,
          "l.store",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{11} + const_k)),
            al_list(al_sym("var"), al_head(t32))
          ),
          nullptr,
          nullptr,
          al_tail(t32)
        );
      } else {
        return xa_air_h2l_emit_facts(
          nullptr,
          "l.storex",
          al_list(
            al_list(al_sym("imm-type"), "i32"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{11}),
            al_list(al_sym("var"), al_head(t32))
          ),
          nullptr,
          nullptr,
          al_tail(t32)
        );
      }
    }();
    const auto r32 = xa_air_h2l_emit_fresh(
      "i64",
      "l.shr",
      al_list(raw_op, al_list(al_sym("imm-i"), int64_t{32})),
      s1
    );
    const auto t16 = xa_air_h2l_emit_fresh(
      "i16",
      "l.trunc",
      al_list(al_list(al_sym("imm-type"), "i16"), al_list(al_sym("var"), al_head(r32))),
      al_tail(r32)
    );
    const auto s2 = [&]() -> AlVal {
      if (al_truthy(has_ck)) {
        return xa_air_h2l_emit_facts(
          nullptr,
          "l.store",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            al_list(al_sym("imm-i"), (int64_t{15} + const_k)),
            al_list(al_sym("var"), al_head(t16))
          ),
          nullptr,
          nullptr,
          al_tail(t16)
        );
      } else {
        return xa_air_h2l_emit_facts(
          nullptr,
          "l.storex",
          al_list(
            al_list(al_sym("imm-type"), "i16"),
            v_op,
            ui_op,
            al_list(al_sym("imm-i"), int64_t{1}),
            al_list(al_sym("imm-i"), int64_t{15}),
            al_list(al_sym("var"), al_head(t16))
          ),
          nullptr,
          nullptr,
          al_tail(t16)
        );
      }
    }();
    const auto r48 = xa_air_h2l_emit_fresh(
      "i64",
      "l.shr",
      al_list(raw_op, al_list(al_sym("imm-i"), int64_t{48})),
      s2
    );
    const auto t8 = xa_air_h2l_emit_fresh(
      "i8",
      "l.trunc",
      al_list(al_list(al_sym("imm-type"), "i8"), al_list(al_sym("var"), al_head(r48))),
      al_tail(r48)
    );
    if (al_truthy(has_ck)) {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.store",
        al_list(
          al_list(al_sym("imm-type"), "i8"),
          v_op,
          al_list(al_sym("imm-i"), (int64_t{17} + const_k)),
          al_list(al_sym("var"), al_head(t8))
        ),
        nullptr,
        nullptr,
        al_tail(t8)
      );
    } else {
      return xa_air_h2l_emit_facts(
        nullptr,
        "l.storex",
        al_list(
          al_list(al_sym("imm-type"), "i8"),
          v_op,
          ui_op,
          al_list(al_sym("imm-i"), int64_t{1}),
          al_list(al_sym("imm-i"), int64_t{17}),
          al_list(al_sym("var"), al_head(t8))
        ),
        nullptr,
        nullptr,
        al_tail(t8)
      );
    }
  }
}

/// Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
/// threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
/// value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
[[nodiscard]] AlVal xa_air_h2l_word_emit_u8set(auto width, auto args, auto known_v, auto known_i, auto known_x, auto const_k, auto dst, auto st) {
  const auto v = al_nth(int64_t{1}, args);
  const auto idx = al_nth(int64_t{2}, args);
  const auto x = al_nth(int64_t{3}, args);
  const auto has_ck = (!al_is_null(const_k));
  const auto src = xa_air_h2l_st_src(st);
  const auto slow = xa_air_h2l_fresh_blk(st);
  const auto fail = al_head(slow);
  const auto join = xa_air_h2l_fresh_blk(al_tail(slow));
  const auto sbm = xa_air_h2l_emit_fresh(
    "i64",
    "l.tc.load",
    al_list(al_list(al_sym("imm-type"), "i64"), al_list(al_sym("imm-sym"), "sandbox")),
    al_tail(join)
  );
  const auto s0 = xa_air_h2l_word_guard(
    "l.ne",
    al_list(al_list(al_sym("var"), al_head(sbm)), al_list(al_sym("imm-i"), int64_t{2})),
    fail,
    src,
    al_tail(sbm)
  );
  const auto s1 = al_if(al_truthy(known_v), [&]() { return s0; }, [&]() { return xa_air_h2l_emit_subtag_guard(v, int64_t{248}, fail, src, s0); });
  const auto s3 = xa_air_h2l_word_owner_guard(v, fail, src, s1);
  const auto s4 = al_if((al_truthy(has_ck) || al_truthy(known_i)), [&]() { return s3; }, [&]() { return xa_air_h2l_emit_fix_guard(idx, fail, src, s3); });
  const auto lenr = xa_air_h2l_emit_fresh(
    "i64",
    "l.load",
    al_list(al_list(al_sym("imm-type"), "i64"), v, al_list(al_sym("imm-i"), int64_t{3})),
    s4
  );
  const auto br = [&]() -> AlVal {
    if (al_truthy(has_ck)) {
      return al_cons(nullptr, xa_air_h2l_word_guard(
        "l.ult",
        al_list(
          al_list(al_sym("imm-i"), (const_k + (width - int64_t{1}))),
          al_list(al_sym("var"), al_head(lenr))
        ),
        fail,
        src,
        al_tail(lenr)
      ));
    } else {
      const auto iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(idx), al_tail(lenr));
      const auto ui = xa_air_h2l_emit_fresh(
        "i64",
        "l.sar",
        al_list(al_list(al_sym("var"), al_head(iw)), al_list(al_sym("imm-i"), int64_t{3})),
        al_tail(iw)
      );
      const auto sb1 = xa_air_h2l_word_guard(
        "l.ult",
        al_list(al_list(al_sym("var"), al_head(ui)), al_list(al_sym("var"), al_head(lenr))),
        fail,
        src,
        al_tail(ui)
      );
      const auto lst = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        al_list(
          al_list(al_sym("var"), al_head(ui)),
          al_list(al_sym("imm-i"), (width - int64_t{1}))
        ),
        sb1
      );
      return al_cons(al_list(al_sym("var"), al_head(ui)), xa_air_h2l_word_guard(
        "l.ult",
        al_list(al_list(al_sym("var"), al_head(lst)), al_list(al_sym("var"), al_head(lenr))),
        fail,
        src,
        al_tail(lst)
      ));
    }
  }();
  const auto s6 = al_if(al_truthy(known_x), [&]() { return al_tail(br); }, [&]() { return xa_air_h2l_emit_fix_guard(x, fail, src, al_tail(br)); });
  const auto xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", al_list(x), s6);
  const auto raw = xa_air_h2l_emit_fresh(
    "i64",
    "l.sar",
    al_list(al_list(al_sym("var"), al_head(xw)), al_list(al_sym("imm-i"), int64_t{3})),
    al_tail(xw)
  );
  const auto s7 = xa_air_h2l_word_u8set_store(
    v,
    al_head(br),
    const_k,
    al_list(al_sym("var"), al_head(raw)),
    width,
    al_tail(raw)
  );
  const auto s8 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(al_head(join), al_list(xa_air_v_op_arg1(v)), src),
    s7
  );
  const auto s9 = xa_air_h2l_open_blk(fail, nullptr, al_list("cold"), s8);
  const auto ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s9);
  const auto s10 = xa_air_h2l_close_blk(
    xa_air_h2l_jump_term(al_head(join), al_list(al_head(ret)), src),
    al_tail(ret)
  );
  return xa_air_h2l_open_blk(al_head(join), al_list(al_list(dst, "val", nullptr)), nullptr, s10);
}

