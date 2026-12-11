// [Alien pure view (cpp) | 24 fns, 0 structs | 3 effectful]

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
template <typename T> inline bool al_is_map(const T& x) {
  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);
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
template <typename T> inline double al_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);
  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;
  else { (void)x; return 0.0; }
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
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }
inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }
inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }
template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {
  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {
    using E = typename C::value_type;
    const int64_t k = al_int(idx);
    if (k >= 0 && k < static_cast<int64_t>(c.size())) {
      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));
      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));
      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);
    }
  } else { (void)idx; (void)v; }
  return c;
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
inline AlVal al_values() { return {}; }
template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }

/// Classifies a dereferenced value into one of the six supported vector families, or nil otherwise.
// local
[[nodiscard]] std::optional<AlSym> xaire_vecx_fam(AlVal v) {
  if (al_is_vec(v)) {
    return al_sym("vec");
  } else if (al_is_vec(v)) {
    return al_sym("i64");
  } else if (al_is_vec(v)) {
    return al_sym("f64");
  } else if (al_is_vec(v)) {
    return al_sym("f32");
  } else if (al_is_vec(v)) {
    return al_sym("i32");
  } else if (al_is_vec(v)) {
    return al_sym("u8");
  } else {
    return std::nullopt;
  }
}

/// Returns the element count of a classified vector value.
// local
[[nodiscard]] int64_t xaire_vecx_len(AlSym fam, AlVal v) {
  const auto xar_case_k = fam;
  if (al_equal(xar_case_k, al_sym("vec"))) {
    return al_len(v);
  } else if (al_equal(xar_case_k, al_sym("i64"))) {
    return al_len(v);
  } else if (al_equal(xar_case_k, al_sym("f64"))) {
    return al_len(v);
  } else if (al_equal(xar_case_k, al_sym("f32"))) {
    return al_len(v);
  } else if (al_equal(xar_case_k, al_sym("i32"))) {
    return al_len(v);
  } else {
    return al_len(v);
  }
}

/// Returns the runtime maximum element count enforced for a vector family.
// local
[[nodiscard]] int64_t xaire_vecx_max(AlSym fam) {
  const auto xar_case_k = fam;
  if (al_equal(xar_case_k, al_sym("vec")) || al_equal(xar_case_k, al_sym("i64")) || al_equal(xar_case_k, al_sym("f64"))) {
    return int64_t{33554432};
  } else if (al_equal(xar_case_k, al_sym("f32")) || al_equal(xar_case_k, al_sym("i32"))) {
    return int64_t{134217724};
  } else {
    return int64_t{268435456};
  }
}

/// Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors.
// local
[[nodiscard]] std::string xaire_vecx_type_name(AlVal v, XaaeMemMap mem) {
  const auto vn = xaire_virtual_type_name(v, mem);
  if (!al_is_null(vn)) {
    return vn;
  } else if (al_is_null(v)) {
    return "nil";
  } else if (al_eq(v, true)) {
    return "bool";
  } else if (al_is_sym(v)) {
    return "symbol";
  } else if (al_is_str(v)) {
    return "string";
  } else if (al_is_vec(v)) {
    return "vec";
  } else if (al_is_vec(v)) {
    return "i64-vec";
  } else if (al_is_vec(v)) {
    return "f64-vec";
  } else if (al_is_vec(v)) {
    return "f32-vec";
  } else if (al_is_vec(v)) {
    return "i32-vec";
  } else if (al_is_vec(v)) {
    return "u8-vec";
  } else if (al_is_map(v)) {
    return "map";
  } else if (al_is_pair(v)) {
    return "pair";
  } else if (al_truthy(slicep(v))) {
    return "slice";
  } else if (al_is_pid(v)) {
    return "pid";
  } else if (al_truthy(functionp(v))) {
    return "function";
  } else {
    return "object";
  }
}

/// Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !vec, -> !vec
[[nodiscard]] std::vector<AlVal> xaire_vecx_copy_vec(std::vector<AlVal> dst, std::vector<AlVal> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_vec(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xaire_vecx_copy_i64(std::vector<int64_t> dst, std::vector<int64_t> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_i64(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f64-vec, -> !f64-vec
[[nodiscard]] std::vector<double> xaire_vecx_copy_f64(std::vector<double> dst, std::vector<double> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_f64(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f32-vec, -> !f32-vec
[[nodiscard]] std::vector<float> xaire_vecx_copy_f32(std::vector<float> dst, std::vector<float> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_f32(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i32-vec, -> !i32-vec
[[nodiscard]] std::vector<int32_t> xaire_vecx_copy_i32(std::vector<int32_t> dst, std::vector<int32_t> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_i32(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !u8-vec, -> !u8-vec
[[nodiscard]] std::vector<uint8_t> xaire_vecx_copy_u8(std::vector<uint8_t> dst, std::vector<uint8_t> src, int64_t s_off, int64_t d_off, int64_t cnt) {
  if (cnt <= int64_t{0}) {
    return dst;
  } else {
    return xaire_vecx_copy_u8(
      al_vec_set(dst, d_off, al_vec_ref(src, s_off)),
      src,
      al_fx_add(s_off, int64_t{1}),
      al_fx_add(d_off, int64_t{1}),
      al_fx_sub(cnt, int64_t{1})
    );
  }
}

/// Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`.
// local
[[nodiscard]] AlVal xaire_vecx_append_fam(AlSym fam, AlVal a, AlVal b, int64_t na, int64_t nb) {
  const auto tot = al_fx_add(na, nb);
  const auto xar_case_k = fam;
  if (al_equal(xar_case_k, al_sym("vec"))) {
    return xaire_vecx_copy_vec(
      xaire_vecx_copy_vec(al_vec_make(tot, nullptr), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  } else if (al_equal(xar_case_k, al_sym("i64"))) {
    return xaire_vecx_copy_i64(
      xaire_vecx_copy_i64(al_i64_vec_make(tot, int64_t{0}), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  } else if (al_equal(xar_case_k, al_sym("f64"))) {
    return xaire_vecx_copy_f64(
      xaire_vecx_copy_f64(al_f64_vec_make(tot, 0.0), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  } else if (al_equal(xar_case_k, al_sym("f32"))) {
    return xaire_vecx_copy_f32(
      xaire_vecx_copy_f32(al_f32_vec_make(tot, 0.0), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  } else if (al_equal(xar_case_k, al_sym("i32"))) {
    return xaire_vecx_copy_i32(
      xaire_vecx_copy_i32(al_i32_vec_make(tot, int64_t{0}), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  } else {
    return xaire_vecx_copy_u8(
      xaire_vecx_copy_u8(al_u8_vec_make(tot, int64_t{0}), a, int64_t{0}, int64_t{0}, na),
      b,
      int64_t{0},
      na,
      nb
    );
  }
}

/// Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`.
// local
[[nodiscard]] AlVal xaire_vecx_push_fam(AlSym fam, AlVal v, int64_t n, AlVal x) {
  const auto tot = al_fx_add(n, int64_t{1});
  const auto xar_case_k = fam;
  if (al_equal(xar_case_k, al_sym("vec"))) {
    return al_vec_set(xaire_vecx_copy_vec(al_vec_make(tot, nullptr), v, int64_t{0}, int64_t{0}, n), n, x);
  } else if (al_equal(xar_case_k, al_sym("i64"))) {
    return al_vec_set(xaire_vecx_copy_i64(al_i64_vec_make(tot, int64_t{0}), v, int64_t{0}, int64_t{0}, n), n, x);
  } else if (al_equal(xar_case_k, al_sym("f64"))) {
    return al_vec_set(xaire_vecx_copy_f64(al_f64_vec_make(tot, 0.0), v, int64_t{0}, int64_t{0}, n), n, x);
  } else if (al_equal(xar_case_k, al_sym("f32"))) {
    return al_vec_set(xaire_vecx_copy_f32(al_f32_vec_make(tot, 0.0), v, int64_t{0}, int64_t{0}, n), n, x);
  } else if (al_equal(xar_case_k, al_sym("i32"))) {
    return al_vec_set(xaire_vecx_copy_i32(al_i32_vec_make(tot, int64_t{0}), v, int64_t{0}, int64_t{0}, n), n, x);
  } else {
    return al_vec_set(xaire_vecx_copy_u8(al_u8_vec_make(tot, int64_t{0}), v, int64_t{0}, int64_t{0}, n), n, x);
  }
}

/// Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`.
// local
[[nodiscard]] AlVal xaire_vecx_sub_fam(AlSym fam, AlVal v, int64_t lo, int64_t cnt) {
  const auto xar_case_k = fam;
  if (al_equal(xar_case_k, al_sym("vec"))) {
    return xaire_vecx_copy_vec(al_vec_make(cnt, nullptr), v, lo, int64_t{0}, cnt);
  } else if (al_equal(xar_case_k, al_sym("i64"))) {
    return xaire_vecx_copy_i64(al_i64_vec_make(cnt, int64_t{0}), v, lo, int64_t{0}, cnt);
  } else if (al_equal(xar_case_k, al_sym("f64"))) {
    return xaire_vecx_copy_f64(al_f64_vec_make(cnt, 0.0), v, lo, int64_t{0}, cnt);
  } else if (al_equal(xar_case_k, al_sym("f32"))) {
    return xaire_vecx_copy_f32(al_f32_vec_make(cnt, 0.0), v, lo, int64_t{0}, cnt);
  } else if (al_equal(xar_case_k, al_sym("i32"))) {
    return xaire_vecx_copy_i32(al_i32_vec_make(cnt, int64_t{0}), v, lo, int64_t{0}, cnt);
  } else {
    return xaire_vecx_copy_u8(al_u8_vec_make(cnt, int64_t{0}), v, lo, int64_t{0}, cnt);
  }
}

/// Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xaire_vecx_chk_elem(AlSym fam, AlVal raw_x, XaaeGenSet dgen, XaaeIntMap agen, XaaeMemMap mem) {
  if (al_eq(fam, al_sym("vec"))) {
    return std::make_tuple(true, raw_x);
  } else {
    return xaire_ok_star_(
      (x(xaire_packed_deref(raw_x, dgen, agen, mem)))(),
      [&]() -> AlVal {
        const auto xar_case_k = fam;
        if (al_equal(xar_case_k, al_sym("i64"))) {
          if ((!al_truthy(xaire_raw_p(x))) &&
            al_is_int(x) &&
            (!al_is_f64(x)) &&
            (x >= int64_t{-9223372036854775807LL-1}) &&
            (x <= int64_t{9223372036854775807LL})) {
            return al_values(true, x);
          } else {
            return xaire_trap("type", "Expected integer");
          }
        } else if (al_equal(xar_case_k, al_sym("f64"))) {
          if ((!al_truthy(xaire_raw_p(x))) && (al_is_f64(x) || al_is_int(x))) {
            return al_values(true, x);
          } else {
            return xaire_trap("type", al_cat("expected an f64 value, got ", xaire_vecx_type_name(x, mem)));
          }
        } else if (al_equal(xar_case_k, al_sym("f32"))) {
          if ((!al_truthy(xaire_raw_p(x))) && (al_is_f64(x) || al_is_int(x))) {
            return al_values(true, x);
          } else {
            return xaire_trap("type", "Expected integer");
          }
        } else if (al_equal(xar_case_k, al_sym("i32"))) {
          if (al_truthy(xaire_raw_p(x)) || (!al_is_int(x)) || al_is_f64(x)) {
            return xaire_trap("type", "Expected integer");
          } else if ((x < int64_t{-2147483648}) || (x > int64_t{2147483647})) {
            return xaire_trap("type", "i32 element out of range (expected -2147483648..2147483647)");
          } else {
            return al_values(true, x);
          }
        } else {
          if (al_truthy(xaire_raw_p(x)) || (!al_is_int(x)) || al_is_f64(x)) {
            return xaire_trap("type", "Expected integer");
          } else if ((x < int64_t{0}) || (x > int64_t{255})) {
            return xaire_trap("type", "u8 element out of range (expected 0..255)");
          } else {
            return al_values(true, x);
          }
        }
      }()
    );
  }
}

/// Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise.
// local
[[nodiscard]] AlVal xaire_vecx_req_fx(AlVal v, XaaeGenSet dgen, XaaeIntMap agen, XaaeMemMap mem) {
  return xaire_ok_star_(
    (dv(xaire_packed_deref(v, dgen, agen, mem)))(),
    al_if(((!al_truthy(xaire_raw_p(dv))) && (!al_is_f64(dv)) && al_truthy(xaire_fixnum_p(dv))), [&]() { return al_values(true, dv); }, [&]() { return xaire_trap("type", "Runtime type error"); })
  );
}

/// Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying.
// local
[[nodiscard]] AlVal xaire_rt_vecx_append(XaaeAnyList vals, [[maybe_unused]] XaaeState st) {
  return xaire_with_rt_ctx(
    xaire_req_arity(
      int64_t{2},
      "rt_b_vecx_append",
      vals,
      xaire_ok_star_(
        (a(xaire_packed_deref(al_nth(int64_t{0}, vals), dgen, agen, mem)))(),
        [&]() -> AlVal {
          const auto fa = xaire_vecx_fam(a);
          if (al_is_null(fa)) {
            return xaire_trap("type", "Runtime type error");
          } else {
            return xaire_ok_star_(
              (b(xaire_packed_deref(al_nth(int64_t{1}, vals), dgen, agen, mem)))(),
              [&]() -> AlVal {
                const auto fb = xaire_vecx_fam(b);
                if (!(al_eq(fa, fb))) {
                  return xaire_trap("type", "Runtime type error");
                } else {
                  const auto na = xaire_vecx_len((*fa), a);
                  const auto nb = xaire_vecx_len((*fa), b);
                  if ((na + nb) > xaire_vecx_max((*fa))) {
                    return xaire_trap("bounds", "Index out of bounds");
                  } else {
                    return al_values(true, al_list(xaire_wrap_arena(xaire_vecx_append_fam((*fa), a, b, na, nb), astk)));
                  }
                }
              }()
            );
          }
        }()
      )
    )
  );
}

/// Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying.
// local
[[nodiscard]] AlVal xaire_rt_vecx_push(XaaeAnyList vals, [[maybe_unused]] XaaeState st) {
  return xaire_with_rt_ctx(
    xaire_req_arity(
      int64_t{2},
      "rt_b_vecx_push",
      vals,
      xaire_ok_star_(
        (v(xaire_packed_deref(al_nth(int64_t{0}, vals), dgen, agen, mem)))(),
        [&]() -> AlVal {
          const auto fam = xaire_vecx_fam(v);
          if (al_is_null(fam)) {
            return xaire_trap("type", "Runtime type error");
          } else {
            return xaire_ok_star_(
              (x(xaire_vecx_chk_elem((*fam), al_nth(int64_t{1}, vals), dgen, agen, mem)))(),
              [&]() -> AlVal {
                const auto n = xaire_vecx_len((*fam), v);
                if ((n + int64_t{1}) > xaire_vecx_max((*fam))) {
                  return xaire_trap("bounds", "Index out of bounds");
                } else {
                  return al_values(true, al_list(xaire_wrap_arena(xaire_vecx_push_fam((*fam), v, n, x), astk)));
                }
              }()
            );
          }
        }()
      )
    )
  );
}

/// Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying.
// local
[[nodiscard]] AlVal xaire_rt_vecx_sub(XaaeAnyList vals, [[maybe_unused]] XaaeState st) {
  return xaire_with_rt_ctx(
    xaire_req_arity(
      int64_t{3},
      "rt_b_vecx_sub",
      vals,
      xaire_ok_star_(
        (v(xaire_packed_deref(al_nth(int64_t{0}, vals), dgen, agen, mem)))(),
        [&]() -> AlVal {
          const auto fam = xaire_vecx_fam(v);
          if (al_is_null(fam)) {
            return xaire_trap("type", "Runtime type error");
          } else {
            return xaire_ok_star_(
              (lo(xaire_vecx_req_fx(al_nth(int64_t{1}, vals), dgen, agen, mem)))(hi(xaire_vecx_req_fx(al_nth(int64_t{2}, vals), dgen, agen, mem))),
              [&]() -> AlVal {
                const auto n = xaire_vecx_len((*fam), v);
                if ((lo < int64_t{0}) || (hi < lo) || (hi > n)) {
                  return xaire_trap("bounds", "Index out of bounds");
                } else {
                  return al_values(true, al_list(xaire_wrap_arena(xaire_vecx_sub_fam((*fam), v, lo, al_fx_sub(hi, lo)), astk)));
                }
              }()
            );
          }
        }()
      )
    )
  );
}

/// Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing.
// local
[[nodiscard]] AlVal xaire_rt_vecx_take_drop(bool is_take, std::string rname, XaaeAnyList vals, [[maybe_unused]] XaaeState st) {
  return xaire_with_rt_ctx(
    xaire_req_arity(
      int64_t{2},
      rname,
      vals,
      xaire_ok_star_(
        (v(xaire_packed_deref(al_nth(int64_t{0}, vals), dgen, agen, mem)))(),
        [&]() -> AlVal {
          const auto fam = xaire_vecx_fam(v);
          if (al_is_null(fam)) {
            return xaire_trap("type", "Runtime type error");
          } else {
            return xaire_ok_star_(
              (k(xaire_vecx_req_fx(al_nth(int64_t{1}, vals), dgen, agen, mem)))(),
              [&]() -> AlVal {
                const auto n = xaire_vecx_len((*fam), v);
                if ((k < int64_t{0}) || (k > n)) {
                  return xaire_trap("bounds", "Index out of bounds");
                } else {
                  const auto lo = al_if(is_take, [&]() { return int64_t{0}; }, [&]() { return k; });
                  const auto cnt = al_if(is_take, [&]() { return k; }, [&]() { return al_fx_sub(n, k); });
                  return al_values(true, al_list(xaire_wrap_arena(xaire_vecx_sub_fam((*fam), v, lo, cnt), astk)));
                }
              }()
            );
          }
        }()
      )
    )
  );
}

/// Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len).
// local
[[nodiscard]] AlVal xaire_rt_vecx_tail(XaaeAnyList vals, [[maybe_unused]] XaaeState st) {
  return xaire_with_rt_ctx(
    xaire_req_arity(
      int64_t{1},
      "rt_b_vecx_tail",
      vals,
      xaire_ok_star_(
        (v(xaire_packed_deref(al_nth(int64_t{0}, vals), dgen, agen, mem)))(),
        [&]() -> AlVal {
          const auto fam = xaire_vecx_fam(v);
          if (al_is_null(fam)) {
            return xaire_trap("type", "Runtime type error");
          } else {
            const auto n = xaire_vecx_len((*fam), v);
            if (n < int64_t{1}) {
              return xaire_trap("bounds", "Index out of bounds");
            } else {
              return al_values(true, al_list(
                xaire_wrap_arena(
                  xaire_vecx_sub_fam((*fam), v, int64_t{1}, al_fx_sub(n, int64_t{1})),
                  astk
                )
              ));
            }
          }
        }()
      )
    )
  );
}

/// Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls.
[[nodiscard]] AlVal xaire_rt_vecx(std::string rname, XaaeAnyList vals, XaaeState st) {
  const auto xar_case_k = rname;
  if (al_equal(xar_case_k, "rt_b_vecx_append")) {
    return xaire_rt_vecx_append(vals, st);
  } else if (al_equal(xar_case_k, "rt_b_vecx_push")) {
    return xaire_rt_vecx_push(vals, st);
  } else if (al_equal(xar_case_k, "rt_b_vecx_sub")) {
    return xaire_rt_vecx_sub(vals, st);
  } else if (al_equal(xar_case_k, "rt_b_vecx_take")) {
    return xaire_rt_vecx_take_drop(true, rname, vals, st);
  } else if (al_equal(xar_case_k, "rt_b_vecx_drop")) {
    return xaire_rt_vecx_take_drop(false, rname, vals, st);
  } else if (al_equal(xar_case_k, "rt_b_vecx_tail")) {
    return xaire_rt_vecx_tail(vals, st);
  } else {
    return xaire_trap("user", al_cat("unknown runtime routine: ", rname));
  }
}

/// Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures.
// local
// effects: (!io !try)
[[nodiscard]] XaaeStList xaire_tests_20a_values(XaaeStList acc) {
  const auto m_vec = "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))";
  const auto m_packed_ok = "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))";
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xaire_st_check(
    "65a.t21c_vecx_vec_ops_and_fresh",
    m_vec,
    "xa_main",
    nullptr,
    int64_t{20000},
    nullptr,
    al_sym("done"),
    "#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
    _x_th_1
  );
  return xaire_st_check(
    "65b.t21c_vecx_packed_six_families",
    m_packed_ok,
    "xa_main",
    nullptr,
    int64_t{20000},
    nullptr,
    al_sym("done"),
    "#(20 2.0 2.0 20 10 255)",
    _x_th_2
  );
}

/// Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels.
// local
// effects: (!io !try)
[[nodiscard]] XaaeStList xaire_tests_20b_signed64_and_errors(XaaeStList acc) {
  const auto m_s64 = "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))";
  const auto m_prec = "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))";
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xaire_st_check(
    "65c.t21c_vecx_signed64_exact",
    m_s64,
    "xa_main",
    nullptr,
    int64_t{20000},
    nullptr,
    al_sym("done"),
    "#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
    _x_th_1
  );
  return xaire_st_check(
    "65d.t21c_vecx_error_precedence",
    m_prec,
    "xa_main",
    nullptr,
    int64_t{30000},
    nullptr,
    al_sym("done"),
    "#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
    _x_th_2
  );
}

/// Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20).
// effects: (!io !try)
[[nodiscard]] XaaeStList xaire_tests_20_t21(XaaeStList acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xaire_tests_20a_values(_x_th_1);
  return xaire_tests_20b_signed64_and_errors(_x_th_2);
}

