// [Alien pure view (cpp) | 17 fns, 0 structs | 1 effectful]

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
static_assert(sizeof(std::size_t) >= 8, "Alien C++20 render prelude requires a 64-bit target");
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
template <typename A, typename B> inline auto al_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    return static_cast<double>(a) / static_cast<double>(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("division by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);
    const int64_t q = x / y, r = x % y;
    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("modulo by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};
    const int64_t m = x % y;
    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;
  } else { (void)a; (void)b; return AlVal{}; }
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
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>
                || (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
                || std::is_same_v<D, const char*> || std::is_same_v<D, char*>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
}
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
    return al_int(std::string_view(x, sizeof(x) - 1));
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return al_int(std::string_view(x ? x : ""));
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    std::size_t i = 0;
    while (i < x.size() && (x[i] == ' ' || x[i] == '\t' || x[i] == '\n' || x[i] == '\r')) ++i;
    const bool neg = i < x.size() && x[i] == '-';
    if (i < x.size() && (x[i] == '+' || x[i] == '-')) ++i;
    const uint64_t lim = neg ? 9223372036854775808ULL : 9223372036854775807ULL;
    uint64_t acc = 0;
    for (; i < x.size() && x[i] >= '0' && x[i] <= '9'; ++i) {
      const uint64_t d = static_cast<uint64_t>(x[i] - '0');
      if (acc > (lim - d) / 10) throw std::overflow_error("al_int: integer exceeds the C++20 view's 64-bit range");
      acc = acc * 10 + d;
    }
    return static_cast<int64_t>(neg ? 0ULL - acc : acc);
  }
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? al_int(x.sv) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline std::string al_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return "nil"; }
  else if constexpr (std::is_same_v<D, std::string>) return x;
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
  if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>)
    return al_at(std::string_view(c, sizeof(c) - 1), raw);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>)
    return al_at(std::string_view(c ? c : ""), raw);
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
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
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}

// Alien `int` is an exact integer; this C++20 view spells it as 64-bit AlInt: int arithmetic is checked and
// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.
using AlInt = int64_t;

// using namespace macros  (import macros)
// namespace result = result  (import result)

/// Map associating string keys with 64-bit integer scores for lookup demos.
using ScoreMap = std::unordered_map<std::string, int64_t>;

/// Nullable score used by the nil-short-circuiting macro examples.
using OptScore = std::optional<int64_t>;

/// Fixed-shape card pairing an entry label with its normalized score.
using ScoreCard = std::tuple<std::string, int64_t>;

/// Closed-union payload of a parse-positive result: the accepted score or its error message.
using ParseOut = AlVal /* int64_t | std::string */;

/// Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
using JobReq = AlMap /* record {:kind: std::string, :path: std::string, :timeout?: int64_t} */;

/// Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
using EventPayload = AlVal /* int64_t | AlSym | std::optional<JobReq> */;

/// Strict element type for tagged demo summary rows (zero explicit 'any').
using DemoAtom = std::optional<AlVal /* AlSym | AlInt | std::string | std::vector<AlInt> | std::pair<AlSym, ParseOut> */>;

/// Strict top-level entry in the demo summary list.
using DemoRow = AlVal /* AlSym | std::vector<DemoAtom> */;

struct Score { int64_t val; bool operator==(const Score&) const = default; };

/// Increments a number by 1; used as a bare-symbol step in some-> demos.
// local
[[nodiscard]] int64_t inc(int64_t n) {
  return (n + int64_t{1});
}

/// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
// local
[[nodiscard]] int64_t dbl(int64_t n) {
  return (n * int64_t{2});
}

/// Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
// local
[[nodiscard]] OptScore lookup_pos(ScoreMap m, std::string key) {
  const auto v = al_map_get_or(m, key, int64_t{0});
  if (v > int64_t{0}) {
    return v;
  } else {
    return std::nullopt;
  }
}

/// Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
// local
[[nodiscard]] OptScore safe_half(int64_t n) {
  if (al_mod(n, int64_t{2}) == int64_t{0}) {
    return al_div(n, int64_t{2});
  } else {
    return std::nullopt;
  }
}

/// Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
// local
[[nodiscard]] int64_t score_or(OptScore v, int64_t fallback) {
  if (!al_is_null(v)) {
    return (*v);
  } else {
    return fallback;
  }
}

/// Splits an integer into quotient and remainder using statically checked multiple return values.
// local
[[nodiscard]] std::tuple<int64_t, int64_t> split_score(int64_t n) {
  return std::make_tuple(al_div(n, int64_t{2}), al_mod(n, int64_t{2}));
}

/// Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
// local
[[nodiscard]] ScoreCard make_score_card(std::string label, OptScore v) {
  return std::make_tuple(label, score_or(v, int64_t{0}));
}

/// Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
// local
// effects: !e
[[nodiscard]] int64_t apply_score(std::function<int64_t(int64_t)> f, int64_t n) {
  return f(n);
}

/// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
/// widening each payload into the closed union (or i64 str).
// local
[[nodiscard]] std::pair<AlSym, ParseOut> parse_positive(int64_t n) {
  if (n > int64_t{0}) {
    const ParseOut v = n;
    return std::pair<AlSym, ParseOut>{al_sym("ok"), v};
  } else {
    const ParseOut v = "non-positive";
    return std::pair<AlSym, ParseOut>{al_sym("err"), v};
  }
}

/// Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
// local
[[nodiscard]] int64_t parse_out_i64(ParseOut v) {
  if (al_is_str(v)) {
    return int64_t{0};
  } else {
    return al_narrow<int64_t>(v);
  }
}

/// Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
// local
[[nodiscard]] result::Result<int64_t, std::string> check_pos_res(int64_t n) {
  if (n > int64_t{0}) {
    return result::ok(n);
  } else {
    return result::err("non-positive");
  }
}

/// Looks up a strictly positive score as a typed Option for let-some and do-with demos.
// local
[[nodiscard]] result::Option<int64_t> lookup_pos_opt(ScoreMap m, std::string key) {
  const auto v = al_map_get_or(m, key, int64_t{0});
  if (v > int64_t{0}) {
    return result::some(v);
  } else {
    return result::none();
  }
}

/// Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
// local
[[nodiscard]] int64_t route_job(JobReq q) {
  [[maybe_unused]] const auto _x_xar_t18_tmp183 = q;
  if (([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (requires { typename _D::mapped_type; }) { (void)_x; return true; } else if constexpr (std::is_same_v<_D, AlVal>) return _x.template try_as<AlMap>() != nullptr; else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; using _E = std::decay_t<decltype(*_x)>; if constexpr (requires { typename _E::mapped_type; }) return true; else if constexpr (std::is_same_v<_E, AlVal>) return _x->template try_as<AlMap>() != nullptr; else return false; } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) &&
    (([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":kind"))) &&
      al_equal(([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":kind"))), "GET")) &&
    ([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":path"))) &&
    (([&](const auto& _m) -> int64_t { using _D = std::decay_t<decltype(_m)>; if constexpr (requires { typename _D::mapped_type; _m.size(); }) return static_cast<int64_t>(_m.size()); else if constexpr (std::is_same_v<_D, AlVal>) { if (const auto* _mp = _m.template try_as<AlMap>()) return static_cast<int64_t>(_mp->size()); return -1; } else if constexpr (requires { _m.has_value(); *_m; }) { if (!_m.has_value()) return -1; using _E = std::decay_t<decltype(*_m)>; if constexpr (requires { typename _E::mapped_type; _m->size(); }) return static_cast<int64_t>(_m->size()); else if constexpr (std::is_same_v<_E, AlVal>) { if (const auto* _mp = _m->template try_as<AlMap>()) return static_cast<int64_t>(_mp->size()); return -1; } else return -1; } else { (void)_m; return -1; } }(_x_xar_t18_tmp183)) == (((([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":timeout"))) ? int64_t{1} : int64_t{0})) + (int64_t{1}) + (int64_t{1})))) {
    [[maybe_unused]] const auto _x_xar_t18_tmp184 = al_narrow<int64_t>(al_if(([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":timeout"))), [&]() { return ([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":timeout"))); }, [&]() { return int64_t{5000}; }));
    const auto p = al_narrow<std::string>(([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":path"))));
    const auto tmo = _x_xar_t18_tmp184;
    return (al_len(p) + tmo);
  } else if (([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (requires { typename _D::mapped_type; }) { (void)_x; return true; } else if constexpr (std::is_same_v<_D, AlVal>) return _x.template try_as<AlMap>() != nullptr; else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; using _E = std::decay_t<decltype(*_x)>; if constexpr (requires { typename _E::mapped_type; }) return true; else if constexpr (std::is_same_v<_E, AlVal>) return _x->template try_as<AlMap>() != nullptr; else return false; } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) &&
    ([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":kind"))) &&
    ([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":path"))) &&
    (([&](const auto& _m) -> int64_t { using _D = std::decay_t<decltype(_m)>; if constexpr (requires { typename _D::mapped_type; _m.size(); }) return static_cast<int64_t>(_m.size()); else if constexpr (std::is_same_v<_D, AlVal>) { if (const auto* _mp = _m.template try_as<AlMap>()) return static_cast<int64_t>(_mp->size()); return -1; } else if constexpr (requires { _m.has_value(); *_m; }) { if (!_m.has_value()) return -1; using _E = std::decay_t<decltype(*_m)>; if constexpr (requires { typename _E::mapped_type; _m->size(); }) return static_cast<int64_t>(_m->size()); else if constexpr (std::is_same_v<_E, AlVal>) { if (const auto* _mp = _m->template try_as<AlMap>()) return static_cast<int64_t>(_mp->size()); return -1; } else return -1; } else { (void)_m; return -1; } }(_x_xar_t18_tmp183)) == (((([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":timeout"))) ? int64_t{1} : int64_t{0})) + (int64_t{1}) + (int64_t{1})))) {
    const auto k = al_narrow<std::string>(([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":kind"))));
    return al_len(k);
  } else {
    throw std::runtime_error(al_str("Match failure"));
  }
}

/// Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
// local
[[nodiscard]] int64_t describe_payload(EventPayload v) {
  [[maybe_unused]] const auto _x_xar_t18_tmp183 = v;
  if (al_is_null(_x_xar_t18_tmp183)) {
    return int64_t{0};
  } else if ([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (std::is_integral_v<_D> && !std::is_same_v<_D, bool>) { const int64_t _n = static_cast<int64_t>(_x); return _n >= -(int64_t{1} << 60) && _n < (int64_t{1} << 60); } else if constexpr (std::is_same_v<_D, AlVal>) { return _x.is_int() && _x.iv >= -(int64_t{1} << 60) && _x.iv < (int64_t{1} << 60); } else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; const AlVal _v(*_x); return _v.is_int() && _v.iv >= -(int64_t{1} << 60) && _v.iv < (int64_t{1} << 60); } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) {
    const auto n = al_narrow<int64_t>(_x_xar_t18_tmp183);
    return n;
  } else if ([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (std::is_same_v<_D, bool>) return _x; else if constexpr (std::is_same_v<_D, AlVal>) return _x.is_sym() || _x.kind == AlVal::Kind::Bool; else if constexpr (requires { _x.name; requires std::is_same_v<std::decay_t<decltype(_x.name)>, std::string>; }) { (void)_x; return true; } else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; const AlVal _v(*_x); return _v.is_sym() || _v.kind == AlVal::Kind::Bool; } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) {
    const auto tag = _x_xar_t18_tmp183;
    return al_len(al_str(tag));
  } else if (([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (requires { typename _D::mapped_type; }) { (void)_x; return true; } else if constexpr (std::is_same_v<_D, AlVal>) return _x.template try_as<AlMap>() != nullptr; else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; using _E = std::decay_t<decltype(*_x)>; if constexpr (requires { typename _E::mapped_type; }) return true; else if constexpr (std::is_same_v<_E, AlVal>) return _x->template try_as<AlMap>() != nullptr; else return false; } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) &&
    ([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":path")))) {
    const auto p = ([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":path")));
    return al_len(p);
  } else {
    throw std::runtime_error(al_str("Match failure"));
  }
}

/// Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
// local
[[nodiscard]] std::vector<DemoAtom> demo_t18a(ScoreMap scores) {
  const JobReq get_dflt = AlMap{{al_sym(":kind"), "GET"}, {al_sym(":path"), "/jobs"}};
  const JobReq get_fast = AlMap{
    {al_sym(":kind"), "GET"},
    {al_sym(":path"), "/jobs"},
    {al_sym(":timeout"), int64_t{75}},
  };
  const JobReq post_req = AlMap{{al_sym(":kind"), "POST"}, {al_sym(":path"), "/jobs"}};
  const EventPayload p_nil = nullptr;
  const EventPayload p_int = int64_t{17};
  const EventPayload p_sym = al_sym("hello");
  const EventPayload p_req = get_dflt;
  const auto r_dflt = route_job(get_dflt);
  const auto r_fast = route_job(get_fast);
  const auto r_post = route_job(post_req);
  const auto u_sum = ((describe_payload(p_nil) + describe_payload(p_int)) + (describe_payload(p_sym) + describe_payload(p_req)));
  const auto is_chain = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_xar_t18_tmp183 = lookup_pos(scores, "alpha");
    [[maybe_unused]] const auto _x_xar_t18_tmp184 = [&]() -> AlVal {
      if (al_is_null(_x_xar_t18_tmp183)) {
        return nullptr;
      } else {
        const auto x = ([]<typename T>(const T& x) { if constexpr (requires { x.has_value(); *x; }) return *x; else return x; })(_x_xar_t18_tmp183);
        return safe_half(x);
      }
    }();
    if (al_is_null(_x_xar_t18_tmp184)) {
      return int64_t{0};
    } else {
      const auto y = ([]<typename T>(const T& x) { if constexpr (requires { x.has_value(); *x; }) return *x; else return x; })(_x_xar_t18_tmp184);
      const auto x = ([]<typename T>(const T& x) { if constexpr (requires { x.has_value(); *x; }) return *x; else return x; })(_x_xar_t18_tmp183);
      return (x + y);
    }
  }();
  const auto ws_hit = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_xar_t18_tmp183 = lookup_pos(scores, "alpha");
    if (al_is_null(_x_xar_t18_tmp183)) {
      return nullptr;
    } else {
      const auto x = ([]<typename T>(const T& x) { if constexpr (requires { x.has_value(); *x; }) return *x; else return x; })(_x_xar_t18_tmp183);
      return (x + int64_t{2});
    }
  }();
  const auto im_rec = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_xar_t18_tmp183 = get_dflt;
    if (([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (requires { typename _D::mapped_type; }) { (void)_x; return true; } else if constexpr (std::is_same_v<_D, AlVal>) return _x.template try_as<AlMap>() != nullptr; else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; using _E = std::decay_t<decltype(*_x)>; if constexpr (requires { typename _E::mapped_type; }) return true; else if constexpr (std::is_same_v<_E, AlVal>) return _x->template try_as<AlMap>() != nullptr; else return false; } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) &&
      (([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":kind"))) &&
        al_equal(([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":kind"))), "GET"))) {
      [[maybe_unused]] const auto _x_xar_t18_tmp184 = al_narrow<int64_t>(al_if(([&](const auto& _m, const auto& _k) -> bool { if constexpr (requires { _m.has_value(); *_m; }) return _m.has_value() && al_has(*_m, _k); else return al_has(_m, _k); }(_x_xar_t18_tmp183, al_sym(":timeout"))), [&]() { return ([&](const auto& _m, const auto& _k) -> AlVal { if constexpr (requires { _m.has_value(); *_m; }) return (_m.has_value() && al_has(*_m, _k)) ? AlVal(al_get(*_m, _k)) : AlVal{}; else return al_has(_m, _k) ? AlVal(al_get(_m, _k)) : AlVal{}; }(_x_xar_t18_tmp183, al_sym(":timeout"))); }, [&]() { return int64_t{250}; }));
      const auto tmo = _x_xar_t18_tmp184;
      return tmo;
    } else {
      return int64_t{0};
    }
  }();
  const auto im_ty = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_xar_t18_tmp183 = p_int;
    if ([&](const auto& _x) -> bool { using _D = std::decay_t<decltype(_x)>; if constexpr (std::is_integral_v<_D> && !std::is_same_v<_D, bool>) { const int64_t _n = static_cast<int64_t>(_x); return _n >= -(int64_t{1} << 60) && _n < (int64_t{1} << 60); } else if constexpr (std::is_same_v<_D, AlVal>) { return _x.is_int() && _x.iv >= -(int64_t{1} << 60) && _x.iv < (int64_t{1} << 60); } else if constexpr (requires { _x.has_value(); *_x; }) { if (!_x.has_value()) return false; const AlVal _v(*_x); return _v.is_int() && _v.iv >= -(int64_t{1} << 60) && _v.iv < (int64_t{1} << 60); } else { (void)_x; return false; } }(_x_xar_t18_tmp183)) {
      const auto n = al_narrow<int64_t>(_x_xar_t18_tmp183);
      return (n * int64_t{2});
    } else {
      return int64_t{0};
    }
  }();
  return std::vector<DemoAtom>{
    al_sym("t18a"),
    al_sym("route-dflt"),
    r_dflt,
    al_sym("route-fast"),
    r_fast,
    al_sym("route-post"),
    r_post,
    al_sym("union-sum"),
    u_sum,
    al_sym("if-some"),
    is_chain,
    al_sym("when-some"),
    score_or(ws_hit, int64_t{0}),
    al_sym("if-match-rec"),
    im_rec,
    al_sym("if-match-ty"),
    im_ty,
  };
}

/// Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
// local
[[nodiscard]] DemoAtom da(DemoAtom x) {
  return x;
}

/// Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
[[nodiscard]] std::vector<DemoRow> demo() {
  const ScoreMap scores = AlMap{{"alpha", int64_t{10}}, {"beta", int64_t{0}}};
  const auto a = when((int64_t{3} > int64_t{2}), int64_t{10}, int64_t{11});
  const auto b = unless(nullptr, int64_t{22});
  const auto c = if_let(v(lookup_pos(scores, "alpha")), (v * int64_t{3}), int64_t{0});
  const auto d = when_let(v(lookup_pos(scores, "alpha")), (v + int64_t{5}));
  const auto e = _to_(int64_t{3}, int64_t{4}, dbl);
  const auto f = doto(al_list(int64_t{1}, int64_t{2}), car(), cdr());
  const auto g = let_ok(
    x(parse_positive(int64_t{7}))(y(parse_positive((parse_out_i64(x) + int64_t{3})))),
    al_cons(al_sym("ok"), (parse_out_i64(y) * int64_t{2}))
  );
  const auto h = cond_let(
    v(lookup_pos(scores, "beta"), (v + int64_t{100})),
    v(lookup_pos(scores, "alpha"), (v + int64_t{5})),
    else_(int64_t{0})
  );
  const auto i = some_to_(scores, lookup_pos("alpha"), safe_half, inc);
  const auto j = some_to_(scores, lookup_pos("beta"), safe_half, inc);
  const auto k = as_to_(int64_t{3}, n, (n + int64_t{7}), (n * int64_t{2}), (int64_t{100} - n));
  const auto l = cond_to_(
    int64_t{10},
    (int64_t{2} > int64_t{1}),
    int64_t{5},
    (int64_t{2} < int64_t{1}),
    int64_t{99},
    true,
    dbl
  );
  const auto m = and_let_star_((x(lookup_pos(scores, "alpha")))(y(safe_half(x))), (x + y));
  const auto nt = Score{int64_t{42}}.val;
  const auto lr = let_result(
    x(check_pos_res(int64_t{7}))(y(check_pos_res((x + int64_t{3})))),
    result::ok((y * int64_t{2}))
  );
  const auto ls = let_some(
    (x(lookup_pos_opt(scores, "alpha")))(y(result::some(int64_t{5}))),
    result::some((x + y))
  );
  const auto dw = do_with(
    result::option_and_then,
    (x(lookup_pos_opt(scores, "alpha")))(_(result::some(int64_t{0})), y(result::some(int64_t{2}))),
    result::some((x * y))
  );
  const auto card = make_score_card("alpha", lookup_pos(scores, "alpha"));
  const auto boosted = apply_score(
    [=](int64_t x) -> int64_t {
      return (x + int64_t{1});
    },
    al_at_c<1>(card)
  );
  const auto split_sum = [&]() -> AlVal {
    const auto [q, r] = split_score(boosted);
    return (q + r);
  }();
  const std::vector<DemoAtom> r1 = std::vector<DemoAtom>{
    da(al_sym("when")),
    da(a),
    da(al_sym("unless")),
    da(b),
    da(al_sym("if-let")),
    da(c),
    da(al_sym("when-let")),
    da(d),
  };
  const std::vector<DemoAtom> r2 = std::vector<DemoAtom>{
    al_sym("thread"),
    e,
    al_sym("doto"),
    f,
    al_sym("let-ok"),
    g,
    al_sym("cond-let"),
    h,
  };
  const std::vector<DemoAtom> r3 = std::vector<DemoAtom>{
    da(al_sym("some-ok")),
    da(i),
    da(al_sym("some-nil")),
    da(j),
    da(al_sym("as")),
    da(k),
    da(al_sym("cond")),
    da(l),
    da(al_sym("and-let")),
    da(m),
  };
  const std::vector<DemoAtom> r4 = std::vector<DemoAtom>{
    da(al_sym("newtype")),
    da(nt),
    da(al_sym("let-result")),
    da(result::result_unwrap_or(lr, int64_t{0})),
    da(al_sym("let-some")),
    da(result::option_unwrap_or(ls, int64_t{0})),
    da(al_sym("do-with")),
    da(result::option_unwrap_or(dw, int64_t{0})),
  };
  const std::vector<DemoAtom> r5 = std::vector<DemoAtom>{
    al_sym("card-label"),
    al_at_c<0>(card),
    al_sym("boosted"),
    boosted,
    al_sym("split-sum"),
    split_sum,
  };
  const std::vector<DemoAtom> r6 = demo_t18a(scores);
  return std::vector<DemoRow>{al_sym("macros-ok"), r1, r2, r3, r4, r5, r6};
}

