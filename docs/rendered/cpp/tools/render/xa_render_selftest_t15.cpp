// [Alien pure view (cpp) | 36 fns, 0 structs | 18 effectful]
// effects: sys-exec=7

#include <any>
#include <concepts>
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
template <typename R, typename T> inline R al_narrow(T&& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);
  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }
  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {
    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};
    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
  } else if constexpr (requires { x.template try_as<R>(); }) {
    if (const auto* p = x.template try_as<R>()) return *p;
    if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
    else return R{};
  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&
                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&
                     requires { x.begin(); x.end(); x.size(); }) {
    R out;
    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());
    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));
    return out;
  } else { (void)x; return R{}; }
}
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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }

/// Render Alien source to one target, returning the rendered text or empty string on parse error.
// local
[[nodiscard]] std::string xar_t15_test_render(std::string src, std::string lang) {
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return "";
  } else {
    const auto forms = al_tail(pres);
    if (al_equal(lang, "compact-src")) {
      return xar_st_m_rcmp_src(src, forms, AlMap{});
    } else if (al_equal(lang, "compact-ast")) {
      return xar_st_m_rcmp(forms, "", AlMap{});
    } else {
      return xar_st_m_rs(src, forms, lang, nullptr);
    }
  }
}

/// Render Alien source inside `xa-try` so diagnostic tests can assert fail-closed error messages.
// local
// effects: !try
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t15_test_try_render(std::string src, std::string lang) {
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return std::make_tuple(nullptr, al_tail(pres));
  } else {
    const auto forms = al_tail(pres);
    const auto tr = al_try([=]() -> AlVal {
      if (al_equal(lang, "compact")) {
        return xar_st_m_rcmp_src(src, forms, AlMap{});
      } else {
        return xar_st_m_rs(src, forms, lang, nullptr);
      }
    });
    if (al_is_vec(tr) && al_eq(al_at_c<0>(tr), al_sym("ok"))) {
      return std::make_tuple(true, al_str(al_at_c<1>(tr)));
    } else {
      return std::make_tuple(nullptr, al_str(al_if(al_is_vec(tr), [&]() { return al_at_c<1>(tr); }, [&]() { return tr; })));
    }
  }
}

/// Check that every needle substring appears in `hay`.
// local
[[nodiscard]] bool xar_t15_test_has_list(std::string hay, auto needles) {
  if (al_is_null(needles)) {
    return true;
  } else if (al_truthy(xar_str_contains_p(hay, al_head(needles)))) {
    return xar_t15_test_has_list(hay, al_tail(needles));
  } else {
    return false;
  }
}

/// Confirm that internal Wave-T15 resolution markers never leak into target code.
// local
[[nodiscard]] bool xar_t15_test_no_markers_p(std::string out) {
  return ((al_len(out) > int64_t{0}) &&
    al_truthy(xar_st_m_has_none(out, "__xar_t15_call", "__xar_t15_generic")));
}

/// Type-check rendered TypeScript with `tsc --noEmit --strict` when installed, else emit `[SKIP]`.
// local
// effects: (!io !fs !exec)
[[nodiscard]] std::tuple<AlVal, AlVal> xar_t15_test_check_tsc(auto td, std::string stem, std::string ts) {
  const auto tsc = xar_which_cached("tsc", td);
  if (al_equal(tsc, "")) {
    (void)(xar_skip("tsc", al_cat(stem, " tsc --noEmit --strict"), al_cat(td, "/x")));
    return std::make_tuple(true, "SKIPPED");
  } else {
    const auto tp = xar_path_join(td, al_cat(stem, "_strict.ts"));
    [[maybe_unused]] const auto _w = al_write_file(tp, ts);
    const auto r = al_sys_exec(al_list(tsc, "--noEmit", "--strict", "--target", "ES2022", "--module", "ES2022", tp), "");
    const auto err = xar_trim(al_cat(al_nth(int64_t{1}, r), " ", al_nth(int64_t{2}, r)));
    (void)(xar_safe_unlink(tp));
    if (al_head(r) == int64_t{0}) {
      return std::make_tuple(true, "");
    } else {
      (void)(al_print(al_cat("  ", stem, " tsc: ", err)));
      return std::make_tuple(nullptr, err);
    }
  }
}

/// Compile and execute a rendered Rust file with an optional prelude and `main` tail under `rustc`.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_run_rust(auto td, std::string stem, std::string hdr, std::string rs, std::string tail, std::string want) {
  const auto rc = xar_which_cached("rustc", td);
  if (al_equal(rc, "")) {
    (void)(xar_skip("rustc", al_cat(stem, " rust run"), al_cat(td, "/x")));
    return true;
  } else {
    const auto src = xar_path_join(td, al_cat(stem, ".rs"));
    const auto exe = xar_path_join(td, al_cat(stem, "_bin"));
    const auto full = al_cat(al_if((al_len(hdr) > int64_t{0}), [&]() { return al_cat(hdr, "\n"); }, [&]() { return ""; }), rs, "\n", tail, "\n");
    [[maybe_unused]] const auto _w = al_write_file(src, full);
    const auto cr = al_sys_exec(al_list(rc, "--edition=2021", "-o", exe, src), "");
    (void)(xar_safe_unlink(src));
    if (!(al_head(cr) == int64_t{0})) {
      (void)(al_print(al_cat("  ", stem, " rustc: ", xar_trim(al_nth(int64_t{2}, cr)))));
      return false;
    } else {
      const auto rr = al_sys_exec(al_list(exe), "");
      (void)(xar_safe_unlink(exe));
      return ((al_head(rr) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(rr))), want));
    }
  }
}

/// Build, vet, and execute a rendered Go view alongside a separate `main` driver file in an offline module.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_run_go(auto td, std::string tag, std::string go_src, std::string driver_body, std::string want) {
  const auto gob = xar_which_cached("go", al_cat(td, "/x"));
  if (al_equal(gob, "")) {
    (void)(xar_skip("go", al_cat(tag, " go build+run"), al_cat(td, "/x")));
    return true;
  } else {
    const auto dir = xar_path_join(td, al_cat(tag, "_go"));
    [[maybe_unused]] const auto _mk = al_sys_mkdir(dir);
    const auto pkg_line = "package alien\n";
    const auto pos = al_string_find(go_src, pkg_line, int64_t{0});
    const auto view = al_if((pos >= int64_t{0}), [&]() { return al_cat(al_sub(go_src, int64_t{0}, pos), "package main\n", al_sub(go_src, al_fx_add(pos, al_len(pkg_line)), al_len(go_src))); }, [&]() { return go_src; });
    const auto drv = al_cat("package main\nimport \"fmt\"\nfunc main() {\n", driver_body, "\n}\n");
    [[maybe_unused]] const auto _m = al_write_file(xar_path_join(dir, "go.mod"), al_cat("module ", tag, "\n\ngo 1.21\n"));
    [[maybe_unused]] const auto _v = al_write_file(xar_path_join(dir, "view.go"), view);
    [[maybe_unused]] const auto _d = al_write_file(xar_path_join(dir, "driver_main.go"), drv);
    const auto sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" vet ./... && \"$1\" build -o run_bin ./... && ./run_bin";
    const auto r = al_sys_exec(al_list("/bin/sh", "-c", sh, "_", gob, dir), "");
    (void)(al_sys_exec(al_list("/bin/rm", "-rf", "--", dir), ""));
    if ((al_head(r) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(r))), want)) {
      return true;
    } else {
      (void)(al_print(al_cat("  ", tag, " go run: rc=", al_str(al_head(r)), " out=", xar_trim(al_head(al_tail(r))), " err=", xar_trim(al_nth(int64_t{2}, r)))));
      return false;
    }
  }
}

