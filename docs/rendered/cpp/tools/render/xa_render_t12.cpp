// [Alien pure view (cpp) | 46 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] AlVal xar_t12_sexp_items(auto xs, auto acc);
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_ty_flags_list(auto tys, auto stbl, auto mod_ctx, auto has_sym, auto has_ref);
[[nodiscard]] AlVal xar_t12_item_tys(auto items, auto acc);
[[nodiscard]] AlVal xar_t12_variant_tys(auto vars, auto acc);
[[nodiscard]] AlVal xar_t15_match_pat_fields(auto ps, auto ftys, auto st);

/// Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
/// the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
[[nodiscard]] bool xar_t12_sym_lit_p(auto ty) {
  return (al_is_pair(ty) &&
    al_truthy(xar_proper_list_p(ty)) &&
    al_is_pair(al_tail(ty)) &&
    al_is_null(al_tail(al_tail(ty))) &&
    al_is_sym(al_head(ty)) &&
    (!al_is_null(al_head(ty))) &&
    (!(al_eq(al_head(ty), true))) &&
    al_equal(al_str(al_head(ty)), "quote") &&
    al_is_sym(al_head(al_tail(ty))) &&
    (!al_is_null(al_head(al_tail(ty)))) &&
    (!(al_eq(al_head(al_tail(ty)), true))));
}

/// Case-normalized member name of a singleton symbol literal, since Alien symbols are
/// case-insensitive and every target spells the member in one canonical casing.
[[nodiscard]] std::string xar_t12_sym_lit_name(auto ty) {
  return al_string_downcase(al_str(al_head(al_tail(ty))));
}

/// Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
/// so a mixed union such as `(or 'ok str)` still renders member by member.
// local
[[nodiscard]] AlVal xar_t12_sym_names_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_is_pair(xs) && xar_t12_sym_lit_p(al_head(xs))) {
    return xar_t12_sym_names_loop(al_tail(xs), al_cons(xar_t12_sym_lit_name(al_head(xs)), acc));
  } else {
    return nullptr;
  }
}

/// Member names of a closed union whose every alternative is a singleton, nil otherwise.
[[nodiscard]] AlVal xar_t12_sym_union_names(auto xs) {
  if (al_truthy(xar_proper_list_p(xs))) {
    return xar_t12_sym_names_loop(xs, nullptr);
  } else {
    return nullptr;
  }
}

/// Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
/// closed member list in a provenance comment.
// local
[[nodiscard]] AlVal xar_t12_sym_tick_join(auto names, auto acc) {
  if (al_is_null(names)) {
    return al_string_join(al_reverse(acc), " | ");
  } else {
    return xar_t12_sym_tick_join(al_tail(names), al_cons(al_cat("'", al_head(names)), acc));
  }
}

/// `/* 'get | 'post */` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout.
[[nodiscard]] std::string xar_t12_sym_cmt(auto names) {
  return al_cat(" /* ", xar_cpp_sanitize_comment(xar_t12_sym_tick_join(names, nullptr), true), " */");
}

/// Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
/// TypeScript/JavaScript literal unions both need.
// local
[[nodiscard]] AlVal xar_t12_sym_quoted_join(auto names, std::string sep, auto acc) {
  if (al_is_null(names)) {
    return al_string_join(al_reverse(acc), sep);
  } else {
    return xar_t12_sym_quoted_join(
      al_tail(names),
      sep,
      al_cons(xar_escape_str(al_head(names)), acc)
    );
  }
}

/// Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
/// string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
[[nodiscard]] std::string xar_t12_sym_union_str(auto names, std::string lang) {
  if (al_equal(lang, "py")) {
    return al_cat("Literal[", xar_t12_sym_quoted_join(names, ", ", nullptr), "]");
  } else if (al_equal(lang, "ts")) {
    return xar_t12_sym_quoted_join(names, " | ", nullptr);
  } else if (al_equal(lang, "js")) {
    if (al_is_null(al_tail(names))) {
      return xar_t12_sym_quoted_join(names, " | ", nullptr);
    } else {
      return al_cat("(", xar_t12_sym_quoted_join(names, " | ", nullptr), ")");
    }
  } else {
    return al_cat("Symbol", xar_t12_sym_cmt(names));
  }
}

/// Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
/// and carries its member list in a comment.
[[nodiscard]] std::string xar_t12_sym_union_alsym(auto names) {
  return al_cat("AlSym", xar_t12_sym_cmt(names));
}

/// Erlang is the one target whose type language carries singleton symbols natively: a closed union of
/// singletons is an atom union in its `-type` / `-spec`.
[[nodiscard]] std::string xar_t12_sym_union_erl(auto names, auto kw, auto acc) {
  if (al_is_null(names)) {
    return al_string_join(al_reverse(acc), " | ");
  } else {
    return xar_t12_sym_union_erl(
      al_tail(names),
      kw,
      al_cons(xar_erl_atom_ident(al_head(names), kw), acc)
    );
  }
}

/// Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
/// the enclosing generic header introduced, as opposed to today's integer literal length.
[[nodiscard]] bool xar_t12_len_var_p(auto x, auto stbl, auto tpset) {
  return (al_is_sym(x) &&
    (!al_is_null(x)) &&
    (!(al_eq(x, true))) &&
    al_truthy([&]() -> AlVal {
      const auto nm = al_string_downcase(al_str(x));
      return al_or(
        ((!al_is_null(tpset)) && al_has(tpset, nm)),
        [&]() -> AlVal {
          return xar_all_tparams_has_p(nm, stbl);
        }
      );
    }()));
}

/// Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none.
[[nodiscard]] std::string xar_t12_vec_tail_len_sym(auto args, auto stbl, auto tpset) {
  if (al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_null(al_tail(al_tail(args)))) {
    const auto slot = al_head(al_tail(args));
    if (xar_t12_len_var_p(slot, stbl, tpset)) {
      return al_str(slot);
    } else if (al_truthy(xar_t21_compound_len_p(slot, stbl, tpset))) {
      return xar_t21_len_raw_str(slot);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none.
[[nodiscard]] std::string xar_t12_prim_vec_len_sym(auto args, auto stbl, auto tpset) {
  if (al_is_pair(args) && al_is_null(al_tail(args))) {
    const auto slot = al_head(args);
    if (xar_t12_len_var_p(slot, stbl, tpset)) {
      return al_str(slot);
    } else if (al_truthy(xar_t21_compound_len_p(slot, stbl, tpset))) {
      return xar_t21_len_raw_str(slot);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// `/* len=N */` provenance comment for a symbolic length, sanitized against block-comment breakout.
[[nodiscard]] std::string xar_t12_len_cmt_s(std::string s) {
  return al_cat(" /* len=", xar_cpp_sanitize_comment(s, true), " */");
}

/// Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact.
[[nodiscard]] std::string xar_t12_len_ident(std::string s, auto kw) {
  return xar_t21_len_ident(s, kw);
}

/// Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
/// variable: erasable everywhere, so only the provenance tag each target can carry survives.
[[nodiscard]] std::string xar_t12_sym_len_str(std::string base, std::string elem, std::string ts_arr, std::string slen, std::string lang, bool packed) {
  const auto unsized = al_if(packed, [&]() { return base; }, [&]() { return al_cat("Vec<", elem, ">"); });
  if (al_equal(lang, "py")) {
    return al_cat("Annotated[", al_if(packed, [&]() { return base; }, [&]() { return al_cat("list[", elem, "]"); }), ", ", xar_escape_str(slen), "]");
  } else if (al_equal(lang, "js")) {
    if (packed) {
      return base;
    } else {
      return al_cat("Array<", elem, ">");
    }
  } else if (al_equal(lang, "ts")) {
    return al_cat((packed ? base : ts_arr), xar_t12_len_cmt_s(slen));
  } else {
    return al_cat(unsized, xar_t12_len_cmt_s(slen));
  }
}

/// Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
/// variable may be used, so a same-named body local can never be mistaken for one.
// local
[[nodiscard]] AlVal xar_t12_sig_forms(auto form) {
  if (!(al_is_pair(al_tail(form)) && al_is_pair(al_tail(al_tail(form))))) {
    return nullptr;
  } else {
    const auto params = al_head(al_tail(al_tail(form)));
    const auto rest = al_tail(al_tail(al_tail(form)));
    const auto has_ret = (al_is_pair(rest) &&
      al_is_sym(al_head(rest)) &&
      al_eq(al_head(rest), al_sym("->")) &&
      al_is_pair(al_tail(rest)));
    if (al_truthy(has_ret)) {
      return al_list(params, al_head(al_tail(rest)));
    } else {
      return al_list(params);
    }
  }
}

/// Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
/// still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_split_len_slot(auto f) {
  const auto [_isb, hn] = xar_strip_bang(al_string_downcase(al_str(al_head(f))));
  const auto args = al_tail(f);
  if (al_truthy(xar_prim_vec_head_p(hn)) &&
    al_is_pair(args) &&
    al_is_null(al_tail(args)) &&
    (al_is_sym(al_head(args)) || al_truthy(xar_t21_len_shape_p(al_head(args))))) {
    return std::make_tuple(al_head(args), nullptr);
  } else if ((al_equal(hn, "vec") || al_equal(hn, "pvec")) &&
    al_is_pair(args) &&
    al_is_pair(al_tail(args)) &&
    al_is_null(al_tail(al_tail(args))) &&
    (al_is_sym(al_head(al_tail(args))) ||
      al_truthy(xar_t21_len_shape_p(al_head(al_tail(args)))))) {
    return std::make_tuple(al_head(al_tail(args)), al_list(al_head(args)));
  } else {
    return std::make_tuple(nullptr, f);
  }
}

/// Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
/// else, the two sets that separate a length variable from an ordinary type variable.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_scan_loop(auto stk, auto lens, auto others) {
  if (al_is_null(stk)) {
    return std::make_tuple(lens, others);
  } else {
    const auto f = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(f) && (!al_is_null(f)) && (!(al_eq(f, true)))) {
      return xar_t12_scan_loop(rem, lens, al_put(others, al_string_downcase(al_str(f)), true));
    } else if (!(al_is_pair(f) &&
      al_truthy(xar_proper_list_p(f)) &&
      al_is_sym(al_head(f)) &&
      (!al_is_null(al_head(f))) &&
      (!(al_eq(al_head(f), true))))) {
      return xar_t12_scan_loop(
        al_if(al_is_pair(f), [&]() { return xar_push_list_rev(f, rem); }, [&]() { return rem; }),
        lens,
        others
      );
    } else {
      const auto [lslot, subs] = xar_t12_split_len_slot(f);
      return xar_t12_scan_loop(
        xar_push_list_rev(subs, rem),
        [&]() -> AlVal {
          if (al_is_null(lslot)) {
            return lens;
          } else if (al_is_sym(lslot)) {
            return al_put(lens, al_string_downcase(al_str(lslot)), true);
          } else {
            return xar_t21_collect_len_vars(lslot, lens);
          }
        }(),
        others
      );
    }
  }
}

/// Keep the header parameters that occur only in length slots, in declaration order.
// local
[[nodiscard]] AlVal xar_t12_pick_len_tps(auto tps, auto lens, auto others, auto acc) {
  if (al_is_null(tps)) {
    return al_reverse(acc);
  } else if (al_has(lens, al_head(tps)) && (!(al_has(others, al_head(tps))))) {
    return xar_t12_pick_len_tps(al_tail(tps), lens, others, al_cons(al_head(tps), acc));
  } else {
    return xar_t12_pick_len_tps(al_tail(tps), lens, others, acc);
  }
}

/// Drop a declaration's length variables from the generic parameter list a target renders.
[[nodiscard]] AlVal xar_t12_strip_len_tps(auto tps, auto lens, auto acc) {
  if (al_is_null(tps)) {
    return al_reverse(acc);
  } else if (al_truthy(xar_str_in_list_p(al_head(tps), lens))) {
    return xar_t12_strip_len_tps(al_tail(tps), lens, acc);
  } else {
    return xar_t12_strip_len_tps(al_tail(tps), lens, al_cons(al_head(tps), acc));
  }
}

/// Length variables of a declaration: the value type parameters it uses only as a vector length, an
/// erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
[[nodiscard]] AlVal xar_t12_len_tparams(auto form, auto tps) {
  if (al_is_null(tps)) {
    return nullptr;
  } else {
    const auto [lens, others] = xar_t12_scan_loop(xar_t12_sig_forms(form), AlMap{}, AlMap{});
    return xar_t12_pick_len_tps(tps, lens, others, nullptr);
  }
}

/// Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
/// its length while no target declares `N` as a generic parameter.
// local
[[nodiscard]] AlVal xar_t12_tpset_lens_loop(auto lens, auto m) {
  if (al_is_null(lens)) {
    return m;
  } else {
    return xar_t12_tpset_lens_loop(
      al_tail(lens),
      al_if(al_has(m, al_head(lens)), [&]() { return m; }, [&]() { return al_put(m, al_head(lens), al_head(lens)); })
    );
  }
}

/// Scoped type-parameter set extended with a declaration's erased length variables.
[[nodiscard]] AlVal xar_t12_tpset_with_lens(auto tpset, auto lens) {
  if (al_is_null(lens)) {
    return tpset;
  } else {
    return xar_t12_tpset_lens_loop(
      lens,
      al_if(al_is_null(tpset), [&]() { return AlMap{}; }, [&]() { return tpset; })
    );
  }
}

/// Atomic bases a refinement may constrain: the primitive types that take no type arguments.
[[nodiscard]] bool xar_t12_atomic_base_p(std::string nm) {
  return (al_equal(nm, "i64") ||
    al_equal(nm, "int") ||
    al_equal(nm, "fixnum") ||
    al_equal(nm, "num") ||
    al_equal(nm, "number") ||
    al_equal(nm, "f64") ||
    al_equal(nm, "float") ||
    al_equal(nm, "bool") ||
    al_equal(nm, "boolean") ||
    al_equal(nm, "str") ||
    al_equal(nm, "string") ||
    al_equal(nm, "sym") ||
    al_equal(nm, "symbol") ||
    al_equal(nm, "slice") ||
    al_equal(nm, "any") ||
    al_equal(nm, "val"));
}

/// A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
/// refinement alias.
[[nodiscard]] bool xar_t12_refine_base_ok_p(std::string nm, auto stbl, auto mod_ctx) {
  return (xar_t12_atomic_base_p(nm) || al_truthy(xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx)));
}

/// Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
/// length of `(vec T N)` and from a parameterized constructor's type arguments.
// local
[[nodiscard]] bool xar_t12_all_pairs_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) && al_is_pair(al_head(xs))) {
    return xar_t12_all_pairs_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
/// symbol binder, and pair predicates over it read as an implicit conjunction.
[[nodiscard]] bool xar_t12_refine_p(auto ty, auto stbl, auto mod_ctx) {
  return (al_is_pair(ty) &&
    al_truthy(xar_proper_list_p(ty)) &&
    (xar_proper_list_len(ty) >= int64_t{3}) &&
    al_is_sym(al_head(ty)) &&
    (!al_is_null(al_head(ty))) &&
    (!(al_eq(al_head(ty), true))) &&
    al_is_sym(al_head(al_tail(ty))) &&
    (!al_is_null(al_head(al_tail(ty)))) &&
    (!(al_eq(al_head(al_tail(ty)), true))) &&
    xar_t12_all_pairs_p(al_tail(al_tail(ty))) &&
    xar_t12_refine_base_ok_p(al_string_downcase(al_str(al_head(ty))), stbl, mod_ctx));
}

/// Base type a refinement constrains, the type every target actually represents.
[[nodiscard]] AlVal xar_t12_refine_base(auto ty) {
  return al_head(ty);
}

/// Print one predicate back in Alien spelling, so each target's refinement note reads identically and
/// needs no target expression renderer.
[[nodiscard]] std::string xar_t12_sexp_str(auto x) {
  if (al_is_null(x)) {
    return "nil";
  } else if (al_eq(x, true)) {
    return "t";
  } else if (al_is_str(x)) {
    return xar_escape_str(x);
  } else if (al_is_sym(x)) {
    return al_str(x);
  } else if (al_is_pair(x)) {
    return al_cat("(", xar_t12_sexp_items(x, nullptr), ")");
  } else {
    return al_str(x);
  }
}

/// Print the elements of a (possibly dotted) predicate list separated by single spaces.
[[nodiscard]] AlVal xar_t12_sexp_items(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_string_join(al_reverse(acc), " ");
  } else if (al_is_pair(xs)) {
    return xar_t12_sexp_items(al_tail(xs), al_cons(xar_t12_sexp_str(al_head(xs)), acc));
  } else {
    return al_string_join(al_reverse(al_cons(al_cat(". ", xar_t12_sexp_str(xs)), acc)), " ");
  }
}

