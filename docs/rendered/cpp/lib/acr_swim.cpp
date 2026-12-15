// [Alien pure view (cpp) | 91 fns, 8 structs | 32 effectful]
// effects: spawn=1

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

template <typename M = void>
struct AlPid {
  int64_t id{};
  AlPid() = default;
  AlPid(int64_t v) : id(v) {}
  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>
  AlPid(const AlPid<U>& o) : id(o.id) {}
  operator int64_t() const { return id; }
  bool operator==(const AlPid&) const = default;
};

template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};
template <typename... Alts, typename U>
struct al_box_accepts<std::variant<Alts...>, U>
  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};
template <typename T> struct AlBox {
  std::shared_ptr<T> ptr;
  AlBox() = default;
  AlBox(std::nullptr_t) : ptr(nullptr) {}
  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}
  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>
  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}
  const T& operator*() const { return *ptr; }
  T& operator*() { return *ptr; }
  const T* operator->() const { return ptr.get(); }
  T* operator->() { return ptr.get(); }
  explicit operator bool() const { return ptr != nullptr; }
  bool is_null() const { return ptr == nullptr; }
  operator const T&() const { return *ptr; }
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
template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));
  } else { return al_div(a, b); }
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
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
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
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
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
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline int64_t al_sys_time_ns() { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }
template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};
template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};
template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };
template <template <typename...> class V, typename Head, typename... Tail>
struct al_find_spec<V, Head, Tail...> {
  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;
};
template <typename T, typename U> inline const T* al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (std::is_same_v<D, T>) return &x;
  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);
  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;
  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();
  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();
  else { (void)x; return nullptr; }
}
template <template <typename...> class V, typename... Alts>
inline auto al_get_if(const std::variant<Alts...>& x) {
  using Match = typename al_find_spec<V, Alts...>::type;
  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);
  else return std::get_if<Match>(&x);
}
template <template <typename...> class V, typename U>
inline auto al_get_if(const U& x) {
  using D = std::decay_t<U>;
  if constexpr (al_is_spec_of<V, D>::value) return &x;
  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {
    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);
  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();
  else { (void)x; return static_cast<const V<>*>(nullptr); }
}