/// Run optional `swiftc -parse` syntax validation, emitting `[SKIP]` when `swiftc` is absent.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_swift_tool(auto td, std::string stem, std::string code) {
  const auto swb = xar_which_cached("swiftc", td);
  if (al_equal(swb, "")) {
    (void)(xar_skip("swiftc", al_cat(stem, " swift syntax check"), al_cat(td, "/x")));
    return true;
  } else {
    const auto p = xar_path_join(td, al_cat(stem, ".swift"));
    [[maybe_unused]] const auto _w = al_write_file(p, code);
    const auto r = al_sys_exec(al_list(swb, "-parse", p), "");
    (void)(xar_safe_unlink(p));
    return (al_head(r) == int64_t{0});
  }
}

/// Run optional `kotlinc` syntax validation, emitting `[SKIP]` when `kotlinc` is absent.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_kotlin_tool(auto td, std::string stem, std::string code) {
  const auto ktb = xar_which_cached("kotlinc", td);
  if (al_equal(ktb, "")) {
    (void)(xar_skip("kotlinc", al_cat(stem, " kotlin syntax check"), al_cat(td, "/x")));
    return true;
  } else {
    const auto p = xar_path_join(td, al_cat(stem, ".kt"));
    const auto jar = xar_path_join(td, al_cat(stem, ".jar"));
    [[maybe_unused]] const auto _w = al_write_file(p, code);
    const auto r = al_sys_exec(al_list(ktb, p, "-d", jar), "");
    (void)(xar_safe_unlink(p));
    (void)(xar_safe_unlink(jar));
    return (al_head(r) == int64_t{0});
  }
}

