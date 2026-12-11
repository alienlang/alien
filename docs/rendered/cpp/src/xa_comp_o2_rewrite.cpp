// [Alien pure view (cpp) | 98 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] AlVal xa_o2_sra_rw_eval(auto expr, auto imm, auto op, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms);
[[nodiscard]] AlVal xa_o2_sra_rw_cont(auto val, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms);
[[nodiscard]] AlVal xa_o2_rw_eval(auto expr, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo);
[[nodiscard]] AlVal xa_o2_rw_cont(auto val, auto kstk, auto mset, auto globs, auto ctxinfo);
[[nodiscard]] AlVal xa_o2_ctor_subst_list(auto xs, auto kstk, auto params, auto args);
[[nodiscard]] AlVal xa_o2_ctor_subst_cont(auto val, auto kstk, auto params, auto args);
[[nodiscard]] AlVal xa_o2_try_expand_ctor_call(auto hn, auto args, auto shad, auto ctxinfo, auto tenv, auto cvenv, auto mset);
[[nodiscard]] AlVal xa_o2_f64abi_fixpt(auto candlist, auto ftypes, auto stypes, auto funs, auto curset, auto hasraw);
[[nodiscard]] AlVal xa_cond_is_default_p(auto test, auto shadow_t);
[[nodiscard]] AlVal xa_o2_single_ret_loop(auto stk, auto seen, auto tables);

/// Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide.
[[nodiscard]] AlVal xa_o2_sra_used_loop(auto stk, auto acc) {
  if (al_is_null(stk)) {
    return acc;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(x)) {
      return xa_o2_sra_used_loop(rem, xa_avl_put(al_str(x), true, acc));
    } else if (al_is_pair(x)) {
      return xa_o2_sra_used_loop(al_cons(al_head(x), al_cons(al_tail(x), rem)), acc);
    } else {
      return xa_o2_sra_used_loop(rem, acc);
    }
  }
}

/// Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA).
[[nodiscard]] AlVal xa_o2_sra_used_init(auto exprs, auto bnds, auto kept) {
  return xa_o2_sra_used_loop(al_list(exprs, bnds, kept), nullptr);
}

/// Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals.
[[nodiscard]] AlVal xa_o2_sra_fresh_sym(auto ctr, auto used, auto eshad, auto funs, auto globs) {
  const auto nm = al_cat("__sra_", al_str(ctr));
  if ((!(al_is_null(xa_sb_has_p(nm, used)))) ||
    (!(al_is_null(xa_sb_has_p(nm, eshad)))) ||
    (!(al_is_null(xa_sb_get(nm, funs)))) ||
    (!(al_is_null(xa_sb_get(nm, globs)))) ||
    (!(al_is_null(xa_sb_get(al_string_downcase(nm), globs))))) {
    return xa_o2_sra_fresh_sym((ctr + int64_t{1}), used, eshad, funs, globs);
  } else {
    return al_cons(al_sym(nm), al_cons((ctr + int64_t{1}), xa_avl_put(nm, true, used)));
  }
}

/// Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor.
[[nodiscard]] AlVal xa_o2_sra_mk_syms(auto elems, auto ctr, auto used, auto eshad, auto funs, auto globs, auto syms_acc, auto rev_bnds) {
  if (al_is_null(elems)) {
    return al_list(al_reverse(syms_acc), rev_bnds, ctr, used);
  } else {
    const auto fr = xa_o2_sra_fresh_sym(ctr, used, eshad, funs, globs);
    const auto s = al_head(fr);
    const auto nctr = al_head(al_tail(fr));
    const auto nused = al_tail(al_tail(fr));
    return xa_o2_sra_mk_syms(
      al_tail(elems),
      nctr,
      nused,
      eshad,
      funs,
      globs,
      al_cons(s, syms_acc),
      al_cons(al_list(s, al_head(elems)), rev_bnds)
    );
  }
}

/// Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`.
[[nodiscard]] AlVal xa_o2_rw_infer_typ(auto expr, auto tenv, auto mset, auto ctxinfo) {
  const auto typtbl = al_nth(int64_t{3}, ctxinfo);
  const auto ftypes = al_if(al_is_null(typtbl), [&]() { return nullptr; }, [&]() { return al_head(typtbl); });
  const auto stypes = al_if(al_is_null(typtbl), [&]() { return nullptr; }, [&]() { return al_head(al_tail(typtbl)); });
  return xa_typ_infer_val(
    expr,
    tenv,
    al_list(
      al_nth(int64_t{0}, ctxinfo),
      ftypes,
      stypes,
      mset,
      al_sym("sound"),
      al_nth(int64_t{1}, ctxinfo)
    )
  );
}

/// Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
/// SRA eliminates its tag check.
[[nodiscard]] AlVal xa_o2_sra_all_typ_p(auto es, auto want, auto tenv, auto mset, auto ctxinfo) {
  if (al_is_null(es)) {
    return true;
  } else if (al_equal(xa_o2_rw_infer_typ(al_head(es), tenv, mset, ctxinfo), want)) {
    return xa_o2_sra_all_typ_p(al_tail(es), want, tenv, mset, ctxinfo);
  } else {
    return nullptr;
  }
}

/// Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA.
[[nodiscard]] AlVal xa_o2_sra_tag_const_p(auto e) {
  return ((!al_is_null(xa_o2_eq_sym_q(e))) || al_is_sym(e));
}

/// Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
/// returns its layout spec.
[[nodiscard]] AlVal xa_o2_sra_rhs_spec(auto rhs, auto shad, auto rhs_tenv, auto mset, auto ctxinfo) {
  if (al_is_null(al_is_pair(rhs)) || al_is_null(al_is_sym(al_head(rhs)))) {
    return nullptr;
  } else {
    const auto hn = al_str(al_head(rhs));
    const auto args = al_tail(rhs);
    if (!(al_is_null(xa_o2_shadowed_p(hn, shad)))) {
      return nullptr;
    } else if (al_equal(hn, "cons") && al_equal(xa_list_len(args), int64_t{2})) {
      return al_list(al_sym("cons"), int64_t{0}, int64_t{2}, args);
    } else if (al_equal(hn, "vec")) {
      return al_list(al_sym("vec"), int64_t{0}, xa_list_len(args), args);
    } else if (al_equal(hn, "__xa_raw_f64_struct")) {
      const auto nlen = xa_list_len(args);
      if ((nlen >= int64_t{2}) &&
        (nlen <= int64_t{7}) &&
        al_truthy(xa_o2_sra_tag_const_p(al_head(args))) &&
        al_truthy(xa_o2_sra_all_typ_p(al_tail(args), "f64", rhs_tenv, mset, ctxinfo))) {
        return al_list(al_sym("__xa_raw_f64_struct"), int64_t{0}, nlen, args);
      } else {
        return nullptr;
      }
    } else if (al_equal(hn, "__xa_raw_i64_struct")) {
      const auto nlen = xa_list_len(args);
      if ((nlen >= int64_t{2}) &&
        (nlen <= int64_t{7}) &&
        al_truthy(xa_o2_sra_tag_const_p(al_head(args))) &&
        al_truthy(xa_o2_sra_all_typ_p(al_tail(args), int64_t{1}, rhs_tenv, mset, ctxinfo))) {
        return al_list(al_sym("__xa_raw_i64_struct"), int64_t{0}, nlen, args);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate.
[[nodiscard]] AlVal xa_o2_sra_valid_read_p(auto kind, auto minidx, [[maybe_unused]] auto n, auto elems_or_cnt, auto hn, auto args, auto argc) {
  if (al_eq(kind, al_sym("cons"))) {
    return (al_equal(argc, int64_t{1}) &&
      (al_equal(hn, "car") ||
        al_equal(hn, "cdr") ||
        al_equal(hn, "pairp") ||
        al_equal(hn, "null") ||
        al_equal(hn, "not")));
  } else if (al_equal(argc, int64_t{1}) &&
    (al_equal(hn, "vecp") || al_equal(hn, "null") || al_equal(hn, "not"))) {
    return true;
  } else if (al_equal(argc, int64_t{1}) && (al_equal(hn, "vec-len") || al_equal(hn, "len"))) {
    return true;
  } else if (al_equal(argc, int64_t{2}) && (al_equal(hn, "vec-ref") || al_equal(hn, "at"))) {
    const auto ci = al_nth(int64_t{1}, args);
    return (al_is_int(ci) && (ci >= minidx) && (ci < elems_or_cnt));
  } else {
    return al_and(
      al_equal(argc, int64_t{2}),
      [&]() -> AlVal {
        return al_and(
          ((al_eq(kind, al_sym("__xa_raw_f64_struct")) && al_equal(hn, "__xa_raw_f64_ref")) ||
            (al_eq(kind, al_sym("__xa_raw_i64_struct")) && al_equal(hn, "__xa_raw_i64_ref"))),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto ci = al_nth(int64_t{1}, args);
              return (al_is_int(ci) && (ci >= int64_t{1}) && (ci < elems_or_cnt));
            }();
          }
        );
      }
    );
  }
}

/// Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack.
[[nodiscard]] AlVal xa_o2_sra_push_check(auto es, auto imm, auto op, auto in_lam, auto stk) {
  if (al_is_null(es)) {
    return stk;
  } else {
    return xa_o2_sra_push_check(
      al_tail(es),
      imm,
      op,
      in_lam,
      al_cons(al_list(al_head(es), imm, op, in_lam), stk)
    );
  }
}

/// Queues all `cond` test and body expressions onto the SRA non-escape check stack.
[[nodiscard]] AlVal xa_o2_sra_push_cond_chk(auto cls, auto imm, auto op, auto in_lam, auto stk) {
  if (al_is_null(cls)) {
    return stk;
  } else {
    const auto cl = al_head(cls);
    if (al_is_pair(cl)) {
      return xa_o2_sra_push_cond_chk(
        al_tail(cls),
        imm,
        op,
        in_lam,
        xa_o2_sra_push_check(cl, imm, op, in_lam, stk)
      );
    } else {
      return xa_o2_sra_push_cond_chk(al_tail(cls), imm, op, in_lam, stk);
    }
  }
}

/// Queues all `case` clause bodies onto the SRA non-escape check stack.
[[nodiscard]] AlVal xa_o2_sra_push_case_chk(auto cls, auto imm, auto op, auto in_lam, auto stk) {
  if (al_is_null(cls)) {
    return stk;
  } else {
    const auto cl = al_head(cls);
    if (al_is_pair(cl)) {
      return xa_o2_sra_push_case_chk(
        al_tail(cls),
        imm,
        op,
        in_lam,
        xa_o2_sra_push_check(al_tail(cl), imm, op, in_lam, stk)
      );
    } else {
      return xa_o2_sra_push_case_chk(al_tail(cls), imm, op, in_lam, stk);
    }
  }
}

/// Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking.
[[nodiscard]] AlVal xa_o2_sra_letstar_chk(auto bnds, auto body, auto imm, auto op, auto in_lam, auto stk) {
  if (al_is_null(bnds)) {
    return al_cons(true, xa_o2_sra_push_check(body, imm, op, in_lam, stk));
  } else {
    const auto b0 = al_head(bnds);
    if (al_is_null(al_is_pair(b0)) ||
      al_is_null(al_is_sym(al_head(b0))) ||
      al_is_null(al_is_pair(al_tail(b0)))) {
      return nullptr;
    } else {
      const auto bnm = al_str(al_head(b0));
      const auto nimm = xa_avl_put(bnm, true, imm);
      const auto nop = xa_avl_put(bnm, true, op);
      return xa_o2_sra_letstar_chk(
        al_tail(bnds),
        body,
        nimm,
        nop,
        in_lam,
        al_cons(al_list(al_nth(int64_t{1}, b0), imm, op, in_lam), stk)
      );
    }
  }
}

/// Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
/// predicates, or `if` truthiness.
[[nodiscard]] AlVal xa_o2_sra_check_loop(auto stk, auto vname, auto kind, auto minidx, auto nlen) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto imm = al_nth(int64_t{1}, it);
    const auto op = al_nth(int64_t{2}, it);
    const auto in_lam = al_nth(int64_t{3}, it);
    if (al_is_sym(expr)) {
      if (al_equal(al_str(expr), vname) && al_is_null(xa_sb_has_p(vname, imm))) {
        return nullptr;
      } else {
        return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen);
      }
    } else if (al_is_null(al_is_pair(expr))) {
      return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen);
    } else {
      const auto hd = al_head(expr);
      const auto args = al_tail(expr);
      if (al_is_null(al_is_sym(hd))) {
        return xa_o2_sra_check_loop(
          xa_o2_sra_push_check(expr, imm, op, in_lam, rem),
          vname,
          kind,
          minidx,
          nlen
        );
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
          return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen);
        } else if (al_equal(hn, vname) && al_is_null(xa_sb_has_p(vname, imm))) {
          return nullptr;
        } else if (al_equal(hn, "lambda")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto nimm = xa_sym_set_add_list(al_head(args), imm);
            const auto nop = xa_sym_set_add_list(al_head(args), op);
            return xa_o2_sra_check_loop(
              xa_o2_sra_push_check(al_tail(args), nimm, nop, true, rem),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        } else if (al_equal(hn, "let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(xa_o2_sc_let_bnds_ok_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto bnds = al_head(args);
            const auto bnames = xa_o2_let_bnd_names(bnds, nullptr);
            const auto nimm = xa_sym_set_add_list(bnames, imm);
            const auto nop = xa_sym_set_add_list(bnames, op);
            const auto s1 = xa_o2_sra_push_check(al_tail(args), nimm, nop, in_lam, rem);
            return xa_o2_sra_check_loop(
              xa_o2_sra_push_check(xa_o2_collect_rhss(bnds, nullptr), imm, op, in_lam, s1),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        } else if (al_equal(hn, "let*")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            const auto lr = xa_o2_sra_letstar_chk(al_head(args), al_tail(args), imm, op, in_lam, rem);
            if (al_is_null(lr)) {
              return nullptr;
            } else {
              return xa_o2_sra_check_loop(al_tail(lr), vname, kind, minidx, nlen);
            }
          }
        } else if (al_equal(hn, "mv-let")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_pair(al_tail(args))) ||
            al_is_null(al_is_pair(al_tail(al_tail(args)))) ||
            al_is_null(xa_o2_sc_all_syms_p(al_head(args)))) {
            return nullptr;
          } else {
            const auto nimm = xa_sym_set_add_list(al_head(args), imm);
            const auto nop = xa_sym_set_add_list(al_head(args), op);
            const auto s1 = xa_o2_sra_push_check(al_tail(al_tail(args)), nimm, nop, in_lam, rem);
            return xa_o2_sra_check_loop(
              al_cons(al_list(al_nth(int64_t{1}, args), imm, op, in_lam), s1),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        } else if (al_equal(hn, "cond")) {
          return xa_o2_sra_check_loop(
            xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem),
            vname,
            kind,
            minidx,
            nlen
          );
        } else if (al_equal(hn, "case")) {
          if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else {
            return xa_o2_sra_check_loop(
              al_cons(al_list(al_head(args), imm, op, in_lam), xa_o2_sra_push_case_chk(al_tail(args), imm, op, in_lam, rem)),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (al_is_null(al_is_pair(args)) ||
            al_is_null(al_is_sym(al_head(args))) ||
            al_is_null(al_is_pair(al_tail(args)))) {
            return nullptr;
          } else if (al_equal(al_str(al_head(args)), vname) && al_is_null(xa_sb_has_p(vname, imm))) {
            return nullptr;
          } else {
            return xa_o2_sra_check_loop(
              xa_o2_sra_push_check(al_tail(args), imm, op, in_lam, rem),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        } else {
          const auto argc = xa_list_len(args);
          if (al_is_null(in_lam) &&
            al_is_null(xa_sb_has_p(vname, imm)) &&
            al_equal(hn, "if") &&
            (al_equal(argc, int64_t{2}) || al_equal(argc, int64_t{3})) &&
            al_truthy(xa_o2_is_var_p(al_head(args), vname))) {
            return xa_o2_sra_check_loop(
              xa_o2_sra_push_check(al_tail(args), imm, op, in_lam, rem),
              vname,
              kind,
              minidx,
              nlen
            );
          } else if (al_is_null(in_lam) &&
            al_is_null(xa_sb_has_p(vname, imm)) &&
            al_is_null(xa_o2_shadowed_p(hn, op)) &&
            al_is_pair(args) &&
            al_truthy(xa_o2_is_var_p(al_head(args), vname)) &&
            al_truthy(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc))) {
            return xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen);
          } else {
            return xa_o2_sra_check_loop(
              xa_o2_sra_push_check(args, imm, op, in_lam, rem),
              vname,
              kind,
              minidx,
              nlen
            );
          }
        }
      }
    }
  }
}

/// Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
/// temp or constant.
[[nodiscard]] AlVal xa_o2_sra_repl_val(auto hn, auto args, auto kind, auto nlen, auto syms) {
  if (al_eq(kind, al_sym("cons"))) {
    if (al_equal(hn, "car")) {
      return al_nth(int64_t{0}, syms);
    } else if (al_equal(hn, "cdr")) {
      return al_nth(int64_t{1}, syms);
    } else if (al_equal(hn, "pairp")) {
      return al_list(al_sym("quote"), true);
    } else {
      return nullptr;
    }
  } else if (al_equal(hn, "vecp")) {
    return al_list(al_sym("quote"), true);
  } else if (al_equal(hn, "null") || al_equal(hn, "not")) {
    return nullptr;
  } else if (al_equal(hn, "vec-len") || al_equal(hn, "len")) {
    return nlen;
  } else {
    return al_nth(al_nth(int64_t{1}, args), syms);
  }
}

/// Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants.
[[nodiscard]] AlVal xa_o2_sra_rw_list(auto xs, auto imm, auto op, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms) {
  if (al_is_null(xs)) {
    return xa_o2_sra_rw_cont(nullptr, kstk, vname, kind, minidx, nlen, syms);
  } else {
    return xa_o2_sra_rw_eval(
      al_head(xs),
      imm,
      op,
      al_cons(al_list(int64_t{0}, nullptr, al_tail(xs), imm, op), kstk),
      vname,
      kind,
      minidx,
      nlen,
      syms
    );
  }
}

/// Explicit-stack SRA rewriter processing `case` clause bodies.
[[nodiscard]] AlVal xa_o2_sra_rw_clauses(auto cls, auto imm, auto op, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms) {
  if (al_is_null(cls)) {
    return xa_o2_sra_rw_cont(nullptr, kstk, vname, kind, minidx, nlen, syms);
  } else {
    const auto cl0 = al_head(cls);
    return xa_o2_sra_rw_list(
      al_tail(cl0),
      imm,
      op,
      al_cons(al_list(int64_t{4}, nullptr, al_tail(cls), al_head(cl0), imm, op), kstk),
      vname,
      kind,
      minidx,
      nlen,
      syms
    );
  }
}

/// Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body.
[[nodiscard]] AlVal xa_o2_sra_rw_letstar(auto bnds, auto body, auto imm, auto op, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms) {
  if (al_is_null(bnds)) {
    return xa_o2_sra_rw_list(
      body,
      imm,
      op,
      al_cons(al_list(int64_t{1}, al_list(al_sym("let*"), nullptr)), kstk),
      vname,
      kind,
      minidx,
      nlen,
      syms
    );
  } else {
    const auto b0 = al_head(bnds);
    return xa_o2_sra_rw_eval(
      al_nth(int64_t{1}, b0),
      imm,
      op,
      al_cons(al_list(
        int64_t{2},
        al_sym("let*"),
        nullptr,
        al_tail(bnds),
        body,
        al_head(b0),
        imm,
        op,
        true
      ), kstk),
      vname,
      kind,
      minidx,
      nlen,
      syms
    );
  }
}

/// Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`.
[[nodiscard]] AlVal xa_o2_sra_rw_eval(auto expr, auto imm, auto op, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms) {
  if (al_is_null(al_is_pair(expr))) {
    return xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms);
  } else {
    const auto hd = al_head(expr);
    const auto args = al_tail(expr);
    if (al_is_null(al_is_sym(hd))) {
      return xa_o2_sra_rw_list(expr, imm, op, kstk, vname, kind, minidx, nlen, syms);
    } else {
      const auto hn = al_str(hd);
      if (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit")) {
        return xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms);
      } else {
        const auto argc = xa_list_len(args);
        if (al_is_null(xa_sb_has_p(vname, imm)) &&
          al_is_null(xa_o2_shadowed_p(hn, op)) &&
          al_is_pair(args) &&
          al_truthy(xa_o2_is_var_p(al_head(args), vname)) &&
          al_truthy(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc))) {
          return xa_o2_sra_rw_cont(
            xa_o2_sra_repl_val(hn, args, kind, nlen, syms),
            kstk,
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_is_null(xa_sb_has_p(vname, imm)) &&
          al_equal(hn, "if") &&
          (al_equal(argc, int64_t{2}) || al_equal(argc, int64_t{3})) &&
          al_truthy(xa_o2_is_var_p(al_head(args), vname))) {
          return xa_o2_sra_rw_list(
            al_tail(args),
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(al_sym("if"), al_list(al_sym("quote"), true))), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_equal(hn, "let")) {
          const auto bnds = al_head(args);
          if (al_is_null(bnds)) {
            return xa_o2_sra_rw_list(
              al_tail(args),
              imm,
              op,
              al_cons(al_list(int64_t{1}, al_list(hd, nullptr)), kstk),
              vname,
              kind,
              minidx,
              nlen,
              syms
            );
          } else {
            const auto b0 = al_head(bnds);
            return xa_o2_sra_rw_eval(
              al_nth(int64_t{1}, b0),
              imm,
              op,
              al_cons(al_list(
                int64_t{2},
                hd,
                nullptr,
                al_tail(bnds),
                al_tail(args),
                al_head(b0),
                imm,
                op,
                nullptr
              ), kstk),
              vname,
              kind,
              minidx,
              nlen,
              syms
            );
          }
        } else if (al_equal(hn, "let*")) {
          return xa_o2_sra_rw_letstar(
            al_head(args),
            al_tail(args),
            imm,
            op,
            kstk,
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_equal(hn, "cond")) {
          if (al_is_null(args)) {
            return xa_o2_sra_rw_cont(al_list(hd), kstk, vname, kind, minidx, nlen, syms);
          } else {
            return xa_o2_sra_rw_list(
              al_head(args),
              imm,
              op,
              al_cons(al_list(int64_t{3}, nullptr, al_tail(args), imm, op), al_cons(al_list(int64_t{1}, al_list(hd)), kstk)),
              vname,
              kind,
              minidx,
              nlen,
              syms
            );
          }
        } else if (al_equal(hn, "case")) {
          return xa_o2_sra_rw_eval(
            al_head(args),
            imm,
            op,
            al_cons(al_list(int64_t{5}, hd, al_tail(args), imm, op), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_equal(hn, "mv-let")) {
          const auto vars = al_head(args);
          const auto nimm = xa_sym_set_add_list(vars, imm);
          const auto nop = xa_sym_set_add_list(vars, op);
          return xa_o2_sra_rw_eval(
            al_nth(int64_t{1}, args),
            imm,
            op,
            al_cons(al_list(int64_t{8}, vars, al_tail(al_tail(args)), nimm, nop), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_equal(hn, "lambda")) {
          const auto nimm = xa_sym_set_add_list(al_head(args), imm);
          const auto nop = xa_sym_set_add_list(al_head(args), op);
          return xa_o2_sra_rw_list(
            al_tail(args),
            nimm,
            nop,
            al_cons(al_list(int64_t{1}, al_list(hd, al_head(args))), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else if (al_equal(hn, "__xa_setq")) {
          return xa_o2_sra_rw_list(
            al_tail(args),
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(hd, al_head(args))), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        } else {
          return xa_o2_sra_rw_list(
            args,
            imm,
            op,
            al_cons(al_list(int64_t{1}, al_list(hd)), kstk),
            vname,
            kind,
            minidx,
            nlen,
            syms
          );
        }
      }
    }
  }
}

/// Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement.
[[nodiscard]] AlVal xa_o2_sra_rw_cont(auto val, auto kstk, auto vname, auto kind, auto minidx, auto nlen, auto syms) {
  if (al_is_null(kstk)) {
    return val;
  } else {
    const auto fr = al_head(kstk);
    const auto rem = al_tail(kstk);
    const auto fk = al_head(fr);
    if (al_equal(fk, int64_t{0})) {
      const auto ndone = al_cons(val, al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_rw_cont(al_reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        return xa_o2_sra_rw_eval(
          al_head(todo),
          al_nth(int64_t{3}, fr),
          al_nth(int64_t{4}, fr),
          al_cons(al_list(
            int64_t{0},
            ndone,
            al_tail(todo),
            al_nth(int64_t{3}, fr),
            al_nth(int64_t{4}, fr)
          ), rem),
          vname,
          kind,
          minidx,
          nlen,
          syms
        );
      }
    } else if (al_equal(fk, int64_t{1})) {
      return xa_o2_sra_rw_cont(
        xa_append_fast(al_nth(int64_t{1}, fr), val),
        rem,
        vname,
        kind,
        minidx,
        nlen,
        syms
      );
    } else if (al_equal(fk, int64_t{2})) {
      const auto hd = al_nth(int64_t{1}, fr);
      const auto vsym = al_nth(int64_t{5}, fr);
      const auto ndone = al_cons(al_list(vsym, val), al_nth(int64_t{2}, fr));
      const auto btodo = al_nth(int64_t{3}, fr);
      const auto body = al_nth(int64_t{4}, fr);
      const auto cimm = al_nth(int64_t{6}, fr);
      const auto cop = al_nth(int64_t{7}, fr);
      const auto isstar = al_nth(int64_t{8}, fr);
      const auto bnm = al_str(xa_mac_bnd_var(al_list(vsym, nullptr)));
      const auto nimm = al_if(al_truthy(isstar), [&]() { return xa_avl_put(bnm, true, cimm); }, [&]() { return cimm; });
      const auto nop = al_if(al_truthy(isstar), [&]() { return xa_avl_put(bnm, true, cop); }, [&]() { return cop; });
      if (al_is_null(btodo)) {
        const auto rbnds = al_reverse(ndone);
        const auto bnames = xa_o2_let_bnd_names(rbnds, nullptr);
        const auto fimm = al_if(al_truthy(isstar), [&]() { return nimm; }, [&]() { return xa_sym_set_add_list(bnames, cimm); });
        const auto fop = al_if(al_truthy(isstar), [&]() { return nop; }, [&]() { return xa_sym_set_add_list(bnames, cop); });
        return xa_o2_sra_rw_list(
          body,
          fimm,
          fop,
          al_cons(al_list(int64_t{1}, al_list(hd, rbnds)), rem),
          vname,
          kind,
          minidx,
          nlen,
          syms
        );
      } else {
        const auto bn = al_head(btodo);
        return xa_o2_sra_rw_eval(
          al_nth(int64_t{1}, bn),
          nimm,
          nop,
          al_cons(al_list(int64_t{2}, hd, ndone, al_tail(btodo), body, al_head(bn), nimm, nop, isstar), rem),
          vname,
          kind,
          minidx,
          nlen,
          syms
        );
      }
    } else if (al_equal(fk, int64_t{3})) {
      const auto ndone = al_cons(val, al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_rw_cont(al_reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        return xa_o2_sra_rw_list(
          al_head(todo),
          al_nth(int64_t{3}, fr),
          al_nth(int64_t{4}, fr),
          al_cons(al_list(
            int64_t{3},
            ndone,
            al_tail(todo),
            al_nth(int64_t{3}, fr),
            al_nth(int64_t{4}, fr)
          ), rem),
          vname,
          kind,
          minidx,
          nlen,
          syms
        );
      }
    } else if (al_equal(fk, int64_t{4})) {
      const auto ncl = al_cons(al_nth(int64_t{3}, fr), val);
      const auto ndone = al_cons(ncl, al_nth(int64_t{1}, fr));
      const auto todo = al_nth(int64_t{2}, fr);
      if (al_is_null(todo)) {
        return xa_o2_sra_rw_cont(al_reverse(ndone), rem, vname, kind, minidx, nlen, syms);
      } else {
        const auto nxt = al_head(todo);
        return xa_o2_sra_rw_list(
          al_tail(nxt),
          al_nth(int64_t{4}, fr),
          al_nth(int64_t{5}, fr),
          al_cons(al_list(
            int64_t{4},
            ndone,
            al_tail(todo),
            al_head(nxt),
            al_nth(int64_t{4}, fr),
            al_nth(int64_t{5}, fr)
          ), rem),
          vname,
          kind,
          minidx,
          nlen,
          syms
        );
      }
    } else if (al_equal(fk, int64_t{5})) {
      return xa_o2_sra_rw_clauses(
        al_nth(int64_t{2}, fr),
        al_nth(int64_t{3}, fr),
        al_nth(int64_t{4}, fr),
        al_cons(al_list(int64_t{1}, al_list(al_nth(int64_t{1}, fr), val)), rem),
        vname,
        kind,
        minidx,
        nlen,
        syms
      );
    } else {
      return xa_o2_sra_rw_list(
        al_nth(int64_t{2}, fr),
        al_nth(int64_t{3}, fr),
        al_nth(int64_t{4}, fr),
        al_cons(al_list(int64_t{1}, al_list(al_sym("mv-let"), al_nth(int64_t{1}, fr), val)), rem),
        vname,
        kind,
        minidx,
        nlen,
        syms
      );
    }
  }
}

/// Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
/// rewrites all reads.
[[nodiscard]] AlVal xa_o2_try_sra(auto vname, auto rhs, auto scope, auto allb, auto kept, auto mset, auto globs, auto rhs_shad, auto body_shad, auto rhs_tenv, auto ctxinfo) {
  if (!(al_is_null(xa_sb_has_p(vname, mset)))) {
    return nullptr;
  } else {
    const auto sp = xa_o2_sra_rhs_spec(rhs, rhs_shad, rhs_tenv, mset, ctxinfo);
    if (al_is_null(sp)) {
      return nullptr;
    } else {
      const auto kind = al_nth(int64_t{0}, sp);
      const auto minidx = al_nth(int64_t{1}, sp);
      const auto nlen = al_nth(int64_t{2}, sp);
      const auto elems = al_nth(int64_t{3}, sp);
      if (al_is_null(xa_o2_sra_check_loop(
        xa_o2_sra_push_check(scope, nullptr, body_shad, nullptr, nullptr),
        vname,
        kind,
        minidx,
        nlen
      ))) {
        return nullptr;
      } else {
        const auto used = xa_o2_sra_used_init(scope, allb, kept);
        const auto funs = al_if(al_is_null(ctxinfo), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, ctxinfo); });
        const auto mk = xa_o2_sra_mk_syms(elems, int64_t{0}, used, body_shad, funs, globs, nullptr, nullptr);
        const auto syms = al_nth(int64_t{0}, mk);
        const auto rev_bnds_2 = al_nth(int64_t{1}, mk);
        const auto rw = xa_o2_sra_rw_list(scope, nullptr, body_shad, nullptr, vname, kind, minidx, nlen, syms);
        return al_cons(rev_bnds_2, rw);
      }
    }
  }
}

/// Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`.
[[nodiscard]] AlVal xa_o2_rw_strict_fixnum_p(auto expr, auto sfenv, auto shad, auto tenv, auto mset, auto ctxinfo) {
  const auto curfn = al_nth(int64_t{0}, ctxinfo);
  const auto funs = al_nth(int64_t{1}, ctxinfo);
  const auto typtbl = al_nth(int64_t{3}, ctxinfo);
  const auto totalset = xa_nth_safe(int64_t{4}, ctxinfo);
  const auto globs = xa_nth_safe(int64_t{7}, ctxinfo);
  const auto ftypes = al_if(al_is_null(typtbl), [&]() { return nullptr; }, [&]() { return al_head(typtbl); });
  const auto stypes = al_if(al_is_null(typtbl), [&]() { return nullptr; }, [&]() { return al_head(al_tail(typtbl)); });
  const auto tstate = al_list(curfn, ftypes, stypes, mset, al_sym("sound"), funs);
  return xa_o2_strict_fixnum_p(expr, sfenv, shad, tenv, tstate, totalset, globs);
}

/// Evaluates sound gradual types for each element of a `(vec ...)` constructor expression.
[[nodiscard]] AlVal xa_o2_rw_elem_types_loop(auto xs, auto tenv, auto mset, auto ctxinfo, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_o2_rw_elem_types_loop(
      al_tail(xs),
      tenv,
      mset,
      ctxinfo,
      al_cons(xa_o2_rw_infer_typ(al_head(xs), tenv, mset, ctxinfo), acc)
    );
  }
}

/// Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil.
[[nodiscard]] AlVal xa_o2_rw_vec_elem_types(auto rhs, auto shad, auto tenv, auto mset, auto ctxinfo) {
  if (al_is_pair(rhs) &&
    al_is_sym(al_head(rhs)) &&
    al_equal(al_str(al_head(rhs)), "vec") &&
    al_is_null(xa_o2_shadowed_p("vec", shad)) &&
    al_is_pair(al_tail(rhs))) {
    return xa_o2_rw_elem_types_loop(al_tail(rhs), tenv, mset, ctxinfo, nullptr);
  } else {
    return nullptr;
  }
}

/// Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings.
[[nodiscard]] AlVal xa_o2_rw_bind_let_cvenv(auto rbnds, auto allb, auto oshad, auto otenv, auto ocv, auto mset, auto ctxinfo, auto acc) {
  if (al_is_null(rbnds)) {
    return acc;
  } else {
    const auto b = al_head(rbnds);
    const auto bnm = al_str(xa_mac_bnd_var(b));
    const auto cv = [&]() -> AlVal {
      if ((!(al_is_null(xa_sb_has_p(bnm, mset)))) ||
        (xa_o2_bce_count_bnd(allb, bnm, int64_t{0}) > int64_t{1})) {
        return nullptr;
      } else {
        return xa_o2_rw_vec_elem_types(al_nth(int64_t{1}, b), oshad, otenv, mset, ctxinfo);
      }
    }();
    return xa_o2_rw_bind_let_cvenv(
      al_tail(rbnds),
      allb,
      oshad,
      otenv,
      ocv,
      mset,
      ctxinfo,
      xa_avl_put(bnm, cv, acc)
    );
  }
}

/// Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs.
[[nodiscard]] AlVal xa_o2_rw_bind_let_tenv(auto rbnds, auto otenv, auto mset, auto ctxinfo, auto acc) {
  if (al_is_null(rbnds)) {
    return acc;
  } else {
    const auto b = al_head(rbnds);
    const auto bnm = al_str(xa_mac_bnd_var(b));
    const auto bt = al_if((!(al_is_null(xa_sb_has_p(bnm, mset)))), [&]() { return int64_t{0}; }, [&]() { return xa_o2_rw_infer_typ(al_nth(int64_t{1}, b), otenv, mset, ctxinfo); });
    return xa_o2_rw_bind_let_tenv(al_tail(rbnds), otenv, mset, ctxinfo, xa_avl_put(bnm, bt, acc));
  }
}

/// Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings.
[[nodiscard]] AlVal xa_o2_rw_bind_let_sfenv(auto rbnds, auto allb, auto oshad, auto otenv, auto osf, auto mset, auto ctxinfo, auto acc) {
  if (al_is_null(rbnds)) {
    return acc;
  } else {
    const auto b = al_head(rbnds);
    const auto bnm = al_str(xa_mac_bnd_var(b));
    const auto ok = [&]() -> AlVal {
      if ((!(al_is_null(xa_sb_has_p(bnm, mset)))) ||
        (xa_o2_bce_count_bnd(allb, bnm, int64_t{0}) > int64_t{1})) {
        return nullptr;
      } else {
        return xa_o2_rw_strict_fixnum_p(al_nth(int64_t{1}, b), osf, oshad, otenv, mset, ctxinfo);
      }
    }();
    return xa_o2_rw_bind_let_sfenv(
      al_tail(rbnds),
      allb,
      oshad,
      otenv,
      osf,
      mset,
      ctxinfo,
      xa_avl_put(
        bnm,
        al_if(al_truthy(ok), [&]() { return true; }, [&]() { return nullptr; }),
        acc
      )
    );
  }
}

/// Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
/// per binding.
[[nodiscard]] AlVal xa_o2_simplify_let_loop(auto bnds, auto allb, auto idx, auto body, auto mset, auto globs, auto shad, auto bshad, auto otenv, auto osf, auto ctxinfo, auto kept) {
  if (al_is_null(bnds)) {
    const auto rk = al_reverse(kept);
    if (al_is_null(rk)) {
      return xa_o2_wrap_body_exprs(body);
    } else {
      return al_cons(al_sym("let"), al_cons(rk, body));
    }
  } else {
    const auto b = al_head(bnds);
    const auto vname = al_str(xa_mac_bnd_var(b));
    const auto rhs = al_nth(int64_t{1}, b);
    const auto keep = al_or(
      al_is_pair(al_head(b)),
      [&]() -> AlVal {
        return xa_o2_let_other_binds_p(allb, idx, int64_t{0}, vname);
      }
    );
    const auto sra = al_if(al_truthy(keep), [&]() { return nullptr; }, [&]() { return xa_o2_try_sra(vname, rhs, body, allb, kept, mset, globs, shad, bshad, otenv, ctxinfo); });
    if (!al_is_null(sra)) {
      return xa_o2_simplify_let_loop(
        al_tail(bnds),
        allb,
        (idx + int64_t{1}),
        al_tail(sra),
        mset,
        globs,
        shad,
        bshad,
        otenv,
        osf,
        ctxinfo,
        xa_append_fast(al_head(sra), kept)
      );
    } else {
      const auto sl = al_if((al_is_null(keep) && al_truthy(xa_o2_all_trapfree_pure_rhss_p(al_tail(bnds), shad))), [&]() { return xa_o2_slice_call_p(rhs); }, [&]() { return nullptr; });
      const auto rw = [&]() -> AlVal {
        if (al_is_null(sl) ||
          al_truthy(xa_o2_let_other_binds_p(allb, idx, int64_t{0}, vname)) ||
          al_truthy(xa_o2_let_other_binds_p(allb, idx, int64_t{0}, xa_o2_imm_name(al_nth(int64_t{0}, sl)))) ||
          al_truthy(xa_o2_let_other_binds_p(allb, idx, int64_t{0}, xa_o2_imm_name(al_nth(int64_t{1}, sl)))) ||
          al_truthy(xa_o2_let_other_binds_p(allb, idx, int64_t{0}, xa_o2_imm_name(al_nth(int64_t{2}, sl))))) {
          return nullptr;
        } else {
          return xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad);
        }
      }();
      if (!al_is_null(rw)) {
        return xa_o2_simplify_let_loop(
          al_tail(bnds),
          allb,
          (idx + int64_t{1}),
          rw,
          mset,
          globs,
          shad,
          bshad,
          otenv,
          osf,
          ctxinfo,
          kept
        );
      } else {
        const auto cp = [&]() -> AlVal {
          if (al_truthy(keep) || al_truthy(xa_o2_uniq_sym_p(rhs, ctxinfo))) {
            return nullptr;
          } else {
            return xa_o2_try_copy_prop_let(
              vname,
              rhs,
              allb,
              idx,
              body,
              mset,
              globs,
              xa_sb_has_p("t", shad),
              shad
            );
          }
        }();
        if (!al_is_null(cp)) {
          return xa_o2_simplify_let_loop(
            al_tail(bnds),
            allb,
            (idx + int64_t{1}),
            al_tail(cp),
            mset,
            globs,
            shad,
            bshad,
            otenv,
            osf,
            ctxinfo,
            kept
          );
        } else {
          const auto cse = [&]() -> AlVal {
            if (al_truthy(keep)) {
              return nullptr;
            } else {
              return xa_o2_try_cse_in(
                vname,
                rhs,
                body,
                allb,
                idx,
                nullptr,
                shad,
                otenv,
                mset,
                globs,
                ctxinfo
              );
            }
          }();
          if (!al_is_null(cse)) {
            return xa_o2_simplify_let_loop(
              al_tail(bnds),
              allb,
              (idx + int64_t{1}),
              cse,
              mset,
              globs,
              shad,
              bshad,
              otenv,
              osf,
              ctxinfo,
              al_cons(b, kept)
            );
          } else if (al_is_null(keep) &&
            al_is_null(xa_sb_has_p(vname, mset)) &&
            al_truthy(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo)) &&
            al_is_null(xa_exprs_use_var_p(body, vname))) {
            return xa_o2_simplify_let_loop(
              al_tail(bnds),
              allb,
              (idx + int64_t{1}),
              body,
              mset,
              globs,
              shad,
              bshad,
              otenv,
              osf,
              ctxinfo,
              kept
            );
          } else {
            return xa_o2_simplify_let_loop(
              al_tail(bnds),
              allb,
              (idx + int64_t{1}),
              body,
              mset,
              globs,
              shad,
              bshad,
              otenv,
              osf,
              ctxinfo,
              al_cons(b, kept)
            );
          }
        }
      }
    }
  }
}

/// Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE.
[[nodiscard]] AlVal xa_o2_simplify_letstar_loop(auto rbnds, auto renvs, auto curbody, auto kept, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(rbnds)) {
    if (al_is_null(kept)) {
      return xa_o2_wrap_body_exprs(curbody);
    } else {
      return al_cons(al_sym("let*"), al_cons(kept, curbody));
    }
  } else {
    const auto b = al_head(rbnds);
    const auto env = al_head(renvs);
    const auto vname = al_str(xa_mac_bnd_var(b));
    const auto rhs = al_nth(int64_t{1}, b);
    const auto scope = al_if(al_is_null(kept), [&]() { return curbody; }, [&]() { return al_list(al_cons(al_sym("let*"), al_cons(kept, curbody))); });
    const auto shad = al_nth(int64_t{0}, env);
    const auto rhs_tenv = al_nth(int64_t{1}, env);
    const auto rhs_sfenv = al_nth(int64_t{2}, env);
    const auto sra = [&]() -> AlVal {
      if (al_is_pair(al_head(b))) {
        return nullptr;
      } else {
        return xa_o2_try_sra(
          vname,
          rhs,
          scope,
          rbnds,
          kept,
          mset,
          globs,
          shad,
          shad,
          rhs_tenv,
          ctxinfo
        );
      }
    }();
    if (!al_is_null(sra)) {
      return xa_o2_simplify_letstar_loop(
        al_tail(rbnds),
        al_tail(renvs),
        al_tail(sra),
        al_reverse(al_head(sra)),
        mset,
        globs,
        ctxinfo
      );
    } else {
      const auto rw = al_if(al_is_pair(al_head(b)), [&]() { return nullptr; }, [&]() { return xa_o2_try_sink_slice(vname, rhs, scope, mset, globs, shad, shad); });
      if (!al_is_null(rw)) {
        return xa_o2_simplify_letstar_loop(
          al_tail(rbnds),
          al_tail(renvs),
          rw,
          nullptr,
          mset,
          globs,
          ctxinfo
        );
      } else {
        const auto cp = [&]() -> AlVal {
          if (al_is_pair(al_head(b)) || al_truthy(xa_o2_uniq_sym_p(rhs, ctxinfo))) {
            return nullptr;
          } else {
            return xa_o2_try_copy_prop_letstar(
              vname,
              rhs,
              scope,
              mset,
              globs,
              xa_sb_has_p("t", shad),
              shad
            );
          }
        }();
        if (!al_is_null(cp)) {
          return xa_o2_simplify_letstar_loop(
            al_tail(rbnds),
            al_tail(renvs),
            al_tail(cp),
            nullptr,
            mset,
            globs,
            ctxinfo
          );
        } else {
          const auto cse = [&]() -> AlVal {
            if (al_is_pair(al_head(b))) {
              return nullptr;
            } else {
              return xa_o2_try_cse_in(
                vname,
                rhs,
                scope,
                rbnds,
                int64_t{0},
                true,
                shad,
                rhs_tenv,
                mset,
                globs,
                ctxinfo
              );
            }
          }();
          if (!al_is_null(cse)) {
            if (al_is_null(kept)) {
              return xa_o2_simplify_letstar_loop(
                al_tail(rbnds),
                al_tail(renvs),
                cse,
                al_list(b),
                mset,
                globs,
                ctxinfo
              );
            } else {
              return xa_o2_simplify_letstar_loop(
                al_tail(rbnds),
                al_tail(renvs),
                al_tail(al_tail(al_head(cse))),
                al_cons(b, al_head(al_tail(al_head(cse)))),
                mset,
                globs,
                ctxinfo
              );
            }
          } else if (al_is_null(al_is_pair(al_head(b))) &&
            al_is_null(xa_sb_has_p(vname, mset)) &&
            al_truthy(xa_o2_tf_pure_in_p(rhs, shad, rhs_tenv, rhs_sfenv, mset, ctxinfo)) &&
            al_is_null(xa_exprs_use_var_p(scope, vname))) {
            return xa_o2_simplify_letstar_loop(
              al_tail(rbnds),
              al_tail(renvs),
              curbody,
              kept,
              mset,
              globs,
              ctxinfo
            );
          } else {
            return xa_o2_simplify_letstar_loop(
              al_tail(rbnds),
              al_tail(renvs),
              curbody,
              al_cons(b, kept),
              mset,
              globs,
              ctxinfo
            );
          }
        }
      }
    }
  }
}

/// Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots.
[[nodiscard]] AlVal xa_o2_simplify_let_with(auto hd, auto bnds, auto rbnds, auto renvs, auto body, auto mset, auto globs, auto shad, auto otenv, auto osf, auto ctxinfo) {
  if (al_equal(al_str(hd), "let*")) {
    return xa_o2_simplify_letstar_loop(rbnds, renvs, body, nullptr, mset, globs, ctxinfo);
  } else {
    const auto bshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, nullptr), shad);
    return xa_o2_simplify_let_loop(
      bnds,
      bnds,
      int64_t{0},
      body,
      mset,
      globs,
      shad,
      bshad,
      otenv,
      osf,
      ctxinfo,
      nullptr
    );
  }
}

/// Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion.
[[nodiscard]] AlVal xa_o2_rw_list(auto xs, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(xs)) {
    return xa_o2_rw_cont(nullptr, kstk, mset, globs, ctxinfo);
  } else {
    return xa_o2_rw_eval(
      al_head(xs),
      shad,
      tenv,
      sfenv,
      cvenv,
      al_cons(std::vector<AlVal>{int64_t{0}, nullptr, al_tail(xs), shad, tenv, sfenv, cvenv}, kstk),
      mset,
      globs,
      ctxinfo
    );
  }
}

/// Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums.
[[nodiscard]] AlVal xa_o2_rw_clauses(auto cls, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(cls)) {
    return xa_o2_rw_cont(nullptr, kstk, mset, globs, ctxinfo);
  } else {
    const auto cl0 = al_head(cls);
    return xa_o2_rw_list(
      al_tail(cl0),
      shad,
      tenv,
      sfenv,
      cvenv,
      al_cons(std::vector<AlVal>{
        int64_t{4},
        nullptr,
        al_tail(cls),
        al_head(cl0),
        shad,
        tenv,
        sfenv,
        cvenv,
      }, kstk),
      mset,
      globs,
      ctxinfo
    );
  }
}

/// Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`.
[[nodiscard]] AlVal xa_o2_rw_let(auto hd, auto args, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo) {
  const auto bnds = al_head(args);
  const auto body = al_tail(args);
  if (al_is_null(bnds)) {
    return xa_o2_rw_list(
      body,
      shad,
      tenv,
      sfenv,
      cvenv,
      al_cons(std::vector<AlVal>{int64_t{9}, hd, nullptr, shad, tenv, sfenv, nullptr, nullptr}, kstk),
      mset,
      globs,
      ctxinfo
    );
  } else {
    const auto b0 = al_head(bnds);
    const auto isstar = al_eq(hd, al_sym("let*"));
    return xa_o2_rw_eval(
      al_nth(int64_t{1}, b0),
      shad,
      tenv,
      sfenv,
      cvenv,
      al_cons(std::vector<AlVal>{
        int64_t{2},
        hd,
        nullptr,
        al_tail(bnds),
        body,
        al_head(b0),
        shad,
        isstar,
        shad,
        tenv,
        tenv,
        sfenv,
        sfenv,
        cvenv,
        cvenv,
        nullptr,
      }, kstk),
      mset,
      globs,
      ctxinfo
    );
  }
}

/// Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form.
[[nodiscard]] AlVal xa_o2_rw_cond(auto hd, auto args, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(args)) {
    return xa_o2_rw_cont(al_list(hd), kstk, mset, globs, ctxinfo);
  } else {
    return xa_o2_rw_list(
      al_head(args),
      shad,
      tenv,
      sfenv,
      cvenv,
      al_cons(std::vector<AlVal>{int64_t{3}, nullptr, al_tail(args), shad, tenv, sfenv, cvenv}, kstk),
      mset,
      globs,
      ctxinfo
    );
  }
}

/// Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification.
[[nodiscard]] AlVal xa_o2_rw_eval(auto expr, auto shad, auto tenv, auto sfenv, auto cvenv, auto kstk, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(al_is_pair(expr))) {
    return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo);
  } else {
    const auto hd = al_head(expr);
    const auto args = al_tail(expr);
    if (al_is_null(al_is_sym(hd))) {
      return xa_o2_rw_list(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
    } else {
      const auto xar_case_k = hd;
      if (al_equal(xar_case_k, al_sym("quote"))) {
        return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo);
      } else if (al_equal(xar_case_k, al_sym("let")) || al_equal(xar_case_k, al_sym("let*"))) {
        return xa_o2_rw_let(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
      } else if (al_equal(xar_case_k, al_sym("cond"))) {
        return xa_o2_rw_cond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo);
      } else if (al_equal(xar_case_k, al_sym("mv-let"))) {
        return xa_o2_rw_eval(
          al_nth(int64_t{1}, args),
          shad,
          tenv,
          sfenv,
          cvenv,
          al_cons(std::vector<AlVal>{
            int64_t{6},
            al_head(args),
            al_tail(al_tail(args)),
            xa_sym_set_add_list(al_head(args), shad),
            xa_typ_env_shadow(al_head(args), tenv),
            xa_o2_sfenv_shadow(al_head(args), sfenv),
            xa_o2_sfenv_shadow(al_head(args), cvenv),
          }, kstk),
          mset,
          globs,
          ctxinfo
        );
      } else if (al_equal(xar_case_k, al_sym("lambda"))) {
        const auto nshad = xa_sym_set_add_list(al_head(args), shad);
        const auto ntenv = xa_typ_env_shadow(al_head(args), tenv);
        const auto nsf = xa_o2_sfenv_shadow(al_head(args), sfenv);
        const auto ncv = xa_o2_sfenv_shadow(al_head(args), cvenv);
        return xa_o2_rw_list(
          al_tail(args),
          nshad,
          ntenv,
          nsf,
          ncv,
          al_cons(std::vector<AlVal>{int64_t{1}, al_list(hd, al_head(args))}, kstk),
          mset,
          globs,
          ctxinfo
        );
      } else if (al_equal(xar_case_k, al_sym("case"))) {
        return xa_o2_rw_eval(
          al_head(args),
          shad,
          tenv,
          sfenv,
          cvenv,
          al_cons(std::vector<AlVal>{int64_t{5}, hd, al_tail(args), shad, tenv, sfenv, cvenv}, kstk),
          mset,
          globs,
          ctxinfo
        );
      } else {
        const auto hn = al_str(hd);
        if ((al_len(hn) > int64_t{0}) && (al_at_c<0>(hn) == int64_t{95})) {
          if (al_equal(hn, "__xa_vec_lit")) {
            return xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo);
          } else if (al_equal(hn, "__xa_setq")) {
            return xa_o2_rw_list(
              al_tail(args),
              shad,
              tenv,
              sfenv,
              cvenv,
              al_cons(std::vector<AlVal>{int64_t{1}, al_list(hd, al_head(args))}, kstk),
              mset,
              globs,
              ctxinfo
            );
          } else {
            if (al_is_null(args) ||
              (al_is_null(al_is_pair(al_head(args))) &&
                (al_is_null(al_tail(args)) ||
                  (al_is_null(al_is_pair(al_nth(int64_t{1}, args))) && al_is_null(al_tail(al_tail(args))))))) {
              const auto c1 = xa_o2_simplify_call(hd, args, shad);
              const auto exp_ = al_if((al_is_pair(c1) && al_eq(al_head(c1), hd)), [&]() { return xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset); }, [&]() { return nullptr; });
              return xa_o2_rw_cont(
                al_if(al_is_null(exp_), [&]() { return c1; }, [&]() { return al_tail(exp_); }),
                kstk,
                mset,
                globs,
                ctxinfo
              );
            } else {
              return xa_o2_rw_list(
                args,
                shad,
                tenv,
                sfenv,
                cvenv,
                al_cons(std::vector<AlVal>{int64_t{8}, hd, shad, tenv, cvenv}, kstk),
                mset,
                globs,
                ctxinfo
              );
            }
          }
        } else if (al_is_null(args) ||
          (al_is_null(al_is_pair(al_head(args))) &&
            (al_is_null(al_tail(args)) ||
              (al_is_null(al_is_pair(al_nth(int64_t{1}, args))) && al_is_null(al_tail(al_tail(args))))))) {
          const auto c1 = xa_o2_simplify_call(hd, args, shad);
          const auto exp_ = al_if((al_is_pair(c1) && al_eq(al_head(c1), hd)), [&]() { return xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset); }, [&]() { return nullptr; });
          return xa_o2_rw_cont(
            al_if(al_is_null(exp_), [&]() { return c1; }, [&]() { return al_tail(exp_); }),
            kstk,
            mset,
            globs,
            ctxinfo
          );
        } else {
          return xa_o2_rw_list(
            args,
            shad,
            tenv,
            sfenv,
            cvenv,
            al_cons(std::vector<AlVal>{int64_t{8}, hd, shad, tenv, cvenv}, kstk),
            mset,
            globs,
            ctxinfo
          );
        }
      }
    }
  }
}

/// Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding.
[[nodiscard]] AlVal xa_o2_rw_cont(auto val, auto kstk, auto mset, auto globs, auto ctxinfo) {
  if (al_is_null(kstk)) {
    return val;
  } else {
    const auto fr = al_head(kstk);
    const auto rem = al_tail(kstk);
    const auto kind = al_at_c<0>(fr);
    const auto xar_case_k = kind;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          const auto ndone = al_cons(val, al_at_c<1>(fr));
          const auto todo = al_at_c<2>(fr);
          if (al_is_null(todo)) {
            return xa_o2_rw_cont(al_reverse(ndone), rem, mset, globs, ctxinfo);
          } else {
            return xa_o2_rw_eval(
              al_head(todo),
              al_at_c<3>(fr),
              al_at_c<4>(fr),
              al_at_c<5>(fr),
              al_at_c<6>(fr),
              al_cons(std::vector<AlVal>{
                int64_t{0},
                ndone,
                al_tail(todo),
                al_at_c<3>(fr),
                al_at_c<4>(fr),
                al_at_c<5>(fr),
                al_at_c<6>(fr),
              }, rem),
              mset,
              globs,
              ctxinfo
            );
          }
        }
        case int64_t{1}:
        {
          return xa_o2_rw_cont(xa_append_fast(al_at_c<1>(fr), val), rem, mset, globs, ctxinfo);
        }
        case int64_t{2}:
        {
          const auto hd = al_at_c<1>(fr);
          const auto vsym = al_at_c<5>(fr);
          const auto ndone = al_cons(al_list(vsym, val), al_at_c<2>(fr));
          const auto btodo = al_at_c<3>(fr);
          const auto body = al_at_c<4>(fr);
          const auto cshad = al_at_c<6>(fr);
          const auto isstar = al_at_c<7>(fr);
          const auto oshad = al_at_c<8>(fr);
          const auto ctenv = al_at_c<9>(fr);
          const auto otenv = al_at_c<10>(fr);
          const auto csf = al_at_c<11>(fr);
          const auto osf = al_at_c<12>(fr);
          const auto ccv = al_at_c<13>(fr);
          const auto ocv = al_at_c<14>(fr);
          const auto renvs = al_at_c<15>(fr);
          const auto nrenvs = al_if(al_truthy(isstar), [&]() { return al_cons(al_list(cshad, ctenv, csf), renvs); }, [&]() { return renvs; });
          const auto bnm = al_if(al_truthy(isstar), [&]() { return al_str(xa_mac_bnd_var(al_list(vsym, nullptr))); }, [&]() { return nullptr; });
          const auto inm = al_and(isstar, [&]() -> AlVal { return (!(al_is_null(xa_sb_has_p(bnm, mset)))); });
          const auto nshad = al_if(al_truthy(isstar), [&]() { return xa_avl_put(bnm, true, cshad); }, [&]() { return cshad; });
          const auto ntenv = [&]() -> AlVal {
            if (al_truthy(isstar)) {
              return xa_avl_put(
                bnm,
                al_if(al_truthy(inm), [&]() { return int64_t{0}; }, [&]() { return xa_o2_rw_infer_typ(val, ctenv, mset, ctxinfo); }),
                ctenv
              );
            } else {
              return ctenv;
            }
          }();
          const auto nsf = [&]() -> AlVal {
            if (al_truthy(isstar)) {
              return xa_avl_put(
                bnm,
                [&]() -> AlVal {
                  if (al_is_null(inm) &&
                    al_truthy(xa_o2_rw_strict_fixnum_p(val, csf, cshad, ctenv, mset, ctxinfo))) {
                    return true;
                  } else {
                    return nullptr;
                  }
                }(),
                csf
              );
            } else {
              return csf;
            }
          }();
          const auto ncv = [&]() -> AlVal {
            if (al_truthy(isstar)) {
              return xa_avl_put(
                bnm,
                al_if(al_truthy(inm), [&]() { return nullptr; }, [&]() { return xa_o2_rw_vec_elem_types(val, cshad, ctenv, mset, ctxinfo); }),
                ccv
              );
            } else {
              return ccv;
            }
          }();
          if (al_is_null(btodo)) {
            const auto rbnds = al_if(al_truthy(isstar), [&]() { return nullptr; }, [&]() { return al_reverse(ndone); });
            const auto fshad = al_if(al_truthy(isstar), [&]() { return nshad; }, [&]() { return xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, nullptr), cshad); });
            const auto ftenv = al_if(al_truthy(isstar), [&]() { return ntenv; }, [&]() { return xa_o2_rw_bind_let_tenv(rbnds, otenv, mset, ctxinfo, otenv); });
            const auto fsf = al_if(al_truthy(isstar), [&]() { return nsf; }, [&]() { return xa_o2_rw_bind_let_sfenv(rbnds, rbnds, oshad, otenv, osf, mset, ctxinfo, osf); });
            const auto fcv = al_if(al_truthy(isstar), [&]() { return ncv; }, [&]() { return xa_o2_rw_bind_let_cvenv(rbnds, rbnds, oshad, otenv, ocv, mset, ctxinfo, ocv); });
            return xa_o2_rw_list(
              body,
              fshad,
              ftenv,
              fsf,
              fcv,
              al_cons(std::vector<AlVal>{int64_t{9}, hd, rbnds, oshad, otenv, osf, ndone, nrenvs}, rem),
              mset,
              globs,
              ctxinfo
            );
          } else {
            const auto bn = al_head(btodo);
            return xa_o2_rw_eval(
              al_nth(int64_t{1}, bn),
              nshad,
              ntenv,
              nsf,
              ncv,
              al_cons(std::vector<AlVal>{
                int64_t{2},
                hd,
                ndone,
                al_tail(btodo),
                body,
                al_head(bn),
                nshad,
                isstar,
                oshad,
                ntenv,
                otenv,
                nsf,
                osf,
                ncv,
                ocv,
                nrenvs,
              }, rem),
              mset,
              globs,
              ctxinfo
            );
          }
        }
        case int64_t{3}:
        {
          const auto ndone = al_cons(val, al_at_c<1>(fr));
          const auto todo = al_at_c<2>(fr);
          if (al_is_null(todo)) {
            return xa_o2_rw_cont(al_cons(al_sym("cond"), al_reverse(ndone)), rem, mset, globs, ctxinfo);
          } else {
            return xa_o2_rw_list(
              al_head(todo),
              al_at_c<3>(fr),
              al_at_c<4>(fr),
              al_at_c<5>(fr),
              al_at_c<6>(fr),
              al_cons(std::vector<AlVal>{
                int64_t{3},
                ndone,
                al_tail(todo),
                al_at_c<3>(fr),
                al_at_c<4>(fr),
                al_at_c<5>(fr),
                al_at_c<6>(fr),
              }, rem),
              mset,
              globs,
              ctxinfo
            );
          }
        }
        case int64_t{4}:
        {
          const auto ncl = al_cons(al_at_c<3>(fr), val);
          const auto ndone = al_cons(ncl, al_at_c<1>(fr));
          const auto todo = al_at_c<2>(fr);
          if (al_is_null(todo)) {
            return xa_o2_rw_cont(al_reverse(ndone), rem, mset, globs, ctxinfo);
          } else {
            const auto nxt = al_head(todo);
            return xa_o2_rw_list(
              al_tail(nxt),
              al_at_c<4>(fr),
              al_at_c<5>(fr),
              al_at_c<6>(fr),
              al_at_c<7>(fr),
              al_cons(std::vector<AlVal>{
                int64_t{4},
                ndone,
                al_tail(todo),
                al_head(nxt),
                al_at_c<4>(fr),
                al_at_c<5>(fr),
                al_at_c<6>(fr),
                al_at_c<7>(fr),
              }, rem),
              mset,
              globs,
              ctxinfo
            );
          }
        }
        case int64_t{5}:
        {
          return xa_o2_rw_clauses(
            al_at_c<2>(fr),
            al_at_c<3>(fr),
            al_at_c<4>(fr),
            al_at_c<5>(fr),
            al_at_c<6>(fr),
            al_cons(std::vector<AlVal>{int64_t{10}, al_at_c<1>(fr), val, al_at_c<3>(fr)}, rem),
            mset,
            globs,
            ctxinfo
          );
        }
        case int64_t{6}:
        {
          return xa_o2_rw_list(
            al_at_c<2>(fr),
            al_at_c<3>(fr),
            al_at_c<4>(fr),
            al_at_c<5>(fr),
            al_at_c<6>(fr),
            al_cons(std::vector<AlVal>{int64_t{7}, al_at_c<1>(fr), val}, rem),
            mset,
            globs,
            ctxinfo
          );
        }
        case int64_t{7}:
        {
          return xa_o2_rw_cont(
            xa_o2_simplify_mvlet(al_at_c<1>(fr), al_at_c<2>(fr), val),
            rem,
            mset,
            globs,
            ctxinfo
          );
        }
        case int64_t{8}:
        {
          const auto hd = al_at_c<1>(fr);
          const auto shad = al_at_c<2>(fr);
          const auto c1 = xa_o2_simplify_call(hd, val, shad);
          const auto exp_ = [&]() -> AlVal {
            if (al_is_pair(c1) && al_eq(al_head(c1), hd)) {
              return xa_o2_try_expand_ctor_call(
                al_str(hd),
                val,
                shad,
                ctxinfo,
                al_at_c<3>(fr),
                al_at_c<4>(fr),
                mset
              );
            } else {
              return nullptr;
            }
          }();
          return xa_o2_rw_cont(
            al_if(al_is_null(exp_), [&]() { return c1; }, [&]() { return al_tail(exp_); }),
            rem,
            mset,
            globs,
            ctxinfo
          );
        }
        case int64_t{9}:
        {
          return xa_o2_rw_cont(
            xa_o2_simplify_let_with(
              al_at_c<1>(fr),
              al_at_c<2>(fr),
              al_at_c<6>(fr),
              al_at_c<7>(fr),
              val,
              mset,
              globs,
              al_at_c<3>(fr),
              al_at_c<4>(fr),
              al_at_c<5>(fr),
              ctxinfo
            ),
            rem,
            mset,
            globs,
            ctxinfo
          );
        }
        default: break;
      }
    }
    return xa_o2_rw_cont(
      xa_o2_simplify_case(al_at_c<1>(fr), al_at_c<2>(fr), val, al_at_c<3>(fr)),
      rem,
      mset,
      globs,
      ctxinfo
    );
  }
}

/// Looks up a symbol's 0-based positional index in a constructor/accessor parameter list.
[[nodiscard]] AlVal xa_o2_ctor_param_idx(auto s, auto params, auto idx) {
  if (al_is_null(params)) {
    return nullptr;
  } else if (al_equal(al_str(s), al_str(al_head(params)))) {
    return idx;
  } else {
    return xa_o2_ctor_param_idx(s, al_tail(params), (idx + int64_t{1}));
  }
}

/// Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
/// and predicates.
[[nodiscard]] AlVal xa_o2_ctor_subst_eval(auto expr, auto params, auto args, auto kstk) {
  if (al_is_sym(expr)) {
    const auto pi = xa_o2_ctor_param_idx(expr, params, int64_t{0});
    return xa_o2_ctor_subst_cont(
      al_if(al_is_null(pi), [&]() { return expr; }, [&]() { return al_nth(pi, args); }),
      kstk,
      params,
      args
    );
  } else if (al_is_null(al_is_pair(expr))) {
    return xa_o2_ctor_subst_cont(expr, kstk, params, args);
  } else {
    const auto hd = al_head(expr);
    if (al_is_sym(hd) && (al_equal(al_str(hd), "quote") || al_equal(al_str(hd), "__xa_vec_lit"))) {
      return xa_o2_ctor_subst_cont(expr, kstk, params, args);
    } else {
      return xa_o2_ctor_subst_list(expr, kstk, params, args);
    }
  }
}

/// Explicit-stack list helper substituting constructor parameters across subexpressions.
[[nodiscard]] AlVal xa_o2_ctor_subst_list(auto xs, auto kstk, auto params, auto args) {
  if (al_is_null(xs)) {
    return xa_o2_ctor_subst_cont(nullptr, kstk, params, args);
  } else {
    return xa_o2_ctor_subst_eval(
      al_head(xs),
      params,
      args,
      al_cons(al_list(nullptr, al_tail(xs)), kstk)
    );
  }
}

/// Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists.
[[nodiscard]] AlVal xa_o2_ctor_subst_cont(auto val, auto kstk, auto params, auto args) {
  if (al_is_null(kstk)) {
    return val;
  } else {
    const auto fr = al_head(kstk);
    const auto rem = al_tail(kstk);
    const auto ndone = al_cons(val, al_head(fr));
    const auto todo = al_nth(int64_t{1}, fr);
    if (al_is_null(todo)) {
      return xa_o2_ctor_subst_cont(al_reverse(ndone), rem, params, args);
    } else {
      return xa_o2_ctor_subst_eval(
        al_head(todo),
        params,
        args,
        al_cons(al_list(ndone, al_tail(todo)), rem)
      );
    }
  }
}

/// Recognizes a 1-arg `(quote sym)` expression (struct tag marker).
[[nodiscard]] AlVal xa_o2_quoted_sym_p(auto e) {
  return (al_is_pair(e) &&
    al_is_sym(al_head(e)) &&
    al_equal(al_str(al_head(e)), "quote") &&
    al_is_pair(al_tail(e)) &&
    al_is_null(al_tail(al_tail(e))) &&
    al_is_sym(al_nth(int64_t{1}, e)));
}

/// Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies.
[[nodiscard]] AlVal xa_o2_var_call1_p(auto e, auto fnm, auto pname) {
  return al_and(
    al_is_pair(e),
    [&]() -> AlVal {
      return al_and(
        al_is_sym(al_head(e)),
        [&]() -> AlVal {
          return al_and(
            al_equal(al_str(al_head(e)), fnm),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(al_tail(e)),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(al_tail(al_tail(e))),
                    [&]() -> AlVal {
                      return xa_o2_is_var_p(al_nth(int64_t{1}, e), pname);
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

/// Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies.
[[nodiscard]] AlVal xa_o2_vec_ref0_p(auto e, auto pname) {
  return al_and(
    al_is_pair(e),
    [&]() -> AlVal {
      return al_and(
        al_is_sym(al_head(e)),
        [&]() -> AlVal {
          return al_and(
            al_equal(al_str(al_head(e)), "vec-ref"),
            [&]() -> AlVal {
              return al_and(
                al_equal(xa_list_len(al_tail(e)), int64_t{2}),
                [&]() -> AlVal {
                  return al_and(
                    xa_o2_is_var_p(al_nth(int64_t{1}, e), pname),
                    [&]() -> AlVal {
                      return al_equal(al_nth(int64_t{2}, e), int64_t{0});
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

/// Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order.
[[nodiscard]] AlVal xa_o2_ctor_direct_elems_p(auto xs, auto params, auto idx) {
  if (al_is_null(xs)) {
    return al_is_null(params);
  } else {
    const auto x = al_head(xs);
    if (al_equal(idx, int64_t{0}) && (al_is_int(x) || al_truthy(xa_o2_quoted_sym_p(x)))) {
      return xa_o2_ctor_direct_elems_p(al_tail(xs), params, (idx + int64_t{1}));
    } else if (al_is_pair(params) && al_is_sym(x) && al_equal(al_str(x), al_str(al_head(params)))) {
      return xa_o2_ctor_direct_elems_p(al_tail(xs), al_tail(params), (idx + int64_t{1}));
    } else {
      return nullptr;
    }
  }
}

/// Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
/// before inlining.
[[nodiscard]] AlVal xa_o2_ctor_arg_match_p(auto arg, auto pt, auto tenv, auto mset, auto curfn, auto ftypes, auto stypes, auto funs) {
  if (al_is_null(pt) || al_equal(pt, int64_t{0}) || al_equal(pt, "bool")) {
    return true;
  } else {
    const auto atyp = xa_typ_eval(
      arg,
      tenv,
      nullptr,
      al_list(curfn, ftypes, stypes, mset, al_sym("sound"), funs)
    );
    return al_equal(atyp, pt);
  }
}

/// Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check.
[[nodiscard]] AlVal xa_o2_ctor_args_ok_p(auto args, auto ptypes, auto tenv, auto mset, auto curfn, auto ftypes, auto stypes, auto funs) {
  if (al_is_null(args)) {
    return true;
  } else {
    const auto pt = al_if(al_is_null(ptypes), [&]() { return int64_t{0}; }, [&]() { return al_head(ptypes); });
    const auto rpt = al_if(al_is_null(ptypes), [&]() { return nullptr; }, [&]() { return al_tail(ptypes); });
    if (al_truthy(xa_o2_ctor_arg_match_p(al_head(args), pt, tenv, mset, curfn, ftypes, stypes, funs))) {
      return xa_o2_ctor_args_ok_p(al_tail(args), rpt, tenv, mset, curfn, ftypes, stypes, funs);
    } else {
      return nullptr;
    }
  }
}

/// Checks that every builtin/special name required by an inlined body is unshadowed at the call site.
[[nodiscard]] AlVal xa_o2_ctor_all_syms_unshad_p(auto names, auto shad) {
  if (al_is_null(names)) {
    return true;
  } else if (al_truthy(xa_o2_shadowed_p(al_head(names), shad))) {
    return nullptr;
  } else {
    return xa_o2_ctor_all_syms_unshad_p(al_tail(names), shad);
  }
}

/// Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion.
[[nodiscard]] AlVal xa_o2_ctor_syms_unshad_tenv_p(auto names, auto shad, auto tenv) {
  if (al_is_null(names)) {
    return true;
  } else if (al_truthy(xa_o2_shadowed_p(al_head(names), shad)) ||
    (!(al_is_null(xa_sb_has_p(al_head(names), tenv))))) {
    return nullptr;
  } else {
    return xa_o2_ctor_syms_unshad_tenv_p(al_tail(names), shad, tenv);
  }
}

/// Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
[[nodiscard]] AlVal xa_o2_ctor_no_param_collide_p(auto names, auto params) {
  if (al_is_null(names)) {
    return true;
  } else if (!(al_is_null(xa_o2_ctor_param_idx(al_sym(al_head(names)), params, int64_t{0})))) {
    return nullptr;
  } else {
    return xa_o2_ctor_no_param_collide_p(al_tail(names), params);
  }
}

/// Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site.
[[nodiscard]] AlVal xa_o2_ctor_body_hygienic_p(auto b0, auto params, auto ops, auto shad, auto tenv) {
  const auto bnd = xa_sym_set_add_list(params, nullptr);
  const auto frees = al_tail(xa_free_vars_loop(al_list(al_cons(b0, bnd)), shad, nullptr, nullptr));
  return al_and(
    xa_o2_ctor_no_param_collide_p(ops, params),
    [&]() -> AlVal {
      return al_and(
        xa_o2_ctor_syms_unshad_tenv_p(ops, shad, tenv),
        [&]() -> AlVal {
          return xa_o2_ctor_syms_unshad_tenv_p(frees, shad, tenv);
        }
      );
    }
  );
}

/// Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates.
[[nodiscard]] AlVal xa_o2_pred_tail_match_p(auto e, auto pname, auto numonly) {
  if (al_is_null(al_is_pair(e)) ||
    al_is_null(al_is_sym(al_head(e))) ||
    (!(al_equal(al_str(al_head(e)), "and")))) {
    return nullptr;
  } else {
    const auto ea = al_tail(e);
    return al_and(
      al_equal(xa_list_len(ea), int64_t{2}),
      [&]() -> AlVal {
        return [&]() -> AlVal {
          const auto c1 = al_nth(int64_t{0}, ea);
          const auto c2 = al_nth(int64_t{1}, ea);
          return al_and(
            al_is_pair(c1),
            [&]() -> AlVal {
              return al_and(
                al_is_sym(al_head(c1)),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_str(al_head(c1)), "fx="),
                    [&]() -> AlVal {
                      return al_and(
                        al_equal(xa_list_len(al_tail(c1)), int64_t{2}),
                        [&]() -> AlVal {
                          return al_and(
                            xa_o2_var_call1_p(al_nth(int64_t{1}, c1), "vec-len", pname),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_int(al_nth(int64_t{2}, c1)),
                                [&]() -> AlVal {
                                  return al_and(
                                    (al_nth(int64_t{2}, c1) >= int64_t{1}),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_is_pair(c2),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_is_sym(al_head(c2)),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_equal(al_str(al_head(c2)), "eq"),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    al_equal(xa_list_len(al_tail(c2)), int64_t{2}),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_o2_vec_ref0_p(al_nth(int64_t{1}, c2), pname),
                                                        [&]() -> AlVal {
                                                          return al_if(al_truthy(numonly), [&]() { return al_is_int(al_nth(int64_t{2}, c2)); }, [&]() { return xa_o2_quoted_sym_p(al_nth(int64_t{2}, c2)); });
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
        }();
      }
    );
  }
}

/// Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors.
[[nodiscard]] AlVal xa_o2_adt_acc_body_p(auto b0, auto pname, auto shad) {
  if (al_is_null(al_is_pair(b0)) ||
    al_is_null(al_is_sym(al_head(b0))) ||
    (!(al_equal(al_str(al_head(b0)), "if")))) {
    return nullptr;
  } else {
    const auto args = al_tail(b0);
    if ((!(al_equal(xa_list_len(args), int64_t{3}))) ||
      al_is_null(xa_o2_ctor_all_syms_unshad_p(
        al_list("if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"),
        shad
      ))) {
      return nullptr;
    } else {
      const auto tst = al_nth(int64_t{0}, args);
      const auto thn = al_nth(int64_t{1}, args);
      const auto els = al_nth(int64_t{2}, args);
      const auto eh = al_if((al_is_pair(els) && al_is_sym(al_head(els))), [&]() { return al_str(al_head(els)); }, [&]() { return ""; });
      return al_and(
        al_is_pair(tst),
        [&]() -> AlVal {
          return al_and(
            al_is_sym(al_head(tst)),
            [&]() -> AlVal {
              return al_and(
                al_equal(al_str(al_head(tst)), "and"),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(xa_list_len(al_tail(tst)), int64_t{2}),
                    [&]() -> AlVal {
                      return al_and(
                        xa_o2_var_call1_p(al_nth(int64_t{1}, tst), "vecp", pname),
                        [&]() -> AlVal {
                          return al_and(
                            xa_o2_pred_tail_match_p(al_nth(int64_t{2}, tst), pname, true),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_pair(thn),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_is_sym(al_head(thn)),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_equal(al_str(al_head(thn)), "vec-ref"),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_equal(xa_list_len(al_tail(thn)), int64_t{2}),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xa_o2_is_var_p(al_nth(int64_t{1}, thn), pname),
                                                [&]() -> AlVal {
                                                  return (al_is_int(al_nth(int64_t{2}, thn)) &&
                                                    (al_nth(int64_t{2}, thn) >= int64_t{1}) &&
                                                    (al_equal(eh, "__xa_b_error") ||
                                                      (al_equal(eh, "error") && al_is_null(xa_o2_shadowed_p("error", shad)))) &&
                                                    al_equal(xa_list_len(al_tail(els)), int64_t{1}) &&
                                                    al_is_str(al_nth(int64_t{1}, els)) &&
                                                    (al_len(al_nth(int64_t{1}, els)) >= int64_t{27}) &&
                                                    al_equal(al_sub(al_nth(int64_t{1}, els), int64_t{0}, int64_t{27}), "ADT accessor tag mismatch: "));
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
  }
}

/// Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining.
[[nodiscard]] AlVal xa_o2_pred_body_p(auto b0, auto pname, auto shad) {
  if (al_is_null(al_is_pair(b0)) || al_is_null(al_is_sym(al_head(b0)))) {
    return nullptr;
  } else {
    const auto hn = al_str(al_head(b0));
    if (al_equal(hn, "__xa_raw_f64_struct_p") || al_equal(hn, "__xa_raw_i64_struct_p")) {
      return al_and(
        al_equal(xa_list_len(al_tail(b0)), int64_t{3}),
        [&]() -> AlVal {
          return al_and(
            xa_o2_is_var_p(al_nth(int64_t{1}, b0), pname),
            [&]() -> AlVal {
              return al_and(
                al_is_int(al_nth(int64_t{2}, b0)),
                [&]() -> AlVal {
                  return al_and(
                    (al_nth(int64_t{2}, b0) >= int64_t{1}),
                    [&]() -> AlVal {
                      return xa_o2_quoted_sym_p(al_nth(int64_t{3}, b0));
                    }
                  );
                }
              );
            }
          );
        }
      );
    } else if (al_is_null(xa_o2_ctor_all_syms_unshad_p(
      al_list("and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"),
      shad
    ))) {
      return nullptr;
    } else if (al_equal(hn, "and")) {
      return al_and(
        al_equal(xa_list_len(al_tail(b0)), int64_t{2}),
        [&]() -> AlVal {
          return al_and(
            al_or(
              xa_o2_var_call1_p(al_nth(int64_t{1}, b0), "__xa_plain_vec_p", pname),
              [&]() -> AlVal {
                return xa_o2_var_call1_p(al_nth(int64_t{1}, b0), "vecp", pname);
              }
            ),
            [&]() -> AlVal {
              return xa_o2_pred_tail_match_p(al_nth(int64_t{2}, b0), pname, nullptr);
            }
          );
        }
      );
    } else if (al_equal(hn, "if")) {
      return al_and(
        al_equal(xa_list_len(al_tail(b0)), int64_t{3}),
        [&]() -> AlVal {
          return al_and(
            xa_o2_var_call1_p(al_nth(int64_t{1}, b0), "vecp", pname),
            [&]() -> AlVal {
              return al_and(
                al_is_null(al_nth(int64_t{3}, b0)),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto sub = al_nth(int64_t{2}, b0);
                    return al_and(
                      al_is_pair(sub),
                      [&]() -> AlVal {
                        return al_and(
                          al_is_sym(al_head(sub)),
                          [&]() -> AlVal {
                            return al_and(
                              al_equal(al_str(al_head(sub)), "if"),
                              [&]() -> AlVal {
                                return al_and(
                                  al_equal(xa_list_len(al_tail(sub)), int64_t{3}),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_is_null(al_nth(int64_t{3}, sub)),
                                      [&]() -> AlVal {
                                        return [&]() -> AlVal {
                                          const auto c1 = al_nth(int64_t{1}, sub);
                                          const auto c2 = al_nth(int64_t{2}, sub);
                                          return al_and(
                                            al_is_pair(c1),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_is_sym(al_head(c1)),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    al_equal(al_str(al_head(c1)), "fx="),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        al_equal(xa_list_len(al_tail(c1)), int64_t{2}),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_o2_var_call1_p(al_nth(int64_t{1}, c1), "vec-len", pname),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                al_is_int(al_nth(int64_t{2}, c1)),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    (al_nth(int64_t{2}, c1) >= int64_t{1}),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        al_is_pair(c2),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            al_is_sym(al_head(c2)),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                al_equal(al_str(al_head(c2)), "eq"),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    al_equal(xa_list_len(al_tail(c2)), int64_t{2}),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xa_o2_vec_ref0_p(al_nth(int64_t{1}, c2), pname),
                                                                                        [&]() -> AlVal {
                                                                                          return al_is_int(al_nth(int64_t{2}, c2));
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
                    );
                  }();
                }
              );
            }
          );
        }
      );
    } else {
      return nullptr;
    }
  }
}

/// Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
/// without side effects.
[[nodiscard]] AlVal xa_o2_ctor_local_immut_sym_p(auto a, auto tenv, auto mset) {
  return (al_is_sym(a) &&
    (!(al_is_null(xa_sb_has_p(al_str(a), tenv)))) &&
    al_is_null(xa_sb_has_p(al_str(a), mset)));
}

/// Confirms an expanded constructor/accessor expression statically preserves its declared return type
/// under sound type evaluation (never trusting unchecked boxed-struct fields).
[[nodiscard]] AlVal xa_o2_ctor_ret_ok_p(auto hn, auto bh, auto b0, auto params, auto ptypes, auto rtype, auto ftypes, auto stypes, auto funs) {
  if (al_is_null(rtype) || al_equal(rtype, int64_t{0}) || al_equal(rtype, "bool")) {
    return true;
  } else if (al_equal(bh, "vec-ref")) {
    return nullptr;
  } else if (al_equal(bh, "__xa_raw_i64_ref") && al_equal(rtype, int64_t{1})) {
    return xa_typ_stypes_has_ri64_ref_p(hn, al_list(b0), stypes);
  } else {
    const auto cenv = xa_typ_env_bind_params(params, ptypes, nullptr);
    return al_equal(xa_typ_eval(
      b0,
      cenv,
      nullptr,
      al_list(hn, ftypes, stypes, nullptr, al_sym("sound"), funs)
    ), rtype);
  }
}

/// Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
/// `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
[[nodiscard]] AlVal xa_o2_ctor_field_proven_p(auto arg, auto idx, auto rtype, auto shad, auto tenv, auto cvenv, auto mset, auto curfn, auto ftypes, auto stypes, auto funs) {
  if (al_is_null(rtype) || al_equal(rtype, int64_t{0}) || al_equal(rtype, "bool")) {
    return true;
  } else if (al_is_sym(arg)) {
    if (!(al_is_null(xa_sb_has_p(al_str(arg), mset)))) {
      return nullptr;
    } else {
      const auto ets = xa_sb_get_val(al_str(arg), cvenv);
      return ((!al_is_null(ets)) &&
        (idx >= int64_t{0}) &&
        (idx < xa_list_len(ets)) &&
        al_equal(al_nth(idx, ets), rtype));
    }
  } else if (al_is_pair(arg) &&
    al_is_sym(al_head(arg)) &&
    al_equal(al_str(al_head(arg)), "vec") &&
    al_is_null(xa_o2_shadowed_p("vec", shad))) {
    const auto elems = al_tail(arg);
    return ((idx >= int64_t{0}) &&
      (idx < xa_list_len(elems)) &&
      al_equal(xa_typ_eval(
        al_nth(idx, elems),
        tenv,
        nullptr,
        al_list(curfn, ftypes, stypes, mset, al_sym("sound"), funs)
      ), rtype));
  } else {
    return nullptr;
  }
}

/// Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
/// `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
[[nodiscard]] AlVal xa_o2_try_expand_ctor_call(auto hn, auto args, auto shad, auto ctxinfo, auto tenv, auto cvenv, auto mset) {
  const auto curfn = al_nth(int64_t{0}, ctxinfo);
  const auto funs = al_nth(int64_t{1}, ctxinfo);
  const auto tfn = al_nth(int64_t{2}, ctxinfo);
  const auto typtbl = al_nth(int64_t{3}, ctxinfo);
  if (al_is_null(typtbl) ||
    al_equal(hn, curfn) ||
    (!(al_is_null(xa_o2_shadowed_p(hn, shad)))) ||
    (!al_is_null(xa_builtin_info(hn))) ||
    al_truthy(xa_trace_matches_p(tfn, hn))) {
    return nullptr;
  } else {
    const auto frec = xa_sb_get_val(hn, funs);
    if (al_is_null(frec)) {
      return nullptr;
    } else {
      const auto arity = al_nth(int64_t{1}, frec);
      const auto params = al_nth(int64_t{2}, frec);
      const auto body = al_nth(int64_t{3}, frec);
      if (al_is_null(body) ||
        (!al_is_null(al_tail(body))) ||
        (!(al_equal(xa_list_len(args), arity)))) {
        return nullptr;
      } else {
        const auto b0 = al_head(body);
        if (al_is_null(al_is_pair(b0)) || al_is_null(al_is_sym(al_head(b0)))) {
          return nullptr;
        } else {
          const auto bh = al_str(al_head(b0));
          const auto ftypes = al_head(typtbl);
          const auto stypes = al_head(al_tail(typtbl));
          const auto fthit = xa_sb_get_val(hn, ftypes);
          const auto ptypes = al_if(al_is_null(fthit), [&]() { return nullptr; }, [&]() { return al_head(fthit); });
          const auto rtype = al_if(al_is_null(fthit), [&]() { return int64_t{0}; }, [&]() { return al_tail(fthit); });
          if ((al_equal(bh, "vec") ||
              al_equal(bh, "__xa_raw_f64_struct") ||
              (al_equal(bh, "__xa_raw_i64_struct") &&
                al_truthy(xa_typ_stypes_has_ri64_ctor_p(hn, body, stypes)))) &&
            (!al_is_null(fthit)) &&
            al_equal(xa_list_len(ptypes), arity) &&
            al_truthy(xa_o2_ctor_direct_elems_p(al_tail(b0), params, int64_t{0})) &&
            al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, al_list(bh), shad, tenv)) &&
            al_truthy(xa_o2_ctor_args_ok_p(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs)) &&
            al_truthy(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs))) {
            return al_cons(al_sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, nullptr));
          } else if (al_equal(arity, int64_t{1}) &&
            (!al_is_null(fthit)) &&
            al_equal(xa_list_len(ptypes), int64_t{1}) &&
            al_truthy(xa_o2_ctor_local_immut_sym_p(al_head(args), tenv, mset)) &&
            al_truthy(xa_o2_adt_acc_body_p(b0, al_str(al_head(params)), shad)) &&
            al_truthy(xa_o2_ctor_body_hygienic_p(
              b0,
              params,
              al_if(al_equal(al_str(al_head(al_nth(int64_t{3}, b0))), "__xa_b_error"), [&]() { return al_list("if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"); }, [&]() { return al_list("if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"); }),
              shad,
              tenv
            )) &&
            al_truthy(xa_o2_ctor_arg_match_p(
              al_head(args),
              al_head(ptypes),
              tenv,
              mset,
              curfn,
              ftypes,
              stypes,
              funs
            )) &&
            al_truthy(xa_o2_ctor_field_proven_p(
              al_head(args),
              al_nth(int64_t{2}, al_nth(int64_t{2}, b0)),
              rtype,
              shad,
              tenv,
              cvenv,
              mset,
              curfn,
              ftypes,
              stypes,
              funs
            ))) {
            return al_cons(al_sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, nullptr));
          } else if (al_equal(arity, int64_t{1}) &&
            (!al_is_null(fthit)) &&
            al_equal(xa_list_len(ptypes), int64_t{1}) &&
            al_equal(xa_list_len(al_tail(b0)), int64_t{2}) &&
            (al_equal(bh, "vec-ref") ||
              al_equal(bh, "__xa_raw_f64_ref") ||
              al_equal(bh, "__xa_raw_i64_ref")) &&
            al_truthy(xa_o2_is_var_p(al_nth(int64_t{1}, b0), al_str(al_head(params)))) &&
            al_is_int(al_nth(int64_t{2}, b0)) &&
            (al_nth(int64_t{2}, b0) >= int64_t{1}) &&
            al_truthy(xa_o2_ctor_body_hygienic_p(b0, params, al_list(bh), shad, tenv)) &&
            al_truthy(xa_o2_ctor_arg_match_p(
              al_head(args),
              al_head(ptypes),
              tenv,
              mset,
              curfn,
              ftypes,
              stypes,
              funs
            )) &&
            (al_truthy(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)) ||
              (al_equal(bh, "vec-ref") &&
                al_truthy(xa_o2_ctor_field_proven_p(
                  al_head(args),
                  al_nth(int64_t{2}, b0),
                  rtype,
                  shad,
                  tenv,
                  cvenv,
                  mset,
                  curfn,
                  ftypes,
                  stypes,
                  funs
                ))))) {
            return al_cons(al_sym("expanded"), al_list(al_head(b0), al_head(args), al_nth(int64_t{2}, b0)));
          } else if (al_equal(arity, int64_t{1}) &&
            (al_is_null(fthit) || al_equal(xa_list_len(ptypes), int64_t{1})) &&
            al_truthy(xa_o2_ctor_local_immut_sym_p(al_head(args), tenv, mset)) &&
            al_truthy(xa_o2_pred_body_p(b0, al_str(al_head(params)), shad)) &&
            al_truthy(xa_o2_ctor_body_hygienic_p(
              b0,
              params,
              al_list(
                "and",
                "if",
                "vecp",
                "__xa_plain_vec_p",
                "__xa_raw_f64_struct_p",
                "__xa_raw_i64_struct_p",
                "fx=",
                "vec-len",
                "eq",
                "vec-ref"
              ),
              shad,
              tenv
            )) &&
            al_truthy(xa_o2_ctor_arg_match_p(
              al_head(args),
              al_if(al_is_null(ptypes), [&]() { return int64_t{0}; }, [&]() { return al_head(ptypes); }),
              tenv,
              mset,
              curfn,
              ftypes,
              stypes,
              funs
            ))) {
            return al_cons(al_sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, nullptr));
          } else {
            return nullptr;
          }
        }
      }
    }
  }
}

/// Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`.
[[nodiscard]] AlVal xa_o2_rw_fixpt_pseed(auto body, auto pseed, auto funs, auto mset, auto globs, auto ctxinfo, auto tenv0, auto sfenv0, auto iter, auto chg) {
  const auto nshad = xa_o2_bshad_loop(body, pseed);
  const auto nbody = xa_o2_rw_list(body, nshad, tenv0, sfenv0, nullptr, nullptr, mset, globs, ctxinfo);
  if (al_truthy(xa_ast_equal_p(nbody, body))) {
    return al_cons(nbody, chg);
  } else if (iter >= int64_t{4}) {
    return al_cons(nbody, true);
  } else {
    return xa_o2_rw_fixpt_pseed(
      nbody,
      pseed,
      funs,
      mset,
      globs,
      ctxinfo,
      tenv0,
      sfenv0,
      (iter + int64_t{1}),
      true
    );
  }
}

/// Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`.
[[nodiscard]] AlVal xa_o2_rw_defuns_loop_mres(auto names, auto funs, auto globs, auto fseed, auto tfn, auto typtbl, auto totaltbl0, auto noalloc0, auto fncaps, auto hasraw, auto retcnts, auto mres_tbl, auto chg, auto utbl) {
  if (al_is_null(names)) {
    return al_list(funs, chg, mres_tbl);
  } else {
    const auto fn = al_head(names);
    const auto frec = xa_sb_get_val(fn, funs);
    const auto params = al_nth(int64_t{2}, frec);
    const auto body = al_nth(int64_t{3}, frec);
    const auto ft0 = al_if(al_is_null(typtbl), [&]() { return nullptr; }, [&]() { return al_head(typtbl); });
    const auto fhit = xa_sb_get_val(fn, ft0);
    const auto ptypes = al_if(al_is_null(fhit), [&]() { return nullptr; }, [&]() { return al_head(fhit); });
    const auto mhit = xa_sb_get_val(fn, mres_tbl);
    const auto mres = al_if((!al_is_null(mhit)), [&]() { return mhit; }, [&]() { return xa_analyze_fn_body_with(params, body); });
    const auto mset = al_nth(int64_t{2}, mres);
    const auto allowbig = xa_o2_raw_i64_ctor_body_p(fn, body, typtbl);
    const auto tenv0 = xa_typ_env_bind_params(params, ptypes, nullptr);
    const auto sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, nullptr);
    const auto ctxinfo = al_list(
      fn,
      funs,
      tfn,
      typtbl,
      totaltbl0,
      noalloc0,
      fncaps,
      globs,
      hasraw,
      retcnts,
      xa_o2_fn_uniq_names(fn, params, body, utbl)
    );
    const auto pseed = xa_o2_bshad_names(params, xa_sym_set_add_list(params, fseed));
    const auto rw = xa_o2_rw_fixpt_pseed(
      body,
      pseed,
      funs,
      mset,
      globs,
      ctxinfo,
      tenv0,
      sfenv0,
      int64_t{0},
      nullptr
    );
    const auto nbody = al_head(rw);
    const auto fchg = al_tail(rw);
    const auto nfuns = [&]() -> AlVal {
      if (al_truthy(fchg)) {
        return xa_sb_put(
          fn,
          al_list(al_nth(int64_t{0}, frec), al_nth(int64_t{1}, frec), params, nbody),
          funs
        );
      } else {
        return funs;
      }
    }();
    const auto nmres = al_if(al_truthy(fchg), [&]() { return xa_sb_put(fn, xa_analyze_fn_body_with(params, nbody), mres_tbl); }, [&]() { return mres_tbl; });
    return xa_o2_rw_defuns_loop_mres(
      al_tail(names),
      nfuns,
      globs,
      fseed,
      tfn,
      typtbl,
      totaltbl0,
      noalloc0,
      fncaps,
      hasraw,
      retcnts,
      nmres,
      al_or(chg, [&]() -> AlVal { return fchg; }),
      utbl
    );
  }
}

/// Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal.
[[nodiscard]] AlVal xa_o2_is_cdr_of_p(auto expr, auto vname) {
  return al_and(
    al_is_pair(expr),
    [&]() -> AlVal {
      return al_and(
        al_is_sym(al_head(expr)),
        [&]() -> AlVal {
          return al_and(
            al_equal(al_str(al_head(expr)), "cdr"),
            [&]() -> AlVal {
              return al_and(
                al_equal(xa_list_len(al_tail(expr)), int64_t{1}),
                [&]() -> AlVal {
                  return xa_o2_is_var_p(al_nth(int64_t{1}, expr), vname);
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters.
[[nodiscard]] AlVal xa_o2_f64abi_bind_params(auto params, auto ptypes, auto kenv, auto tenv) {
  if (al_is_null(params)) {
    return al_cons(kenv, tenv);
  } else {
    const auto p = al_str(al_head(params));
    const auto pt = al_if(al_is_null(ptypes), [&]() { return int64_t{0}; }, [&]() { return al_head(ptypes); });
    const auto rpt = al_if(al_is_null(ptypes), [&]() { return nullptr; }, [&]() { return al_tail(ptypes); });
    return xa_o2_f64abi_bind_params(
      al_tail(params),
      rpt,
      xa_avl_put(p, (al_equal(pt, "f64") ? al_sym("f64") : al_sym("gpr")), kenv),
      xa_avl_put(p, pt, tenv)
    );
  }
}

/// Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`.
[[nodiscard]] AlVal xa_o2_f64abi_st_raw_f64_nf(auto st, auto stypes) {
  if (al_truthy(xa_typ_stypes_generic_p(st, stypes))) {
    return int64_t{0};
  } else {
    const auto rec = xa_typ_stypes_rec(st, stypes);
    if (al_is_null(rec)) {
      return int64_t{0};
    } else {
      const auto nf = al_head(rec);
      if ((nf >= int64_t{1}) &&
        (nf <= int64_t{6}) &&
        al_truthy(xa_typ_all_f64_fields_p(al_tail(rec)))) {
        return nf;
      } else {
        return int64_t{0};
      }
    }
  }
}

/// Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
/// for inline `$f64` lowering.
[[nodiscard]] AlVal xa_o2_f64abi_raw_acc_fn_info(auto hn, auto funs, auto ftypes, auto stypes) {
  const auto frec = xa_sb_get_val(hn, funs);
  if (al_is_null(frec)) {
    return nullptr;
  } else {
    const auto ps = al_nth(int64_t{2}, frec);
    const auto bd = al_nth(int64_t{3}, frec);
    if (al_is_pair(ps) && al_is_null(al_tail(ps)) && al_is_pair(bd) && al_is_null(al_tail(bd))) {
      const auto b0 = al_head(bd);
      if (al_is_pair(b0) && al_is_sym(al_head(b0)) && al_equal(xa_list_len(al_tail(b0)), int64_t{2})) {
        const auto bh = al_str(al_head(b0));
        const auto ba0 = al_nth(int64_t{1}, b0);
        const auto ci = al_nth(int64_t{2}, b0);
        if (al_equal(bh, "__xa_raw_f64_ref") &&
          al_is_sym(ba0) &&
          al_equal(al_str(ba0), al_str(al_head(ps))) &&
          al_is_int(ci) &&
          (ci >= int64_t{1}) &&
          (ci <= int64_t{6})) {
          const auto fthit = xa_sb_get_val(hn, ftypes);
          const auto pt = al_if(al_is_null(fthit), [&]() { return int64_t{0}; }, [&]() { return al_head(fthit); });
          if (al_is_str(pt) && (xa_o2_f64abi_st_raw_f64_nf(pt, stypes) >= ci)) {
            return al_cons(pt, ci);
          } else {
            return nullptr;
          }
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
}

/// Infers an expression's gradual type during `$f64` dual-entry ABI verification.
[[nodiscard]] AlVal xa_o2_f64abi_expr_typ(auto expr, auto tenv, auto ftypes, auto stypes, auto funs, auto fn) {
  return xa_typ_eval(
    expr,
    tenv,
    nullptr,
    al_list(fn, ftypes, stypes, nullptr, al_sym("sound"), funs)
  );
}

/// Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking.
[[nodiscard]] AlVal xa_o2_f64abi_fixexpr_p(auto expr, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn) {
  if (al_is_int(expr) && al_truthy(xa_fixnum_fits(expr))) {
    return true;
  } else if (al_is_sym(expr)) {
    const auto nm = al_str(expr);
    return (al_equal(al_tail(xa_avl_get(nm, kenv)), al_sym("gpr")) &&
      al_equal(al_tail(xa_avl_get(nm, tenv)), int64_t{1}));
  } else {
    return al_equal(xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn), int64_t{1});
  }
}

/// Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type.
[[nodiscard]] AlVal xa_o2_f64abi_gpr_arg_ok_p(auto arg, auto pt, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn) {
  if (al_is_null(pt) || al_equal(pt, int64_t{0}) || al_equal(pt, "bool")) {
    return true;
  } else if (al_equal(pt, int64_t{1})) {
    return xa_o2_f64abi_fixexpr_p(arg, kenv, tenv, ftypes, stypes, funs, fn);
  } else {
    const auto at = xa_o2_f64abi_expr_typ(arg, tenv, ftypes, stypes, funs, fn);
    if (al_equal(pt, "vec")) {
      return al_or(
        al_equal(at, "vec"),
        [&]() -> AlVal {
          return al_and(
            xa_typ_is_struct_p(at),
            [&]() -> AlVal {
              return (!(al_is_null(xa_typ_stypes_rec(at, stypes))));
            }
          );
        }
      );
    } else if (al_equal(pt, "list")) {
      return (al_equal(at, "list") ||
        al_equal(at, "pair") ||
        al_is_null(arg) ||
        (al_is_pair(arg) &&
          al_is_sym(al_head(arg)) &&
          al_equal(al_str(al_head(arg)), "quote") &&
          al_is_null(al_nth(int64_t{1}, arg))));
    } else {
      return al_equal(at, pt);
    }
  }
}

/// Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion.
[[nodiscard]] AlVal xa_o2_f64abi_push_exprs(auto xs, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_o2_f64abi_push_exprs(al_tail(xs), al_cons(al_head(xs), stk));
  }
}

/// Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules.
[[nodiscard]] AlVal xa_o2_f64abi_all_f64_loop(auto stk, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto expr = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(expr)) {
      if (al_eq(al_tail(xa_avl_get(al_str(expr), kenv)), al_sym("f64"))) {
        return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
      } else {
        return nullptr;
      }
    } else if (al_is_null(al_is_pair(expr)) || al_is_null(al_is_sym(al_head(expr)))) {
      return nullptr;
    } else {
      const auto hn = al_str(al_head(expr));
      const auto args = al_tail(expr);
      const auto argc = xa_list_len(args);
      if (!(al_is_null(xa_sb_has_p(hn, kenv)))) {
        return nullptr;
      } else if (al_equal(hn, "progn") ||
        al_equal(hn, "let") ||
        al_equal(hn, "let*") ||
        al_equal(hn, "cond")) {
        if (al_equal(xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn), "f64")) {
          return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else {
          return nullptr;
        }
      } else if (al_equal(hn, "if") && al_equal(argc, int64_t{3})) {
        return xa_o2_f64abi_all_f64_loop(
          xa_o2_f64abi_push_exprs(al_tail(args), rem),
          kenv,
          tenv,
          ftypes,
          stypes,
          funs,
          fn,
          curset
        );
      } else {
        const auto frec = xa_sb_get_val(hn, funs);
        if (!al_is_null(frec)) {
          if (al_equal(argc, al_nth(int64_t{1}, frec)) &&
            (al_truthy(xa_sb_has_p(hn, curset)) ||
              (!(al_is_null(xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes)))))) {
            return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
          } else {
            return nullptr;
          }
        } else if ((argc >= int64_t{2}) &&
          (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/"))) {
          return xa_o2_f64abi_all_f64_loop(
            xa_o2_f64abi_push_exprs(args, rem),
            kenv,
            tenv,
            ftypes,
            stypes,
            funs,
            fn,
            curset
          );
        } else if ((al_equal(argc, int64_t{1}) && (al_equal(hn, "f64") || al_equal(hn, "f64sqrt"))) ||
          (al_equal(argc, int64_t{2}) &&
            (al_equal(hn, "f64+") ||
              al_equal(hn, "f64-") ||
              al_equal(hn, "f64*") ||
              al_equal(hn, "f64/"))) ||
          (al_equal(argc, int64_t{2}) &&
            al_equal(hn, "__xa_raw_f64_ref") &&
            al_is_int(al_nth(int64_t{1}, args)) &&
            (al_nth(int64_t{1}, args) >= int64_t{1}) &&
            (al_nth(int64_t{1}, args) <= xa_o2_f64abi_st_raw_f64_nf(
              xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn),
              stypes
            ))) ||
          (al_equal(argc, int64_t{2}) &&
            (al_equal(hn, "f64-vec-ref") || al_equal(hn, "at")) &&
            al_equal(xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn), "f64-vec")) ||
          (al_equal(argc, int64_t{2}) &&
            al_truthy(xa_word_f64load_p(hn)) &&
            al_equal(xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn), "str"))) {
          return xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn, curset);
        } else {
          return nullptr;
        }
      }
    }
  }
}

/// Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules.
[[nodiscard]] AlVal xa_o2_f64abi_all_f64_p(auto args, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  return xa_o2_f64abi_all_f64_loop(args, kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/// Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
/// allocation-free in `$f64` bodies.
[[nodiscard]] AlVal xa_o2_f64abi_nonraw_vec_p(auto at, auto stypes, auto hasraw) {
  if (al_equal(at, "vec")) {
    return al_is_null(hasraw);
  } else if (al_is_str(at) && al_truthy(xa_typ_is_struct_p(at))) {
    if (al_truthy(xa_typ_stypes_generic_p(at, stypes))) {
      return true;
    } else {
      const auto rec = xa_typ_stypes_rec(at, stypes);
      if (al_is_null(rec)) {
        return nullptr;
      } else {
        const auto nf = al_head(rec);
        if (nf < int64_t{0}) {
          return true;
        } else {
          return (!((nf >= int64_t{1}) &&
            (nf <= int64_t{6}) &&
            (al_truthy(xa_typ_all_f64_fields_p(al_tail(rec))) ||
              al_truthy(xa_typ_all_i64_fields_p(al_tail(rec))))));
        }
      }
    }
  } else {
    return nullptr;
  }
}

/// Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules.
[[nodiscard]] AlVal xa_o2_f64abi_is_f64_expr_p(auto expr, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  return xa_o2_f64abi_all_f64_loop(al_list(expr), kenv, tenv, ftypes, stypes, funs, fn, curset);
}

/// Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants.
[[nodiscard]] AlVal xa_o2_f64abi_gpr_bi_p(auto hn, auto args, auto argc, [[maybe_unused]] auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto hasraw) {
  if (al_equal(argc, int64_t{1})) {
    return xa_str_in(
      hn,
      "fx-",
      "not",
      "null",
      "car",
      "cdr",
      "pairp",
      "symbolp",
      "stringp",
      "numberp",
      "vecp",
      "__xa_plain_vec_p",
      "mapp",
      "slicep",
      "f64p",
      "i64-vecp",
      "f64-vecp",
      "f32-vecp",
      "i32-vecp",
      "u8-vecp",
      "string-length",
      "vec-len",
      "f64-vec-len",
      "i64-vec-len",
      "f32-vec-len",
      "i32-vec-len",
      "u8-vec-len",
      "u8-vec-sum",
      "slice-len",
      "len"
    );
  } else if (al_equal(argc, int64_t{2})) {
    return al_or(
      xa_word_pure2_p(hn),
      [&]() -> AlVal {
        return al_or(
          xa_str_in(
            hn,
            "fx+",
            "fx-",
            "fx*",
            "fx/",
            "fxmod",
            "fxand",
            "fxor",
            "fxxor",
            "fxshl",
            "fxshr",
            "fx<",
            "fx>",
            "fx<=",
            "fx>=",
            "fx=",
            "eq",
            "u8-vec-ref",
            "i32-vec-ref",
            "char-code-at",
            "byte"
          ),
          [&]() -> AlVal {
            return al_or(
              al_and(
                al_equal(hn, "vec-ref"),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto at = xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn);
                    return xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw);
                  }();
                }
              ),
              [&]() -> AlVal {
                return al_and(
                  al_equal(hn, "at"),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto at = xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn);
                      return al_or(
                        xa_str_in(at, "u8-vec", "i32-vec", "str", "slice", "list", "pair"),
                        [&]() -> AlVal {
                          return xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw);
                        }
                      );
                    }();
                  }
                );
              }
            );
          }
        );
      }
    );
  } else {
    return (al_equal(argc, int64_t{3}) && al_equal(hn, "u8-vec-find"));
  }
}

/// Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack.
[[nodiscard]] AlVal xa_o2_f64abi_push_all(auto xs, auto dem, auto tail, auto kenv, auto tenv, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else {
    return xa_o2_f64abi_push_all(
      al_tail(xs),
      dem,
      tail,
      kenv,
      tenv,
      al_cons(al_list(al_head(xs), dem, tail, kenv, tenv), stk)
    );
  }
}

/// Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form.
[[nodiscard]] AlVal xa_o2_f64abi_push_seq(auto xs, auto dem, auto tail, auto kenv, auto tenv, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else if (al_is_null(al_tail(xs))) {
    return al_cons(al_list(al_head(xs), dem, tail, kenv, tenv), stk);
  } else {
    return xa_o2_f64abi_push_seq(
      al_tail(xs),
      dem,
      tail,
      kenv,
      tenv,
      al_cons(al_list(al_head(xs), al_sym("stmt"), nullptr, kenv, tenv), stk)
    );
  }
}

/// Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests.
[[nodiscard]] AlVal xa_o2_f64abi_push_andor(auto xs, auto dem, auto kenv, auto tenv, auto stk) {
  if (al_is_null(xs)) {
    return stk;
  } else if (al_is_null(al_tail(xs))) {
    return al_cons(al_list(al_head(xs), dem, nullptr, kenv, tenv), stk);
  } else {
    return xa_o2_f64abi_push_andor(
      al_tail(xs),
      dem,
      kenv,
      tenv,
      al_cons(al_list(al_head(xs), al_sym("cond"), nullptr, kenv, tenv), stk)
    );
  }
}

/// Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`.
[[nodiscard]] AlVal xa_o2_f64abi_push_cond(auto cls, auto dem, auto tail, auto kenv, auto tenv, auto stk, auto hasdef) {
  if (al_is_null(cls)) {
    if (al_eq(dem, al_sym("f64")) && al_is_null(hasdef)) {
      return nullptr;
    } else {
      return al_cons(true, stk);
    }
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl)) || al_is_null(al_is_pair(al_tail(cl)))) {
      return nullptr;
    } else {
      const auto isdef = xa_cond_is_default_p(al_head(cl), xa_avl_get("t", kenv));
      const auto s1 = xa_o2_f64abi_push_seq(al_tail(cl), dem, tail, kenv, tenv, stk);
      const auto s2 = al_if(al_truthy(isdef), [&]() { return s1; }, [&]() { return al_cons(al_list(al_head(cl), al_sym("cond"), nullptr, kenv, tenv), s1); });
      return xa_o2_f64abi_push_cond(
        al_tail(cls),
        dem,
        tail,
        kenv,
        tenv,
        s2,
        al_or(
          hasdef,
          [&]() -> AlVal {
            return al_and(isdef, [&]() -> AlVal { return al_is_null(al_tail(cls)); });
          }
        )
      );
    }
  }
}

/// Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
/// ABI checking.
[[nodiscard]] AlVal xa_o2_f64abi_bind_let(auto bnds, auto okv, auto otenv, auto ckv, auto ctenv, auto stk, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  if (al_is_null(bnds)) {
    return al_list(ckv, ctenv, stk);
  } else {
    const auto b = al_head(bnds);
    if (al_is_null(al_is_pair(b)) ||
      al_is_null(al_is_sym(al_head(b))) ||
      al_is_null(al_is_pair(al_tail(b))) ||
      (!al_is_null(al_tail(al_tail(b))))) {
      return nullptr;
    } else {
      const auto vnm = al_str(al_head(b));
      if (al_equal(vnm, "nil") || al_equal(vnm, "t")) {
        return nullptr;
      } else {
        const auto rhs = al_nth(int64_t{1}, b);
        const auto isf = xa_o2_f64abi_is_f64_expr_p(rhs, okv, otenv, ftypes, stypes, funs, fn, curset);
        const auto rdem = (al_truthy(isf) ? al_sym("f64") : al_sym("gpr"));
        const auto rt = al_if(al_truthy(isf), [&]() { return "f64"; }, [&]() { return xa_o2_f64abi_expr_typ(rhs, otenv, ftypes, stypes, funs, fn); });
        return xa_o2_f64abi_bind_let(
          al_tail(bnds),
          okv,
          otenv,
          xa_avl_put(vnm, rdem, ckv),
          xa_avl_put(vnm, rt, ctenv),
          al_cons(al_list(rhs, rdem, nullptr, okv, otenv), stk),
          ftypes,
          stypes,
          funs,
          fn,
          curset
        );
      }
    }
  }
}

/// Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs.
[[nodiscard]] AlVal xa_o2_f64abi_bind_letstar(auto bnds, auto ckv, auto ctenv, auto stk, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  if (al_is_null(bnds)) {
    return al_list(ckv, ctenv, stk);
  } else {
    const auto b = al_head(bnds);
    if (al_is_null(al_is_pair(b)) ||
      al_is_null(al_is_sym(al_head(b))) ||
      al_is_null(al_is_pair(al_tail(b))) ||
      (!al_is_null(al_tail(al_tail(b))))) {
      return nullptr;
    } else {
      const auto vnm = al_str(al_head(b));
      if (al_equal(vnm, "nil") || al_equal(vnm, "t")) {
        return nullptr;
      } else {
        const auto rhs = al_nth(int64_t{1}, b);
        const auto isf = xa_o2_f64abi_is_f64_expr_p(rhs, ckv, ctenv, ftypes, stypes, funs, fn, curset);
        const auto rdem = (al_truthy(isf) ? al_sym("f64") : al_sym("gpr"));
        const auto rt = al_if(al_truthy(isf), [&]() { return "f64"; }, [&]() { return xa_o2_f64abi_expr_typ(rhs, ctenv, ftypes, stypes, funs, fn); });
        return xa_o2_f64abi_bind_letstar(
          al_tail(bnds),
          xa_avl_put(vnm, rdem, ckv),
          xa_avl_put(vnm, rt, ctenv),
          al_cons(al_list(rhs, rdem, nullptr, ckv, ctenv), stk),
          ftypes,
          stypes,
          funs,
          fn,
          curset
        );
      }
    }
  }
}

/// Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter.
[[nodiscard]] AlVal xa_o2_f64abi_push_call_args(auto args, auto ptypes, auto kenv, auto tenv, auto stk, auto ftypes, auto stypes, auto funs, auto fn) {
  if (al_is_null(args)) {
    return al_cons(true, stk);
  } else {
    const auto pt = al_if(al_is_null(ptypes), [&]() { return int64_t{0}; }, [&]() { return al_head(ptypes); });
    const auto rpt = al_if(al_is_null(ptypes), [&]() { return nullptr; }, [&]() { return al_tail(ptypes); });
    if (al_equal(pt, "f64")) {
      return xa_o2_f64abi_push_call_args(
        al_tail(args),
        rpt,
        kenv,
        tenv,
        al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), stk),
        ftypes,
        stypes,
        funs,
        fn
      );
    } else if (al_truthy(xa_o2_f64abi_gpr_arg_ok_p(al_head(args), pt, kenv, tenv, ftypes, stypes, funs, fn))) {
      return xa_o2_f64abi_push_call_args(
        al_tail(args),
        rpt,
        kenv,
        tenv,
        al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), stk),
        ftypes,
        stypes,
        funs,
        fn
      );
    } else {
      return nullptr;
    }
  }
}

/// Dispatches `-O2` `$f64` ABI call-step handling when the callee demands `f64` (no funs entry): recognizes
/// `f64sqrt`/`f64`/`f64[+-*/]`/polymorphic arith/`__xa_raw_f64_ref`/`f64-vec-ref`/`at` on `f64-vec`. Returns
/// `(_ . nstk)` to continue, or nil to fail.
[[nodiscard]] AlVal xa_o2_f64abi_step_call_f64(auto hn, auto args, auto argc, auto rem, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto curset) {
  if (al_equal(argc, int64_t{1}) && al_equal(hn, "f64sqrt")) {
    return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), rem));
  } else if (al_equal(argc, int64_t{1}) && al_equal(hn, "f64")) {
    if (al_truthy(xa_o2_f64abi_is_f64_expr_p(al_head(args), kenv, tenv, ftypes, stypes, funs, fn, curset))) {
      return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), rem));
    } else if (al_truthy(xa_o2_f64abi_fixexpr_p(al_head(args), kenv, tenv, ftypes, stypes, funs, fn))) {
      return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), rem));
    } else {
      return nullptr;
    }
  } else if (al_equal(argc, int64_t{2}) &&
    (al_equal(hn, "f64+") ||
      al_equal(hn, "f64-") ||
      al_equal(hn, "f64*") ||
      al_equal(hn, "f64/"))) {
    return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("f64"), nullptr, kenv, tenv), rem)));
  } else if ((argc >= int64_t{2}) &&
    (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/"))) {
    if (al_equal(argc, int64_t{2}) || al_equal(hn, "+") || al_equal(hn, "*")) {
      return al_cons(al_sym("ok"), xa_o2_f64abi_push_all(args, al_sym("f64"), nullptr, kenv, tenv, rem));
    } else {
      return nullptr;
    }
  } else if (al_equal(argc, int64_t{2}) && al_equal(hn, "__xa_raw_f64_ref")) {
    const auto ci = al_nth(int64_t{1}, args);
    if (al_is_int(ci) && (ci >= int64_t{1}) && (ci <= int64_t{6})) {
      const auto at = xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn);
      if (al_is_str(at) && (xa_o2_f64abi_st_raw_f64_nf(at, stypes) >= ci)) {
        return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), rem));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_equal(argc, int64_t{2}) &&
    (al_equal(hn, "f64-vec-ref") ||
      (al_equal(hn, "at") &&
        al_equal(xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn), "f64-vec"))) &&
    al_equal(xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn), "f64-vec") &&
    al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(int64_t{1}, args), kenv, tenv, ftypes, stypes, funs, fn))) {
    return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("gpr"), nullptr, kenv, tenv), rem)));
  } else if (al_equal(argc, int64_t{2}) &&
    al_truthy(xa_word_f64load_p(hn)) &&
    al_equal(xa_o2_f64abi_expr_typ(al_head(args), tenv, ftypes, stypes, funs, fn), "str") &&
    al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(int64_t{1}, args), kenv, tenv, ftypes, stypes, funs, fn))) {
    return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("gpr"), nullptr, kenv, tenv), rem)));
  } else {
    return nullptr;
  }
}

/// Dispatches `-O2` `$f64` ABI call-step handling when the callee has no funs entry and the demand is not
/// `f64`: covers polymorphic numeric/boolean comparisons and non-allocating GPR builtins. Returns
/// `(_ . nstk)` to continue, or nil to fail.
[[nodiscard]] AlVal xa_o2_f64abi_step_call_gpr(auto hn, auto args, auto argc, auto rem, auto kenv, auto tenv, auto ftypes, auto stypes, auto funs, auto fn, auto curset, auto hasraw) {
  if (al_equal(argc, int64_t{2}) &&
    (al_equal(hn, "f64<") || al_equal(hn, "f64>") || al_equal(hn, "f64="))) {
    return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("f64"), nullptr, kenv, tenv), rem)));
  } else if (al_equal(argc, int64_t{2}) &&
    (al_equal(hn, "<") || al_equal(hn, ">") || al_equal(hn, "="))) {
    if (al_truthy(xa_o2_f64abi_is_f64_expr_p(al_head(args), kenv, tenv, ftypes, stypes, funs, fn, curset)) &&
      al_truthy(xa_o2_f64abi_is_f64_expr_p(
        al_nth(int64_t{1}, args),
        kenv,
        tenv,
        ftypes,
        stypes,
        funs,
        fn,
        curset
      ))) {
      return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("f64"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("f64"), nullptr, kenv, tenv), rem)));
    } else if (al_truthy(xa_o2_f64abi_fixexpr_p(al_head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
      al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(int64_t{1}, args), kenv, tenv, ftypes, stypes, funs, fn))) {
      return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("gpr"), nullptr, kenv, tenv), rem)));
    } else {
      return nullptr;
    }
  } else if (al_equal(argc, int64_t{2}) && (al_equal(hn, "<=") || al_equal(hn, ">="))) {
    if (al_truthy(xa_o2_f64abi_fixexpr_p(al_head(args), kenv, tenv, ftypes, stypes, funs, fn)) &&
      al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(int64_t{1}, args), kenv, tenv, ftypes, stypes, funs, fn))) {
      return al_cons(al_sym("ok"), al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), al_cons(al_list(al_nth(int64_t{1}, args), al_sym("gpr"), nullptr, kenv, tenv), rem)));
    } else {
      return nullptr;
    }
  } else if (al_truthy(xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn, hasraw))) {
    return al_cons(al_sym("ok"), xa_o2_f64abi_push_all(args, al_sym("gpr"), nullptr, kenv, tenv, rem));
  } else {
    return nullptr;
  }
}

/// Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
/// dual-entry calling convention.
[[nodiscard]] AlVal xa_o2_f64abi_body_loop(auto stk, auto fn, auto arity, auto ftypes, auto stypes, auto funs, auto curset, auto hasraw) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto it = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_nth(int64_t{0}, it);
    const auto dem = al_nth(int64_t{1}, it);
    const auto tail = al_nth(int64_t{2}, it);
    const auto kenv = al_nth(int64_t{3}, it);
    const auto tenv = al_nth(int64_t{4}, it);
    if (al_is_null(expr) || al_eq(expr, true)) {
      if (al_eq(dem, al_sym("f64"))) {
        return nullptr;
      } else {
        return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
      }
    } else if (al_is_int(expr)) {
      if ((!(al_eq(dem, al_sym("f64")))) && al_truthy(xa_fixnum_fits(expr))) {
        return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
      } else {
        return nullptr;
      }
    } else if (al_is_sym(expr)) {
      const auto nm = al_str(expr);
      const auto khit = xa_avl_get(nm, kenv);
      if (al_is_null(khit)) {
        if ((!(al_eq(dem, al_sym("f64")))) && (al_equal(nm, "t") || al_equal(nm, "nil"))) {
          return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
        } else {
          return nullptr;
        }
      } else {
        const auto kd = al_tail(khit);
        if (al_eq(kd, al_sym("f64"))) {
          if (al_eq(dem, al_sym("f64")) || al_eq(dem, al_sym("stmt"))) {
            return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return nullptr;
          }
        } else if (al_eq(dem, al_sym("f64"))) {
          return nullptr;
        } else {
          return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      }
    } else if (al_is_null(al_is_pair(expr)) || al_is_null(al_is_sym(al_head(expr)))) {
      return nullptr;
    } else {
      const auto hn = al_str(al_head(expr));
      const auto args = al_tail(expr);
      const auto argc = xa_list_len(args);
      if (al_equal(hn, "quote")) {
        if (al_eq(dem, al_sym("f64"))) {
          return nullptr;
        } else {
          const auto qv = al_head(args);
          if (al_is_null(qv) || al_is_sym(qv) || (al_is_int(qv) && al_truthy(xa_fixnum_fits(qv)))) {
            return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          } else {
            return nullptr;
          }
        }
      } else if (al_equal(hn, "if")) {
        if (al_eq(dem, al_sym("f64")) && (!(al_equal(argc, int64_t{3})))) {
          return nullptr;
        } else if ((argc < int64_t{2}) || (argc > int64_t{3})) {
          return nullptr;
        } else {
          const auto s1 = al_if(al_equal(argc, int64_t{3}), [&]() { return al_cons(al_list(al_nth(int64_t{2}, args), dem, tail, kenv, tenv), rem); }, [&]() { return rem; });
          const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), dem, tail, kenv, tenv), s1);
          const auto s3 = al_cons(al_list(al_head(args), al_sym("cond"), nullptr, kenv, tenv), s2);
          return xa_o2_f64abi_body_loop(s3, fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if (al_equal(hn, "progn")) {
        if (al_is_null(args)) {
          if (al_eq(dem, al_sym("f64"))) {
            return nullptr;
          } else {
            return xa_o2_f64abi_body_loop(rem, fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        } else {
          return xa_o2_f64abi_body_loop(
            xa_o2_f64abi_push_seq(args, dem, tail, kenv, tenv, rem),
            fn,
            arity,
            ftypes,
            stypes,
            funs,
            curset,
            hasraw
          );
        }
      } else if (al_equal(hn, "and") || al_equal(hn, "or")) {
        if (al_eq(dem, al_sym("f64"))) {
          return nullptr;
        } else {
          const auto ad = al_if(al_eq(dem, al_sym("stmt")), [&]() { return al_sym("cond"); }, [&]() { return dem; });
          return xa_o2_f64abi_body_loop(
            xa_o2_f64abi_push_andor(args, ad, kenv, tenv, rem),
            fn,
            arity,
            ftypes,
            stypes,
            funs,
            curset,
            hasraw
          );
        }
      } else if (al_equal(hn, "cond")) {
        const auto cr = xa_o2_f64abi_push_cond(args, dem, tail, kenv, tenv, rem, nullptr);
        if (al_is_null(cr)) {
          return nullptr;
        } else {
          return xa_o2_f64abi_body_loop(al_tail(cr), fn, arity, ftypes, stypes, funs, curset, hasraw);
        }
      } else if (al_equal(hn, "let")) {
        if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
          return nullptr;
        } else {
          const auto lr = xa_o2_f64abi_bind_let(
            al_head(args),
            kenv,
            tenv,
            kenv,
            tenv,
            rem,
            ftypes,
            stypes,
            funs,
            fn,
            curset
          );
          if (al_is_null(lr)) {
            return nullptr;
          } else {
            return xa_o2_f64abi_body_loop(
              xa_o2_f64abi_push_seq(
                al_tail(args),
                dem,
                tail,
                al_nth(int64_t{0}, lr),
                al_nth(int64_t{1}, lr),
                al_nth(int64_t{2}, lr)
              ),
              fn,
              arity,
              ftypes,
              stypes,
              funs,
              curset,
              hasraw
            );
          }
        }
      } else if (al_equal(hn, "let*")) {
        if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
          return nullptr;
        } else {
          const auto lr = xa_o2_f64abi_bind_letstar(
            al_head(args),
            kenv,
            tenv,
            rem,
            ftypes,
            stypes,
            funs,
            fn,
            curset
          );
          if (al_is_null(lr)) {
            return nullptr;
          } else {
            return xa_o2_f64abi_body_loop(
              xa_o2_f64abi_push_seq(
                al_tail(args),
                dem,
                tail,
                al_nth(int64_t{0}, lr),
                al_nth(int64_t{1}, lr),
                al_nth(int64_t{2}, lr)
              ),
              fn,
              arity,
              ftypes,
              stypes,
              funs,
              curset,
              hasraw
            );
          }
        }
      } else if (!(al_is_null(xa_sb_has_p(hn, kenv)))) {
        return nullptr;
      } else {
        const auto cfrec = xa_sb_get_val(hn, funs);
        if (!al_is_null(cfrec)) {
          if (!(al_equal(argc, al_nth(int64_t{1}, cfrec)))) {
            return nullptr;
          } else if (al_truthy(xa_sb_has_p(hn, curset)) &&
            (al_eq(dem, al_sym("f64")) || al_eq(dem, al_sym("stmt")))) {
            const auto cfhit = xa_sb_get_val(hn, ftypes);
            const auto cpt = al_if(al_is_null(cfhit), [&]() { return nullptr; }, [&]() { return al_head(cfhit); });
            const auto pr = xa_o2_f64abi_push_call_args(args, cpt, kenv, tenv, rem, ftypes, stypes, funs, fn);
            if (al_is_null(pr)) {
              return nullptr;
            } else {
              return xa_o2_f64abi_body_loop(al_tail(pr), fn, arity, ftypes, stypes, funs, curset, hasraw);
            }
          } else {
            const auto rai = xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes);
            if (al_eq(dem, al_sym("f64")) &&
              (!al_is_null(rai)) &&
              al_truthy(xa_o2_f64abi_gpr_arg_ok_p(
                al_head(args),
                al_head(rai),
                kenv,
                tenv,
                ftypes,
                stypes,
                funs,
                fn
              ))) {
              return xa_o2_f64abi_body_loop(
                al_cons(al_list(al_head(args), al_sym("gpr"), nullptr, kenv, tenv), rem),
                fn,
                arity,
                ftypes,
                stypes,
                funs,
                curset,
                hasraw
              );
            } else {
              return nullptr;
            }
          }
        } else if (al_eq(dem, al_sym("f64"))) {
          const auto sr = xa_o2_f64abi_step_call_f64(
            hn,
            args,
            argc,
            rem,
            kenv,
            tenv,
            ftypes,
            stypes,
            funs,
            fn,
            curset
          );
          if (al_is_null(sr)) {
            return nullptr;
          } else {
            return xa_o2_f64abi_body_loop(al_tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        } else {
          const auto sr = xa_o2_f64abi_step_call_gpr(
            hn,
            args,
            argc,
            rem,
            kenv,
            tenv,
            ftypes,
            stypes,
            funs,
            fn,
            curset,
            hasraw
          );
          if (al_is_null(sr)) {
            return nullptr;
          } else {
            return xa_o2_f64abi_body_loop(al_tail(sr), fn, arity, ftypes, stypes, funs, curset, hasraw);
          }
        }
      }
    }
  }
}

/// Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`.
[[nodiscard]] AlVal xa_o2_f64abi_fn_ok_p(auto fn, auto ftypes, auto stypes, auto funs, auto curset, auto hasraw) {
  const auto frec = xa_sb_get_val(fn, funs);
  const auto arity = al_nth(int64_t{1}, frec);
  const auto params = al_nth(int64_t{2}, frec);
  const auto body = al_nth(int64_t{3}, frec);
  const auto fhit = xa_sb_get_val(fn, ftypes);
  const auto ptypes = al_if(al_is_null(fhit), [&]() { return nullptr; }, [&]() { return al_head(fhit); });
  const auto ep = xa_o2_f64abi_bind_params(params, ptypes, nullptr, nullptr);
  return xa_o2_f64abi_body_loop(
    xa_o2_f64abi_push_seq(body, al_sym("f64"), true, al_head(ep), al_tail(ep), nullptr),
    fn,
    arity,
    ftypes,
    stypes,
    funs,
    curset,
    hasraw
  );
}

/// Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
/// `$f64` ABI fixpoint.
[[nodiscard]] AlVal xa_o2_f64abi_seed(auto names, auto funs, auto ftypes, auto cands, auto candlist) {
  if (al_is_null(names)) {
    return al_cons(cands, candlist);
  } else {
    const auto fn = al_head(names);
    if (al_equal(al_len(fn), int64_t{0})) {
      return xa_o2_f64abi_seed(al_tail(names), funs, ftypes, cands, candlist);
    } else {
      const auto frec = xa_sb_get_val(fn, funs);
      const auto arity = al_nth(int64_t{1}, frec);
      const auto params = al_nth(int64_t{2}, frec);
      const auto body = al_nth(int64_t{3}, frec);
      const auto fhit = xa_sb_get_val(fn, ftypes);
      if (al_equal(al_head(frec), int64_t{0}) ||
        al_is_null(body) ||
        (arity < int64_t{1}) ||
        (arity > int64_t{6}) ||
        al_is_null(fhit) ||
        (!(al_equal(al_tail(fhit), "f64")))) {
        return xa_o2_f64abi_seed(al_tail(names), funs, ftypes, cands, candlist);
      } else if (al_is_null(xa_o2_f64abi_count_f64(params, al_head(fhit), nullptr, int64_t{0}))) {
        return xa_o2_f64abi_seed(al_tail(names), funs, ftypes, cands, candlist);
      } else {
        const auto mres = xa_analyze_fn_body_with(params, body);
        if (al_is_null(al_head(mres)) &&
          al_is_null(al_nth(int64_t{1}, mres)) &&
          al_is_null(al_nth(int64_t{2}, mres))) {
          return xa_o2_f64abi_seed(
            al_tail(names),
            funs,
            ftypes,
            xa_sb_put(fn, true, cands),
            al_cons(fn, candlist)
          );
        } else {
          return xa_o2_f64abi_seed(al_tail(names), funs, ftypes, cands, candlist);
        }
      }
    }
  }
}

/// Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set.
[[nodiscard]] AlVal xa_o2_f64abi_fixpt_step(auto todo, auto ftypes, auto stypes, auto funs, auto curset, auto hasraw, auto nextset, auto nextlist, auto changed) {
  if (al_is_null(todo)) {
    if (al_truthy(changed)) {
      return xa_o2_f64abi_fixpt(nextlist, ftypes, stypes, funs, nextset, hasraw);
    } else {
      return curset;
    }
  } else {
    const auto fn = al_head(todo);
    if (al_truthy(xa_o2_f64abi_fn_ok_p(fn, ftypes, stypes, funs, curset, hasraw))) {
      return xa_o2_f64abi_fixpt_step(
        al_tail(todo),
        ftypes,
        stypes,
        funs,
        curset,
        hasraw,
        xa_sb_put(fn, true, nextset),
        al_cons(fn, nextlist),
        changed
      );
    } else {
      return xa_o2_f64abi_fixpt_step(
        al_tail(todo),
        ftypes,
        stypes,
        funs,
        curset,
        hasraw,
        nextset,
        nextlist,
        true
      );
    }
  }
}

/// Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points.
[[nodiscard]] AlVal xa_o2_f64abi_fixpt(auto candlist, auto ftypes, auto stypes, auto funs, auto curset, auto hasraw) {
  if (al_is_null(candlist)) {
    return nullptr;
  } else {
    return xa_o2_f64abi_fixpt_step(
      candlist,
      ftypes,
      stypes,
      funs,
      curset,
      hasraw,
      nullptr,
      nullptr,
      nullptr
    );
  }
}

/// Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
/// contracts/retguard) and stores it in `lintbl` slot 7.
[[nodiscard]] AlVal xa_o2_attach_f64abi(auto mod) {
  if (al_is_null(xa_cmod_o2_p(mod)) ||
    (!(al_equal(al_len(xa_cmod_xcmobjpfx(mod)), int64_t{0}))) ||
    (!al_is_null(xa_cmod_xcmprof(mod))) ||
    al_truthy(xa_cmod_sandbox_p(mod)) ||
    al_truthy([&]() -> AlVal {
      const auto tfn = xa_cmod_trace_fn(mod);
      if (al_is_null(tfn)) {
        return nullptr;
      } else {
        return (al_len(tfn) > int64_t{0});
      }
    }()) ||
    al_truthy(xa_cmod_contracts_p(mod)) ||
    (!al_is_null(xa_cmod_retguard(mod)))) {
    return mod;
  } else {
    const auto tt = xa_cmod_typtbl(mod);
    const auto ft = al_if(al_is_null(tt), [&]() { return nullptr; }, [&]() { return al_head(tt); });
    const auto st = al_if(al_is_null(tt), [&]() { return nullptr; }, [&]() { return al_head(al_tail(tt)); });
    const auto hasraw = xa_o2_mod_has_raw_struct_p(mod);
    const auto sr = xa_o2_f64abi_seed(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), ft, nullptr, nullptr);
    const auto f64t = xa_o2_f64abi_fixpt(al_tail(sr), ft, st, xa_cmod_xcmfuns(mod), al_head(sr), hasraw);
    if (al_is_null(f64t)) {
      return mod;
    } else {
      const auto lt = xa_cmod_lintbl(mod);
      const auto nlt = al_list(
        xa_lintbl_cons(lt),
        xa_lintbl_vec(lt),
        xa_lintbl_map(lt),
        xa_lintbl_rev(lt),
        xa_lintbl_noalloc(lt),
        xa_lintbl_total(lt),
        xa_lintbl_bce(lt),
        f64t
      );
      return xa_cmod_set_lintbl(mod, nlt);
    }
  }
}

/// Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis.
[[nodiscard]] AlVal xa_o2_mv_last_expr(auto xs) {
  if (al_is_null(al_tail(xs))) {
    return al_head(xs);
  } else {
    return xa_o2_mv_last_expr(al_tail(xs));
  }
}

/// Recognizes an unshadowed `t` catch-all test in a `cond` clause.
[[nodiscard]] AlVal xa_cond_is_default_p(auto test, auto shadow_t) {
  return (al_equal(test, true) && al_is_null(shadow_t));
}

/// Recognizes an `else` or `t` default arm head in a `case` form.
[[nodiscard]] AlVal xa_case_is_def_head_p(auto hd) {
  if (al_is_null(al_is_sym(hd))) {
    return nullptr;
  } else {
    const auto nm = al_str(hd);
    return (al_equal(nm, "else") || al_equal(nm, "t"));
  }
}

/// Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
/// `t` default.
[[nodiscard]] AlVal xa_o2_mv_push_cond(auto cls, auto curfn, auto depth, auto shad, auto stk) {
  if (al_is_null(cls)) {
    return nullptr;
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl)) || al_is_null(al_is_pair(al_tail(cl)))) {
      return nullptr;
    } else {
      const auto nstk = al_cons(al_list(xa_o2_mv_last_expr(al_tail(cl)), curfn, depth, shad), stk);
      if (al_is_null(al_tail(cls))) {
        if (al_truthy(xa_cond_is_default_p(al_head(cl), xa_avl_get("t", shad)))) {
          return al_cons(true, nstk);
        } else {
          return nullptr;
        }
      } else {
        return xa_o2_mv_push_cond(al_tail(cls), curfn, depth, shad, nstk);
      }
    }
  }
}

/// Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists.
[[nodiscard]] AlVal xa_o2_mv_push_case(auto cls, auto hasdef, auto curfn, auto depth, auto shad, auto stk) {
  if (al_is_null(cls)) {
    if (al_truthy(hasdef)) {
      return al_cons(true, stk);
    } else {
      return nullptr;
    }
  } else {
    const auto cl = al_head(cls);
    if (al_is_null(al_is_pair(cl)) || al_is_null(al_is_pair(al_tail(cl)))) {
      return nullptr;
    } else {
      const auto isdef = al_or(hasdef, [&]() -> AlVal { return xa_case_is_def_head_p(al_head(cl)); });
      const auto nstk = al_cons(al_list(xa_o2_mv_last_expr(al_tail(cl)), curfn, depth, shad), stk);
      return xa_o2_mv_push_case(al_tail(cls), isdef, curfn, depth, shad, nstk);
    }
  }
}

/// Single-value return inference for undeclared callees: true when every tail
/// leaf of the (transitively inlined) body yields exactly one value. Forms that
/// may return several values (funcall, apply, nonlocal returns, ...) and
/// unknown shapes fail closed.
/// Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
[[nodiscard]] AlVal xa_o2_single_ret_opaque_p(auto hn) {
  const auto bn = xa_bi_name(hn);
  return (al_equal(bn, "funcall") ||
    al_equal(bn, "apply") ||
    al_equal(bn, "catch-return") ||
    al_equal(bn, "return-val"));
}

/// Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
/// declared arity or transitive body inspection with cycle guard.
[[nodiscard]] AlVal xa_o2_single_ret_call_target(auto hn, auto check_arity, auto argc, auto stk, auto seen, auto tables) {
  const auto frec = xa_sb_get_val(hn, al_head(tables));
  const auto declared = xa_sb_get_val(hn, al_nth(int64_t{2}, tables));
  if (al_is_null(frec)) {
    return al_and(
      (!(al_truthy(xa_sb_has_p(al_string_downcase(hn), al_nth(int64_t{1}, tables))))),
      [&]() -> AlVal {
        return al_and(
          xa_builtin_info(xa_bi_name(hn)),
          [&]() -> AlVal {
            return xa_o2_single_ret_loop(stk, seen, tables);
          }
        );
      }
    );
  } else if (!al_is_null(declared)) {
    if (al_equal(declared, int64_t{1})) {
      return xa_o2_single_ret_loop(stk, seen, tables);
    } else {
      return nullptr;
    }
  } else if (!(al_is_null(xa_sb_has_p(hn, seen)))) {
    return xa_o2_single_ret_loop(stk, seen, tables);
  } else if ((al_is_null(check_arity) || al_equal(argc, al_nth(int64_t{1}, frec))) &&
    al_is_pair(al_nth(int64_t{3}, frec))) {
    return xa_o2_single_ret_loop(
      al_cons(al_list(
        xa_o2_mv_last_expr(al_nth(int64_t{3}, frec)),
        hn,
        int64_t{0},
        xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr)
      ), stk),
      xa_avl_put(hn, true, seen),
      tables
    );
  } else {
    return nullptr;
  }
}

/// Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
/// body inspection with cycle guard.
[[nodiscard]] AlVal xa_o2_single_ret_call(auto hn, auto args, auto stk, auto seen, auto tables) {
  return xa_o2_single_ret_call_target(hn, true, xa_list_len(args), stk, seen, tables);
}

/// Check every operand that short-circuit evaluation may return.
[[nodiscard]] AlVal xa_o2_single_ret_push(auto args, auto curfn, auto shad, auto stk) {
  if (al_is_null(args)) {
    return stk;
  } else {
    return xa_o2_single_ret_push(
      al_tail(args),
      curfn,
      shad,
      al_cons(al_list(al_head(args), curfn, int64_t{0}, shad), stk)
    );
  }
}

/// Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
/// (failing closed on opaque ops).
[[nodiscard]] AlVal xa_o2_single_ret_loop(auto stk, auto seen, auto tables) {
  if (al_is_null(stk)) {
    return true;
  } else {
    const auto item = al_head(stk);
    const auto rem = al_tail(stk);
    const auto expr = al_head(item);
    const auto curfn = al_nth(int64_t{1}, item);
    const auto shad = al_nth(int64_t{3}, item);
    if (al_is_null(al_is_pair(expr))) {
      return xa_o2_single_ret_loop(rem, seen, tables);
    } else if (al_is_null(al_is_sym(al_head(expr)))) {
      return nullptr;
    } else {
      const auto hn = al_str(al_head(expr));
      const auto bn = xa_bi_name(hn);
      const auto args = al_tail(expr);
      if (!(al_is_null(xa_sb_has_p(hn, shad)))) {
        return nullptr;
      } else if (al_equal(hn, "quote") || al_equal(hn, "lambda")) {
        return xa_o2_single_ret_loop(rem, seen, tables);
      } else if (al_equal(hn, "values")) {
        if (al_equal(xa_list_len(args), int64_t{1})) {
          return xa_o2_single_ret_loop(rem, seen, tables);
        } else {
          return nullptr;
        }
      } else if (al_equal(hn, "__xa_uniq")) {
        if (al_is_pair(al_tail(args))) {
          return xa_o2_single_ret_loop(
            al_cons(al_list(al_nth(int64_t{1}, args), curfn, int64_t{0}, shad), rem),
            seen,
            tables
          );
        } else {
          return nullptr;
        }
      } else if ((al_equal(bn, "funcall") || al_equal(bn, "apply")) &&
        al_is_null(xa_sb_has_p(hn, al_head(tables)))) {
        if (al_is_pair(args) &&
          al_is_sym(al_head(args)) &&
          (!al_is_null(al_head(args))) &&
          (!(al_eq(al_head(args), true)))) {
          const auto tnm = al_str(al_head(args));
          const auto ta = xa_bi_alias_p(tnm);
          const auto tb = al_if(al_truthy(ta), [&]() { return xa_bi_name(tnm); }, [&]() { return tnm; });
          if (al_equal(tb, "funcall") || al_equal(tb, "apply")) {
            return nullptr;
          } else if ((!al_truthy(ta)) && (!(al_is_null(xa_sb_has_p(tb, shad))))) {
            return nullptr;
          } else if (al_truthy(ta)) {
            if (!al_is_null(xa_builtin_info(tb))) {
              return xa_o2_single_ret_loop(rem, seen, tables);
            } else {
              return nullptr;
            }
          } else if (al_truthy(xa_sb_has_p(tb, al_head(tables)))) {
            return xa_o2_single_ret_call_target(tb, nullptr, int64_t{0}, rem, seen, tables);
          } else if ((!(al_truthy(xa_sb_has_p(al_string_downcase(tb), al_nth(int64_t{1}, tables))))) &&
            (!al_is_null(xa_builtin_info(tb)))) {
            return xa_o2_single_ret_loop(rem, seen, tables);
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else if (al_truthy(xa_o2_single_ret_opaque_p(hn)) && al_is_null(xa_sb_has_p(hn, al_head(tables)))) {
        return nullptr;
      } else if (al_equal(hn, "if")) {
        if (al_is_null(al_is_pair(al_tail(args)))) {
          return nullptr;
        } else {
          const auto s1 = al_if(al_is_pair(al_tail(al_tail(args))), [&]() { return al_cons(al_list(al_nth(int64_t{2}, args), curfn, int64_t{0}, shad), rem); }, [&]() { return rem; });
          const auto s2 = al_cons(al_list(al_nth(int64_t{1}, args), curfn, int64_t{0}, shad), s1);
          return xa_o2_single_ret_loop(s2, seen, tables);
        }
      } else if (al_equal(hn, "and") || al_equal(hn, "or")) {
        return xa_o2_single_ret_loop(xa_o2_single_ret_push(args, curfn, shad, rem), seen, tables);
      } else if (al_equal(hn, "progn") || al_equal(hn, "with-arena")) {
        if (al_is_null(al_is_pair(args))) {
          return xa_o2_single_ret_loop(rem, seen, tables);
        } else {
          return xa_o2_single_ret_loop(
            al_cons(al_list(xa_o2_mv_last_expr(args), curfn, int64_t{0}, shad), rem),
            seen,
            tables
          );
        }
      } else if (al_equal(hn, "let") || al_equal(hn, "let*")) {
        if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
          return nullptr;
        } else {
          const auto nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(al_head(args), nullptr), shad);
          return xa_o2_single_ret_loop(
            al_cons(al_list(xa_o2_mv_last_expr(al_tail(args)), curfn, int64_t{0}, nshad), rem),
            seen,
            tables
          );
        }
      } else if (al_equal(hn, "mv-let") || al_equal(hn, "bind")) {
        if (al_is_null(al_is_pair(args)) ||
          al_is_null(al_is_pair(al_tail(args))) ||
          al_is_null(al_is_pair(al_tail(al_tail(args))))) {
          return nullptr;
        } else {
          const auto nshad = xa_sym_set_add_list(al_head(args), shad);
          return xa_o2_single_ret_loop(
            al_cons(al_list(xa_o2_mv_last_expr(al_tail(al_tail(args))), curfn, int64_t{0}, nshad), rem),
            seen,
            tables
          );
        }
      } else if (al_equal(hn, "cond")) {
        const auto res = xa_o2_mv_push_cond(args, curfn, int64_t{0}, shad, rem);
        if (al_is_null(res)) {
          return nullptr;
        } else {
          return xa_o2_single_ret_loop(al_tail(res), seen, tables);
        }
      } else if (al_equal(hn, "case")) {
        if (al_is_null(al_is_pair(args)) || al_is_null(al_is_pair(al_tail(args)))) {
          return nullptr;
        } else {
          const auto res = xa_o2_mv_push_case(al_tail(args), nullptr, curfn, int64_t{0}, shad, rem);
          if (al_is_null(res)) {
            return nullptr;
          } else {
            return xa_o2_single_ret_loop(al_tail(res), seen, tables);
          }
        }
      } else if (al_equal(hn, "->>")) {
        if (al_is_null(al_is_pair(args))) {
          return nullptr;
        } else if (al_is_null(al_tail(args))) {
          return xa_o2_single_ret_loop(
            al_cons(al_list(al_head(args), curfn, int64_t{0}, shad), rem),
            seen,
            tables
          );
        } else {
          const auto ls = xa_o2_mv_last_expr(al_tail(args));
          if (al_is_sym(ls)) {
            const auto lhn = al_str(ls);
            if ((!(al_is_null(xa_sb_has_p(lhn, shad)))) ||
              (al_truthy(xa_o2_single_ret_opaque_p(lhn)) && al_is_null(xa_sb_has_p(lhn, al_head(tables))))) {
              return nullptr;
            } else {
              return xa_o2_single_ret_call_target(lhn, nullptr, int64_t{0}, rem, seen, tables);
            }
          } else if (al_is_pair(ls) && al_is_sym(al_head(ls))) {
            const auto lhn = al_str(al_head(ls));
            if ((!(al_is_null(xa_sb_has_p(lhn, shad)))) ||
              (al_truthy(xa_o2_single_ret_opaque_p(lhn)) && al_is_null(xa_sb_has_p(lhn, al_head(tables))))) {
              return nullptr;
            } else {
              return xa_o2_single_ret_call_target(lhn, nullptr, int64_t{0}, rem, seen, tables);
            }
          } else {
            return nullptr;
          }
        }
      } else {
        return xa_o2_single_ret_call(hn, args, rem, seen, tables);
      }
    }
  }
}

/// Proves a direct call can replace its primary value with a scalar temporary without losing secondary values.
[[nodiscard]] AlVal xa_o2_function_single_ret_p(auto callee, auto funs, auto globs, auto retcnts) {
  const auto declared = xa_sb_get_val(callee, retcnts);
  const auto frec = xa_sb_get_val(callee, funs);
  if (al_equal(declared, int64_t{1})) {
    return true;
  } else if (!al_is_null(declared)) {
    return nullptr;
  } else if (al_is_null(frec) || al_is_null(al_is_pair(al_nth(int64_t{3}, frec)))) {
    return nullptr;
  } else {
    return xa_o2_single_ret_loop(
      al_list(
        al_list(
          xa_o2_mv_last_expr(al_nth(int64_t{3}, frec)),
          callee,
          int64_t{0},
          xa_sym_set_add_list(al_nth(int64_t{2}, frec), nullptr)
        )
      ),
      xa_avl_put(callee, true, nullptr),
      al_list(funs, globs, retcnts)
    );
  }
}