namespace acr_swim {

struct SwimPing;
struct SwimAck;
struct SwimPingReq;
struct SwimIndirectPing;
struct SwimIndirectAck;
struct SwimGossip;
struct SwimJoinReq;
struct SwimJoinHello;
struct SwimMembersReq;
struct SwimAliveReq;
struct SwimUpdateCrdt;
struct SwimGetCrdt;
struct SwimInjectSuspect;
struct SwimCrash;
struct SwimStop;
using SwimMsg = std::variant<SwimPing, SwimAck, SwimPingReq, SwimIndirectPing, SwimIndirectAck, SwimGossip, SwimJoinReq, SwimJoinHello, SwimMembersReq, SwimAliveReq, SwimUpdateCrdt, SwimGetCrdt, SwimInjectSuspect, SwimCrash, SwimStop>;

// export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

// namespace crdt = acr_crdt  (import acr_crdt)

/// Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof.
using SwimStatus = AlSym /* 'alive | 'suspect | 'dead */;

/// Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK.
using SwimPhase = AlSym /* 'idle | 'direct | 'indirect */;

/// Positive protocol timing in milliseconds (a zero period or timeout would spin the detector).
using SwimMs = int64_t /* refine ms: (> ms 0) */;

/// Non-negative peer count for indirect-probe helpers and gossip fanout.
using SwimFanout = int64_t /* refine k: (>= k 0) */;

/// Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max).
using SwimInc = int64_t /* refine n: (and (>= n 0) (<= n 1152921504606846975)) */;

/// Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts).
struct SwimConfig {
  SwimMs period_ms;
  SwimMs ack_timeout_ms;
  SwimMs indirect_timeout_ms;
  SwimMs suspect_timeout_ms;
  SwimFanout indirect_k;
  SwimFanout gossip_fanout;
};

[[nodiscard]] inline SwimConfig make_swimconfig(SwimMs period_ms, SwimMs ack_timeout_ms, SwimMs indirect_timeout_ms, SwimMs suspect_timeout_ms, SwimFanout indirect_k, SwimFanout gossip_fanout) {
  return SwimConfig{std::move(period_ms), std::move(ack_timeout_ms), std::move(indirect_timeout_ms), std::move(suspect_timeout_ms), std::move(indirect_k), std::move(gossip_fanout)};
}

/// Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE).
struct SwimMember {
  std::string id;
  AlPid<AlBox<SwimMsg>> node_pid;
  SwimStatus status;
  SwimInc incarnation;
  int64_t since_ns;
};

[[nodiscard]] inline SwimMember make_swimmember(std::string id, AlPid<AlBox<SwimMsg>> node_pid, SwimStatus status, SwimInc incarnation, int64_t since_ns) {
  return SwimMember{std::move(id), std::move(node_pid), std::move(status), std::move(incarnation), std::move(since_ns)};
}

/// Compact membership rumor piggybacked on SWIM protocol messages.
struct SwimRumor {
  std::string id;
  AlPid<AlBox<SwimMsg>> node_pid;
  AlSym status;
  int64_t incarnation;
};

[[nodiscard]] inline SwimRumor make_swimrumor(std::string id, AlPid<AlBox<SwimMsg>> node_pid, AlSym status, int64_t incarnation) {
  return SwimRumor{std::move(id), std::move(node_pid), std::move(status), std::move(incarnation)};
}

/// Active failure-detector probe tracking for the current probe phase.
struct SwimProbe {
  SwimPhase phase;
  int64_t seq;
  std::string target_id;
  std::optional<AlPid<AlBox<SwimMsg>>> target_pid;
  int64_t deadline_ns;
};

[[nodiscard]] inline SwimProbe make_swimprobe(SwimPhase phase, int64_t seq, std::string target_id, std::optional<AlPid<AlBox<SwimMsg>>> target_pid, int64_t deadline_ns) {
  return SwimProbe{std::move(phase), std::move(seq), std::move(target_id), std::move(target_pid), std::move(deadline_ns)};
}

/// Outstanding ping-req relay accepted by this node as an indirect-probe helper.
struct SwimRelay {
  int64_t seq;
  std::string target_id;
  AlPid<AlBox<SwimMsg>> target_pid;
  AlPid<AlBox<SwimMsg>> requester;
  int64_t deadline_ns;
};

[[nodiscard]] inline SwimRelay make_swimrelay(int64_t seq, std::string target_id, AlPid<AlBox<SwimMsg>> target_pid, AlPid<AlBox<SwimMsg>> requester, int64_t deadline_ns) {
  return SwimRelay{std::move(seq), std::move(target_id), std::move(target_pid), std::move(requester), std::move(deadline_ns)};
}

/// Synchronous replies sent by a SWIM node actor back to API callers.
struct SwimOk {
  AlPid<AlBox<SwimMsg>> from;
};

struct SwimRejected {
  AlPid<AlBox<SwimMsg>> from;
  std::string reason;
};

struct SwimMembersAns {
  AlPid<AlBox<SwimMsg>> from;
  std::vector<SwimMember> members;
};

struct SwimAliveAns {
  AlPid<AlBox<SwimMsg>> from;
  std::vector<std::string> alive;
};

struct SwimStateAns {
  AlPid<AlBox<SwimMsg>> from;
  std::optional<crdt::Crdtval> val;
};

struct SwimStopped {
  AlPid<AlBox<SwimMsg>> from;
};

using SwimReply = std::variant<SwimOk, SwimRejected, SwimMembersAns, SwimAliveAns, SwimStateAns, SwimStopped>;

/// Typed protocol and control messages handled by a SWIM node actor.
struct SwimPing {
  int64_t seq;
  std::string from_id;
  AlPid<AlBox<SwimMsg>> from_pid;
  std::vector<SwimRumor> rumors;
  std::unordered_map<std::string, std::string> crdt_wire;
};

struct SwimAck {
  int64_t seq;
  std::string from_id;
  AlPid<AlBox<SwimMsg>> from_pid;
  std::vector<SwimRumor> rumors;
  std::unordered_map<std::string, std::string> crdt_wire;
};

struct SwimPingReq {
  int64_t seq;
  std::string target_id;
  AlPid<AlBox<SwimMsg>> target_pid;
  AlPid<AlBox<SwimMsg>> requester;
  std::vector<SwimRumor> rumors;
};

struct SwimIndirectPing {
  int64_t seq;
  AlPid<AlBox<SwimMsg>> from_pid;
  AlPid<AlBox<SwimMsg>> requester;
};

struct SwimIndirectAck {
  int64_t seq;
  std::string target_id;
  AlPid<AlBox<SwimMsg>> target_pid;
  AlPid<AlBox<SwimMsg>> requester;
};

struct SwimGossip {
  std::vector<SwimRumor> rumors;
  std::unordered_map<std::string, std::string> crdt_wire;
};

struct SwimJoinReq {
  AlPid<AlBox<SwimMsg>> seed;
  AlPid<SwimReply> reply_to;
};

struct SwimJoinHello {
  std::string from_id;
  AlPid<AlBox<SwimMsg>> from_pid;
  int64_t incarnation;
  std::vector<SwimRumor> rumors;
  std::unordered_map<std::string, std::string> crdt_wire;
};

struct SwimMembersReq {
  AlPid<SwimReply> reply_to;
};

struct SwimAliveReq {
  AlPid<SwimReply> reply_to;
};

struct SwimUpdateCrdt {
  std::string key;
  crdt::Crdtval val;
  AlPid<SwimReply> reply_to;
};

struct SwimGetCrdt {
  std::string key;
  AlPid<SwimReply> reply_to;
};

struct SwimInjectSuspect {
  std::string target_id;
  int64_t incarnation;
  AlPid<SwimReply> reply_to;
};

struct SwimCrash {
  AlPid<SwimReply> reply_to;
};

struct SwimStop {
  AlPid<SwimReply> reply_to;
};

/// Typed handle to a running SWIM node actor.
using SwimPid = AlPid<SwimMsg>;

/// Full immutable state threaded through the tail-recursive SWIM actor loop.
struct SwimState {
  std::string id;
  SwimPid me;
  SwimConfig cfg;
  int64_t incarnation;
  std::unordered_map<std::string, SwimMember> members;
  std::unordered_map<std::string, crdt::Crdtval> crdts;
  SwimProbe probe;
  int64_t next_seq;
  int64_t next_probe_ns;
  int64_t rng;
  std::vector<SwimRelay> relays;
  int64_t next_tick_ns;
  std::string probe_cursor;
};

[[nodiscard]] inline SwimState make_swimstate(std::string id, SwimPid me, SwimConfig cfg, int64_t incarnation, std::unordered_map<std::string, SwimMember> members, std::unordered_map<std::string, crdt::Crdtval> crdts, SwimProbe probe, int64_t next_seq, int64_t next_probe_ns, int64_t rng, std::vector<SwimRelay> relays, int64_t next_tick_ns, std::string probe_cursor) {
  return SwimState{std::move(id), std::move(me), std::move(cfg), std::move(incarnation), std::move(members), std::move(crdts), std::move(probe), std::move(next_seq), std::move(next_probe_ns), std::move(rng), std::move(relays), std::move(next_tick_ns), std::move(probe_cursor)};
}

struct SwimConfig;
struct SwimMember;
struct SwimRumor;
struct SwimProbe;
struct SwimRelay;
struct SwimState;
[[nodiscard]] SwimState apply_known_rumor(SwimState st, SwimRumor r, SwimStatus rst, SwimInc rinc, int64_t now);

/// Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped.
[[nodiscard]] int64_t swim_incarnation_max() {
  return int64_t{1152921504606846975LL};
}

/// Maximum DEAD tombstones retained in the membership table (oldest retired first).
[[nodiscard]] int64_t swim_dead_cap() {
  return int64_t{256};
}

/// Maximum outstanding ping-req relays a helper tracks; further requests are dropped.
[[nodiscard]] int64_t swim_relay_cap() {
  return int64_t{64};
}

/// DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow.
[[nodiscard]] int64_t swim_dead_retention_ns(SwimConfig cfg) {
  const auto ms0 = cfg.suspect_timeout_ms;
  const auto ms = [&]() -> AlVal {
    if (ms0 <= int64_t{0}) {
      return int64_t{0};
    } else if (ms0 > int64_t{2882303761LL}) {
      return int64_t{2882303761LL};
    } else {
      return ms0;
    }
  }();
  return al_fx_mul(al_fx_mul(int64_t{20}, ms), int64_t{1000000});
}

/// Return default SWIM protocol timings suitable for local and emulated clusters.
[[nodiscard]] SwimConfig swim_default_config() {
  return make_swimconfig(
    int64_t{40},
    int64_t{60},
    int64_t{80},
    int64_t{300},
    int64_t{3},
    int64_t{3}
  );
}

/// Construct an idle SwimProbe sentinel.
// local
[[nodiscard]] SwimProbe idle_probe() {
  return make_swimprobe(al_sym("idle"), int64_t{0}, "", nullptr, int64_t{0});
}

/// Emit one SwimState construction, copying all fields not explicitly replaced by an update.
// macro
[[nodiscard]] AlVal swim_copy_state(auto st, const std::vector<AlVal>& updates) {
  const auto field_value = [=](auto self, auto field, auto xs) -> AlVal {
    if (al_is_null(xs)) {
      return al_tail(field);
    } else if (al_eq(al_head(field), al_head(al_head(xs)))) {
      return al_head(al_tail(al_head(xs)));
    } else {
      return self(self, field, al_tail(xs));
    }
  };
  const auto fields = [=](auto self, auto xs, auto acc) -> AlVal {
    if (al_is_null(xs)) {
      return al_reverse(acc);
    } else {
      return self(self, al_tail(xs), al_cons(field_value(field_value, al_head(xs), updates), acc));
    }
  };
  return al_quasiquote(sexp(
    al_sym("make-swimstate"),
    al_unquote_splice(fields(
      fields,
      al_quasiquote(sexp(
        sexp(al_sym("id"), al_sym("swimstate-id"), al_unquote(st)),
        sexp(al_sym("me"), al_sym("swimstate-me"), al_unquote(st)),
        sexp(al_sym("cfg"), al_sym("swimstate-cfg"), al_unquote(st)),
        sexp(al_sym("incarnation"), al_sym("swimstate-incarnation"), al_unquote(st)),
        sexp(al_sym("members"), al_sym("swimstate-members"), al_unquote(st)),
        sexp(al_sym("crdts"), al_sym("swimstate-crdts"), al_unquote(st)),
        sexp(al_sym("probe"), al_sym("swimstate-probe"), al_unquote(st)),
        sexp(al_sym("next-seq"), al_sym("swimstate-next-seq"), al_unquote(st)),
        sexp(al_sym("next-probe-ns"), al_sym("swimstate-next-probe-ns"), al_unquote(st)),
        sexp(al_sym("rng"), al_sym("swimstate-rng"), al_unquote(st)),
        sexp(al_sym("relays"), al_sym("swimstate-relays"), al_unquote(st)),
        sexp(al_sym("next-tick-ns"), al_sym("swimstate-next-tick-ns"), al_unquote(st)),
        sexp(al_sym("probe-cursor"), al_sym("swimstate-probe-cursor"), al_unquote(st))
      )),
      nullptr
    ))
  ));
}

/// Replace the membership map without changing other state.
// local
[[nodiscard]] SwimState with_members(SwimState st, std::unordered_map<std::string, SwimMember> m) {
  return swim_copy_state(st, members(m));
}

/// Commit the new incarnation and membership map together during self-refutation.
// local
[[nodiscard]] SwimState with_inc_members(SwimState st, int64_t inc, std::unordered_map<std::string, SwimMember> m) {
  return swim_copy_state(st, incarnation(inc), members(m));
}

/// Replace the local CRDT map after a gossip merge or update.
// local
[[nodiscard]] SwimState with_crdts(SwimState st, std::unordered_map<std::string, crdt::Crdtval> cm) {
  return swim_copy_state(st, crdts(cm));
}

/// Replace the outstanding probe record.
// local
[[nodiscard]] SwimState with_probe(SwimState st, SwimProbe pr) {
  return swim_copy_state(st, probe(pr));
}

/// Advance the stored PRNG state.
// local
[[nodiscard]] SwimState with_rng(SwimState st, int64_t rng) {
  return swim_copy_state(st, rng(rng));
}

/// Replace the outstanding ping-req relays.
// local
[[nodiscard]] SwimState with_relays(SwimState st, std::vector<SwimRelay> rs) {
  return swim_copy_state(st, relays(rs));
}

/// Record the probe, next sequence and deadline, and PRNG state for a new round.
// local
[[nodiscard]] SwimState with_probe_round(SwimState st, SwimProbe pr, int64_t seq, int64_t next_p, int64_t rng) {
  return swim_copy_state(st, probe(pr), next_seq(seq), next_probe_ns(next_p), rng(rng));
}

/// Advance the round-robin probe cursor to the last probed member.
// local
[[nodiscard]] SwimState with_cursor(SwimState st, std::string c) {
  return swim_copy_state(st, probe_cursor(c));
}

/// Set the monotonic deadline for the next tick.
// local
[[nodiscard]] SwimState with_next_tick(SwimState st, int64_t t_ns) {
  return swim_copy_state(st, next_tick_ns(t_ns));
}

/// Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
/// since the low bits of a power-of-two LCG have tiny periods).
// local
[[nodiscard]] int64_t next_rng(int64_t seed) {
  return (al_fx_add(al_fx_mul(seed, int64_t{1103515245}), int64_t{12345}) & int64_t{2147483647});
}

/// Compute an initial non-zero PRNG seed from node id bytes.
// local
[[nodiscard]] int64_t hash_str_loop(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    if (acc == int64_t{0}) {
      return int64_t{1};
    } else {
      return acc;
    }
  } else {
    return hash_str_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      (al_fx_add(al_fx_mul(acc, int64_t{33}), al_at(s, i)) & int64_t{2147483647})
    );
  }
}

/// Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored).
// local
[[nodiscard]] std::optional<SwimStatus> rumor_status(AlSym st) {
  const auto xar_case_k = st;
  if (al_equal(xar_case_k, al_sym("alive"))) {
    return al_sym("alive");
  } else if (al_equal(xar_case_k, al_sym("suspect"))) {
    return al_sym("suspect");
  } else if (al_equal(xar_case_k, al_sym("dead"))) {
    return al_sym("dead");
  } else {
    return std::nullopt;
  }
}

/// Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges.
// local
[[nodiscard]] int64_t status_rank(SwimStatus st) {
  const auto xar_case_k = st;
  if (al_equal(xar_case_k, al_sym("alive"))) {
    return int64_t{0};
  } else if (al_equal(xar_case_k, al_sym("suspect"))) {
    return int64_t{1};
  } else if (al_equal(xar_case_k, al_sym("dead"))) {
    return int64_t{2};
  } else {
    return {};
  }
}

/// Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow.
// local
[[nodiscard]] int64_t ms_to_ns(int64_t ms) {
  if (ms <= int64_t{0}) {
    return int64_t{0};
  } else if (ms > int64_t{57646075230LL}) {
    return int64_t{57646075230000000LL};
  } else {
    return al_fx_mul(ms, int64_t{1000000});
  }
}

/// Return the minimum of two fixnums.
// local
[[nodiscard]] int64_t fx_min(int64_t a, int64_t b) {
  if (a < b) {
    return a;
  } else {
    return b;
  }
}

/// Collect all SwimMember records from map m over keys ks.
// local
[[nodiscard]] std::vector<SwimMember> collect_members_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::vector<SwimMember> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    return collect_members_loop(al_tail(ks), m, al_cons(al_get(m, al_head(ks)), acc));
  }
}

/// Collect ids of all members currently in 'alive status.
// local
[[nodiscard]] std::vector<std::string> collect_alive_ids_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::vector<std::string> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto mb = al_get(m, al_head(ks));
    return collect_alive_ids_loop(
      al_tail(ks),
      m,
      al_if(al_eq(mb.status, al_sym("alive")), [&]() { return al_cons(mb.id, acc); }, [&]() { return acc; })
    );
  }
}

/// Build a rumor list snapshot from the current membership map.
// local
[[nodiscard]] std::vector<SwimRumor> build_rumors_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::vector<SwimRumor> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto mb = al_get(m, al_head(ks));
    return build_rumors_loop(
      al_tail(ks),
      m,
      al_cons(make_swimrumor(mb.id, mb.node_pid, mb.status, mb.incarnation), acc)
    );
  }
}

/// Build full membership rumor snapshot for piggybacking.
// local
[[nodiscard]] std::vector<SwimRumor> state_rumors(SwimState st) {
  const auto m = st.members;
  return build_rumors_loop(al_map_keys(m), m, {});
}

/// Encode all local CRDT states into a wire map (key -> encoded string).
// local
[[nodiscard]] std::unordered_map<std::string, std::string> encode_crdts_loop(std::vector<std::string> ks, std::unordered_map<std::string, crdt::Crdtval> cm, std::unordered_map<std::string, std::string> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    return encode_crdts_loop(al_tail(ks), cm, al_put(acc, k, crdt::crdt_encode(al_get(cm, k))));
  }
}

/// Produce wire-encoded snapshot of all CRDT keys on this node.
// local
[[nodiscard]] std::unordered_map<std::string, std::string> state_crdt_wire(SwimState st) {
  const auto cm = st.crdts;
  return encode_crdts_loop(al_map_keys(cm), cm, {});
}

/// Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped).
// local
[[nodiscard]] std::unordered_map<std::string, crdt::Crdtval> merge_crdt_wire_loop(std::vector<std::string> ks, std::unordered_map<std::string, std::string> wire, std::unordered_map<std::string, crdt::Crdtval> cm) {
  if (al_list_empty(ks)) {
    return cm;
  } else {
    const auto k = al_head(ks);
    const auto dec = crdt::crdt_decode(al_get(wire, k));
    if (al_is_null(dec)) {
      return merge_crdt_wire_loop(al_tail(ks), wire, cm);
    } else {
      const auto nv = al_if(al_has(cm, k), [&]() { return crdt::crdt_merge(al_get(cm, k), dec); }, [&]() { return dec; });
      return merge_crdt_wire_loop(al_tail(ks), wire, al_put(cm, k, nv));
    }
  }
}

/// Merge an incoming CRDT wire map into SwimState.
// local
[[nodiscard]] SwimState merge_crdt_wire(SwimState st, std::unordered_map<std::string, std::string> wire) {
  const auto ks = al_map_keys(wire);
  if (al_list_empty(ks)) {
    return st;
  } else {
    return with_crdts(st, merge_crdt_wire_loop(ks, wire, st.crdts));
  }
}

/// Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2.
// local
[[nodiscard]] std::vector<SwimMember> collect_peers_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::string skip1, std::string skip2, bool only_alive, std::vector<SwimMember> acc) {
  if (al_list_empty(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    const auto mb = al_get(m, k);
    const auto st = mb.status;
    const auto ok = al_and(
      (!(al_equal(k, skip1))),
      [&]() -> AlVal {
        return al_and(
          (!(al_equal(k, skip2))),
          [&]() -> AlVal {
            return (only_alive ? al_eq(st, al_sym("alive")) : (!(al_eq(st, al_sym("dead")))));
          }
        );
      }
    );
    return collect_peers_loop(
      al_tail(ks),
      m,
      skip1,
      skip2,
      only_alive,
      al_if(al_truthy(ok), [&]() { return al_cons(mb, acc); }, [&]() { return acc; })
    );
  }
}

/// Return the nth element of a non-empty SwimMember list (0-indexed).
// local
[[nodiscard]] SwimMember nth_member(std::vector<SwimMember> xs, int64_t idx) {
  if ((idx <= int64_t{0}) || al_list_empty(al_tail(xs))) {
    return al_head(xs);
  } else {
    return nth_member(al_tail(xs), al_fx_sub(idx, int64_t{1}));
  }
}

/// Remove the element at idx from a SwimMember list.
// local
[[nodiscard]] std::vector<SwimMember> remove_nth_member(std::vector<SwimMember> xs, int64_t idx, std::vector<SwimMember> acc) {
  if (al_list_empty(xs)) {
    return acc;
  } else if (idx == int64_t{0}) {
    if (al_list_empty(acc)) {
      return al_tail(xs);
    } else {
      return remove_nth_member(al_tail(xs), int64_t{-1}, acc);
    }
  } else {
    return remove_nth_member(al_tail(xs), al_fx_sub(idx, int64_t{1}), al_cons(al_head(xs), acc));
  }
}

/// Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng).
// local
[[nodiscard]] std::pair<std::vector<SwimMember>, int64_t> pick_k_members(std::vector<SwimMember> pool, int64_t k, int64_t rng, std::vector<SwimMember> acc) {
  const auto plen = al_len(pool);
  if ((k <= int64_t{0}) || (plen == int64_t{0})) {
    return std::pair<std::vector<SwimMember>, int64_t>{acc, rng};
  } else {
    const auto r1 = next_rng(rng);
    const auto idx = al_mod(al_fx_div(r1, int64_t{65536}), plen);
    const auto chosen = nth_member(pool, idx);
    const auto rest = remove_nth_member(pool, idx, {});
    return pick_k_members(rest, al_fx_sub(k, int64_t{1}), r1, al_cons(chosen, acc));
  }
}

/// Send a SwimMsg to each member in xs.
// local
// effects: !actors
[[nodiscard]] bool send_to_members(std::vector<SwimMember> xs, SwimMsg msg) {
  if (al_list_empty(xs)) {
    return true;
  } else {
    (void)(al_send(al_head(xs).node_pid, msg));
    return send_to_members(al_tail(xs), msg);
  }
}

/// Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng.
// local
// effects: !actors
[[nodiscard]] int64_t gossip_to_peers(SwimState st, std::vector<SwimRumor> rumors, std::unordered_map<std::string, std::string> wire, int64_t fanout) {
  const auto peers = collect_peers_loop(al_map_keys(st.members), st.members, st.id, "", false, {});
  const auto picked = pick_k_members(peers, fanout, st.rng, {});
  (void)(send_to_members(al_head(picked), SwimGossip{rumors, wire}));
  return al_tail(picked);
}

/// Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE.
// local
// effects: !actors
[[nodiscard]] SwimState refute_self(SwimState st, int64_t rinc) {
  const auto my_id = st.id;
  const auto new_inc = al_fx_add(rinc, int64_t{1});
  const auto self_mb = make_swimmember(my_id, st.me, al_sym("alive"), new_inc, int64_t{0});
  const auto m2 = al_put(st.members, my_id, self_mb);
  const auto st2 = with_inc_members(st, new_inc, m2);
  const auto refute_rumor = make_swimrumor(my_id, st.me, al_sym("alive"), new_inc);
  const auto rng2 = gossip_to_peers(
    st2,
    std::vector<SwimRumor>{refute_rumor},
    state_crdt_wire(st2),
    al_fx_add(int64_t{1}, al_len(al_map_keys(m2)))
  );
  return with_rng(st2, rng2);
}

/// Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
/// ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
/// record starts a fresh since-ns timer.
// local
// effects: !actors
[[nodiscard]] SwimState apply_rumor(SwimState st, SwimRumor r, int64_t now) {
  const auto rst = rumor_status(r.status);
  const auto rinc = r.incarnation;
  if (al_is_null(rst) || (rinc < int64_t{0}) || (rinc > swim_incarnation_max())) {
    return st;
  } else {
    return apply_known_rumor(st, r, (*rst), rinc, now);
  }
}

/// Merge a rumor whose status and incarnation were already validated by apply-rumor.
// local
// effects: !actors
[[nodiscard]] SwimState apply_known_rumor(SwimState st, SwimRumor r, SwimStatus rst, SwimInc rinc, int64_t now) {
  const auto my_id = st.id;
  const auto rid = r.id;
  const auto rpid = r.node_pid;
  if (al_equal(rid, my_id)) {
    if ((!(al_eq(rst, al_sym("alive")))) &&
      (rinc >= st.incarnation) &&
      (rinc < swim_incarnation_max())) {
      return refute_self(st, rinc);
    } else {
      return st;
    }
  } else {
    const auto members = st.members;
    const auto since = (al_eq(rst, al_sym("alive")) ? int64_t{0} : now);
    if (!(al_has(members, rid))) {
      if (al_eq(rst, al_sym("dead"))) {
        return st;
      } else {
        return with_members(st, al_put(members, rid, make_swimmember(rid, rpid, rst, rinc, since)));
      }
    } else {
      const auto cur = al_get(members, rid);
      const auto cur_inc = cur.incarnation;
      const auto wins = ((rinc > cur_inc) || ((rinc == cur_inc) && (status_rank(rst) > status_rank(cur.status))));
      if (al_truthy(wins)) {
        return with_members(st, al_put(members, rid, make_swimmember(rid, rpid, rst, rinc, since)));
      } else {
        return st;
      }
    }
  }
}

/// Apply a list of SwimRumors sequentially into SwimState.
// local
// effects: !actors
[[nodiscard]] SwimState apply_rumors(SwimState st, std::vector<SwimRumor> rs, int64_t now) {
  if (al_list_empty(rs)) {
    return st;
  } else {
    return apply_rumors(apply_rumor(st, al_head(rs), now), al_tail(rs), now);
  }
}

/// Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged.
// local
// effects: !actors
[[nodiscard]] SwimState mark_suspect(SwimState st, std::string target_id, int64_t now) {
  const auto members = st.members;
  if (!(al_has(members, target_id))) {
    return st;
  } else {
    const auto cur = al_get(members, target_id);
    if (!(al_eq(cur.status, al_sym("alive")))) {
      return st;
    } else {
      const auto inc = cur.incarnation;
      const auto tpid = cur.node_pid;
      const auto st2 = with_members(
        st,
        al_put(members, target_id, make_swimmember(target_id, tpid, al_sym("suspect"), inc, now))
      );
      const auto rumor = make_swimrumor(target_id, tpid, al_sym("suspect"), inc);
      const auto rng2 = gossip_to_peers(
        st2,
        std::vector<SwimRumor>{rumor},
        state_crdt_wire(st2),
        st2.cfg.gossip_fanout
      );
      return with_rng(st2, rng2);
    }
  }
}

/// Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors.
// local
[[nodiscard]] std::pair<std::unordered_map<std::string, SwimMember>, std::vector<SwimRumor>> promote_suspects_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::string my_id, int64_t now, int64_t sus_tmo_ns, std::vector<SwimRumor> promoted) {
  if (al_list_empty(ks)) {
    return std::pair<std::unordered_map<std::string, SwimMember>, std::vector<SwimRumor>>{m, promoted};
  } else {
    const auto k = al_head(ks);
    const auto mb = al_get(m, k);
    if ((!(al_equal(k, my_id))) &&
      al_eq(mb.status, al_sym("suspect")) &&
      (al_fx_sub(now, mb.since_ns) >= sus_tmo_ns)) {
      const auto mb2 = make_swimmember(k, mb.node_pid, al_sym("dead"), mb.incarnation, now);
      const auto r = make_swimrumor(k, mb.node_pid, al_sym("dead"), mb.incarnation);
      return promote_suspects_loop(
        al_tail(ks),
        al_put(m, k, mb2),
        my_id,
        now,
        sus_tmo_ns,
        al_cons(r, promoted)
      );
    } else {
      return promote_suspects_loop(al_tail(ks), m, my_id, now, sus_tmo_ns, promoted);
    }
  }
}

/// Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors.
// local
// effects: !actors
[[nodiscard]] SwimState check_suspect_timeouts(SwimState st, int64_t now) {
  const auto sus_ns = ms_to_ns(st.cfg.suspect_timeout_ms);
  const auto m = st.members;
  const auto res = promote_suspects_loop(al_map_keys(m), m, st.id, now, sus_ns, {});
  const auto dead_rs = al_tail(res);
  if (al_is_null(dead_rs)) {
    return st;
  } else {
    const auto st2 = with_members(st, al_head(res));
    const auto rng2 = gossip_to_peers(st2, dead_rs, state_crdt_wire(st2), st2.cfg.gossip_fanout);
    return with_rng(st2, rng2);
  }
}

/// Remove DEAD records (other than self) that have been dead for at least retention-ns.
// local
[[nodiscard]] std::unordered_map<std::string, SwimMember> drop_expired_dead(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, std::string my_id, int64_t now, int64_t retention_ns) {
  if (al_list_empty(ks)) {
    return m;
  } else {
    const auto k = al_head(ks);
    const auto mb = al_get(m, k);
    return drop_expired_dead(
      al_tail(ks),
      [&]() -> AlVal {
        if ((!(al_equal(k, my_id))) &&
          al_eq(mb.status, al_sym("dead")) &&
          (al_fx_sub(now, mb.since_ns) >= retention_ns)) {
          return al_del(m, k);
        } else {
          return m;
        }
      }(),
      my_id,
      now,
      retention_ns
    );
  }
}

/// Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id).
// local
[[nodiscard]] std::pair<int64_t, std::string> oldest_dead_loop(std::vector<std::string> ks, std::unordered_map<std::string, SwimMember> m, int64_t cnt, std::string best_id, int64_t best_ns) {
  if (al_list_empty(ks)) {
    return std::pair<int64_t, std::string>{cnt, best_id};
  } else {
    const auto mb = al_get(m, al_head(ks));
    if (al_eq(mb.status, al_sym("dead"))) {
      if ((cnt == int64_t{0}) || (mb.since_ns < best_ns)) {
        return oldest_dead_loop(al_tail(ks), m, al_fx_add(cnt, int64_t{1}), al_head(ks), mb.since_ns);
      } else {
        return oldest_dead_loop(al_tail(ks), m, al_fx_add(cnt, int64_t{1}), best_id, best_ns);
      }
    } else {
      return oldest_dead_loop(al_tail(ks), m, cnt, best_id, best_ns);
    }
  }
}

/// Retire the oldest DEAD records until at most swim-dead-cap tombstones remain.
// local
[[nodiscard]] std::unordered_map<std::string, SwimMember> cap_dead(std::unordered_map<std::string, SwimMember> m) {
  const auto r = oldest_dead_loop(al_map_keys(m), m, int64_t{0}, "", int64_t{0});
  if (al_head(r) <= swim_dead_cap()) {
    return m;
  } else {
    return cap_dead(al_del(m, al_tail(r)));
  }
}

/// Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded.
// local
[[nodiscard]] SwimState retire_dead(SwimState st, int64_t now) {
  const auto m = st.members;
  const auto m2 = cap_dead(drop_expired_dead(al_map_keys(m), m, st.id, now, swim_dead_retention_ns(st.cfg)));
  if (al_len(al_map_keys(m2)) == al_len(al_map_keys(m))) {
    return st;
  } else {
    return with_members(st, m2);
  }
}

