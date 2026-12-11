// [Alien pure view (cpp) | 45 fns, 0 structs | 0 effectful]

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
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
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

[[nodiscard]] bool xal_as_stmts_exit_p(std::vector<AlVal> stmts);
[[nodiscard]] std::vector<std::pair<AlSym, AlVal>> xal_as_filter_sc_refs(std::vector<std::string> ks, std::unordered_map<std::string, int64_t> scope, std::unordered_map<int64_t, bool> mut_set, std::unordered_map<std::string, bool> syms, std::unordered_map<int64_t, bool> seen, std::vector<std::pair<AlSym, AlVal>> acc);
[[nodiscard]] std::vector<std::pair<AlSym, AlVal>> xal_as_filter_sl_refs(std::vector<std::string> ks, std::unordered_map<std::string, bool> syms, std::vector<std::pair<AlSym, AlVal>> acc);
[[nodiscard]] std::pair<std::vector<std::string>, std::vector<AlVal>> xal_as_alloc_mv_vars(std::vector<AlVal> bs, std::vector<AlVal> est, std::vector<std::string> acc);
[[nodiscard]] std::vector<AlVal> xal_as_emit_expr_list(std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps, std::vector<std::string> acc);
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_if_join(std::string cv, std::vector<std::vector<AlVal>> stc, AlVal t_arm, AlVal e_arm, bool has_else, std::vector<AlVal> rest, std::vector<AlVal> ectx, std::vector<AlVal> e1, std::vector<AlVal> mode);
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_stmts(std::vector<AlVal> stmts, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<AlVal> mode);
[[nodiscard]] std::vector<std::string> xal_as_emit_field_consts(std::string snm, std::vector<std::vector<AlVal>> flist, std::vector<std::string> acc);

/// Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies.
// local
[[nodiscard]] std::unordered_map<std::string, int64_t> xal_as_drop_bind_names(std::vector<AlVal> bs, std::unordered_map<std::string, int64_t> scope) {
  if (al_list_empty(bs)) {
    return scope;
  } else {
    const auto b = al_head(bs);
    return xal_as_drop_bind_names(
      al_tail(bs),
      [&]() -> AlVal {
        if (al_is_pair(b) && al_is_sym(al_head(b))) {
          const auto nm = al_str(al_head(b));
          if (al_has(scope, nm)) {
            return al_del(scope, nm);
          } else {
            return scope;
          }
        } else {
          return scope;
        }
      }()
    );
  }
}

/// Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing.
// local
[[nodiscard]] std::pair<std::vector<int64_t>, std::unordered_map<int64_t, bool>> xal_as_assigned_lids_loop(std::vector<AlVal> stmts, std::unordered_map<std::string, int64_t> scope, std::unordered_map<int64_t, bool> seen, std::vector<int64_t> acc) {
  if (al_list_empty(stmts)) {
    return std::pair<std::vector<int64_t>, std::unordered_map<int64_t, bool>>{acc, seen};
  } else {
    const auto s = al_head(stmts);
    const auto rest = al_tail(stmts);
    if (!(al_is_pair(s) && al_is_sym(al_head(s)))) {
      return xal_as_assigned_lids_loop(rest, scope, seen, acc);
    } else {
      const auto op = al_head(s);
      if (al_eq(op, al_sym("set!"))) {
        const auto nm = al_str(al_nth(int64_t{1}, s));
        const auto lid = al_map_get_or(scope, nm, int64_t{-1});
        if ((lid >= int64_t{0}) && (!(al_has(seen, lid)))) {
          return xal_as_assigned_lids_loop(rest, scope, al_put(seen, lid, true), al_cons(lid, acc));
        } else {
          return xal_as_assigned_lids_loop(rest, scope, seen, acc);
        }
      } else if (al_eq(op, al_sym("let")) || al_eq(op, al_sym("let*"))) {
        const auto sc1 = xal_as_drop_bind_names(al_nth(int64_t{1}, s), scope);
        const auto r1 = xal_as_assigned_lids_loop(al_tail(al_tail(s)), sc1, seen, acc);
        return xal_as_assigned_lids_loop(rest, scope, al_tail(r1), al_head(r1));
      } else if (al_eq(op, al_sym("let-mv"))) {
        const auto sc1 = xal_as_drop_bind_names(al_nth(int64_t{1}, s), scope);
        const auto r1 = xal_as_assigned_lids_loop(al_tail(al_tail(al_tail(s))), sc1, seen, acc);
        return xal_as_assigned_lids_loop(rest, scope, al_tail(r1), al_head(r1));
      } else if (al_eq(op, al_sym("if"))) {
        const auto r1 = xal_as_assigned_lids_loop(std::vector<AlVal>{al_nth(int64_t{2}, s)}, scope, seen, acc);
        const auto r2 = [&]() -> AlVal {
          if (xal_proper_list_len(s) == int64_t{4}) {
            return xal_as_assigned_lids_loop(
              std::vector<AlVal>{al_nth(int64_t{3}, s)},
              scope,
              al_tail(r1),
              al_head(r1)
            );
          } else {
            return r1;
          }
        }();
        return xal_as_assigned_lids_loop(rest, scope, al_tail(r2), al_head(r2));
      } else if (al_eq(op, al_sym("while"))) {
        const auto r1 = xal_as_assigned_lids_loop(al_tail(al_tail(s)), scope, seen, acc);
        return xal_as_assigned_lids_loop(rest, scope, al_tail(r1), al_head(r1));
      } else if (al_eq(op, al_sym("progn"))) {
        const auto r1 = xal_as_assigned_lids_loop(al_tail(s), scope, seen, acc);
        return xal_as_assigned_lids_loop(rest, scope, al_tail(r1), al_head(r1));
      } else {
        return xal_as_assigned_lids_loop(rest, scope, seen, acc);
      }
    }
  }
}

/// Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`.
// local
[[nodiscard]] std::vector<int64_t> xal_as_assigned_lids(std::vector<AlVal> stmts, std::unordered_map<std::string, int64_t> scope) {
  return al_reverse(al_head(xal_as_assigned_lids_loop(stmts, scope, {}, {})));
}

/// Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`.
// local
[[nodiscard]] bool xal_as_has_break_p(std::vector<AlVal> stmts) {
  if (al_list_empty(stmts)) {
    return false;
  } else {
    const auto s = al_head(stmts);
    if (!(al_is_pair(s) && al_is_sym(al_head(s)))) {
      return xal_as_has_break_p(al_tail(stmts));
    } else {
      const auto op = al_head(s);
      if (al_eq(op, al_sym("break"))) {
        return true;
      } else if (al_eq(op, al_sym("while"))) {
        return xal_as_has_break_p(al_tail(stmts));
      } else if (al_eq(op, al_sym("let")) || al_eq(op, al_sym("let*"))) {
        return (xal_as_has_break_p(al_tail(al_tail(s))) || xal_as_has_break_p(al_tail(stmts)));
      } else if (al_eq(op, al_sym("let-mv"))) {
        return (xal_as_has_break_p(al_tail(al_tail(al_tail(s)))) || xal_as_has_break_p(al_tail(stmts)));
      } else if (al_eq(op, al_sym("if"))) {
        return (xal_as_has_break_p(std::vector<AlVal>{al_nth(int64_t{2}, s)}) ||
          ((xal_proper_list_len(s) == int64_t{4}) &&
            xal_as_has_break_p(std::vector<AlVal>{al_nth(int64_t{3}, s)})) ||
          xal_as_has_break_p(al_tail(stmts)));
      } else if (al_eq(op, al_sym("progn"))) {
        return (xal_as_has_break_p(al_tail(s)) || xal_as_has_break_p(al_tail(stmts)));
      } else {
        return xal_as_has_break_p(al_tail(stmts));
      }
    }
  }
}

/// Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths.
// local
[[nodiscard]] bool xal_as_stmt_exits_p(AlVal s) {
  if (!(al_is_pair(s) && al_is_sym(al_head(s)))) {
    return false;
  } else {
    const auto op = al_head(s);
    if (al_eq(op, al_sym("return")) || al_eq(op, al_sym("break"))) {
      return true;
    } else if (al_eq(op, al_sym("if")) && (xal_proper_list_len(s) == int64_t{4})) {
      return (xal_as_stmt_exits_p(al_nth(int64_t{2}, s)) && xal_as_stmt_exits_p(al_nth(int64_t{3}, s)));
    } else if (al_eq(op, al_sym("let")) || al_eq(op, al_sym("let*"))) {
      return xal_as_stmts_exit_p(al_tail(al_tail(s)));
    } else if (al_eq(op, al_sym("let-mv"))) {
      return xal_as_stmts_exit_p(al_tail(al_tail(al_tail(s))));
    } else if (al_eq(op, al_sym("progn"))) {
      return xal_as_stmts_exit_p(al_tail(s));
    } else {
      return false;
    }
  }
}