/// Verify Swift and Kotlin delimiter balance, determinism, target needles, clean markers, and optional compilers.
// local
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_t15_test_check_sk(auto td, std::string stem, std::string src, auto sw_needles, auto kt_needles) {
  const auto sw1 = xar_t15_test_render(src, "swift");
  const auto sw2 = xar_t15_test_render(src, "swift");
  const auto kt1 = xar_t15_test_render(src, "kotlin");
  const auto kt2 = xar_t15_test_render(src, "kotlin");
  const auto sw_det = al_equal(sw1, sw2);
  const auto kt_det = al_equal(kt1, kt2);
  const auto sw_bal = xar_st_sk_balanced_p(sw1);
  const auto kt_bal = xar_st_sk_balanced_p(kt1);
  const auto sw_txt = (xar_t15_test_no_markers_p(sw1) && xar_t15_test_has_list(sw1, sw_needles));
  const auto kt_txt = (xar_t15_test_no_markers_p(kt1) && xar_t15_test_has_list(kt1, kt_needles));
  const auto sw_tool = xar_t15_test_swift_tool(td, stem, sw1);
  const auto kt_tool = xar_t15_test_kotlin_tool(td, stem, kt1);
  const auto ok = al_and(
    sw_det,
    [&]() -> AlVal {
      return al_and(
        kt_det,
        [&]() -> AlVal {
          return al_and(
            sw_bal,
            [&]() -> AlVal {
              return al_and(
                kt_bal,
                [&]() -> AlVal {
                  return al_and(
                    sw_txt,
                    [&]() -> AlVal {
                      return al_and(
                        kt_txt,
                        [&]() -> AlVal {
                          return al_and(sw_tool, [&]() -> AlVal { return kt_tool; });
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
  return std::vector<AlVal>{
    ok,
    al_cat(" sk:", xar_st_m_flags(
      "sw-d"(sw_det),
      "sw-b"(sw_bal),
      "sw-t"(sw_txt),
      "sw-c"(sw_tool),
      "kt-d"(kt_det),
      "kt-b"(kt_bal),
      "kt-t"(kt_txt),
      "kt-c"(kt_tool)
    )),
  };
}

/// Verify both source-preserving and AST compact views preserve Wave-T15 forms and re-parse cleanly.
// local
[[nodiscard]] bool xar_t15_test_check_compact(std::string src, auto src_needles, auto ast_needles) {
  const auto cs = xar_t15_test_render(src, "compact-src");
  const auto ca = xar_t15_test_render(src, "compact-ast");
  const auto ps = xar_parse_lisp(cs);
  const auto pa = xar_parse_lisp(ca);
  return ((!al_is_null(al_head(ps))) &&
    (!al_is_null(al_head(pa))) &&
    xar_t15_test_has_list(cs, src_needles) &&
    xar_t15_test_has_list(ca, ast_needles));
}

/// Core two-result Convert fixture with three concrete impls (including def-) and return-only resolution contexts.
// local
[[nodiscard]] std::string xar_t15_test_conv_src() {
  return al_cat("(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 f64)\n", "  (def convert ((x i64)) -> f64 (if (= x 42) 42.5 1.5)))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(def conv-str ((n i64)) -> str (convert n))\n", "(def conv-f64 ((n i64)) -> f64 (convert n))\n", "(def conv-bool ((n i64)) -> bool (convert n))\n", "(def conv-let ((n i64)) -> str (let (((s str) (convert n))) s))\n", "(def recv-str ((x str)) -> str x)\n", "(def conv-arg ((n i64)) -> str (recv-str (convert n)))\n", "(def conv-lam () -> (fn (i64) str) (lambda ((x i64)) -> str (convert x)))\n", "(def conv-bind ((n i64)) -> str\n", "  (bind ((s str) (b bool)) (values (convert n) (convert n))\n", "    (if b s (str \"no\"))))\n");
}

/// Check multi-parameter Convert rendering idioms and marker erasure across the 7 compiled/interpreted targets.
// local
[[nodiscard]] bool xar_t15_test_conv_text_ok(std::string py, std::string js, std::string ts, std::string rs, std::string go, std::string erl, std::string cpp) {
  return (xar_t15_test_no_markers_p(py) &&
    xar_t15_test_no_markers_p(js) &&
    xar_t15_test_no_markers_p(ts) &&
    xar_t15_test_no_markers_p(rs) &&
    xar_t15_test_no_markers_p(go) &&
    xar_t15_test_no_markers_p(erl) &&
    xar_t15_test_no_markers_p(cpp) &&
    al_truthy(xar_has_all(py, "Protocol", "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) &&
    al_truthy(xar_has_all(js, "Convert_i64_str", "Convert_i64_f64", "Convert_i64_bool")) &&
    al_truthy(xar_has_all(
      ts,
      "interface Convert",
      "Convert_i64_str",
      "Convert_i64_f64",
      "Convert_i64_bool"
    )) &&
    al_truthy(xar_has_all(
      rs,
      "pub trait Convert",
      "impl Convert<String> for i64",
      "impl Convert<f64> for i64",
      "impl Convert<bool> for i64"
    )) &&
    al_truthy(xar_has_all(go, "type Convert[", "interface")) &&
    al_truthy(xar_has_all(erl, "convert_i64_str", "convert_i64_f64", "convert_i64_bool")) &&
    al_truthy(xar_has_all(
      cpp,
      "struct Convert",
      "template <>",
      "Convert<int64_t, std::string>",
      "Convert<int64_t, double>",
      "Convert<int64_t, bool>"
    )));
}

/// Build the Rust main driver exercising all Convert impls and return-only call sites.
// local
[[nodiscard]] std::string xar_t15_test_conv_rs_tail() {
  return al_cat("fn main() {\n", "    let b1 = if conv_bool(42) { 1 } else { 0 };\n", "    let b0 = if conv_bool(7) { 1 } else { 0 };\n", "    println!(\"{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}\",\n", "        conv_str(42), conv_str(7), conv_f64(42), conv_f64(7), b1, b0,\n", "        conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7));\n", "}\n");
}

/// Build the Go driver body exercising all Convert impls and return-only call sites.
// local
[[nodiscard]] std::string xar_t15_test_conv_go_body() {
  return al_cat("b2i := func(b bool) int { if b { return 1 }; return 0 }\n", "fmt.Printf(\"%s|%s|%.1f|%.1f|%d|%d|%s|%s|%s|%s|%s\\n\",\n", "  convStr(42), convStr(7), convF64(42), convF64(7), b2i(convBool(42)), b2i(convBool(7)),\n", "  convLet(42), convArg(42), convLam()(42), convBind(42), convBind(7))");
}

/// Build the C++20 main driver exercising all Convert impls and return-only call sites.
// local
[[nodiscard]] std::string xar_t15_test_conv_cpp_tail() {
  return al_cat("#include <iostream>\n", "int main() {\n", "  std::cout << conv_str(42) << \"|\" << conv_str(7) << \"|\" << conv_f64(42) << \"|\" << conv_f64(7)\n", "            << \"|\" << (conv_bool(42) ? 1 : 0) << \"|\" << (conv_bool(7) ? 1 : 0)\n", "            << \"|\" << conv_let(42) << \"|\" << conv_arg(42) << \"|\" << conv_lam()(42)\n", "            << \"|\" << conv_bind(42) << \"|\" << conv_bind(7) << \"\\n\";\n", "  return 0;\n", "}\n");
}

/// Self-test: two-result Convert (i64 -> str, f64, bool) across all 10 targets with live execution.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_conv_run(auto td) {
  const auto src = xar_t15_test_conv_src();
  const auto want = "42|other|42.5|1.5|1|0|42|42|42|42|no";
  const auto py = xar_t15_test_render(src, "py");
  const auto js = xar_t15_test_render(src, "js");
  const auto ts = xar_t15_test_render(src, "ts");
  const auto rs = xar_t15_test_render(src, "rust");
  const auto go = xar_t15_test_render(src, "go");
  const auto erl = xar_t15_test_render(src, "erl");
  const auto cpp = xar_t15_test_render(src, "cpp");
  const auto py_drv = "print('|'.join([conv_str(42), conv_str(7), str(conv_f64(42)), str(conv_f64(7)), str(1 if conv_bool(42) else 0), str(1 if conv_bool(7) else 0), conv_let(42), conv_arg(42), conv_lam()(42), conv_bind(42), conv_bind(7)]))";
  const auto js_drv = "console.log([convStr(42n), convStr(7n), String(convF64(42n)), String(convF64(7n)), convBool(42n)?'1':'0', convBool(7n)?'1':'0', convLet(42n), convArg(42n), convLam()(42n), convBind(42n), convBind(7n)].join('|'));";
  const auto erl_expr = "{alien_mod:conv_str(42), alien_mod:conv_str(7), alien_mod:conv_f64(42), alien_mod:conv_f64(7), alien_mod:conv_bool(42), alien_mod:conv_bool(7), alien_mod:conv_let(42), alien_mod:conv_arg(42), (alien_mod:conv_lam())(42), alien_mod:conv_bind(42), alien_mod:conv_bind(7)}";
  const auto ok_py = xar_st_run_py(td, "t15-conv-py", py, py_drv, want);
  const auto ok_js = xar_st_run_js(td, "t15-conv-js", js, js_drv, want);
  const auto ok_ts = xar_st_run_ts(td, "t15_conv_ts", ts, js_drv, want);
  const auto ok_rs = xar_t15_test_run_rust(td, "t15_conv_rs", "", rs, xar_t15_test_conv_rs_tail(), want);
  const auto ok_go = xar_t15_test_run_go(td, "t15conv", go, xar_t15_test_conv_go_body(), want);
  const auto ok_erl = xar_st_run_erl(
    td,
    "t15-conv-erl",
    erl,
    erl_expr,
    "{\"42\",\"other\",42.5,1.5,true,false,\"42\",\"42\",\"42\",\"42\",\"no\"}"
  );
  const auto ok_cpp = xar_st_run_cpp_one(td, "t15_conv_cpp", cpp, xar_t15_test_conv_cpp_tail(), want);
  const auto txt = xar_t15_test_conv_text_ok(py, js, ts, rs, go, erl, cpp);
  const auto sk = xar_t15_test_check_sk(
    td,
    "t15_conv",
    src,
    al_list("protocol Convert", "associatedtype", "Convert_i64_str"),
    al_list("interface Convert", "ConvertI64Str")
  );
  const auto cmp = xar_t15_test_check_compact(
    src,
    al_list(
      "(trait (Convert a b)",
      "(impl (Convert i64 str)",
      "(impl (Convert i64 f64)",
      "(impl (Convert i64 bool)",
      "(def- convert"
    ),
    al_list(
      "(trait (convert a b)",
      "(impl (convert i64 str)",
      "(impl (convert i64 f64)",
      "(impl (convert i64 bool)"
    )
  );
  const auto [ok_tsc, tsc_err] = xar_t15_test_check_tsc(td, "t15_conv", ts);
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_tsc,
                [&]() -> AlVal {
                  return al_and(
                    ok_rs,
                    [&]() -> AlVal {
                      return al_and(
                        ok_go,
                        [&]() -> AlVal {
                          return al_and(
                            ok_erl,
                            [&]() -> AlVal {
                              return al_and(
                                ok_cpp,
                                [&]() -> AlVal {
                                  return al_and(
                                    txt,
                                    [&]() -> AlVal {
                                      return al_and(al_at_c<0>(sk), [&]() -> AlVal { return cmp; });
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
  return al_truthy(xar_st_report(
    "t15-two-result-convert",
    ok,
    [&]() -> AlVal {
      if (al_truthy(ok)) {
        return "two-result Convert (i64->str/f64/bool, return/let/arg/lambda/bind) across all 10 targets + live py/js/ts/rust/go/erl/cpp ok";
      } else {
        return al_cat(xar_st_m_flags(
          "py"(ok_py),
          "js"(ok_js),
          "ts"(ok_ts),
          "rs"(ok_rs),
          "go"(ok_go),
          "erl"(ok_erl),
          "cpp"(ok_cpp),
          "txt"(txt),
          "cmp"(cmp)
        ), " tsc=", xar_okstr(ok_tsc, tsc_err), al_at_c<1>(sk));
      }
    }()
  ));
}

/// Associated-type Seq/Elem fixture with two concrete impls, :where projection, and equality constraint.
// local
[[nodiscard]] std::string xar_t15_test_seq_src() {
  return al_cat("(trait (Seq c)\n", "  (:type Elem)\n", "  (seq-head ((xs c) (d Elem)) -> Elem)\n", "  (seq-len ((xs c)) -> i64))\n", "(impl (Seq str)\n", "  (:type Elem i64)\n", "  (def seq-head ((xs str) (d i64)) -> i64 (if (equal xs \"\") d (int (len xs))))\n", "  (def seq-len ((xs str)) -> i64 (int (len xs))))\n", "(impl (Seq i64)\n", "  (:type Elem str)\n", "  (def seq-head ((xs i64) (d str)) -> str (if (= xs 0) d (str \"nz\")))\n", "  (def seq-len ((xs i64)) -> i64 xs))\n", "(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)\n", "  (seq-head xs d))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64\n", "  (+ (seq-head xs 0) (seq-len xs)))\n", "(def use-str-head () -> i64 (seq-head \"abc\" 9))\n", "(def use-empty-head () -> i64 (seq-head \"\" 9))\n", "(def use-i64-head () -> str (seq-head 5 (str \"z\")))\n", "(def use-first-or () -> i64 (first-or \"abcd\" 0))\n", "(def use-sum-seq () -> i64 (sum-seq \"abc\"))\n");
}

/// Check associated-type Seq/Elem rendering idioms and marker erasure across the 7 core code targets.
// local
[[nodiscard]] bool xar_t15_test_seq_text_ok(std::string py, std::string js, std::string ts, std::string rs, std::string go, std::string erl, std::string cpp) {
  return (xar_t15_test_no_markers_p(py) &&
    xar_t15_test_no_markers_p(js) &&
    xar_t15_test_no_markers_p(ts) &&
    xar_t15_test_no_markers_p(rs) &&
    xar_t15_test_no_markers_p(go) &&
    xar_t15_test_no_markers_p(erl) &&
    xar_t15_test_no_markers_p(cpp) &&
    al_truthy(xar_has_all(py, "Seq", "Elem", "Seq_str", "Seq_i64")) &&
    al_truthy(xar_has_all(js, "Seq_str", "Seq_i64")) &&
    al_truthy(xar_has_all(ts, "interface Seq", "Seq_str", "Seq_i64")) &&
    al_truthy(xar_has_all(
      rs,
      "pub trait Seq",
      "type Elem;",
      "type Elem = i64;",
      "type Elem = String;",
      "<C as Seq>::Elem"
    )) &&
    al_truthy(xar_has_all(go, "type Seq[", "interface")) &&
    al_truthy(xar_has_all(erl, "seq_head_str", "seq_head_i64", "Elem")) &&
    al_truthy(xar_has_all(cpp, "struct Seq", "using Elem = int64_t;", "using Elem = std::string;")));
}

/// Self-test: associated types Seq/Elem and :where constraints across all 10 targets with live execution.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_seq_run(auto td) {
  const auto src = xar_t15_test_seq_src();
  const auto want = "3|9|nz|4|6";
  const auto py = xar_t15_test_render(src, "py");
  const auto js = xar_t15_test_render(src, "js");
  const auto ts = xar_t15_test_render(src, "ts");
  const auto rs = xar_t15_test_render(src, "rust");
  const auto go = xar_t15_test_render(src, "go");
  const auto erl = xar_t15_test_render(src, "erl");
  const auto cpp = xar_t15_test_render(src, "cpp");
  const auto py_drv = "print('|'.join([str(use_str_head()), str(use_empty_head()), use_i64_head(), str(use_first_or()), str(use_sum_seq())]))";
  const auto js_drv = "console.log([String(useStrHead()), String(useEmptyHead()), useI64Head(), String(useFirstOr()), String(useSumSeq())].join('|'));";
  const auto rs_tail = "fn main() { println!(\"{}|{}|{}|{}|{}\", use_str_head(), use_empty_head(), use_i64_head(), use_first_or(), use_sum_seq()); }";
  const auto go_body = "fmt.Printf(\"%d|%d|%s|%d|%d\\n\", useStrHead(), useEmptyHead(), useI64Head(), useFirstOr(), useSumSeq())";
  const auto cpp_tail = "#include <iostream>\nint main() { std::cout << use_str_head() << \"|\" << use_empty_head() << \"|\" << use_i64_head() << \"|\" << use_first_or() << \"|\" << use_sum_seq() << \"\\n\"; return 0; }";
  const auto erl_expr = "{alien_mod:use_str_head(), alien_mod:use_empty_head(), alien_mod:use_i64_head(), alien_mod:use_first_or(), alien_mod:use_sum_seq()}";
  const auto ok_py = xar_st_run_py(td, "t15-seq-py", py, py_drv, want);
  const auto ok_js = xar_st_run_js(td, "t15-seq-js", js, js_drv, want);
  const auto ok_ts = xar_st_run_ts(td, "t15_seq_ts", ts, js_drv, want);
  const auto ok_rs = xar_t15_test_run_rust(td, "t15_seq_rs", "", rs, rs_tail, want);
  const auto ok_go = xar_t15_test_run_go(td, "t15seq", go, go_body, want);
  const auto ok_erl = xar_st_run_erl(td, "t15-seq-erl", erl, erl_expr, "{3,9,\"nz\",4,6}");
  const auto ok_cpp = xar_st_run_cpp_one(td, "t15_seq_cpp", cpp, cpp_tail, want);
  const auto txt = xar_t15_test_seq_text_ok(py, js, ts, rs, go, erl, cpp);
  const auto sk = xar_t15_test_check_sk(
    td,
    "t15_seq",
    src,
    al_list("protocol Seq", "associatedtype Elem", "Seq_str"),
    al_list("interface Seq", "SeqStr")
  );
  const auto cmp = xar_t15_test_check_compact(
    src,
    al_list(
      "(trait (Seq c)",
      "(:type Elem)",
      "(:type Elem i64)",
      "(:type Elem str)",
      ":where (Seq c)",
      "(= (Elem c) i64)",
      "(Elem c)"
    ),
    al_list(
      "(trait (seq c)",
      "(:type elem)",
      "(:type elem i64)",
      "(:type elem str)",
      ":where (seq c)",
      "(= (elem c) i64)"
    )
  );
  const auto [ok_tsc, tsc_err] = xar_t15_test_check_tsc(td, "t15_seq", ts);
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_tsc,
                [&]() -> AlVal {
                  return al_and(
                    ok_rs,
                    [&]() -> AlVal {
                      return al_and(
                        ok_go,
                        [&]() -> AlVal {
                          return al_and(
                            ok_erl,
                            [&]() -> AlVal {
                              return al_and(
                                ok_cpp,
                                [&]() -> AlVal {
                                  return al_and(
                                    txt,
                                    [&]() -> AlVal {
                                      return al_and(al_at_c<0>(sk), [&]() -> AlVal { return cmp; });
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
  return al_truthy(xar_st_report(
    "t15-assoc-seq-where",
    ok,
    [&]() -> AlVal {
      if (al_truthy(ok)) {
        return "associated Seq/Elem + :where + equality constraint across all 10 targets + live py/js/ts/rust/go/erl/cpp ok";
      } else {
        return al_cat(xar_st_m_flags(
          "py"(ok_py),
          "js"(ok_js),
          "ts"(ok_ts),
          "rs"(ok_rs),
          "go"(ok_go),
          "erl"(ok_erl),
          "cpp"(ok_cpp),
          "txt"(txt),
          "cmp"(cmp)
        ), " tsc=", xar_okstr(ok_tsc, tsc_err), al_at_c<1>(sk));
      }
    }()
  ));
}

/// Parameterized multi-parameter impl and constructor expected-type fixture kept separate for attribution.
// local
[[nodiscard]] std::string xar_t15_test_param_src() {
  return al_cat("(trait (Show a)\n", "  (shw ((v a)) -> str))\n", "(impl (Show i64)\n", "  (def shw ((v i64)) -> str (if (= v 1) (str \"1\") (str \"n\"))))\n", "(impl (Show str)\n", "  (def shw ((v str)) -> str v))\n", "(trait (Convert a b)\n", "  (convert ((x a)) -> b))\n", "(impl (Convert i64 str)\n", "  (def convert ((x i64)) -> str (if (= x 42) (str \"42\") (str \"other\"))))\n", "(impl (Convert i64 bool)\n", "  (def- convert ((x i64)) -> bool (= x 42)))\n", "(impl ((a Show) (b Show)) (Convert (pair a b) str)\n", "  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat \",\" (shw (cdr x))))))\n", "(def (to-str a :where (Convert a str)) ((x a)) -> str (convert x))\n", "(def (to-bool a :where (Convert a bool)) ((x a)) -> bool (convert x))\n", "(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b) (cons x (convert x)))\n", "(def conv-ctor () -> (pair i64 bool) (cons 1 (convert 42)))\n", "(def use-pair-bool () -> (pair i64 bool) (to-pair 42))\n", "(def use-to-str () -> str (to-str 42))\n", "(def use-to-bool () -> bool (to-bool 42))\n");
}

/// Self-test: parameterized (Convert (pair a b) str), :where generic, and cons expected-type across 10 targets.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_param_run(auto td) {
  const auto src = xar_t15_test_param_src();
  const auto py = xar_t15_test_render(src, "py");
  const auto js = xar_t15_test_render(src, "js");
  const auto ts = xar_t15_test_render(src, "ts");
  const auto rs = xar_t15_test_render(src, "rust");
  const auto go = xar_t15_test_render(src, "go");
  const auto erl = xar_t15_test_render(src, "erl");
  const auto cpp = xar_t15_test_render(src, "cpp");
  const auto no_m = (xar_t15_test_no_markers_p(py) &&
    xar_t15_test_no_markers_p(js) &&
    xar_t15_test_no_markers_p(ts) &&
    xar_t15_test_no_markers_p(rs) &&
    xar_t15_test_no_markers_p(go) &&
    xar_t15_test_no_markers_p(erl) &&
    xar_t15_test_no_markers_p(cpp));
  const auto ok_py = xar_st_run_py(td, "t15-param-py", py, "print(use_to_str())", "42");
  const auto ok_js = xar_st_run_js(td, "t15-param-js", js, "console.log(useToStr());", "42");
  const auto ok_ts = xar_st_run_ts(td, "t15_param_ts", ts, "console.log(useToStr());", "42");
  const auto ok_erl_live = xar_st_run_erl(
    td,
    "t15-param-erl",
    erl,
    "{alien_mod:use_to_str(),alien_mod:use_to_bool(),alien_mod:use_pair_bool()}",
    "{\"42\",true,[42|true]}"
  );
  const auto ok_rs = xar_t15_test_run_rust(
    td,
    "t15_param_rs",
    "",
    rs,
    "fn main() { println!(\"{}|{}\", use_to_str(), <(i64, String) as Convert<String>>::convert((1, String::from(\"b\")))); }\n",
    "42|1,b"
  );
  const auto sk = xar_t15_test_check_sk(
    td,
    "t15_param",
    src,
    al_list("protocol Convert", "Convert_i64_str"),
    al_list("interface Convert", "ConvertI64Str")
  );
  const auto cmp = xar_t15_test_check_compact(
    src,
    al_list(
      "(impl ((a Show) (b Show)) (Convert (pair a b) str)",
      ":where (Convert a str)",
      "(cons 1 (convert 42))"
    ),
    al_list("(impl ((a show) (b show)) (convert (pair a b) str)", ":where (convert a str)")
  );
  return al_truthy(xar_st_m_with_val(
    td,
    (go_ok(go_err, "t15_param.go", go, "go"))(erl_ok(erl_err, "alien_mod.erl", erl, "erl"), cpp_ok(cpp_err, "t15_param.cpp", cpp, "cpp")),
    [&]() -> AlVal {
      const auto ok = al_and(
        no_m,
        [&]() -> AlVal {
          return al_and(
            ok_py,
            [&]() -> AlVal {
              return al_and(
                ok_js,
                [&]() -> AlVal {
                  return al_and(
                    ok_ts,
                    [&]() -> AlVal {
                      return al_and(
                        ok_rs,
                        [&]() -> AlVal {
                          return al_and(
                            ok_erl_live,
                            [&]() -> AlVal {
                              return al_and(
                                go_ok,
                                [&]() -> AlVal {
                                  return al_and(
                                    erl_ok,
                                    [&]() -> AlVal {
                                      return al_and(
                                        cpp_ok,
                                        [&]() -> AlVal {
                                          return al_and(al_at_c<0>(sk), [&]() -> AlVal { return cmp; });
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
      return xar_st_report(
        "t15-param-impl-ctor",
        ok,
        [&]() -> AlVal {
          if (al_truthy(ok)) {
            return "parameterized Convert (pair a b) str, :where generic, and cons want across all 10 targets + live py/js/ts/rust/erl ok";
          } else {
            return al_cat(xar_st_m_flags(
              "nom"(no_m),
              "py"(ok_py),
              "js"(ok_js),
              "ts"(ok_ts),
              "rs"(ok_rs),
              "erl-live"(ok_erl_live),
              "cmp"(cmp)
            ), " ", xar_st_m_okstrs("go"(go_ok, go_err), "erl"(erl_ok, erl_err), "cpp"(cpp_ok, cpp_err)), al_at_c<1>(sk));
          }
        }()
      );
    }()
  ));
}

/// Full typed structural record fixture exercising unsorted keys, optional absent, present nil, open numeric key, and !record.
// local
[[nodiscard]] std::string xar_t15_test_rec_src() {
  return al_cat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> str (get c ':host))\n", "(def read-opt-timeout ((c Cfg)) -> (? i64) (get c ':timeout))\n", "(def read-opt-note ((c Cfg)) -> (? str) (get c ':note))\n", "(def read-timeout-or ((c Cfg)) -> i64 (get-or c ':timeout 5000))\n", "(def read-tls-or ((c Cfg)) -> (? bool) (get-or c ':tls t))\n", "(def read-note-or ((c Cfg)) -> (? str) (get-or c ':note \"fb\"))\n", "(def open-host ((m (record (:host str) &open))) -> str (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> str (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> str (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n");
}

/// Go and C++20 live-executable record fixture using universal map returns compatible with heterogeneous AlMap/map[any]any.
// local
[[nodiscard]] std::string xar_t15_test_rec_native_src() {
  return al_cat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def mk-absent () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls nil))\n", "(def mk-present () -> Cfg (map ':host \"127.0.0.1\" ':port 8080 ':tls t ':timeout 250 ':note nil))\n", "(def read-host ((c Cfg)) -> any (get c ':host))\n", "(def opt-timeout-nil-p ((c Cfg)) -> i64 (if (null (get c ':timeout)) 1 0))\n", "(def opt-note-nil-p ((c Cfg)) -> i64 (if (null (get c ':note)) 1 0))\n", "(def read-timeout-or ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def tls-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':tls t)) 1 0))\n", "(def note-or-nil-p ((c Cfg)) -> i64 (if (null (get-or c ':note \"fb\")) 1 0))\n", "(def open-host ((m (record (:host str) &open))) -> any (get m ':host))\n", "(def (row-host r) ((m (record (:host str) &open r))) -> any (get m ':host))\n", "(def mk-open () -> (record (:host str) &open) (map ':host \"srv\" 99 \"extra\"))\n", "(def read-open-num ((m (record (:host str) &open))) -> any (get m 99))\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n", "(def uniq-host ((c (!record (:host str) (:port i64)))) -> any (get c ':host))\n", "(def mk-uniq () -> (!record (:host str) (:port i64)) (map ':host \"u\" ':port 9000))\n");
}

/// Rust live-executable record signature fixture checking closed, open, row-polymorphic, and !record types.
// local
[[nodiscard]] std::string xar_t15_test_rec_rs_src() {
  return al_cat("(type Cfg (record (:port i64) (:host str) (:tls (? bool)) (:timeout :opt i64) (:note :opt (? str))))\n", "(def keep-cfg ((c Cfg)) -> Cfg c)\n", "(def keep-open ((m (record (:host str) &open))) -> (record (:host str) &open) m)\n", "(def (keep-row r) ((m (record (:host str) &open r))) -> (record (:host str) &open r) m)\n", "(def keep-uniq ((c (!record (:host str) (:port i64)))) -> (!record (:host str) (:port i64)) c)\n");
}

/// Check canonical record type spellings and annotations across the 7 core code targets.
// local
[[nodiscard]] bool xar_t15_test_rec_text_ok(std::string py, std::string js, std::string ts, std::string rs, std::string go, std::string erl, std::string cpp) {
  return (xar_t15_test_no_markers_p(py) &&
    xar_t15_test_no_markers_p(js) &&
    xar_t15_test_no_markers_p(ts) &&
    xar_t15_test_no_markers_p(rs) &&
    xar_t15_test_no_markers_p(go) &&
    xar_t15_test_no_markers_p(erl) &&
    xar_t15_test_no_markers_p(cpp) &&
    al_truthy(xar_has_all(
      py,
      "Annotated[dict[_AlSym, Any], \"record :host",
      ":timeout",
      "Annotated[dict[Any, Any], \"record :host",
      "open",
      "@unique"
    )) &&
    al_truthy(xar_has_all(js, "Map<symbol, *>", "@unique")) &&
    al_truthy(xar_has_all(
      ts,
      "AlRecord<{ \":host\": string; \":note\"?: string | null; \":port\": bigint; \":timeout\"?: bigint | null; \":tls\": boolean | null }>",
      "ReadonlyMap<unknown, unknown>",
      "/** @unique */"
    )) &&
    al_truthy(xar_has_all(
      rs,
      "HashMap<Val, Val> /* record {:host: String",
      "/* record {:host: String} open */"
    )) &&
    al_truthy(xar_has_all(
      go,
      "map[any]any /* record {:host string",
      "/* record {:host string} open */"
    )) &&
    al_truthy(xar_has_all(erl, "#{':host' := string()", "':timeout' => integer()", "_ => term()")) &&
    al_truthy(xar_has_all(
      cpp,
      "AlMap /* record {:host: std::string",
      "/* record {:host: std::string} open */"
    )));
}

/// Build the Rust driver exercising closed, open (with numeric key), row-polymorphic, and unique records.
// local
[[nodiscard]] std::string xar_t15_test_rec_rs_tail() {
  return al_cat("fn main() {\n", "    let mut c = HashMap::new();\n", "    c.insert(Val::Sym(\":host\"), Val::Str(\"127.0.0.1\"));\n", "    c.insert(Val::Sym(\":port\"), Val::Int(8080));\n", "    c.insert(Val::Sym(\":tls\"), Val::Nil);\n", "    let mut o = HashMap::new();\n", "    o.insert(Val::Sym(\":host\"), Val::Str(\"srv\"));\n", "    o.insert(Val::Int(99), Val::Str(\"extra\"));\n", "    let mut u = HashMap::new();\n", "    u.insert(Val::Sym(\":host\"), Val::Str(\"u\"));\n", "    u.insert(Val::Sym(\":port\"), Val::Int(9000));\n", "    let c2 = keep_cfg(c);\n", "    let o2 = keep_open(o.clone());\n", "    let r2 = keep_row(o);\n", "    let u2 = keep_uniq(u);\n", "    println!(\"{}|{}|{}|{}\", c2.len(), o2.len(), r2.len(), u2.len());\n", "}\n");
}

/// Build the C++20 main driver verifying optional absent, present nil, get-or presence, open numeric key, and !record.
// local
[[nodiscard]] std::string xar_t15_test_rec_cpp_tail() {
  return al_cat("#include <iostream>\n", "int main() {\n", "  auto a = mk_absent();\n", "  auto b = mk_present();\n", "  auto o = mk_open();\n", "  auto u = keep_uniq(mk_uniq());\n", "  std::cout << static_cast<std::string>(read_host(a))\n", "            << \"|\" << opt_timeout_nil_p(a) << \"|\" << opt_note_nil_p(b)\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(a))\n", "            << \"|\" << static_cast<int64_t>(read_timeout_or(b))\n", "            << \"|\" << tls_or_nil_p(a) << \"|\" << note_or_nil_p(b)\n", "            << \"|\" << static_cast<std::string>(open_host(o))\n", "            << \"|\" << static_cast<std::string>(row_host(o))\n", "            << \"|\" << static_cast<std::string>(read_open_num(o))\n", "            << \"|\" << static_cast<std::string>(uniq_host(u)) << \"\\n\";\n", "  return 0;\n", "}\n");
}

/// Run the Python, JS, TS (Node + optional strict tsc), and Erlang live record checks.
// local
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_t15_test_rec_dyn(auto td, std::string py, std::string js, std::string ts, std::string erl) {
  const auto py_drv = al_cat("a = mk_absent(); b = mk_present(); o = mk_open(); u = keep_uniq(mk_uniq())\n", "print('|'.join([read_host(a), str(read_opt_timeout(a) is None), str(read_opt_note(b) is None), ", "str(read_timeout_or(a)), str(read_timeout_or(b)), str(read_tls_or(a) is None), str(read_note_or(b) is None), ", "open_host(o), row_host(o), str(read_open_num(o)), uniq_host(u)]))");
  const auto js_drv = al_cat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) == null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
  const auto ts_drv = al_cat("const a = mkAbsent(), b = mkPresent(), o = mkOpen(), u = keepUniq(mkUniq());\n", "console.log([readHost(a), String(readOptTimeout(a) === null), String(readOptNote(b) === null), ", "String(readTimeoutOr(a)), String(readTimeoutOr(b)), String(readTlsOr(a) === null), String(readNoteOr(b) === null), ", "openHost(o), rowHost(o), String(readOpenNum(o)), uniqHost(u)].join('|'));");
  const auto erl_expr = al_cat("begin A = alien_mod:mk_absent(), B = alien_mod:mk_present(), O = alien_mod:mk_open(), U = alien_mod:keep_uniq(alien_mod:mk_uniq()), ", "{alien_mod:read_host(A), alien_mod:read_opt_timeout(A), alien_mod:read_opt_note(B), ", "alien_mod:read_timeout_or(A), alien_mod:read_timeout_or(B), alien_mod:read_tls_or(A), alien_mod:read_note_or(B), ", "alien_mod:open_host(O), alien_mod:row_host(O), alien_mod:read_open_num(O), alien_mod:uniq_host(U)} end");
  const auto ok_py = xar_st_run_py(
    td,
    "t15-rec-py",
    py,
    py_drv,
    "127.0.0.1|True|True|5000|250|True|True|srv|srv|extra|u"
  );
  const auto ok_js = xar_st_run_js(
    td,
    "t15-rec-js",
    js,
    js_drv,
    "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
  );
  const auto ok_ts = xar_st_run_ts(
    td,
    "t15_rec_ts",
    ts,
    ts_drv,
    "127.0.0.1|true|true|5000|250|true|true|srv|srv|extra|u"
  );
  const auto ok_erl = xar_st_run_erl(
    td,
    "t15-rec-erl",
    erl,
    erl_expr,
    "{\"127.0.0.1\",nil,nil,5000,250,nil,nil,\"srv\",\"srv\",\"extra\",\"u\"}"
  );
  const auto [ok_tsc, tsc_err] = xar_t15_test_check_tsc(td, "t15_rec", ts);
  return std::vector<AlVal>{
    al_and(
      ok_py,
      [&]() -> AlVal {
        return al_and(
          ok_js,
          [&]() -> AlVal {
            return al_and(ok_ts, [&]() -> AlVal { return al_and(ok_tsc, [&]() -> AlVal { return ok_erl; }); });
          }
        );
      }
    ),
    al_cat(xar_st_m_flags("py"(ok_py), "js"(ok_js), "ts"(ok_ts), "erl"(ok_erl)), " tsc=", xar_okstr(ok_tsc, tsc_err)),
  };
}

/// Self-test: structural records (optional absent, present nil, get-or presence, open numeric key, !record) across 10 targets.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_rec_run(auto td) {
  const auto src = xar_t15_test_rec_src();
  const auto nsrc = xar_t15_test_rec_native_src();
  const auto rsrc = xar_t15_test_rec_rs_src();
  const auto py = xar_t15_test_render(src, "py");
  const auto js = xar_t15_test_render(src, "js");
  const auto ts = xar_t15_test_render(src, "ts");
  const auto rs = xar_t15_test_render(src, "rust");
  const auto go = xar_t15_test_render(src, "go");
  const auto erl = xar_t15_test_render(src, "erl");
  const auto cpp = xar_t15_test_render(src, "cpp");
  const auto go_nat = xar_t15_test_render(nsrc, "go");
  const auto cpp_nat = xar_t15_test_render(nsrc, "cpp");
  const auto rs_nat = xar_t15_test_render(rsrc, "rust");
  const auto rs_hdr = "use std::collections::HashMap;\n#[derive(Clone, Debug, PartialEq, Eq, Hash)]\npub enum Val { Sym(&'static str), Int(i64), Str(&'static str), Nil }\n";
  const auto go_body = al_cat("a := mkAbsent(); b := mkPresent(); o := mkOpen(); u := keepUniq(mkUniq())\n", "fmt.Printf(\"%v|%d|%d|%v|%v|%d|%d|%v|%v|%v|%v\\n\", ", "readHost(a), optTimeoutNilP(a), optNoteNilP(b), readTimeoutOr(a), readTimeoutOr(b), ", "tlsOrNilP(a), noteOrNilP(b), openHost(o), rowHost(o), readOpenNum(o), uniqHost(u))");
  const auto dyn = xar_t15_test_rec_dyn(td, py, js, ts, erl);
  const auto ok_go = xar_t15_test_run_go(
    td,
    "t15rec",
    go_nat,
    go_body,
    "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
  );
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t15_rec_cpp",
    cpp_nat,
    xar_t15_test_rec_cpp_tail(),
    "127.0.0.1|1|1|5000|250|1|1|srv|srv|extra|u"
  );
  const auto ok_rs = xar_t15_test_run_rust(
    td,
    "t15_rec_rs",
    rs_hdr,
    rs_nat,
    xar_t15_test_rec_rs_tail(),
    "3|2|2|2"
  );
  const auto txt = xar_t15_test_rec_text_ok(py, js, ts, rs, go, erl, cpp);
  const auto sk = xar_t15_test_check_sk(
    td,
    "t15_rec",
    src,
    al_list("[AnyHashable: Any] /* record", "open", "inout"),
    al_list("Map<Any, Any?> /* record", "open")
  );
  const auto cmp = xar_t15_test_check_compact(
    src,
    al_list(
      "(record (:port i64) (:host str)",
      "(:timeout :opt i64)",
      "(:note :opt (? str))",
      "&open",
      "(!record (:host str) (:port i64))",
      "(get-or c ':timeout 5000)"
    ),
    al_list(
      "(record",
      "(:port i64)",
      "(:host str)",
      "(:timeout :opt i64)",
      "&open",
      "(!record (:host str) (:port i64))"
    )
  );
  const auto ok = al_and(
    al_at_c<0>(dyn),
    [&]() -> AlVal {
      return al_and(
        ok_go,
        [&]() -> AlVal {
          return al_and(
            ok_cpp,
            [&]() -> AlVal {
              return al_and(
                ok_rs,
                [&]() -> AlVal {
                  return al_and(
                    txt,
                    [&]() -> AlVal {
                      return al_and(al_at_c<0>(sk), [&]() -> AlVal { return cmp; });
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
  return al_truthy(xar_st_report(
    "t15-records",
    ok,
    al_if(al_truthy(ok), [&]() { return "records (optional absent/present nil, get-or presence, open numeric key, &open r, !record) across all 10 targets + live py/js/ts/erl/go/cpp/rust ok"; }, [&]() { return al_cat(al_at_c<1>(dyn), xar_st_m_flags("go"(ok_go), "cpp"(ok_cpp), "rs"(ok_rs), "txt"(txt), "cmp"(cmp)), al_at_c<1>(sk)); })
  ));
}

/// Assert that rendering `src` fails closed with an error containing `needle` for every language in `langs`.
// local
// effects: !try
[[nodiscard]] bool xar_t15_test_diag_raises_all(std::string src, auto langs, std::string needle) {
  if (al_is_null(langs)) {
    return true;
  } else {
    const auto [ok, msg] = xar_t15_test_try_render(src, al_head(langs));
    if ((!al_truthy(ok)) && al_truthy(xar_str_contains_p(msg, needle))) {
      return xar_t15_test_diag_raises_all(src, al_tail(langs), needle);
    } else {
      return false;
    }
  }
}

/// Self-test: fail-closed erasure collision, return-only ambiguity, and duplicate record key diagnostics.
// local
// effects: (!io !try)
[[nodiscard]] bool xar_t15_test_diag_run() {
  const auto col_lbl_src = al_cat("(struct foo-bar (x i64))\n", "(struct foo_bar (x i64))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert foo-bar str) (def convert ((x foo-bar)) -> str (str \"a\")))\n", "(impl (Convert foo_bar str) (def convert ((x foo_bar)) -> str (str \"b\")))\n");
  const auto col_nat_src = al_cat("(type AliasI64 i64)\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"a\")))\n", "(impl (Convert AliasI64 str) (def convert ((x AliasI64)) -> str (str \"b\")))\n");
  const auto ambig_src = al_cat("(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 str) (def convert ((x i64)) -> str (str \"42\")))\n", "(impl (Convert i64 f64) (def convert ((x i64)) -> f64 42.5))\n", "(def ambig () (convert 42))\n");
  const auto dup_rec_src = "(def bad-rec ((r (record (:host str) (:host i64)))) -> i64 0)\n";
  const auto all9 = al_list("py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin");
  const auto ok_col_lbl = xar_t15_test_diag_raises_all(
    col_lbl_src,
    al_list("py", "js", "ts", "go", "erl", "swift", "kotlin"),
    "collide after erasure in "
  );
  const auto ok_col_nat = xar_t15_test_diag_raises_all(
    col_nat_src,
    al_list("rust", "cpp"),
    "collide after erasure in "
  );
  const auto ok_ambig = xar_t15_test_diag_raises_all(ambig_src, all9, "needs an explicit witness in ");
  const auto ok_ambig_cmp = [&]() -> AlVal {
    const auto [ok, _o] = xar_t15_test_try_render(ambig_src, "compact");
    return ok;
  }();
  const auto ok_dup = xar_t15_test_diag_raises_all(dup_rec_src, all9, "duplicate record key");
  const auto row_src = "(def (f r) ((x r) (c (record (:host str) &open r))) -> str (get c ':host))";
  const auto ok_row = xar_t15_test_diag_raises_all(row_src, all9, "also occurs as a value type");
  const auto helpers = al_cat("(trait (Dual a b) (m-fast ((x a)) -> b) (m_fast ((x a)) -> b))\n", "(impl (Dual i64 str) (def m-fast ((x i64)) -> str \"dash\") (def m_fast ((x i64)) -> str \"under\"))\n");
  const auto ok_helpers = xar_t15_test_diag_raises_all(helpers, al_list("py"), "collide after erasure in ");
  const auto alias_src = al_cat("(type ResultText str)\n(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 ResultText) (def convert ((x i64)) -> ResultText \"ok\"))\n", "(def use-alias () -> ResultText (convert 1))\n");
  const auto ok_alias = [&]() -> AlVal {
    const auto [pass, _out] = xar_t15_test_try_render(alias_src, "ts");
    return pass;
  }();
  const auto ok = al_and(
    ok_col_lbl,
    [&]() -> AlVal {
      return al_and(
        ok_col_nat,
        [&]() -> AlVal {
          return al_and(
            ok_ambig,
            [&]() -> AlVal {
              return al_and(
                ok_ambig_cmp,
                [&]() -> AlVal {
                  return al_and(
                    ok_dup,
                    [&]() -> AlVal {
                      return al_and(
                        ok_row,
                        [&]() -> AlVal {
                          return al_and(ok_helpers, [&]() -> AlVal { return ok_alias; });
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
  return al_truthy(xar_st_report(
    "t15-diagnostics",
    ok,
    [&]() -> AlVal {
      if (al_truthy(ok)) {
        return "erasure collision (label + native alias), return-only ambiguity (9 targets, compact kept), and duplicate record key fail closed";
      } else {
        return al_cat("diag:", xar_st_m_flags(
          "col-lbl"(ok_col_lbl),
          "col-nat"(ok_col_nat),
          "ambig"(ok_ambig),
          "ambig-cmp"(ok_ambig_cmp),
          "dup"(ok_dup)
        ));
      }
    }()
  ));
}

/// Render both record-call fixtures on every target so row and refinement metadata reach their type printers.
// local
// effects: !io
[[nodiscard]] bool xar_t15_test_record_calls() {
  const auto port_src = al_cat("(type Port (i64 port (>= port 1)))\n", "(def f ((c (record (:port Port)))) -> i64 1)\n", "(def use-port () -> i64 (f (map ':port 80)))\n", "(def make-cfg () -> (record (:port Port)) (map ':port 80))\n");
  const auto row_src = al_cat("(def (with-host r) ((cfg (record (:host str) &open r)) (h str))\n", "  -> (record (:host str) &open r) (put cfg ':host h))\n", "(def use-host () (get (with-host (map ':host \"a\" ':port 1) \"b\") ':port))\n");
  const auto langs = al_list("py", "js", "ts", "rust", "go", "erl", "cpp", "swift", "kotlin", "compact-ast");
  const auto check = [=](auto src) -> AlVal {
    return xar_all_p(
      langs,
      [=](auto lang) -> AlVal {
        return xar_t15_test_no_markers_p(xar_t15_test_render(al_narrow<std::string>(src), al_narrow<std::string>(lang)));
      }
    );
  };
  return (al_truthy(xar_st_report(
      "t15-record-refinement-call",
      check(port_src),
      "refinement binder shares its alias name"
    )) &&
    al_truthy(xar_st_report(
      "t15-record-row-call",
      check(row_src),
      "row-polymorphic record call across all 10 targets"
    )));
}

/// Check that C++ aliases and flattened witness names get an explicit collision diagnostic.
// local
// effects: (!io !try)
[[nodiscard]] bool xar_t15_test_cpp_collisions() {
  const auto alias_src = al_cat("(trait (Conv a b) (conv ((p a)) -> b))\n", "(impl (Conv i64 int) (def conv ((p i64)) -> int 1))\n", "(impl (Conv i64 i64) (def conv ((p i64)) -> i64 2))\n");
  const auto label_src = al_cat("(struct x (v i64)) (struct x_y (v i64)) (struct y_z (v i64)) (struct z (v i64))\n", "(trait (C a b) (cc ((p a) (q b)) -> i64))\n", "(impl (C x y_z) (def cc ((p x) (q y_z)) -> i64 1))\n", "(impl (C x_y z) (def cc ((p x_y) (q z)) -> i64 2))\n", "(def main () (list (cc (x 1) (y_z 2)) (cc (x_y 1) (z 2))))\n");
  const auto needle = "collide after erasure in cpp";
  const auto alias_ok = xar_t15_test_diag_raises_all(alias_src, al_list("cpp"), needle);
  const auto label_ok = xar_t15_test_diag_raises_all(label_src, al_list("cpp"), needle);
  return al_truthy(xar_st_report(
    "t15-cpp-collisions",
    al_and(alias_ok, [&]() -> AlVal { return label_ok; }),
    xar_st_m_flags("int-alias"(alias_ok), "witness-label"(label_ok))
  ));
}

/// Compile and execute a C++ constraint using a module-qualified associated type and method.
// local
// effects: (!io !fs !exec)
[[nodiscard]] bool xar_t15_test_cpp_qualified_projection(auto td) {
  const auto src = al_cat("(module sq (export Seq hd Elem)\n", "  (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))\n", "  (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 3)))\n", "(import sq)\n", "(def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/hd xs))\n", "(import sq :as s)\n", "(def (from-alias c :where (s/Seq c) (= (s/Elem c) i64)) ((xs c)) -> i64 (s/hd xs))\n");
  const auto code = xar_t15_test_render(src, "cpp");
  const auto text_ok = xar_has_all(
    code,
    "std::same_as<typename sq::Seq<C>::Elem, int64_t>",
    "return sq::Seq<C>::hd(xs);"
  );
  const auto run_ok = xar_st_run_cpp_one(
    td,
    "t15_cpp_qualified_projection",
    code,
    "#include <iostream>\nint main() { std::cout << g(int64_t{1}) << '|' << from_alias(int64_t{2}) << '\\n'; }",
    "3|3"
  );
  return al_truthy(xar_st_report(
    "t15-cpp-qualified-projection",
    al_and(text_ok, [&]() -> AlVal { return run_ok; }),
    xar_st_m_flags("text"(text_ok), "cpp"(run_ok))
  ));
}

/// Run Wave-T15 renderer self-tests, including the merge-review regressions.
// effects: (!io !fs !exec !try)
[[nodiscard]] bool xar_t15_test_run(auto td) {
  const auto ok1 = xar_t15_test_conv_run(td);
  const auto ok2 = xar_t15_test_seq_run(td);
  const auto ok3 = xar_t15_test_param_run(td);
  const auto ok4 = xar_t15_test_rec_run(td);
  const auto ok5 = xar_t15_test_diag_run();
  const auto ok6 = xar_t15_test_record_calls();
  const auto ok7 = xar_t15_test_cpp_collisions();
  const auto ok8 = xar_t15_test_cpp_qualified_projection(td);
  return (al_truthy(ok1) &&
    al_truthy(ok2) &&
    al_truthy(ok3) &&
    al_truthy(ok4) &&
    al_truthy(ok5) &&
    al_truthy(ok6) &&
    al_truthy(ok7) &&
    al_truthy(ok8));
}