/// Keep only relays whose deadline has not passed.
// local
[[nodiscard]] std::vector<SwimRelay> live_relays(std::vector<SwimRelay> rs, int64_t now, std::vector<SwimRelay> acc) {
  if (al_list_empty(rs)) {
    return acc;
  } else if (now < al_head(rs).deadline_ns) {
    return live_relays(al_tail(rs), now, al_cons(al_head(rs), acc));
  } else {
    return live_relays(al_tail(rs), now, acc);
  }
}

/// Drop expired ping-req relays.
// local
[[nodiscard]] SwimState expire_relays(SwimState st, int64_t now) {
  if (al_is_null(st.relays)) {
    return st;
  } else {
    return with_relays(st, live_relays(st.relays, now, {}));
  }
}

/// Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1).
// local
[[nodiscard]] int64_t ns_add(int64_t a, int64_t b) {
  const auto mx = swim_incarnation_max();
  if (b <= int64_t{0}) {
    return a;
  } else if (a >= al_fx_sub(mx, b)) {
    return mx;
  } else {
    return al_fx_add(a, b);
  }
}

/// Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now).
// local
[[nodiscard]] int64_t ns_rem(int64_t deadline, int64_t now) {
  if (deadline <= now) {
    return int64_t{0};
  } else if ((deadline >= int64_t{0}) && (now < int64_t{0})) {
    const auto mx = swim_incarnation_max();
    const auto neg_now = al_if((now == int64_t{-1152921504606846976LL}), [&]() { return swim_incarnation_max(); }, [&]() { return al_fx_sub(int64_t{0}, now); });
    if (deadline >= al_fx_sub(mx, neg_now)) {
      return mx;
    } else {
      return al_fx_add(deadline, neg_now);
    }
  } else {
    return al_fx_sub(deadline, now);
  }
}

/// Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
/// target at once when no helper (or no target pid) is available.
// local
// effects: !actors
[[nodiscard]] SwimState escalate_direct_probe(SwimState st, SwimProbe pr, int64_t now) {
  const auto tid = pr.target_id;
  const auto tpid = pr.target_pid;
  const auto cfg = st.cfg;
  const auto helpers = collect_peers_loop(al_map_keys(st.members), st.members, st.id, tid, true, {});
  const auto picked = pick_k_members(helpers, cfg.indirect_k, st.rng, {});
  const auto chosen = al_head(picked);
  if (al_is_null(chosen) || al_is_null(tpid)) {
    return with_probe(mark_suspect(st, tid, now), idle_probe());
  } else {
    (void)(send_to_members(chosen, SwimPingReq{pr.seq, tid, tpid, st.me, state_rumors(st)}));
    return with_rng(
      with_probe(
        st,
        make_swimprobe(
          al_sym("indirect"),
          pr.seq,
          tid,
          tpid,
          ns_add(now, ms_to_ns(cfg.indirect_timeout_ms))
        )
      ),
      al_tail(picked)
    );
  }
}

/// Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
/// target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
// local
// effects: !actors
[[nodiscard]] SwimState check_probe_timeout(SwimState st, int64_t now) {
  const auto pr = st.probe;
  const auto pending = (now < pr.deadline_ns);
  const auto xar_case_k = pr.phase;
  if (al_equal(xar_case_k, al_sym("idle"))) {
    return st;
  } else if (al_equal(xar_case_k, al_sym("direct"))) {
    if (al_truthy(pending)) {
      return st;
    } else {
      return escalate_direct_probe(st, pr, now);
    }
  } else if (al_equal(xar_case_k, al_sym("indirect"))) {
    if (al_truthy(pending)) {
      return st;
    } else {
      return with_probe(mark_suspect(st, pr.target_id, now), idle_probe());
    }
  } else {
    return {};
  }
}

/// Compare two strings bytewise starting at index i; returns t iff a < b.
// local
[[nodiscard]] bool str_lt_at(std::string a, std::string b, int64_t i, int64_t la, int64_t lb) {
  if ((i == la) && (i == lb)) {
    return false;
  } else if (i == la) {
    return true;
  } else if (i == lb) {
    return false;
  } else if (al_at(a, i) < al_at(b, i)) {
    return true;
  } else if (al_at(a, i) > al_at(b, i)) {
    return false;
  } else {
    return str_lt_at(a, b, al_fx_add(i, int64_t{1}), la, lb);
  }
}

/// Strict lexicographic bytewise less-than on strings.
// local
[[nodiscard]] bool str_lt(std::string a, std::string b) {
  return str_lt_at(a, b, int64_t{0}, al_len(a), al_len(b));
}

/// Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
/// so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
// local
[[nodiscard]] std::string rr_pick(std::vector<SwimMember> ms, std::string cursor, std::string succ, bool has_succ, std::string least) {
  if (al_list_empty(ms)) {
    if (has_succ) {
      return succ;
    } else {
      return least;
    }
  } else {
    const auto id = al_head(ms).id;
    if (str_lt(cursor, id) && ((!has_succ) || str_lt(id, succ))) {
      return rr_pick(al_tail(ms), cursor, id, true, (str_lt(id, least) ? al_str(id) : al_str(least)));
    } else {
      return rr_pick(
        al_tail(ms),
        cursor,
        succ,
        has_succ,
        (str_lt(id, least) ? al_str(id) : al_str(least))
      );
    }
  }
}

/// Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due.
// local
// effects: !actors
[[nodiscard]] SwimState maybe_start_probe(SwimState st, int64_t now) {
  const auto pr = st.probe;
  const auto cfg = st.cfg;
  if ((!(al_eq(pr.phase, al_sym("idle")))) || (now < st.next_probe_ns)) {
    return st;
  } else {
    const auto next_p = ns_add(now, ms_to_ns(cfg.period_ms));
    const auto members = st.members;
    const auto peers = collect_peers_loop(al_map_keys(members), members, st.id, "", false, {});
    if (al_list_empty(peers)) {
      return with_probe_round(st, pr, st.next_seq, next_p, st.rng);
    } else {
      const auto tid = rr_pick(peers, st.probe_cursor, "", false, al_head(peers).id);
      const auto tpid = (al_get(members, tid)).node_pid;
      const auto seq = st.next_seq;
      const auto rumors = state_rumors(st);
      const auto wire = state_crdt_wire(st);
      (void)(al_send(tpid, SwimPing{seq, st.id, st.me, rumors, wire}));
      const auto st1 = with_probe_round(
        with_cursor(st, tid),
        make_swimprobe(
          al_sym("direct"),
          seq,
          tid,
          tpid,
          ns_add(now, ms_to_ns(cfg.ack_timeout_ms))
        ),
        al_if((seq >= swim_incarnation_max()), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(seq, int64_t{1}); }),
        next_p,
        st.rng
      );
      const auto rng2 = gossip_to_peers(st1, rumors, wire, cfg.gossip_fanout);
      return with_rng(st1, rng2);
    }
  }
}

/// Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms].
// local
[[nodiscard]] int64_t next_wait_ms(SwimState st, int64_t now) {
  const auto cfg = st.cfg;
  const auto cap = cfg.period_ms;
  const auto d_probe = ns_rem(st.next_probe_ns, now);
  const auto pr = st.probe;
  const auto d_ns = al_if(al_eq(pr.phase, al_sym("idle")), [&]() { return d_probe; }, [&]() { return fx_min(d_probe, ns_rem(pr.deadline_ns, now)); });
  const auto ms = al_fx_div(d_ns, int64_t{1000000});
  if (ms <= int64_t{5}) {
    return int64_t{5};
  } else if (ms > cap) {
    return cap;
  } else {
    return ms;
  }
}

/// Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
/// check probe deadlines, start the next probe, and schedule the next tick deadline.
// effects: !actors
[[nodiscard]] SwimState swim_state_tick(SwimState st, int64_t now) {
  const auto st1 = check_suspect_timeouts(st, now);
  const auto st2 = retire_dead(st1, now);
  const auto st3 = expire_relays(st2, now);
  const auto st4 = check_probe_timeout(st3, now);
  const auto st5 = maybe_start_probe(st4, now);
  return with_next_tick(st5, ns_add(now, ms_to_ns(next_wait_ms(st5, now))));
}

/// Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns.
// local
[[nodiscard]] int64_t wait_until_ms(int64_t deadline_ns, int64_t now) {
  const auto d = ns_rem(deadline_ns, now);
  if (d <= int64_t{0}) {
    return int64_t{0};
  } else {
    const auto q = al_fx_div(d, int64_t{1000000});
    if (al_mod(d, int64_t{1000000}) == int64_t{0}) {
      return q;
    } else {
      return al_fx_add(q, int64_t{1});
    }
  }
}

/// Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot.
// local
// effects: !actors
[[nodiscard]] SwimState on_ping(SwimState st, int64_t seq, std::string from_id, SwimPid from_pid, std::vector<SwimRumor> rumors, std::unordered_map<std::string, std::string> wire, int64_t now) {
  const auto st1 = apply_rumors(st, rumors, now);
  const auto st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, al_sym("alive"), int64_t{0}), now);
  const auto st3 = merge_crdt_wire(st2, wire);
  (void)(al_send(from_pid, SwimAck{seq, st3.id, st3.me, state_rumors(st3), state_crdt_wire(st3)}));
  return st3;
}

/// Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target.
// local
// effects: !actors
[[nodiscard]] SwimState on_ack(SwimState st, int64_t seq, std::string from_id, SwimPid from_pid, std::vector<SwimRumor> rumors, std::unordered_map<std::string, std::string> wire, int64_t now) {
  const auto st1 = apply_rumors(st, rumors, now);
  const auto st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, al_sym("alive"), int64_t{0}), now);
  const auto st3 = merge_crdt_wire(st2, wire);
  const auto pr = st3.probe;
  if ((!(al_eq(pr.phase, al_sym("idle")))) &&
    (pr.seq == seq) &&
    al_equal(pr.target_id, from_id) &&
    al_equal(pr.target_pid, from_pid)) {
    return with_probe(st3, idle_probe());
  } else {
    return st3;
  }
}

/// Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf.
// local
// effects: !actors
[[nodiscard]] SwimState on_ping_req(SwimState st, int64_t seq, std::string target_id, SwimPid target_pid, SwimPid requester, std::vector<SwimRumor> rumors, int64_t now) {
  const auto st1 = apply_rumors(st, rumors, now);
  if (al_len(st1.relays) >= swim_relay_cap()) {
    return st1;
  } else {
    const auto dl = ns_add(now, ms_to_ns(st1.cfg.indirect_timeout_ms));
    (void)(al_send(target_pid, SwimIndirectPing{seq, st1.me, requester}));
    return with_relays(
      st1,
      al_cons(make_swimrelay(seq, target_id, target_pid, requester, dl), st1.relays)
    );
  }
}

/// Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester).
// local
[[nodiscard]] bool relay_matches(SwimRelay r, int64_t seq, std::string target_id, SwimPid target_pid, SwimPid requester) {
  return ((r.seq == seq) &&
    al_equal(r.target_id, target_id) &&
    al_equal(r.target_pid, target_pid) &&
    al_equal(r.requester, requester));
}

/// Reverse-append a relay list onto tail.
// local
[[nodiscard]] std::vector<SwimRelay> rev_append_relays(std::vector<SwimRelay> xs, std::vector<SwimRelay> tail) {
  if (al_list_empty(xs)) {
    return tail;
  } else {
    return rev_append_relays(al_tail(xs), al_cons(al_head(xs), tail));
  }
}

/// Remove the first relay matching an indirect ACK, returning (found . remaining-relays).
// local
[[nodiscard]] std::pair<bool, std::vector<SwimRelay>> take_relay(std::vector<SwimRelay> rs, int64_t seq, std::string target_id, SwimPid target_pid, SwimPid requester, std::vector<SwimRelay> acc) {
  if (al_list_empty(rs)) {
    return std::pair<bool, std::vector<SwimRelay>>{nullptr, acc};
  } else if (relay_matches(al_head(rs), seq, target_id, target_pid, requester)) {
    return std::pair<bool, std::vector<SwimRelay>>{true, rev_append_relays(acc, al_tail(rs))};
  } else {
    return take_relay(
      al_tail(rs),
      seq,
      target_id,
      target_pid,
      requester,
      al_cons(al_head(rs), acc)
    );
  }
}

/// Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay.
// local
// effects: !actors
[[nodiscard]] SwimState on_indirect_ack(SwimState st, int64_t seq, std::string target_id, SwimPid target_pid, SwimPid requester) {
  const auto r = take_relay(st.relays, seq, target_id, target_pid, requester, {});
  if (!al_truthy(al_head(r))) {
    return st;
  } else {
    const auto st1 = with_relays(st, al_tail(r));
    (void)(al_send(requester, SwimAck{seq, target_id, target_pid, state_rumors(st1), state_crdt_wire(st1)}));
    return st1;
  }
}

/// Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot.
// local
// effects: !actors
[[nodiscard]] SwimState on_join_hello(SwimState st, std::string from_id, SwimPid from_pid, int64_t inc, std::vector<SwimRumor> rumors, std::unordered_map<std::string, std::string> wire, int64_t now) {
  const auto st1 = apply_rumors(st, rumors, now);
  const auto st2 = apply_rumor(st1, make_swimrumor(from_id, from_pid, al_sym("alive"), inc), now);
  const auto st3 = merge_crdt_wire(st2, wire);
  const auto all_rumors = state_rumors(st3);
  const auto all_wire = state_crdt_wire(st3);
  (void)(al_send(from_pid, SwimGossip{all_rumors, all_wire}));
  return with_rng(st3, gossip_to_peers(st3, all_rumors, all_wire, st3.cfg.gossip_fanout));
}

/// Apply one peer protocol message to st at monotonic time now (control messages are ignored).
// effects: !actors
[[nodiscard]] SwimState swim_state_handle(SwimState st, SwimMsg msg, int64_t now) {
  const auto xar_m = msg;
  if (const auto* xar_v = std::get_if<SwimPing>(&xar_m)) {
    const auto seq = xar_v->seq;
    const auto from_id = xar_v->from_id;
    const auto from_pid = xar_v->from_pid;
    const auto rumors = xar_v->rumors;
    const auto wire = xar_v->crdt_wire;
    return on_ping(st, seq, from_id, from_pid, rumors, wire, now);
  }
  if (const auto* xar_v = std::get_if<SwimAck>(&xar_m)) {
    const auto seq = xar_v->seq;
    const auto from_id = xar_v->from_id;
    const auto from_pid = xar_v->from_pid;
    const auto rumors = xar_v->rumors;
    const auto wire = xar_v->crdt_wire;
    return on_ack(st, seq, from_id, from_pid, rumors, wire, now);
  }
  if (const auto* xar_v = std::get_if<SwimPingReq>(&xar_m)) {
    const auto seq = xar_v->seq;
    const auto target_id = xar_v->target_id;
    const auto target_pid = xar_v->target_pid;
    const auto requester = xar_v->requester;
    const auto rumors = xar_v->rumors;
    return on_ping_req(st, seq, target_id, target_pid, requester, rumors, now);
  }
  if (const auto* xar_v = std::get_if<SwimIndirectPing>(&xar_m)) {
    const auto seq = xar_v->seq;
    const auto from_pid = xar_v->from_pid;
    const auto requester = xar_v->requester;
    (void)(al_send(from_pid, SwimIndirectAck{seq, st.id, st.me, requester}));
    return st;
  }
  if (const auto* xar_v = std::get_if<SwimIndirectAck>(&xar_m)) {
    const auto seq = xar_v->seq;
    const auto target_id = xar_v->target_id;
    const auto target_pid = xar_v->target_pid;
    const auto requester = xar_v->requester;
    return on_indirect_ack(st, seq, target_id, target_pid, requester);
  }
  if (const auto* xar_v = std::get_if<SwimGossip>(&xar_m)) {
    const auto rumors = xar_v->rumors;
    const auto wire = xar_v->crdt_wire;
    return merge_crdt_wire(apply_rumors(st, rumors, now), wire);
  }
  if (const auto* xar_v = std::get_if<SwimJoinHello>(&xar_m)) {
    const auto from_id = xar_v->from_id;
    const auto from_pid = xar_v->from_pid;
    const auto inc = xar_v->incarnation;
    const auto rumors = xar_v->rumors;
    const auto wire = xar_v->crdt_wire;
    return on_join_hello(st, from_id, from_pid, inc, rumors, wire, now);
  }
  return st;
}

/// Create a fresh single-member SwimState for node id with handle me at monotonic time now.
[[nodiscard]] SwimState swim_state_new(std::string id, SwimPid me, SwimConfig cfg, int64_t now) {
  const auto p = ns_add(now, ms_to_ns(cfg.period_ms));
  return make_swimstate(
    id,
    me,
    cfg,
    int64_t{0},
    al_put(AlMap{}, id, make_swimmember(id, me, al_sym("alive"), int64_t{0}, int64_t{0})),
    AlMap{},
    idle_probe(),
    int64_t{1},
    p,
    hash_str_loop(id, int64_t{0}, al_len(id), int64_t{5381}),
    nullptr,
    p,
    ""
  );
}

/// Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st.
[[nodiscard]] std::vector<SwimMember> swim_state_members(SwimState st) {
  const auto m = st.members;
  return collect_members_loop(al_map_keys(m), m, {});
}

/// Membership record for id in st, or nil when unknown or retired.
[[nodiscard]] std::optional<SwimMember> swim_state_member(SwimState st, std::string id) {
  const auto m = st.members;
  if (al_has(m, id)) {
    return al_narrow<std::optional<SwimMember>>(al_get(m, id));
  } else {
    return std::nullopt;
  }
}