/// Returns true if any statement in `stmts` definitely exits before falling through.
// local
[[nodiscard]] bool xal_as_stmts_exit_p(std::vector<AlVal> stmts) {
  if (al_list_empty(stmts)) {
    return false;
  } else {
    return (xal_as_stmt_exits_p(al_head(stmts)) || xal_as_stmts_exit_p(al_tail(stmts)));
  }
}

/// Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee.
// local
[[nodiscard]] bool xal_as_uses_oracle_p(std::vector<AlVal> wl, std::vector<AlVal> ectx) {
  if (al_list_empty(wl)) {
    return false;
  } else {
    const auto x = al_head(wl);
    const auto rest = al_tail(wl);
    if (!(al_is_pair(x) && al_truthy(xal_proper_list_p(x)) && al_is_sym(al_head(x)))) {
      return xal_as_uses_oracle_p(rest, ectx);
    } else {
      const auto op = al_head(x);
      if (al_truthy(xal_as_io_active_p(op, al_at_c<3>(ectx), al_at_c<4>(ectx)))) {
        return true;
      } else if (al_eq(op, al_sym("call-leaf"))) {
        const auto cal = al_get(al_at_c<2>(ectx), al_str(al_nth(int64_t{1}, x)));
        if (al_truthy(al_at_c<4>(cal))) {
          return true;
        } else {
          return xal_as_uses_oracle_p(xal_append_fast(al_tail(al_tail(x)), rest), ectx);
        }
      } else if (al_eq(op, al_sym("let")) || al_eq(op, al_sym("let*"))) {
        return xal_as_uses_oracle_p(
          xal_as_push_let_inits(al_nth(int64_t{1}, x), xal_append_fast(al_tail(al_tail(x)), rest)),
          ectx
        );
      } else if (al_eq(op, al_sym("let-mv"))) {
        return true;
      } else {
        return xal_as_uses_oracle_p(xal_append_fast(al_tail(x), rest), ectx);
      }
    }
  }
}

/// Builds a membership map `lid -> t` for a list of `lid`s.
// local
[[nodiscard]] std::unordered_map<int64_t, bool> xal_as_lid_set(std::vector<int64_t> lids, std::unordered_map<int64_t, bool> acc) {
  if (al_list_empty(lids)) {
    return acc;
  } else {
    return xal_as_lid_set(al_tail(lids), al_put(acc, al_head(lids), true));
  }
}

/// Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_as_collect_syms(std::vector<AlVal> wl, std::unordered_map<std::string, bool> acc) {
  if (al_list_empty(wl)) {
    return acc;
  } else {
    const auto x = al_head(wl);
    const auto rest = al_tail(wl);
    if (al_is_sym(x)) {
      return xal_as_collect_syms(rest, al_put(acc, al_str(x), true));
    } else if (al_is_pair(x)) {
      return xal_as_collect_syms(al_cons(al_head(x), al_cons(al_tail(x), rest)), acc);
    } else {
      return xal_as_collect_syms(rest, acc);
    }
  }
}

/// Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop.
// local
[[nodiscard]] std::vector<std::pair<AlSym, AlVal>> xal_as_loop_outer_refs(std::unordered_map<std::string, int64_t> scope, std::unordered_map<std::string, std::string> ro_slices, std::unordered_map<int64_t, bool> mut_set, std::unordered_map<std::string, bool> syms) {
  const auto sks = al_map_keys(scope);
  const auto sc_refs = xal_as_filter_sc_refs(sks, scope, mut_set, syms, {}, {});
  const auto sl_refs = xal_as_filter_sl_refs(al_map_keys(ro_slices), syms, {});
  return xal_append_fast(sc_refs, sl_refs);
}

/// Filters outer read-only scalar `lid`s referenced in `syms`.
// local
[[nodiscard]] std::vector<std::pair<AlSym, AlVal>> xal_as_filter_sc_refs(std::vector<std::string> ks, std::unordered_map<std::string, int64_t> scope, std::unordered_map<int64_t, bool> mut_set, std::unordered_map<std::string, bool> syms, std::unordered_map<int64_t, bool> seen, std::vector<std::pair<AlSym, AlVal>> acc) {
  if (al_list_empty(ks)) {
    return al_reverse(acc);
  } else {
    const auto nm = al_head(ks);
    const auto lid = al_get(scope, nm);
    if (al_has(syms, nm) && (!(al_has(mut_set, lid))) && (!(al_has(seen, lid)))) {
      return xal_as_filter_sc_refs(
        al_tail(ks),
        scope,
        mut_set,
        syms,
        al_put(seen, lid, true),
        al_cons(al_cons(al_sym("scalar"), lid), acc)
      );
    } else {
      return xal_as_filter_sc_refs(al_tail(ks), scope, mut_set, syms, seen, acc);
    }
  }
}

/// Filters outer read-only slice names referenced in `syms`.
// local
[[nodiscard]] std::vector<std::pair<AlSym, AlVal>> xal_as_filter_sl_refs(std::vector<std::string> ks, std::unordered_map<std::string, bool> syms, std::vector<std::pair<AlSym, AlVal>> acc) {
  if (al_list_empty(ks)) {
    return al_reverse(acc);
  } else {
    const auto nm = al_head(ks);
    return xal_as_filter_sl_refs(
      al_tail(ks),
      syms,
      al_if(al_has(syms, nm), [&]() { return al_cons(al_cons(al_sym("slice"), nm), acc); }, [&]() { return acc; })
    );
  }
}

/// Collects current Lean variable strings for a list of `lid`s from `est.vals`.
// local
[[nodiscard]] std::vector<std::string> xal_as_lid_vars(std::vector<int64_t> lids, std::unordered_map<int64_t, std::string> vals, std::vector<std::string> acc) {
  if (al_list_empty(lids)) {
    return al_reverse(acc);
  } else {
    return xal_as_lid_vars(al_tail(lids), vals, al_cons(al_get(vals, al_head(lids)), acc));
  }
}

/// Builds a list of `"Word"` type strings matching the length of `lids`.
// local
[[nodiscard]] std::vector<std::string> xal_as_word_types(std::vector<int64_t> lids, std::vector<std::string> acc) {
  if (al_list_empty(lids)) {
    return acc;
  } else {
    return xal_as_word_types(al_tail(lids), al_cons("Word", acc));
  }
}

/// Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`.
// local
[[nodiscard]] std::vector<AlVal> xal_as_fresh_lids(std::vector<int64_t> lids, std::unordered_map<int64_t, std::string> vals, std::vector<AlVal> est, std::vector<std::string> acc) {
  if (al_list_empty(lids)) {
    return std::vector<AlVal>{al_reverse(acc), vals, est};
  } else {
    const auto fv = xal_as_fresh_var("lv", est);
    return xal_as_fresh_lids(
      al_tail(lids),
      al_put(vals, al_head(lids), al_head(fv)),
      al_tail(fv),
      al_cons(al_head(fv), acc)
    );
  }
}

/// Emits a return expression `v` with MutState `ms` in the active control-flow `mode`.
// local
[[nodiscard]] std::string xal_as_emit_ret_val(std::string v, std::string ms, std::vector<AlVal> mode) {
  const auto k = al_at_c<0>(mode);
  if (al_eq(k, al_sym("fn"))) {
    return al_cat("SRes.ok ", v, " ", ms);
  } else if (al_eq(k, al_sym("loop"))) {
    return al_cat("SRes.ok (Flow.ret ", v, ") ", ms);
  } else if (al_eq(k, al_sym("join-brk"))) {
    return al_cat("SRes.ok (Flow.ret (Flow.ret ", v, ")) ", ms);
  } else {
    return al_cat("SRes.ok (Flow.ret ", v, ") ", ms);
  }
}

/// Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`.
// local
[[nodiscard]] std::string xal_as_emit_break_val(std::string ls, std::string ms, std::vector<AlVal> mode) {
  if (al_eq(al_at_c<0>(mode), al_sym("join-brk"))) {
    return al_cat("SRes.ok (Flow.ret (Flow.next ", ls, ")) ", ms);
  } else {
    return al_cat("SRes.ok (Flow.next ", ls, ") ", ms);
  }
}