/// Join a refinement's predicates with commas, the implicit conjunction spelled out.
// local
[[nodiscard]] AlVal xar_t12_preds_join(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_string_join(al_reverse(acc), ", ");
  } else {
    return xar_t12_preds_join(al_tail(xs), al_cons(xar_t12_sexp_str(al_head(xs)), acc));
  }
}

/// Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
/// form its syntax allows.
[[nodiscard]] std::string xar_t12_refine_note(auto ty) {
  return al_cat("refine ", al_str(al_head(al_tail(ty))), ": ", xar_t12_preds_join(al_tail(al_tail(ty)), nullptr));
}

/// Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
/// TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
/// which a nested block comment would close) and Erlang (which has no block comment at all).
[[nodiscard]] std::string xar_t12_refine_decorate(std::string base, std::string note, std::string lang) {
  if (al_equal(lang, "py")) {
    return al_cat("Annotated[", base, ", ", xar_escape_str(note), "]");
  } else if (al_equal(lang, "js") || al_equal(lang, "erl")) {
    return base;
  } else {
    return al_cat(base, " /* ", xar_cpp_sanitize_comment(note, true), " */");
  }
}

/// Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
/// the target's own literal union, anything else keeps the existing member-by-member spelling.
[[nodiscard]] std::string xar_t12_or_str(auto args, std::string lang, auto kw, auto env, auto stbl) {
  const auto mems = xar_flatten_or_args(args);
  const auto sn = xar_t12_sym_union_names(mems);
  if (!al_is_null(sn)) {
    return xar_t12_sym_union_str(sn, lang);
  } else {
    const auto ts = xar_dedup_strs(xar_render_type_list_in(mems, lang, kw, env, stbl, nullptr));
    if (al_is_null(ts)) {
      return xar_render_type_in(al_sym("any"), lang, kw, env, stbl);
    } else if (al_is_null(al_tail(ts))) {
      return al_head(ts);
    } else if (al_equal(lang, "py")) {
      return al_string_join(ts, " | ");
    } else if (al_equal(lang, "js")) {
      return al_cat("(", al_string_join(ts, " | "), ")");
    } else if (al_equal(lang, "ts")) {
      return al_string_join(ts, " | ");
    } else {
      return al_cat("AlienVal<(", al_string_join(ts, ", "), ")>");
    }
  }
}

/// Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
/// type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
[[nodiscard]] std::string xar_t12_case_fallback(std::string lang) {
  if (al_equal(lang, "rust")) {
    return "unreachable!(\"non-exhaustive case\")";
  } else {
    return xar_lit_nil(lang);
  }
}

/// Record which typing names a Python view must import for one annotation: `Literal` for a singleton
/// symbol union, `Annotated` for a refinement.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_ty_flags(auto ty, auto stbl, auto mod_ctx, auto has_sym, auto has_ref) {
  if (xar_t12_sym_lit_p(ty)) {
    return std::make_tuple(true, has_ref);
  } else if (xar_t12_refine_p(ty, stbl, mod_ctx)) {
    return std::make_tuple(has_sym, true);
  } else if (al_is_pair(ty) && al_truthy(xar_proper_list_p(ty))) {
    return xar_t12_ty_flags_list(al_tail(ty), stbl, mod_ctx, has_sym, has_ref);
  } else {
    return std::make_tuple(has_sym, has_ref);
  }
}

/// Fold the typing-import scan across a type expression's arguments.
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_ty_flags_list(auto tys, auto stbl, auto mod_ctx, auto has_sym, auto has_ref) {
  if (!al_is_pair(tys)) {
    return std::make_tuple(has_sym, has_ref);
  } else {
    const auto [s1, r1] = xar_t12_ty_flags(al_head(tys), stbl, mod_ctx, has_sym, has_ref);
    return xar_t12_ty_flags_list(al_tail(tys), stbl, mod_ctx, s1, r1);
  }
}

/// Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
/// the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
// local
[[nodiscard]] AlVal xar_t12_decl_tys(auto f, auto acc) {
  const auto hn = al_string_downcase(al_str(al_head(f)));
  if (al_equal(hn, "def") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "defun-local")) {
    return xar_t12_item_tys(xar_t12_sig_forms(f), acc);
  } else if (al_equal(hn, "struct") || al_equal(hn, "defstruct")) {
    if (al_is_pair(al_tail(al_tail(f)))) {
      return xar_t12_item_tys(al_tail(al_tail(f)), acc);
    } else {
      return acc;
    }
  } else if (al_equal(hn, "data")) {
    return xar_t12_variant_tys(al_tail(al_tail(f)), acc);
  } else if (al_equal(hn, "lambda") || al_equal(hn, "bind")) {
    if (al_is_pair(al_tail(f))) {
      return xar_t12_item_tys(al_list(al_head(al_tail(f))), acc);
    } else {
      return acc;
    }
  } else if (al_equal(hn, "type")) {
    if (al_is_pair(al_tail(f)) && al_is_pair(al_tail(al_tail(f)))) {
      return al_cons(al_head(al_tail(al_tail(f))), acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/// Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
/// field lists while leaving a bare `(x)` or untyped binder alone.
[[nodiscard]] AlVal xar_t12_item_tys(auto items, auto acc) {
  if (!al_is_pair(items)) {
    return acc;
  } else if (al_is_pair(al_head(items)) && al_truthy(xar_proper_list_p(al_head(items)))) {
    return xar_t12_item_tys(al_tail(items), xar_t12_item_tys(al_head(items), acc));
  } else if (al_is_pair(al_head(items)) && al_is_sym(al_head(al_head(items)))) {
    return xar_t12_item_tys(al_tail(items), acc);
  } else {
    return xar_t12_item_tys(al_tail(items), al_cons(al_head(items), acc));
  }
}

/// Harvest every `data` variant's field types.
[[nodiscard]] AlVal xar_t12_variant_tys(auto vars, auto acc) {
  if (!al_is_pair(vars)) {
    return acc;
  } else {
    return xar_t12_variant_tys(
      al_tail(vars),
      al_if((al_is_pair(al_head(vars)) && al_is_pair(al_tail(al_head(vars)))), [&]() { return xar_t12_item_tys(al_tail(al_head(vars)), acc); }, [&]() { return acc; })
    );
  }
}

/// Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
/// exactly when a singleton union or a refinement needs the name.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t12_flags_loop(auto stk, auto stbl, auto has_sym, auto has_ref) {
  if (!al_is_pair(stk)) {
    return std::make_tuple(has_sym, has_ref);
  } else {
    const auto f = al_head(stk);
    const auto rem = al_tail(stk);
    if (!al_is_pair(f)) {
      return xar_t12_flags_loop(rem, stbl, has_sym, has_ref);
    } else {
      const auto tys = al_if((al_is_sym(al_head(f)) && (!al_is_null(al_head(f))) && (!(al_eq(al_head(f), true)))), [&]() { return xar_t12_decl_tys(f, nullptr); }, [&]() { return nullptr; });
      const auto [s1, r1] = xar_t12_ty_flags_list(tys, stbl, AlMap{}, has_sym, has_ref);
      return xar_t12_flags_loop(xar_push_list_rev(f, rem), stbl, s1, r1);
    }
  }
}

/// Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
/// Wave-T12 shapes whose Python spelling needs a `typing` import.
[[nodiscard]] AlVal xar_t12_prescan_flags(auto forms, auto stbl) {
  const auto [has_sym, has_ref] = xar_t12_flags_loop(al_list(forms), stbl, nullptr, nullptr);
  const auto s1 = al_if(al_truthy(has_sym), [&]() { return al_put(stbl, "__has_sym_lit", true); }, [&]() { return stbl; });
  if (al_truthy(has_ref)) {
    return al_put(s1, "__has_refine", true);
  } else {
    return s1;
  }
}

/// True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`.
[[nodiscard]] bool xar_t15_kstem_coll_p(auto fields, std::string klow, std::string kstem, auto kw) {
  if (!al_is_pair(fields)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto k2 = al_str(al_head(al_head(fields)));
    return ((!(al_equal(al_string_downcase(k2), klow))) &&
      al_equal(xar_pascal_ident(al_sub(k2, int64_t{1}, al_len(k2)), kw), kstem));
  }())) {
    return true;
  } else {
    return xar_t15_kstem_coll_p(al_tail(fields), klow, kstem, kw);
  }
}

/// Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings.
[[nodiscard]] AlVal xar_t15_match_pat_st(auto pat, auto st) {
  if (al_is_sym(pat) && (!al_is_null(pat)) && (!(al_eq(pat, true)))) {
    const auto low = al_string_downcase(al_str(pat));
    if (al_equal(low, "_") || al_equal(low, "else")) {
      return st;
    } else {
      return xar_t15_var(st, pat, nullptr);
    }
  } else if (al_is_pair(pat) && al_is_sym(al_head(pat)) && (!al_is_null(al_head(pat)))) {
    const auto sig = xar_t15_find(
      al_get(st, "registry"),
      "sig/",
      al_head(pat),
      al_get(st, "scope"),
      al_get(st, "imports")
    );
    return xar_t15_match_pat_fields(
      al_tail(pat),
      al_if(al_truthy(sig), [&]() { return al_head(al_tail(sig)); }, [&]() { return nullptr; }),
      st
    );
  } else {
    return st;
  }
}

/// Bind constructor pattern field variables to their variant field types (or nil when untyped/nested).
// local
[[nodiscard]] AlVal xar_t15_match_pat_fields(auto ps, auto ftys, auto st) {
  if (!al_is_pair(ps)) {
    return st;
  } else {
    const auto p = al_head(ps);
    const auto ft = al_if(al_is_pair(ftys), [&]() { return al_head(ftys); }, [&]() { return nullptr; });
    return xar_t15_match_pat_fields(
      al_tail(ps),
      al_if(al_is_pair(ftys), [&]() { return al_tail(ftys); }, [&]() { return nullptr; }),
      [&]() -> AlVal {
        if (al_is_sym(p) &&
          (!al_is_null(p)) &&
          (!(al_eq(p, true))) &&
          (!(al_equal(al_string_downcase(al_str(p)), "_")))) {
          return xar_t15_var(st, p, ft);
        } else {
          return xar_t15_match_pat_st(p, st);
        }
      }()
    );
  }
}