/// Current self incarnation of st.
[[nodiscard]] int64_t swim_state_incarnation(SwimState st) {
  return st.incarnation;
}

/// Phase of the active probe in st ('idle, 'direct, or 'indirect).
[[nodiscard]] SwimPhase swim_state_probe_phase(SwimState st) {
  return st.probe.phase;
}

/// Target id of the active probe in st ("" when idle).
[[nodiscard]] std::string swim_state_probe_target(SwimState st) {
  return st.probe.target_id;
}

/// Sequence number of the active probe in st (0 when idle).
[[nodiscard]] int64_t swim_state_probe_seq(SwimState st) {
  return st.probe.seq;
}

/// Number of outstanding ping-req relays tracked by st.
[[nodiscard]] int64_t swim_state_relay_count(SwimState st) {
  return al_len(st.relays);
}

/// Monotonic deadline (ns) at which st's next protocol tick is due.
[[nodiscard]] int64_t swim_state_next_tick_ns(SwimState st) {
  return st.next_tick_ns;
}

/// Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
/// the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
// local
// effects: (!io !actors)
[[nodiscard]] AlSym swim_loop(SwimState st) {
  const auto now = al_sys_time_ns();
  const auto st0 = al_if((now >= st.next_tick_ns), [&]() { return swim_state_tick(st, now); }, [&]() { return st; });
  const auto wait_ms = wait_until_ms(st0.next_tick_ns, now);
  const auto xar_msg = al_recv_timeout(wait_ms); // recv-match
  if (al_is_null(xar_msg)) {
    return swim_loop(st0);
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<SwimPing>(xar_m)) {
      const auto seq = xar_v->seq;
      const auto from_id = xar_v->from_id;
      const auto from_pid = xar_v->from_pid;
      const auto rumors = xar_v->rumors;
      const auto wire = xar_v->crdt_wire;
      return swim_loop(on_ping(st0, seq, from_id, from_pid, rumors, wire, al_sys_time_ns()));
    }
    if (const auto* xar_v = al_get_if<SwimAck>(xar_m)) {
      const auto seq = xar_v->seq;
      const auto from_id = xar_v->from_id;
      const auto from_pid = xar_v->from_pid;
      const auto rumors = xar_v->rumors;
      const auto wire = xar_v->crdt_wire;
      return swim_loop(on_ack(st0, seq, from_id, from_pid, rumors, wire, al_sys_time_ns()));
    }
    if (const auto* xar_v = al_get_if<SwimPingReq>(xar_m)) {
      const auto seq = xar_v->seq;
      const auto target_id = xar_v->target_id;
      const auto target_pid = xar_v->target_pid;
      const auto requester = xar_v->requester;
      const auto rumors = xar_v->rumors;
      return swim_loop(on_ping_req(st0, seq, target_id, target_pid, requester, rumors, al_sys_time_ns()));
    }
    if (const auto* xar_v = al_get_if<SwimIndirectPing>(xar_m)) {
      const auto seq = xar_v->seq;
      const auto from_pid = xar_v->from_pid;
      const auto requester = xar_v->requester;
      (void)(al_send(from_pid, SwimIndirectAck{seq, st0.id, st0.me, requester}));
      return swim_loop(st0);
    }
    if (const auto* xar_v = al_get_if<SwimIndirectAck>(xar_m)) {
      const auto seq = xar_v->seq;
      const auto target_id = xar_v->target_id;
      const auto target_pid = xar_v->target_pid;
      const auto requester = xar_v->requester;
      return swim_loop(on_indirect_ack(st0, seq, target_id, target_pid, requester));
    }
    if (const auto* xar_v = al_get_if<SwimGossip>(xar_m)) {
      const auto rumors = xar_v->rumors;
      const auto wire = xar_v->crdt_wire;
      return swim_loop(merge_crdt_wire(apply_rumors(st0, rumors, al_sys_time_ns()), wire));
    }
    if (const auto* xar_v = al_get_if<SwimJoinReq>(xar_m)) {
      const auto seed = xar_v->seed;
      const auto reply_to = xar_v->reply_to;
      (void)(al_send(seed, SwimJoinHello{st0.id, st0.me, st0.incarnation, state_rumors(st0), state_crdt_wire(st0)}));
      (void)(al_send(reply_to, SwimOk{st0.me}));
      return swim_loop(st0);
    }
    if (const auto* xar_v = al_get_if<SwimJoinHello>(xar_m)) {
      const auto from_id = xar_v->from_id;
      const auto from_pid = xar_v->from_pid;
      const auto inc = xar_v->incarnation;
      const auto rumors = xar_v->rumors;
      const auto wire = xar_v->crdt_wire;
      return swim_loop(on_join_hello(st0, from_id, from_pid, inc, rumors, wire, al_sys_time_ns()));
    }
    if (const auto* xar_v = al_get_if<SwimMembersReq>(xar_m)) {
      const auto reply_to = xar_v->reply_to;
      (void)(al_send(reply_to, SwimMembersAns{st0.me, swim_state_members(st0)}));
      return swim_loop(st0);
    }
    if (const auto* xar_v = al_get_if<SwimAliveReq>(xar_m)) {
      const auto reply_to = xar_v->reply_to;
      const auto m = st0.members;
      (void)(al_send(reply_to, SwimAliveAns{st0.me, collect_alive_ids_loop(al_map_keys(m), m, {})}));
      return swim_loop(st0);
    }
    if (const auto* xar_v = al_get_if<SwimUpdateCrdt>(xar_m)) {
      const auto key = xar_v->key;
      const auto val = xar_v->val;
      const auto reply_to = xar_v->reply_to;
      const auto cm = st0.crdts;
      if (al_has(cm, key) && (!(al_truthy(crdt::crdt_same_variant(al_get(cm, key), val))))) {
        (void)(al_send(reply_to, SwimRejected{st0.me, "incompatible CRDT variant for key"}));
        return swim_loop(st0);
      } else {
        const auto nv = al_if(al_has(cm, key), [&]() { return crdt::crdt_merge(al_get(cm, key), val); }, [&]() { return val; });
        const auto st1 = with_crdts(st0, al_put(cm, key, nv));
        const auto rng2 = gossip_to_peers(st1, state_rumors(st1), state_crdt_wire(st1), st1.cfg.gossip_fanout);
        (void)(al_send(reply_to, SwimOk{st1.me}));
        return swim_loop(with_rng(st1, rng2));
      }
    }
    if (const auto* xar_v = al_get_if<SwimGetCrdt>(xar_m)) {
      const auto key = xar_v->key;
      const auto reply_to = xar_v->reply_to;
      const auto cm = st0.crdts;
      const auto v = al_if(al_has(cm, key), [&]() { return al_get(cm, key); }, [&]() { return nullptr; });
      (void)(al_send(reply_to, SwimStateAns{st0.me, v}));
      return swim_loop(st0);
    }
    if (const auto* xar_v = al_get_if<SwimInjectSuspect>(xar_m)) {
      const auto target_id = xar_v->target_id;
      const auto inc = xar_v->incarnation;
      const auto reply_to = xar_v->reply_to;
      const auto m = st0.members;
      if (al_has(m, target_id)) {
        const auto tpid = (al_get(m, target_id)).node_pid;
        const auto rumor = make_swimrumor(target_id, tpid, al_sym("suspect"), inc);
        const auto st1 = apply_rumor(st0, rumor, al_sys_time_ns());
        const auto all_peers = collect_peers_loop(al_map_keys(st1.members), st1.members, st1.id, "", false, {});
        (void)(send_to_members(all_peers, SwimGossip{std::vector<SwimRumor>{rumor}, {}}));
        (void)(al_send(reply_to, SwimOk{st1.me}));
        return swim_loop(st1);
      } else {
        (void)(al_send(reply_to, SwimOk{st0.me}));
        return swim_loop(st0);
      }
    }
    if (const auto* xar_v = al_get_if<SwimCrash>(xar_m)) {
      const auto reply_to = xar_v->reply_to;
      (void)(al_send(reply_to, SwimOk{st0.me}));
      return al_sym("crashed");
    }
    if (const auto* xar_v = al_get_if<SwimStop>(xar_m)) {
      const auto reply_to = xar_v->reply_to;
      (void)(al_send(reply_to, SwimStopped{st0.me}));
      return al_sym("stopped");
    }
    return {};
  }
}

/// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool _x_acr_rt_pid_alive(AlPid<M> p) {
  [[maybe_unused]] const auto _s = al_self();
  if (al_eq(p, _s)) {
    return true;
  } else {
    return al_is_pid(p);
  }
}

/// Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors).
// local
// effects: !actors
[[nodiscard]] std::optional<SwimReply> swim_await_reply(SwimPid node, int64_t slice, int64_t rem) {
  const auto w = ((rem < slice) ? rem : slice);
  const auto got = [&]() -> AlVal {
    const auto xar_msg = al_recv_timeout(w); // recv-match
    if (al_is_null(xar_msg)) {
      return nullptr;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          return SwimOk{from};
        }
      }
      if (const auto* xar_v = al_get_if<SwimRejected>(xar_m)) {
        const auto from = xar_v->from;
        const auto why = xar_v->reason;
        if (al_equal(from, node)) {
          return SwimRejected{from, why};
        }
      }
      if (const auto* xar_v = al_get_if<SwimMembersAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto ms = xar_v->members;
        if (al_equal(from, node)) {
          return SwimMembersAns{from, ms};
        }
      }
      if (const auto* xar_v = al_get_if<SwimAliveAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto ids = xar_v->alive;
        if (al_equal(from, node)) {
          return SwimAliveAns{from, ids};
        }
      }
      if (const auto* xar_v = al_get_if<SwimStateAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto v = xar_v->val;
        if (al_equal(from, node)) {
          return SwimStateAns{from, v};
        }
      }
      if (const auto* xar_v = al_get_if<SwimStopped>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          return SwimStopped{from};
        }
      }
      return nullptr;
    }
  }();
  if (!al_is_null(got)) {
    return got;
  } else if (al_fx_sub(rem, w) <= int64_t{0}) {
    return std::nullopt;
  } else if (_x_acr_rt_pid_alive(node)) {
    return swim_await_reply(
      node,
      al_if((slice < int64_t{250}), [&]() { return al_fx_mul(slice, int64_t{2}); }, [&]() { return int64_t{500}; }),
      al_fx_sub(rem, w)
    );
  } else {
    const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
    if (al_is_null(xar_msg)) {
      return std::nullopt;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          return SwimOk{from};
        }
      }
      if (const auto* xar_v = al_get_if<SwimRejected>(xar_m)) {
        const auto from = xar_v->from;
        const auto why = xar_v->reason;
        if (al_equal(from, node)) {
          return SwimRejected{from, why};
        }
      }
      if (const auto* xar_v = al_get_if<SwimMembersAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto ms = xar_v->members;
        if (al_equal(from, node)) {
          return SwimMembersAns{from, ms};
        }
      }
      if (const auto* xar_v = al_get_if<SwimAliveAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto ids = xar_v->alive;
        if (al_equal(from, node)) {
          return SwimAliveAns{from, ids};
        }
      }
      if (const auto* xar_v = al_get_if<SwimStateAns>(xar_m)) {
        const auto from = xar_v->from;
        const auto v = xar_v->val;
        if (al_equal(from, node)) {
          return SwimStateAns{from, v};
        }
      }
      if (const auto* xar_v = al_get_if<SwimStopped>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          return SwimStopped{from};
        }
      }
      return std::nullopt;
    }
  }
}

/// Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node).
// local
// effects: !actors
[[nodiscard]] std::optional<SwimReply> swim_rpc(SwimPid node, SwimMsg msg) {
  if (!_x_acr_rt_pid_alive(node)) {
    return std::nullopt;
  } else {
    (void)(al_send(node, msg));
    return swim_await_reply(node, int64_t{25}, int64_t{5000});
  }
}

/// Start a new SWIM node actor with custom SwimConfig timings.
// effects: (!io !actors)
[[nodiscard]] SwimPid swim_start_opts(std::string id, SwimConfig cfg) {
  return al_spawn([=]() -> AlVal {
    return swim_loop(swim_state_new(id, al_self(), cfg, al_sys_time_ns()));
  }, nullptr);
}

/// Start a new SWIM node actor using default protocol timings.
// effects: (!io !actors)
[[nodiscard]] SwimPid swim_start(std::string id) {
  return swim_start_opts(id, swim_default_config());
}

/// Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement).
// effects: !actors
[[nodiscard]] bool swim_join(SwimPid node, SwimPid seed) {
  const auto rep = swim_rpc(node, SwimJoinReq{seed, al_self()});
  if (al_is_null(rep)) {
    return false;
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
      (void)xar_v;
      return true;
    }
    return false;
  }
}

/// Query all known membership records (ALIVE, SUSPECT, DEAD) on node.
// effects: !actors
[[nodiscard]] std::vector<SwimMember> swim_members(SwimPid node) {
  const auto rep = swim_rpc(node, SwimMembersReq{al_self()});
  if (al_is_null(rep)) {
    return {};
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimMembersAns>(xar_m)) {
      const auto ms = xar_v->members;
      return ms;
    }
    return {};
  }
}

/// Query the ids of all members currently considered ALIVE by node.
// effects: !actors
[[nodiscard]] std::vector<std::string> swim_alive_members(SwimPid node) {
  const auto rep = swim_rpc(node, SwimAliveReq{al_self()});
  if (al_is_null(rep)) {
    return {};
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimAliveAns>(xar_m)) {
      const auto ids = xar_v->alive;
      return ids;
    }
    return {};
  }
}

/// Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
/// different CRDT variant (the update is rejected) or the node does not answer.
// effects: !actors
[[nodiscard]] bool swim_gossip_state(SwimPid node, std::string key, crdt::Crdtval val) {
  const auto rep = swim_rpc(node, SwimUpdateCrdt{key, val, al_self()});
  if (al_is_null(rep)) {
    return false;
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
      (void)xar_v;
      return true;
    }
    return false;
  }
}

/// Retrieve the current merged CRDT value for key on node, or nil if absent.
// effects: !actors
[[nodiscard]] std::optional<crdt::Crdtval> swim_get_state(SwimPid node, std::string key) {
  const auto rep = swim_rpc(node, SwimGetCrdt{key, al_self()});
  if (al_is_null(rep)) {
    return std::nullopt;
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimStateAns>(xar_m)) {
      const auto v = xar_v->val;
      return v;
    }
    return std::nullopt;
  }
}

/// Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation.
// effects: !actors
[[nodiscard]] bool swim_inject_suspect(SwimPid node, std::string target_id, int64_t incarnation) {
  const auto rep = swim_rpc(node, SwimInjectSuspect{target_id, incarnation, al_self()});
  if (al_is_null(rep)) {
    return false;
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
      (void)xar_v;
      return true;
    }
    return false;
  }
}

/// Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice.
// effects: !actors
[[nodiscard]] bool swim_crash_node(SwimPid node) {
  if (!_x_acr_rt_pid_alive(node)) {
    return false;
  } else {
    const auto me = al_self();
    (void)(al_monitor(node));
    (void)(al_send(node, SwimCrash{me}));
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      return false;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SwimOk>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          {
            const auto xar_msg_2 = al_recv_timeout(int64_t{2000}); // recv-match
            if (al_is_null(xar_msg_2)) {
              (void)(nullptr);
            } else {
              const auto xar_m_2 = al_at_c<1>(xar_msg_2);
              bool xar_mdone = false;
              if (!xar_mdone && ((al_is_pair(xar_m_2) &&
                al_eq(al_head(xar_m_2), al_sym("down")) &&
                (al_is_pair(al_tail(xar_m_2)) &&
                  (al_is_pair(al_tail(al_tail(xar_m_2))) && al_is_null(al_tail(al_tail(al_tail(xar_m_2))))))))) {
                const auto p = al_head(al_tail(xar_m_2));
                if (al_equal(p, node)) {
                  xar_mdone = true;
                  (void)(true);
                }
              }
            }
          }
          return true;
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_equal(p, node)) {
          return false;
        }
      }
      return false;
    }
  }
}

/// Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail).
// effects: !actors
[[nodiscard]] bool swim_stop(SwimPid node) {
  if (!_x_acr_rt_pid_alive(node)) {
    return false;
  } else {
    const auto me = al_self();
    (void)(al_monitor(node));
    (void)(al_send(node, SwimStop{me}));
    const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
    if (al_is_null(xar_msg)) {
      return false;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SwimStopped>(xar_m)) {
        const auto from = xar_v->from;
        if (al_equal(from, node)) {
          {
            const auto xar_msg_2 = al_recv_timeout(int64_t{2000}); // recv-match
            if (al_is_null(xar_msg_2)) {
              (void)(nullptr);
            } else {
              const auto xar_m_2 = al_at_c<1>(xar_msg_2);
              bool xar_mdone = false;
              if (!xar_mdone && ((al_is_pair(xar_m_2) &&
                al_eq(al_head(xar_m_2), al_sym("down")) &&
                (al_is_pair(al_tail(xar_m_2)) &&
                  (al_is_pair(al_tail(al_tail(xar_m_2))) && al_is_null(al_tail(al_tail(al_tail(xar_m_2))))))))) {
                const auto p = al_head(al_tail(xar_m_2));
                if (al_equal(p, node)) {
                  xar_mdone = true;
                  (void)(true);
                }
              }
            }
          }
          return true;
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_equal(p, node)) {
          return false;
        }
      }
      return false;
    }
  }
}

}  // namespace acr_swim