/// Emits the fallthrough exit at the end of a statement sequence for the active `mode`.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_fallthrough(std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<AlVal> mode) {
  const auto k = al_at_c<0>(mode);
  const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(est));
  if (al_eq(k, al_sym("loop"))) {
    const auto lfn = al_at_c<1>(mode);
    const auto fvar = al_at_c<2>(mode);
    const auto use_io = al_at_c<3>(mode);
    const auto inv_args = al_at_c<4>(mode);
    const auto mlids = al_at_c<5>(mode);
    const auto mvars = xal_as_lid_vars(mlids, al_at_c<3>(est), {});
    const auto msvars = xal_as_live_vars(al_at_c<5>(ectx), al_at_c<4>(est), nullptr);
    const auto a0 = al_if(al_truthy(use_io), [&]() { return al_cons(fvar, al_cons("oracle", inv_args)); }, [&]() { return al_cons(fvar, inv_args); });
    const auto all_args = xal_append_fast(a0, xal_append_fast(mvars, msvars));
    return std::pair<std::string, std::vector<AlVal>>{al_cat(lfn, " ", xal_join(all_args, " ")), est};
  } else if (al_eq(k, al_sym("join")) || al_eq(k, al_sym("join-brk"))) {
    const auto jv = xal_as_tuple_val(xal_as_lid_vars(al_at_c<1>(mode), al_at_c<3>(est), {}));
    return std::pair<std::string, std::vector<AlVal>>{al_cat("SRes.ok (Flow.next ", jv, ") ", ms), est};
  } else {
    return std::pair<std::string, std::vector<AlVal>>{al_cat("SRes.trap ", ms), est};
  }
}

/// Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_let_inits(std::vector<AlVal> bs, std::vector<AlVal> ectx, std::unordered_map<std::string, int64_t> outer_scope, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps, std::vector<std::pair<std::string, std::string>> inits) {
  if (al_list_empty(bs)) {
    return std::vector<AlVal>{al_reverse(inits), est, steps};
  } else {
    const auto b = al_head(bs);
    const auto nm = al_str(al_head(b));
    const auto r = xal_as_emit_expr(
      al_nth(int64_t{2}, b),
      ectx,
      xal_as_replace_scope(est, outer_scope),
      steps
    );
    const auto fv = xal_as_fresh_var(xal_as_var_base(nm), al_at_c<1>(r));
    const auto step = std::vector<AlVal>{al_sym("let-val"), al_head(fv), "Word", al_at_c<0>(r)};
    return xal_as_emit_let_inits(
      al_tail(bs),
      ectx,
      outer_scope,
      al_tail(fv),
      al_cons(step, al_at_c<2>(r)),
      al_cons(al_cons(nm, al_head(fv)), inits)
    );
  }
}

/// Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`.
// local
[[nodiscard]] std::vector<AlVal> xal_as_apply_let_binds(std::vector<std::pair<std::string, std::string>> inits, std::vector<AlVal> est) {
  if (al_list_empty(inits)) {
    return est;
  } else {
    return xal_as_apply_let_binds(
      al_tail(inits),
      xal_as_bind_scalar(est, al_head(al_head(inits)), al_tail(al_head(inits)))
    );
  }
}

/// Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding.
// local
[[nodiscard]] std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>> xal_as_emit_letstar_binds(std::vector<AlVal> bs, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  if (al_list_empty(bs)) {
    return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{est, steps};
  } else {
    const auto b = al_head(bs);
    const auto nm = al_str(al_head(b));
    const auto r = xal_as_emit_expr(al_nth(int64_t{2}, b), ectx, est, steps);
    const auto fv = xal_as_fresh_var(xal_as_var_base(nm), al_at_c<1>(r));
    const auto e2 = xal_as_bind_scalar(al_tail(fv), nm, al_head(fv));
    const auto step = std::vector<AlVal>{al_sym("let-val"), al_head(fv), "Word", al_at_c<0>(r)};
    return xal_as_emit_letstar_binds(al_tail(bs), ectx, e2, al_cons(step, al_at_c<2>(r)));
  }
}

/// Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`).
// local
[[nodiscard]] std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>> xal_as_emit_let_mv(std::vector<AlVal> bs, std::vector<AlVal> mve, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  const auto op = al_head(mve);
  const auto ar = xal_as_emit_expr_list(al_tail(mve), ectx, est, steps, {});
  const auto avals = al_at_c<0>(ar);
  const auto e1 = al_at_c<1>(ar);
  const auto st1 = al_at_c<2>(ar);
  const auto io_cur = al_get(al_at_c<4>(e1), "io");
  const auto op_s = [&]() -> AlVal {
    if (al_eq(op, al_sym("x64-cpuid"))) {
      return al_cat("(IoOp.x64Cpuid ", al_nth(int64_t{0}, avals), " ", al_nth(int64_t{1}, avals), ")");
    } else if (al_eq(op, al_sym("x64-rdrand"))) {
      return "IoOp.x64Rdrand";
    } else if (al_eq(op, al_sym("x64-rdseed"))) {
      return "IoOp.x64Rdseed";
    } else if (al_eq(op, al_sym("a64-rndr"))) {
      return "IoOp.a64Rndr";
    } else {
      return "IoOp.a64Rndrrs";
    }
  }();
  const auto helper = (al_eq(op, al_sym("x64-cpuid")) ? "sIsaQuad" : "sIsaPair");
  const auto br = xal_as_alloc_mv_vars(bs, e1, {});
  const auto bvars = al_head(br);
  const auto e2 = al_tail(br);
  const auto nio = xal_as_fresh_var("io", e2);
  const auto e3 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
  const auto rhs = al_cat(helper, " oracle ", op_s, " ", io_cur);
  const auto tup_var = xal_as_fresh_var("mv", e3);
  const auto e4 = al_tail(tup_var);
  const auto s_call = std::vector<AlVal>{al_sym("let-tuple"), al_list(al_head(tup_var), al_head(nio)), rhs};
  const auto s_unp = std::vector<AlVal>{al_sym("let-tuple"), bvars, al_head(tup_var)};
  return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e4, al_cons(s_unp, al_cons(s_call, st1))};
}

/// Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`.
// local
[[nodiscard]] std::pair<std::vector<std::string>, std::vector<AlVal>> xal_as_alloc_mv_vars(std::vector<AlVal> bs, std::vector<AlVal> est, std::vector<std::string> acc) {
  if (al_list_empty(bs)) {
    return std::pair<std::vector<std::string>, std::vector<AlVal>>{al_reverse(acc), est};
  } else {
    const auto nm = al_str(al_head(al_head(bs)));
    const auto fv = xal_as_fresh_var(xal_as_var_base(nm), est);
    const auto e1 = xal_as_bind_scalar(al_tail(fv), nm, al_head(fv));
    return xal_as_alloc_mv_vars(al_tail(bs), e1, al_cons(al_head(fv), acc));
  }
}

/// Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`.
// local
[[nodiscard]] std::vector<AlVal> xal_as_emit_expr_list(std::vector<AlVal> xs, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps, std::vector<std::string> acc) {
  if (al_list_empty(xs)) {
    return std::vector<AlVal>{al_reverse(acc), est, steps};
  } else {
    const auto r = xal_as_emit_expr(al_head(xs), ectx, est, steps);
    return xal_as_emit_expr_list(
      al_tail(xs),
      ectx,
      al_at_c<1>(r),
      al_at_c<2>(r),
      al_cons(al_at_c<0>(r), acc)
    );
  }
}

/// Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers).
// local
[[nodiscard]] std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>> xal_as_emit_isa_stmt(std::vector<AlVal> s, AlSym op, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  const auto r = [&]() -> AlVal {
    if (al_eq(op, al_sym("a64-msr!"))) {
      const auto si = xal_as_sysreg_info(al_str(al_nth(int64_t{1}, s)));
      const auto sr = al_if(al_is_null(si), [&]() { return ""; }, [&]() { return al_head(si); });
      const auto rv = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, est, steps);
      return std::vector<AlVal>{
        al_cat("(IoOp.a64Msr \"", sr, "\" ", al_at_c<0>(rv), ")"),
        al_at_c<1>(rv),
        al_at_c<2>(rv),
      };
    } else if (al_eq(op, al_sym("x64-out8!")) ||
      al_eq(op, al_sym("x64-out16!")) ||
      al_eq(op, al_sym("x64-out32!")) ||
      al_eq(op, al_sym("x64-wrmsr!"))) {
      const auto r1 = xal_as_emit_expr(al_nth(int64_t{1}, s), ectx, est, steps);
      const auto r2 = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, al_at_c<1>(r1), al_at_c<2>(r1));
      const auto ops = [&]() -> AlVal {
        if (al_eq(op, al_sym("x64-out8!"))) {
          return al_cat("(IoOp.x64Out 1 ", al_at_c<0>(r1), " ", al_at_c<0>(r2), ")");
        } else if (al_eq(op, al_sym("x64-out16!"))) {
          return al_cat("(IoOp.x64Out 2 ", al_at_c<0>(r1), " ", al_at_c<0>(r2), ")");
        } else if (al_eq(op, al_sym("x64-out32!"))) {
          return al_cat("(IoOp.x64Out 4 ", al_at_c<0>(r1), " ", al_at_c<0>(r2), ")");
        } else {
          return al_cat("(IoOp.x64Wrmsr ", al_at_c<0>(r1), " ", al_at_c<0>(r2), ")");
        }
      }();
      return std::vector<AlVal>{ops, al_at_c<1>(r2), al_at_c<2>(r2)};
    } else if (al_eq(op, al_sym("a64-dc-cvac")) ||
      al_eq(op, al_sym("a64-dc-civac")) ||
      al_eq(op, al_sym("a64-ic-ivau"))) {
      const auto r1 = xal_as_emit_expr(al_nth(int64_t{1}, s), ectx, est, steps);
      const auto ctor = [&]() -> AlVal {
        if (al_eq(op, al_sym("a64-dc-cvac"))) {
          return "IoOp.a64DcCvac";
        } else if (al_eq(op, al_sym("a64-dc-civac"))) {
          return "IoOp.a64DcCivac";
        } else {
          return "IoOp.a64IcIvau";
        }
      }();
      return std::vector<AlVal>{
        al_cat("(", ctor, " ", al_at_c<0>(r1), ")"),
        al_at_c<1>(r1),
        al_at_c<2>(r1),
      };
    } else {
      const auto ctor = [&]() -> AlVal {
        if (al_eq(op, al_sym("a64-dsb-sy"))) {
          return "IoOp.a64DsbSy";
        } else if (al_eq(op, al_sym("a64-dsb-ish"))) {
          return "IoOp.a64DsbIsh";
        } else if (al_eq(op, al_sym("a64-dsb-ishst"))) {
          return "IoOp.a64DsbIshst";
        } else {
          return "IoOp.a64Isb";
        }
      }();
      return std::vector<AlVal>{ctor, est, steps};
    }
  }();
  const auto e1 = al_at_c<1>(r);
  const auto st1 = al_at_c<2>(r);
  const auto io_cur = al_get(al_at_c<4>(e1), "io");
  const auto nio = xal_as_fresh_var("io", e1);
  const auto e2 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
  const auto step = std::vector<AlVal>{
    al_sym("let-val"),
    al_head(nio),
    "IoEnv σ",
    al_cat("sIsaVoid oracle ", al_at_c<0>(r), " ", io_cur),
  };
  return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, st1)};
}

/// Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`.
// local
[[nodiscard]] std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>> xal_as_emit_mem_stmt(std::vector<AlVal> s, AlSym op, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<std::vector<AlVal>> steps) {
  if (al_eq(op, al_sym("put!")) ||
    al_eq(op, al_sym("put-u16!")) ||
    al_eq(op, al_sym("put-u32!")) ||
    al_eq(op, al_sym("put-u64!"))) {
    const auto w = [&]() -> AlVal {
      if (al_eq(op, al_sym("put!"))) {
        return int64_t{1};
      } else if (al_eq(op, al_sym("put-u16!"))) {
        return int64_t{2};
      } else if (al_eq(op, al_sym("put-u32!"))) {
        return int64_t{4};
      } else {
        return int64_t{8};
      }
    }();
    const auto snm = al_str(al_nth(int64_t{1}, s));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, est, steps);
    const auto rv = xal_as_emit_expr(al_nth(int64_t{3}, s), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto e1 = al_at_c<1>(rv);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
    const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
    const auto step = std::vector<AlVal>{
      al_sym("opt-val"),
      al_head(ns),
      al_cat("Slice.store ", al_str(w), " ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rv)),
      ms,
    };
    return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, al_at_c<2>(rv))};
  } else if (al_eq(op, al_sym("field-put!"))) {
    const auto srec = al_get(al_at_c<1>(ectx), al_str(al_nth(int64_t{1}, s)));
    const auto frec = al_get(al_at_c<5>(srec), al_str(al_nth(int64_t{2}, s)));
    const auto snm = al_str(al_nth(int64_t{3}, s));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{4}, s), ectx, est, steps);
    const auto rv = xal_as_emit_expr(al_nth(int64_t{5}, s), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto e1 = al_at_c<1>(rv);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
    const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
    const auto expr = al_cat("Slice.fieldStore ", al_str(al_at_c<1>(frec)), " ", al_str(al_at_c<2>(frec)), " ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rv));
    const auto step = std::vector<AlVal>{al_sym("opt-val"), al_head(ns), expr, ms};
    return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, al_at_c<2>(rv))};
  } else if (al_eq(op, al_sym("mmio-put-u8!")) ||
    al_eq(op, al_sym("mmio-put-u16!")) ||
    al_eq(op, al_sym("mmio-put-u32!")) ||
    al_eq(op, al_sym("mmio-put-u64!"))) {
    const auto w = [&]() -> AlVal {
      if (al_eq(op, al_sym("mmio-put-u8!"))) {
        return int64_t{1};
      } else if (al_eq(op, al_sym("mmio-put-u16!"))) {
        return int64_t{2};
      } else if (al_eq(op, al_sym("mmio-put-u32!"))) {
        return int64_t{4};
      } else {
        return int64_t{8};
      }
    }();
    const auto snm = al_str(al_nth(int64_t{1}, s));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, est, steps);
    const auto rv = xal_as_emit_expr(al_nth(int64_t{3}, s), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto e1 = al_at_c<1>(rv);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    if (al_equal(al_at_c<3>(ectx), "trace")) {
      const auto io_cur = al_get(al_at_c<4>(e1), "io");
      const auto nio = xal_as_fresh_var("io", e1);
      const auto e2 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
      const auto expr = al_cat("Slice.mmioStore ", al_str(w), " oracle ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rv), " ", io_cur);
      const auto step = std::vector<AlVal>{al_sym("opt-val"), al_head(nio), expr, ms};
      return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, al_at_c<2>(rv))};
    } else {
      const auto ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
      const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
      const auto expr = al_cat("Slice.mmioStoreRam ", al_str(w), " ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rv));
      const auto step = std::vector<AlVal>{al_sym("opt-val"), al_head(ns), expr, ms};
      return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, al_at_c<2>(rv))};
    }
  } else if (al_eq(op, al_sym("atomic-store-rel-u64!"))) {
    const auto snm = al_str(al_nth(int64_t{1}, s));
    const auto ri = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, est, steps);
    const auto rv = xal_as_emit_expr(al_nth(int64_t{3}, s), ectx, al_at_c<1>(ri), al_at_c<2>(ri));
    const auto e1 = al_at_c<1>(rv);
    const auto svar = xal_as_slice_cur_var(snm, ectx, e1);
    const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
    const auto ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
    const auto e2 = xal_as_set_live(al_tail(ns), snm, al_head(ns));
    const auto step = std::vector<AlVal>{
      al_sym("opt-val"),
      al_head(ns),
      al_cat("Slice.atomicStoreRel ", svar, " ", al_at_c<0>(ri), " ", al_at_c<0>(rv)),
      ms,
    };
    return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, al_at_c<2>(rv))};
  } else if (al_eq(op, al_sym("atomic-xadd-u64!")) || al_eq(op, al_sym("atomic-cas-u64!"))) {
    const auto r = xal_as_emit_expr(s, ectx, est, steps);
    return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{al_at_c<1>(r), al_at_c<2>(r)};
  } else if (al_eq(op, al_sym("fence-acq")) ||
    al_eq(op, al_sym("fence-rel")) ||
    al_eq(op, al_sym("fence-seq"))) {
    if (al_truthy(xal_as_io_active_p(op, al_at_c<3>(ectx), al_at_c<4>(ectx)))) {
      const auto kind = [&]() -> AlVal {
        if (al_eq(op, al_sym("fence-acq"))) {
          return "FenceKind.acq";
        } else if (al_eq(op, al_sym("fence-rel"))) {
          return "FenceKind.rel";
        } else {
          return "FenceKind.seq";
        }
      }();
      const auto io_cur = al_get(al_at_c<4>(est), "io");
      const auto nio = xal_as_fresh_var("io", est);
      const auto e2 = xal_as_set_live(al_tail(nio), "io", al_head(nio));
      const auto step = std::vector<AlVal>{
        al_sym("let-val"),
        al_head(nio),
        "IoEnv σ",
        al_cat("sFence oracle ", kind, " ", io_cur),
      };
      return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{e2, al_cons(step, steps)};
    } else {
      return std::pair<std::vector<AlVal>, std::vector<std::vector<AlVal>>>{est, steps};
    }
  } else {
    return xal_as_emit_isa_stmt(s, op, ectx, est, steps);
  }
}

/// Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`.
// local
[[nodiscard]] std::string xal_as_fmt_param(std::string nm, std::string ty, std::string body) {
  const auto pnm = al_if(al_truthy(xal_as_ident_used_p(nm, body)), [&]() { return nm; }, [&]() { return al_cat("_", nm); });
  return al_cat("(", pnm, " : ", ty, ")");
}

/// Builds the parameter declarations and caller argument list for a `while` loop helper.
// local
[[nodiscard]] std::vector<AlVal> xal_as_setup_loop_outer(std::vector<std::pair<AlSym, AlVal>> refs, std::vector<AlVal> ectx, std::vector<AlVal> caller_est, std::unordered_map<int64_t, std::string> loop_vals, std::unordered_map<std::string, std::string> loop_ro, std::vector<AlVal> est, std::vector<std::pair<std::string, std::string>> p_decls, std::vector<std::string> c_args) {
  if (al_list_empty(refs)) {
    return std::vector<AlVal>{al_reverse(p_decls), al_reverse(c_args), loop_vals, loop_ro, est};
  } else {
    const auto rf = al_head(refs);
    const auto k = al_head(rf);
    const auto id = al_tail(rf);
    if (al_eq(k, al_sym("scalar"))) {
      const auto fv = xal_as_fresh_var("lp", est);
      const auto cval = al_get(al_at_c<3>(caller_est), id);
      return xal_as_setup_loop_outer(
        al_tail(refs),
        ectx,
        caller_est,
        al_put(loop_vals, id, al_head(fv)),
        loop_ro,
        al_tail(fv),
        al_cons(al_cons(al_head(fv), "Word"), p_decls),
        al_cons(cval, c_args)
      );
    } else {
      const auto fv = xal_as_fresh_var(xal_as_var_base(id), est);
      const auto cval = al_get(al_at_c<8>(ectx), id);
      return xal_as_setup_loop_outer(
        al_tail(refs),
        ectx,
        caller_est,
        loop_vals,
        al_put(loop_ro, id, al_head(fv)),
        al_tail(fv),
        al_cons(al_cons(al_head(fv), "Slice"), p_decls),
        al_cons(cval, c_args)
      );
    }
  }
}

/// Builds mutable scalar parameter declarations for a `while` loop helper.
// local
[[nodiscard]] std::vector<AlVal> xal_as_setup_loop_mut(std::vector<int64_t> mlids, std::vector<AlVal> caller_est, std::unordered_map<int64_t, std::string> loop_vals, std::vector<AlVal> est, std::vector<std::pair<std::string, std::string>> p_decls, std::vector<std::string> c_args) {
  if (al_list_empty(mlids)) {
    return std::vector<AlVal>{al_reverse(p_decls), al_reverse(c_args), loop_vals, est};
  } else {
    const auto lid = al_head(mlids);
    const auto fv = xal_as_fresh_var("lm", est);
    const auto cval = al_get(al_at_c<3>(caller_est), lid);
    return xal_as_setup_loop_mut(
      al_tail(mlids),
      caller_est,
      al_put(loop_vals, lid, al_head(fv)),
      al_tail(fv),
      al_cons(al_cons(al_head(fv), "Word"), p_decls),
      al_cons(cval, c_args)
    );
  }
}

/// Builds MutState slot parameter declarations for a `while` loop helper.
// local
[[nodiscard]] std::vector<AlVal> xal_as_setup_loop_ms(std::vector<std::pair<std::string, AlSym>> mslots, std::vector<AlVal> caller_est, std::unordered_map<std::string, std::string> loop_live, std::vector<AlVal> est, std::vector<std::pair<std::string, std::string>> p_decls, std::vector<std::string> c_args) {
  if (al_list_empty(mslots)) {
    return std::vector<AlVal>{al_reverse(p_decls), al_reverse(c_args), loop_live, est};
  } else {
    const auto sl = al_head(mslots);
    const auto k = al_head(sl);
    const auto is_io = al_eq(al_tail(sl), al_sym("io"));
    const auto fv = xal_as_fresh_var(
      al_if(al_truthy(is_io), [&]() { return "io"; }, [&]() { return xal_as_var_base(k); }),
      est
    );
    const auto cval = al_get(al_at_c<4>(caller_est), k);
    return xal_as_setup_loop_ms(
      al_tail(mslots),
      caller_est,
      al_put(loop_live, k, al_head(fv)),
      al_tail(fv),
      al_cons(al_cons(al_head(fv), (al_truthy(is_io) ? "IoEnv σ" : "Slice")), p_decls),
      al_cons(cval, c_args)
    );
  }
}

/// Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones.
// local
[[nodiscard]] std::vector<std::string> xal_as_fmt_param_list(std::vector<std::pair<std::string, std::string>> ps, std::string body, std::vector<std::string> acc) {
  if (al_list_empty(ps)) {
    return al_reverse(acc);
  } else {
    return xal_as_fmt_param_list(
      al_tail(ps),
      body,
      al_cons(xal_as_fmt_param(al_head(al_head(ps)), al_tail(al_head(ps)), body), acc)
    );
  }
}

/// Extracts just the Lean parameter name strings from a `(name . type)` list.
// local
[[nodiscard]] std::vector<std::string> xal_as_param_names(std::vector<std::pair<std::string, std::string>> ps, std::vector<std::string> acc) {
  if (al_list_empty(ps)) {
    return al_reverse(acc);
  } else {
    return xal_as_param_names(al_tail(ps), al_cons(al_head(al_head(ps)), acc));
  }
}

/// Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_while(std::vector<AlVal> s, std::vector<AlVal> rest, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<AlVal> mode) {
  const auto cond_e = al_nth(int64_t{1}, s);
  const auto body = al_tail(al_tail(s));
  const auto mlids = xal_as_assigned_lids(body, al_at_c<2>(est));
  const auto syms = xal_as_collect_syms(al_cons(cond_e, body), {});
  const auto orefs = xal_as_loop_outer_refs(
    al_at_c<2>(est),
    al_at_c<8>(ectx),
    xal_as_lid_set(mlids, {}),
    syms
  );
  const auto loop_io = al_and(
    al_at_c<6>(ectx),
    [&]() -> AlVal {
      return xal_as_uses_oracle_p(al_cons(cond_e, body), ectx);
    }
  );
  const auto k = al_at_c<6>(est);
  const auto lfn = al_cat(al_at_c<0>(ectx), "_loop_", al_str(k));
  const auto e0 = std::vector<AlVal>{
    al_at_c<0>(est),
    al_at_c<1>(est),
    al_at_c<2>(est),
    al_at_c<3>(est),
    al_at_c<4>(est),
    al_at_c<5>(est),
    al_fx_add(k, int64_t{1}),
  };
  const auto fvr = xal_as_fresh_var("f", e0);
  const auto fvar = al_head(fvr);
  const auto outr = xal_as_setup_loop_outer(orefs, ectx, est, {}, {}, al_tail(fvr), {}, {});
  const auto mutr = xal_as_setup_loop_mut(mlids, est, al_at_c<2>(outr), al_at_c<4>(outr), {}, {});
  const auto msr = xal_as_setup_loop_ms(al_at_c<5>(ectx), est, {}, al_at_c<3>(mutr), {}, {});
  const auto l_ectx = std::vector<AlVal>{
    al_at_c<0>(ectx),
    al_at_c<1>(ectx),
    al_at_c<2>(ectx),
    al_at_c<3>(ectx),
    al_at_c<4>(ectx),
    al_at_c<5>(ectx),
    al_at_c<6>(ectx),
    al_at_c<7>(ectx),
    al_at_c<3>(outr),
    al_at_c<9>(ectx),
  };
  const auto l_est0 = std::vector<AlVal>{
    al_at_c<0>(al_at_c<3>(msr)),
    al_at_c<1>(al_at_c<3>(msr)),
    al_at_c<2>(est),
    al_at_c<2>(mutr),
    al_at_c<2>(msr),
    al_at_c<5>(al_at_c<3>(msr)),
    al_at_c<6>(al_at_c<3>(msr)),
  };
  const auto l_mode = std::vector<AlVal>{
    al_sym("loop"),
    al_cat(al_at_c<9>(ectx), ".", lfn),
    fvar,
    loop_io,
    xal_as_param_names(al_at_c<0>(outr), {}),
    mlids,
  };
  const auto rc = xal_as_emit_expr(cond_e, l_ectx, l_est0, nullptr);
  const auto est_c = al_at_c<1>(rc);
  const auto rb = xal_as_emit_stmts(body, l_ectx, est_c, l_mode);
  const auto est_b = al_tail(rb);
  const auto exit_ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at_c<3>(est_c), {}));
  const auto exit_ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(est_c));
  const auto step_body = xal_as_wrap_steps(
    al_at_c<2>(rc),
    al_cat("if !(", al_at_c<0>(rc), ") then\n", "  SRes.ok (Flow.next ", exit_ls, ") ", exit_ms, "\n", "else\n", xal_as_indent(al_head(rb), "  "))
  );
  const auto f_pat = al_if(al_truthy(xal_as_ident_used_p(fvar, step_body)), [&]() { return fvar; }, [&]() { return "_"; });
  const auto zero_ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(l_est0));
  const auto l_body = al_cat("match fuel with\n", "| 0 => SRes.outOfFuel ", zero_ms, "\n", "| ", f_pat, " + 1 =>\n", xal_as_indent(step_body, "  "));
  const auto all_pdecls = xal_append_fast(al_at_c<0>(outr), xal_append_fast(al_at_c<0>(mutr), al_at_c<0>(msr)));
  const auto sig_parts = xal_append_fast(
    xal_append_fast(
      al_if(al_truthy(al_at_c<6>(ectx)), [&]() { return al_list("{σ : Type}"); }, [&]() { return nullptr; }),
      al_cons("(fuel : Nat)", al_if(al_truthy(loop_io), [&]() { return al_list("(oracle : σ → IoOp → IoReply × σ)"); }, [&]() { return nullptr; }))
    ),
    xal_as_fmt_param_list(all_pdecls, l_body, {})
  );
  const auto l_ty = xal_as_tuple_type(xal_as_word_types(mlids, {}));
  const auto ldef = al_cat("def ", lfn, " ", xal_join(sig_parts, " "), " : SRes (Flow Word (", l_ty, ")) (", al_at_c<7>(ectx), ") :=\n", xal_as_indent(l_body, "  "));
  const auto est_after_def = std::vector<AlVal>{
    al_at_c<0>(est_b),
    al_at_c<1>(est_b),
    al_at_c<2>(est),
    al_at_c<3>(est),
    al_at_c<4>(est),
    al_cons(ldef, al_at_c<5>(est_b)),
    al_at_c<6>(est_b),
  };
  const auto call_args = xal_append_fast(
    al_cons("defaultFuel", al_if(al_truthy(loop_io), [&]() { return al_list("oracle"); }, [&]() { return nullptr; })),
    xal_append_fast(al_at_c<1>(outr), xal_append_fast(al_at_c<1>(mutr), al_at_c<1>(msr)))
  );
  const auto call_s = al_cat(al_at_c<9>(ectx), ".", lfn, " ", xal_join(call_args, " "));
  const auto fl = xal_as_fresh_lids(mlids, al_at_c<3>(est_after_def), est_after_def, {});
  const auto fm = xal_as_fresh_slots(
    al_at_c<5>(ectx),
    al_at_c<4>(al_at_c<2>(fl)),
    al_at_c<2>(fl),
    nullptr
  );
  const auto e_next = std::vector<AlVal>{
    al_at_c<0>(al_at_c<2>(fm)),
    al_at_c<1>(al_at_c<2>(fm)),
    al_at_c<2>(est),
    al_at_c<1>(fl),
    al_at_c<1>(fm),
    al_at_c<5>(al_at_c<2>(fm)),
    al_at_c<6>(al_at_c<2>(fm)),
  };
  const auto rr = xal_as_emit_stmts(rest, ectx, e_next, mode);
  const auto ret_arm = xal_as_emit_ret_val("rv_w", "ms_w", mode);
  const auto match_s = al_cat("match ", call_s, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok (Flow.ret rv_w) ms_w => ", ret_arm, "\n", "| SRes.ok (Flow.next ", xal_as_tuple_pat(al_at_c<0>(fl), al_head(rr)), ") ", xal_as_tuple_pat(al_at_c<0>(fm), al_head(rr)), " =>\n", xal_as_indent(al_head(rr), "  "));
  return std::pair<std::string, std::vector<AlVal>>{match_s, al_tail(rr)};
}

/// Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_if_stmt(std::vector<AlVal> s, std::vector<AlVal> rest, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<AlVal> mode) {
  const auto has_else = (xal_proper_list_len(s) == int64_t{4});
  const auto rc = xal_as_emit_expr(al_nth(int64_t{1}, s), ectx, est, nullptr);
  const auto cv = al_at_c<0>(rc);
  const auto e1 = al_at_c<1>(rc);
  const auto stc = al_at_c<2>(rc);
  const auto t_arm = al_nth(int64_t{2}, s);
  const auto e_arm = al_if(al_truthy(has_else), [&]() { return al_nth(int64_t{3}, s); }, [&]() { return nullptr; });
  const auto t_exits = xal_as_stmt_exits_p(t_arm);
  const auto e_exits = al_and(has_else, [&]() -> AlVal { return xal_as_stmt_exits_p(e_arm); });
  if (al_list_empty(rest) || (al_truthy(t_exits) && al_truthy(e_exits))) {
    const auto rt = xal_as_emit_stmts(std::vector<AlVal>{t_arm}, ectx, e1, mode);
    const auto et = al_tail(rt);
    const auto e1b = std::vector<AlVal>{
      al_at_c<0>(et),
      al_at_c<1>(et),
      al_at_c<2>(e1),
      al_at_c<3>(e1),
      al_at_c<4>(e1),
      al_at_c<5>(et),
      al_at_c<6>(et),
    };
    const auto re = xal_as_emit_stmts(
      al_if(al_truthy(has_else), [&]() { return al_list(e_arm); }, [&]() { return nullptr; }),
      ectx,
      e1b,
      mode
    );
    return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(
      stc,
      al_cat("if ", cv, " then\n", xal_as_indent(al_head(rt), "  "), "\nelse\n", xal_as_indent(al_head(re), "  "))
    ), al_tail(re)};
  } else if (al_truthy(t_exits)) {
    const auto rt = xal_as_emit_stmts(std::vector<AlVal>{t_arm}, ectx, e1, mode);
    const auto et = al_tail(rt);
    const auto e1b = std::vector<AlVal>{
      al_at_c<0>(et),
      al_at_c<1>(et),
      al_at_c<2>(e1),
      al_at_c<3>(e1),
      al_at_c<4>(e1),
      al_at_c<5>(et),
      al_at_c<6>(et),
    };
    const auto re = xal_as_emit_stmts(
      al_if(al_truthy(has_else), [&]() { return al_cons(e_arm, rest); }, [&]() { return rest; }),
      ectx,
      e1b,
      mode
    );
    return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(
      stc,
      al_cat("if ", cv, " then\n", xal_as_indent(al_head(rt), "  "), "\nelse\n", xal_as_indent(al_head(re), "  "))
    ), al_tail(re)};
  } else if (al_truthy(e_exits)) {
    const auto rt = xal_as_emit_stmts(al_cons(t_arm, rest), ectx, e1, mode);
    const auto et = al_tail(rt);
    const auto e1b = std::vector<AlVal>{
      al_at_c<0>(et),
      al_at_c<1>(et),
      al_at_c<2>(e1),
      al_at_c<3>(e1),
      al_at_c<4>(e1),
      al_at_c<5>(et),
      al_at_c<6>(et),
    };
    const auto re = xal_as_emit_stmts(std::vector<AlVal>{e_arm}, ectx, e1b, mode);
    return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(
      stc,
      al_cat("if ", cv, " then\n", xal_as_indent(al_head(rt), "  "), "\nelse\n", xal_as_indent(al_head(re), "  "))
    ), al_tail(re)};
  } else {
    return xal_as_emit_if_join(cv, stc, t_arm, e_arm, al_truthy(has_else), rest, ectx, e1, mode);
  }
}

/// Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`.
// local
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_if_join(std::string cv, std::vector<std::vector<AlVal>> stc, AlVal t_arm, AlVal e_arm, bool has_else, std::vector<AlVal> rest, std::vector<AlVal> ectx, std::vector<AlVal> e1, std::vector<AlVal> mode) {
  const auto both = al_if(has_else, [&]() { return al_list(t_arm, e_arm); }, [&]() { return al_list(t_arm); });
  const auto jlids = xal_as_assigned_lids(both, al_at_c<2>(e1));
  const auto in_loop = (al_eq(al_at_c<0>(mode), al_sym("loop")) || al_eq(al_at_c<0>(mode), al_sym("join-brk")));
  const auto has_brk = al_and(in_loop, [&]() -> AlVal { return xal_as_has_break_p(both); });
  const auto loop_mlids = [&]() -> AlVal {
    if (al_eq(al_at_c<0>(mode), al_sym("loop"))) {
      return al_at_c<5>(mode);
    } else if (al_eq(al_at_c<0>(mode), al_sym("join-brk"))) {
      return al_at_c<2>(mode);
    } else {
      return nullptr;
    }
  }();
  const auto jmode = al_if(al_truthy(has_brk), [&]() { return std::vector<AlVal>{al_sym("join-brk"), jlids, loop_mlids}; }, [&]() { return std::vector<AlVal>{al_sym("join"), jlids}; });
  const auto rt = xal_as_emit_stmts(std::vector<AlVal>{t_arm}, ectx, e1, jmode);
  const auto et = al_tail(rt);
  const auto e1b = std::vector<AlVal>{
    al_at_c<0>(et),
    al_at_c<1>(et),
    al_at_c<2>(e1),
    al_at_c<3>(e1),
    al_at_c<4>(e1),
    al_at_c<5>(et),
    al_at_c<6>(et),
  };
  const auto re = xal_as_emit_stmts(
    al_if(has_else, [&]() { return al_list(e_arm); }, [&]() { return nullptr; }),
    ectx,
    e1b,
    jmode
  );
  const auto ee = al_tail(re);
  const auto e_join = std::vector<AlVal>{
    al_at_c<0>(ee),
    al_at_c<1>(ee),
    al_at_c<2>(e1),
    al_at_c<3>(e1),
    al_at_c<4>(e1),
    al_at_c<5>(ee),
    al_at_c<6>(ee),
  };
  const auto fl = xal_as_fresh_lids(jlids, al_at_c<3>(e_join), e_join, {});
  const auto fm = xal_as_fresh_slots(
    al_at_c<5>(ectx),
    al_at_c<4>(al_at_c<2>(fl)),
    al_at_c<2>(fl),
    nullptr
  );
  const auto e_next = std::vector<AlVal>{
    al_at_c<0>(al_at_c<2>(fm)),
    al_at_c<1>(al_at_c<2>(fm)),
    al_at_c<2>(e1),
    al_at_c<1>(fl),
    al_at_c<1>(fm),
    al_at_c<5>(al_at_c<2>(fm)),
    al_at_c<6>(al_at_c<2>(fm)),
  };
  const auto rr = xal_as_emit_stmts(rest, ectx, e_next, mode);
  const auto if_expr = al_cat("(if ", cv, " then\n", xal_as_indent(al_head(rt), "  "), "\nelse\n", xal_as_indent(al_head(re), "  "), ")");
  const auto arms = al_if(al_truthy(has_brk), [&]() { return al_cat("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => ", xal_as_emit_ret_val("rv_j", "ms_j", mode), "\n", "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => ", xal_as_emit_break_val("ls_j", "ms_j", mode), "\n"); }, [&]() { return al_cat("| SRes.ok (Flow.ret rv_j) ms_j => ", xal_as_emit_ret_val("rv_j", "ms_j", mode), "\n"); });
  const auto match_s = al_cat("match ", if_expr, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", arms, "| SRes.ok (Flow.next ", xal_as_tuple_pat(al_at_c<0>(fl), al_head(rr)), ") ", xal_as_tuple_pat(al_at_c<0>(fm), al_head(rr)), " =>\n", xal_as_indent(al_head(rr), "  "));
  return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(stc, match_s), al_tail(rr)};
}

/// Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`.
[[nodiscard]] std::pair<std::string, std::vector<AlVal>> xal_as_emit_stmts(std::vector<AlVal> stmts, std::vector<AlVal> ectx, std::vector<AlVal> est, std::vector<AlVal> mode) {
  if (al_list_empty(stmts)) {
    return xal_as_emit_fallthrough(ectx, est, mode);
  } else {
    const auto s = al_head(stmts);
    const auto rest = al_tail(stmts);
    const auto op = al_head(s);
    if (al_eq(op, al_sym("xa-as-restore-scope"))) {
      return xal_as_emit_stmts(rest, ectx, xal_as_replace_scope(est, al_nth(int64_t{1}, s)), mode);
    } else if (al_eq(op, al_sym("return"))) {
      const auto r = xal_as_emit_expr(al_nth(int64_t{1}, s), ectx, est, nullptr);
      const auto e1 = al_at_c<1>(r);
      const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(e1));
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_at_c<2>(r), xal_as_emit_ret_val(al_at_c<0>(r), ms, mode)), e1};
    } else if (al_eq(op, al_sym("break"))) {
      const auto mlids = al_if(al_eq(al_at_c<0>(mode), al_sym("loop")), [&]() { return al_at_c<5>(mode); }, [&]() { return al_at_c<2>(mode); });
      const auto ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at_c<3>(est), {}));
      const auto ms = xal_as_pack_ms(al_at_c<5>(ectx), al_at_c<4>(est));
      return std::pair<std::string, std::vector<AlVal>>{xal_as_emit_break_val(ls, ms, mode), est};
    } else if (al_eq(op, al_sym("set!"))) {
      const auto nm = al_str(al_nth(int64_t{1}, s));
      const auto lid = al_get(al_at_c<2>(est), nm);
      const auto r = xal_as_emit_expr(al_nth(int64_t{2}, s), ectx, est, nullptr);
      const auto fv = xal_as_fresh_var(xal_as_var_base(nm), al_at_c<1>(r));
      const auto e2 = xal_as_set_val(al_tail(fv), lid, al_head(fv));
      const auto rr = xal_as_emit_stmts(rest, ectx, e2, mode);
      const auto step = std::vector<AlVal>{al_sym("let-val"), al_head(fv), "Word", al_at_c<0>(r)};
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_cons(step, al_at_c<2>(r)), al_head(rr)), al_tail(rr)};
    } else if (al_eq(op, al_sym("progn"))) {
      return xal_as_emit_stmts(xal_append_fast(al_tail(s), rest), ectx, est, mode);
    } else if (al_eq(op, al_sym("let"))) {
      const auto saved = al_at_c<2>(est);
      const auto ir = xal_as_emit_let_inits(al_nth(int64_t{1}, s), ectx, saved, est, {}, {});
      const auto e1 = xal_as_apply_let_binds(al_at_c<0>(ir), al_at_c<1>(ir));
      const auto rr = xal_as_emit_stmts(
        xal_append_fast(
          al_tail(al_tail(s)),
          al_cons(al_list(al_sym("xa-as-restore-scope"), saved), rest)
        ),
        ectx,
        e1,
        mode
      );
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_at_c<2>(ir), al_head(rr)), al_tail(rr)};
    } else if (al_eq(op, al_sym("let*"))) {
      const auto saved = al_at_c<2>(est);
      const auto br = xal_as_emit_letstar_binds(al_nth(int64_t{1}, s), ectx, est, {});
      const auto rr = xal_as_emit_stmts(
        xal_append_fast(
          al_tail(al_tail(s)),
          al_cons(al_list(al_sym("xa-as-restore-scope"), saved), rest)
        ),
        ectx,
        al_head(br),
        mode
      );
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_tail(br), al_head(rr)), al_tail(rr)};
    } else if (al_eq(op, al_sym("let-mv"))) {
      const auto saved = al_at_c<2>(est);
      const auto br = xal_as_emit_let_mv(al_nth(int64_t{1}, s), al_nth(int64_t{2}, s), ectx, est, {});
      const auto rr = xal_as_emit_stmts(
        xal_append_fast(
          al_tail(al_tail(al_tail(s))),
          al_cons(al_list(al_sym("xa-as-restore-scope"), saved), rest)
        ),
        ectx,
        al_head(br),
        mode
      );
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_tail(br), al_head(rr)), al_tail(rr)};
    } else if (al_eq(op, al_sym("if"))) {
      return xal_as_emit_if_stmt(s, rest, ectx, est, mode);
    } else if (al_eq(op, al_sym("while"))) {
      return xal_as_emit_while(s, rest, ectx, est, mode);
    } else {
      const auto mr = xal_as_emit_mem_stmt(s, op, ectx, est, {});
      const auto rr = xal_as_emit_stmts(rest, ectx, al_head(mr), mode);
      return std::pair<std::string, std::vector<AlVal>>{xal_as_wrap_steps(al_tail(mr), al_head(rr)), al_tail(rr)};
    }
  }
}

/// Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list.
// local
[[nodiscard]] std::vector<AlVal> xal_as_seed_leaf_params(std::vector<std::vector<AlVal>> params, std::unordered_map<std::string, bool> ms_set, std::vector<AlVal> est, std::unordered_map<std::string, std::string> ro, std::vector<std::pair<std::string, std::string>> pdecls) {
  if (al_list_empty(params)) {
    return std::vector<AlVal>{est, ro, al_reverse(pdecls)};
  } else {
    const auto p = al_head(params);
    const auto nm = al_at_c<0>(p);
    const auto k = al_at_c<1>(p);
    const auto lnm = xal_as_var_base(nm);
    if (al_eq(k, al_sym("i64"))) {
      return xal_as_seed_leaf_params(
        al_tail(params),
        ms_set,
        xal_as_bind_scalar(est, nm, lnm),
        ro,
        al_cons(al_cons(lnm, "Word"), pdecls)
      );
    } else if (al_has(ms_set, nm)) {
      return xal_as_seed_leaf_params(
        al_tail(params),
        ms_set,
        xal_as_set_live(est, nm, lnm),
        ro,
        al_cons(al_cons(lnm, "Slice"), pdecls)
      );
    } else {
      return xal_as_seed_leaf_params(
        al_tail(params),
        ms_set,
        est,
        al_put(ro, nm, lnm),
        al_cons(al_cons(lnm, "Slice"), pdecls)
      );
    }
  }
}

/// Builds a membership map `slot-key -> t` from `mslots`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_as_mslot_set(std::vector<std::pair<std::string, AlSym>> mslots, std::unordered_map<std::string, bool> acc) {
  if (al_list_empty(mslots)) {
    return acc;
  } else {
    return xal_as_mslot_set(al_tail(mslots), al_put(acc, al_head(al_head(mslots)), true));
  }
}

/// Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record.
// local
[[nodiscard]] std::string xal_as_emit_leaf(std::vector<AlVal> lrec, std::unordered_map<std::string, std::vector<AlVal>> smap, std::unordered_map<std::string, std::vector<AlVal>> lmap, std::string mmio_model, std::optional<std::string> isa_oracle, std::string mod_name) {
  const auto nm = al_at_c<0>(lrec);
  const auto params = al_at_c<1>(lrec);
  const auto isr_p = al_at_c<2>(lrec);
  const auto body = al_at_c<3>(lrec);
  const auto uses_io = al_at_c<4>(lrec);
  const auto mslots = al_at_c<6>(lrec);
  const auto fn_id = xal_as_fn_ident(nm);
  const auto ms_ty = xal_as_tuple_type(xal_as_mslots_types(mslots, nullptr));
  const auto est0 = std::vector<AlVal>{
    int64_t{0},
    int64_t{0},
    AlMap{},
    AlMap{},
    al_if(al_truthy(uses_io), [&]() { return al_put(AlMap{}, "io", "io"); }, [&]() { return AlMap{}; }),
    nullptr,
    int64_t{0},
  };
  const auto seed = xal_as_seed_leaf_params(params, xal_as_mslot_set(mslots, {}), est0, {}, {});
  const auto ectx = std::vector<AlVal>{
    fn_id,
    smap,
    lmap,
    mmio_model,
    isa_oracle,
    mslots,
    uses_io,
    ms_ty,
    al_at_c<1>(seed),
    mod_name,
  };
  const auto rr = xal_as_emit_stmts(body, ectx, al_at_c<0>(seed), std::vector<AlVal>{al_sym("fn")});
  const auto body_s = al_head(rr);
  const auto loops = al_reverse(al_at_c<5>(al_tail(rr)));
  const auto p_base = xal_as_fmt_param_list(al_at_c<2>(seed), body_s, {});
  const auto p_io = [&]() -> AlVal {
    if (al_truthy(uses_io)) {
      return al_list(
        xal_as_fmt_param("oracle", "σ → IoOp → IoReply × σ", body_s),
        xal_as_fmt_param("io", "IoEnv σ", body_s)
      );
    } else {
      return nullptr;
    }
  }();
  const auto p_all = xal_append_fast(
    al_if(al_truthy(uses_io), [&]() { return al_list("{σ : Type}"); }, [&]() { return nullptr; }),
    xal_append_fast(p_base, p_io)
  );
  const auto sig_args = al_if(al_is_null(p_all), [&]() { return ""; }, [&]() { return al_cat(" ", xal_join(p_all, " ")); });
  const auto isr_hdr = (al_truthy(isr_p) ? "-- (attrs isr)\n" : "");
  const auto fdef = al_cat(isr_hdr, "def ", fn_id, sig_args, " : SRes Word (", ms_ty, ") :=\n", xal_as_indent(body_s, "  "));
  const auto blocks = xal_append_fast(loops, al_list(fdef));
  return xal_join(blocks, "\n\n");
}

/// Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`.
// local
[[nodiscard]] std::string xal_as_emit_struct_consts(std::vector<AlVal> srec) {
  const auto snm = xal_as_fn_ident(al_at_c<0>(srec));
  const auto sz = al_at_c<1>(srec);
  const auto flist = al_at_c<4>(srec);
  const auto hdr = al_cat("def ", snm, "_sizeof : Word := ", xal_as_emit_lit(sz));
  const auto fdefs = xal_as_emit_field_consts(snm, flist, {});
  return xal_join(al_cons(hdr, fdefs), "\n");
}

/// Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct.
// local
[[nodiscard]] std::vector<std::string> xal_as_emit_field_consts(std::string snm, std::vector<std::vector<AlVal>> flist, std::vector<std::string> acc) {
  if (al_list_empty(flist)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(flist);
    const auto fid = xal_as_fn_ident(al_at_c<0>(f));
    return xal_as_emit_field_consts(
      snm,
      al_tail(flist),
      al_cons(al_cat("def ", snm, "_off_", fid, " : Word := ", xal_as_emit_lit(al_at_c<1>(f))), acc)
    );
  }
}

/// Emits Lean code for all structs in `slist`.
// local
[[nodiscard]] std::vector<std::string> xal_as_emit_structs(std::vector<std::vector<AlVal>> slist, std::vector<std::string> acc) {
  if (al_list_empty(slist)) {
    return al_reverse(acc);
  } else {
    return xal_as_emit_structs(
      al_tail(slist),
      al_cons(xal_as_emit_struct_consts(al_head(slist)), acc)
    );
  }
}

/// Emits Lean code for all leaves in topological order.
// local
[[nodiscard]] std::vector<std::string> xal_as_emit_leaves(std::vector<std::vector<AlVal>> leaves, std::unordered_map<std::string, std::vector<AlVal>> smap, std::unordered_map<std::string, std::vector<AlVal>> lmap, std::string mmio_model, std::optional<std::string> isa_oracle, std::string mod_name, std::vector<std::string> acc) {
  if (al_list_empty(leaves)) {
    return al_reverse(acc);
  } else {
    return xal_as_emit_leaves(
      al_tail(leaves),
      smap,
      lmap,
      mmio_model,
      isa_oracle,
      mod_name,
      al_cons(xal_as_emit_leaf(al_head(leaves), smap, lmap, mmio_model, isa_oracle, mod_name), acc)
    );
  }
}

/// Counts ISR and privileged leaves in an analyzed leaf list for `--stats`.
// local
[[nodiscard]] std::pair<int64_t, int64_t> xal_as_count_leaf_flags(std::vector<std::vector<AlVal>> leaves, int64_t isr, int64_t priv) {
  if (al_list_empty(leaves)) {
    return std::pair<int64_t, int64_t>{isr, priv};
  } else {
    const auto l = al_head(leaves);
    return xal_as_count_leaf_flags(
      al_tail(leaves),
      al_if(al_truthy(al_at_c<2>(l)), [&]() { return al_fx_add(isr, int64_t{1}); }, [&]() { return isr; }),
      al_if(al_truthy(al_at_c<7>(l)), [&]() { return al_fx_add(priv, int64_t{1}); }, [&]() { return priv; })
    );
  }
}

/// Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`.
[[nodiscard]] std::vector<AlVal> xal_as_emit_module(std::vector<AlVal> amod, std::unordered_map<std::string, AlVal> cfg) {
  const auto slist = al_at_c<0>(amod);
  const auto smap = al_at_c<1>(amod);
  const auto leaves = al_at_c<2>(amod);
  const auto lmap = al_at_c<3>(amod);
  const auto uses_unchk = al_at_c<4>(amod);
  const auto mod_name = al_map_get_or(cfg, "module", "AlienSExtracted");
  const auto import_pre = al_map_get_or(cfg, "import-prelude", nullptr);
  const auto pre_mod = al_map_get_or(cfg, "prelude-module", "AlienSModel");
  const auto mmio_model = al_map_get_or(cfg, "mmio-model", "trace");
  const auto isa_oracle = al_map_get_or(cfg, "isa-oracle", nullptr);
  const auto hdr = al_cat("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n", "-- mmio_model=", mmio_model, " isa_oracle=", al_if(al_is_null(isa_oracle), [&]() { return "none"; }, [&]() { return isa_oracle; }), "\n", (al_truthy(uses_unchk) ? "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n" : ""), "\n", al_if(al_truthy(import_pre), [&]() { return al_cat("import ", pre_mod, "\n\nnamespace ", mod_name, "\n\nopen ", pre_mod, "\n\n"); }, [&]() { return al_cat("namespace ", mod_name, "\n\n", xal_as_prelude_body(), "\n"); }));
  const auto s_parts = xal_as_emit_structs(slist, {});
  const auto l_parts = xal_as_emit_leaves(leaves, smap, lmap, mmio_model, isa_oracle, mod_name, {});
  const auto all_parts = xal_append_fast(s_parts, l_parts);
  const auto body = xal_join(all_parts, "\n\n");
  const auto out = al_cat(hdr, body, "\n\nend ", mod_name, "\n");
  const auto fcnt = xal_as_count_leaf_flags(leaves, int64_t{0}, int64_t{0});
  const auto stats = std::vector<AlVal>{
    xal_proper_list_len(slist),
    xal_proper_list_len(leaves),
    al_head(fcnt),
    al_tail(fcnt),
    xal_count_lines(out),
  };
  return std::vector<AlVal>{out, stats};
}

