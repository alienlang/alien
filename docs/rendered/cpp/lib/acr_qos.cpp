// [Alien pure view (cpp) | 150 fns, 22 structs | 92 effectful]
// effects: spawn=8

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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
inline AlVal al_recv() { return nullptr; }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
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

namespace acr_qos {

template <typename R = AlVal>
struct QosDone;
template <typename R = AlVal>
struct QosFailed;
template <typename R = AlVal>
struct QosSubmitted;
template <typename R = AlVal>
struct QosPrioAck;
template <typename R = AlVal>
struct QosCancelAck;
template <typename R = AlVal>
struct QosStatsAck;
template <typename R = AlVal>
struct QosLaneAck;
template <typename R = AlVal>
struct QosStopAck;
template <typename R = AlVal>
using QosReply = std::variant<QosDone<R>, QosFailed<R>, QosSubmitted<R>, QosPrioAck<R>, QosCancelAck<R>, QosStatsAck<R>, QosLaneAck<R>, QosStopAck<R>>;

// export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

// namespace sup = acr_supervisor  (import acr_supervisor)
// namespace res = result  (import result)
// namespace qa = acr_qos_affinity  (import acr_qos_affinity)
// namespace ref = acr_ref  (import acr_ref)

/// Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values.
struct QosConfig {
  bool enabled;
  AlSym source;
  bool pin_workers;
  int64_t heap_quota_kb;
  int64_t mbox_watermark;
};

[[nodiscard]] inline QosConfig make_qosconfig(bool enabled, AlSym source, bool pin_workers, int64_t heap_quota_kb, int64_t mbox_watermark) {
  return QosConfig{std::move(enabled), std::move(source), std::move(pin_workers), std::move(heap_quota_kb), std::move(mbox_watermark)};
}

/// Verdict sent by a one-shot liveness proxy.
struct QosProbe {
  int64_t ref;
  bool alive;
};

using QosProbeMsg = std::variant<QosProbe>;

/// Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
/// "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
/// "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
using QosStats = std::unordered_map<std::string, int64_t>;

/// One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
/// submitter's sys-time-ns stamp.
template <typename A = AlVal, typename R = AlVal>
struct QosTask {
  int64_t id;
  AlSym lane;
  A arg;
  AlPid<AlBox<QosReply<R>>> reply_to;
  int64_t submit_ns;
};

template <typename A, typename R>
[[nodiscard]] inline QosTask<A, R> make_qostask(int64_t id, AlSym lane, A arg, AlPid<AlBox<QosReply<R>>> reply_to, int64_t submit_ns) {
  return QosTask<A, R>{std::move(id), std::move(lane), std::move(arg), std::move(reply_to), std::move(submit_ns)};
}

/// Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
/// QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
/// scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
template <typename R>
struct QosDone {
  AlPid<AlSym> sched;
  int64_t id;
  AlSym lane;
  R val;
  int64_t wait_ns;
  int64_t run_ns;
};

template <typename R>
struct QosFailed {
  AlPid<AlSym> sched;
  int64_t id;
  AlSym lane;
};

template <typename R>
struct QosSubmitted {
  int64_t ref;
  int64_t id;
  bool ok;
};

template <typename R>
struct QosPrioAck {
  int64_t ref;
  bool found;
};

template <typename R>
struct QosCancelAck {
  int64_t ref;
  AlSym state;
};

template <typename R>
struct QosStatsAck {
  int64_t ref;
  QosStats stats;
};

template <typename R>
struct QosLaneAck {
  int64_t ref;
  int64_t count;
};

template <typename R>
struct QosStopAck {
  int64_t ref;
  bool clean;
};

/// Commands accepted by a lane worker actor.
template <typename A = AlVal, typename R = AlVal>
struct QosRun {
  QosTask<A, R> task;
};

template <typename A = AlVal, typename R = AlVal>
using QosWorkerCmd = std::variant<QosRun<A, R>>;

/// Commands accepted by the QoS dispatcher actor (workers report results through it, so the
/// dispatcher alone decides each task's terminal outcome).
template <typename A = AlVal, typename R = AlVal>
struct QosSubmit {
  int64_t ref;
  AlSym lane;
  A arg;
  AlPid<QosReply<R>> reply_to;
  int64_t submit_ns;
};

template <typename A = AlVal, typename R = AlVal>
struct QosResult {
  AlPid<QosWorkerCmd<A, R>> worker;
  int64_t id;
  R val;
  int64_t wait_ns;
  int64_t run_ns;
};

template <typename A = AlVal, typename R = AlVal>
struct QosSetPrio {
  int64_t ref;
  int64_t id;
  AlSym lane;
  AlPid<QosReply<R>> reply_to;
};

template <typename A = AlVal, typename R = AlVal>
struct QosCancel {
  int64_t ref;
  int64_t id;
  AlPid<QosReply<R>> reply_to;
};

template <typename A = AlVal, typename R = AlVal>
struct QosAddLane {
  int64_t ref;
  AlSym lane;
  int64_t count;
  AlPid<QosReply<R>> reply_to;
};

template <typename A = AlVal, typename R = AlVal>
struct QosStatsReq {
  int64_t ref;
  AlPid<QosReply<R>> reply_to;
};

template <typename A = AlVal, typename R = AlVal>
struct QosSchedStop {
  int64_t ref;
  AlPid<QosReply<R>> reply_to;
};

template <typename A = AlVal, typename R = AlVal>
using QosCmd = std::variant<QosSubmit<A, R>, QosResult<A, R>, QosSetPrio<A, R>, QosCancel<A, R>, QosAddLane<A, R>, QosStatsReq<A, R>, QosSchedStop<A, R>>;

/// Persistent two-list FIFO of queued tasks with its length.
template <typename A = AlVal, typename R = AlVal>
struct QosQueue {
  std::vector<QosTask<A, R>> front;
  std::vector<QosTask<A, R>> back;
  int64_t n;
};

template <typename A, typename R>
[[nodiscard]] inline QosQueue<A, R> make_qosqueue(std::vector<QosTask<A, R>> front, std::vector<QosTask<A, R>> back, int64_t n) {
  return QosQueue<A, R>{std::move(front), std::move(back), std::move(n)};
}

/// Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
/// assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
/// per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
template <typename A = AlVal, typename R = AlVal>
struct QosSt {
  QosQueue<A, R> hi;
  QosQueue<A, R> nm;
  QosQueue<A, R> lo;
  std::unordered_map<AlSym, std::vector<AlPid<QosWorkerCmd<A, R>>>> idle;
  std::unordered_map<AlPid<QosWorkerCmd<A, R>>, QosTask<A, R>> busy;
  std::unordered_map<AlPid<QosWorkerCmd<A, R>>, AlSym> classes;
  std::unordered_map<std::string, int64_t> ctr;
  int64_t streak;
  int64_t aging_ns;
  int64_t burst;
  int64_t cap;
  int64_t seq;
  std::unordered_map<int64_t, bool> abandoned;
};

template <typename A, typename R>
[[nodiscard]] inline QosSt<A, R> make_qosst(QosQueue<A, R> hi, QosQueue<A, R> nm, QosQueue<A, R> lo, std::unordered_map<AlSym, std::vector<AlPid<QosWorkerCmd<A, R>>>> idle, std::unordered_map<AlPid<QosWorkerCmd<A, R>>, QosTask<A, R>> busy, std::unordered_map<AlPid<QosWorkerCmd<A, R>>, AlSym> classes, std::unordered_map<std::string, int64_t> ctr, int64_t streak, int64_t aging_ns, int64_t burst, int64_t cap, int64_t seq, std::unordered_map<int64_t, bool> abandoned) {
  return QosSt<A, R>{std::move(hi), std::move(nm), std::move(lo), std::move(idle), std::move(busy), std::move(classes), std::move(ctr), std::move(streak), std::move(aging_ns), std::move(burst), std::move(cap), std::move(seq), std::move(abandoned)};
}

/// Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
/// (releases included), so the guard's final view is exact; over marks a refused overrun.
struct QosUsage {
  int64_t used;
  int64_t peak;
  bool over;
};

using QosGuardMsg = std::variant<QosUsage>;

/// Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
/// :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
/// :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
struct QosDown {
  AlSym id;
  AlSym reason;
  int64_t used;
  int64_t peak;
  int64_t quota;
};

using QosNotice = std::variant<QosDown>;

/// Guard-to-notifier messages: the usage shadow after each report, then the final notice fields.
struct QosShadow {
  int64_t used;
  int64_t peak;
};

struct QosFinal {
  AlSym reason;
  int64_t used;
  int64_t peak;
};

using QosNotifyMsg = std::variant<QosShadow, QosFinal>;

/// Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
/// (invariant 0 <= used <= quota) and every change is reported to the guard.
struct QosMeter {
  AlPid<QosGuardMsg> guard;
  int64_t quota;
  int64_t used;
  int64_t peak;
  int64_t charges;
};

[[nodiscard]] inline QosMeter make_qosmeter(AlPid<QosGuardMsg> guard, int64_t quota, int64_t used, int64_t peak, int64_t charges) {
  return QosMeter{std::move(guard), std::move(quota), std::move(used), std::move(peak), std::move(charges)};
}

/// Start-up handoff from a freshly spawned quota-guarded actor to its creator.
template <typename M = AlVal>
struct QosHandoffMsg {
  int64_t ref;
  AlPid<M> worker;
  AlPid<QosGuardMsg> guard;
};

template <typename M = AlVal>
using QosHandoff = std::variant<QosHandoffMsg<M>>;

/// Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard.
template <typename M = AlVal>
struct QosHandle {
  AlSym id;
  AlPid<M> worker;
  AlPid<QosGuardMsg> guard;
};

template <typename M>
[[nodiscard]] inline QosHandle<M> make_qoshandle(AlSym id, AlPid<M> worker, AlPid<QosGuardMsg> guard) {
  return QosHandle<M>{std::move(id), std::move(worker), std::move(guard)};
}

/// Outcome of a send attempt.
struct QosAccepted {
  int64_t depth;
};

struct QosFull {
  int64_t depth;
};

struct QosTimedOut {};

struct QosDeadConsumer {};

struct QosClosed {};

using QosSendResult = std::variant<QosAccepted, QosFull, QosTimedOut, QosDeadConsumer, QosClosed>;

/// Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer).
template <typename V = AlVal>
struct QosGot {
  V val;
};

template <typename V = AlVal>
struct QosEmpty {};

template <typename V = AlVal>
struct QosRecvTimedOut {};

template <typename V = AlVal>
struct QosRecvClosed {};

template <typename V = AlVal>
struct QosRecvDenied {};

template <typename V = AlVal>
using QosRecvResult = std::variant<QosGot<V>, QosEmpty<V>, QosRecvTimedOut<V>, QosRecvClosed<V>, QosRecvDenied<V>>;

/// Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
/// "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
/// "pruned", "denied", "bind_rejected", "dead", "closed".
using QosChanStats = std::unordered_map<std::string, int64_t>;

/// Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
/// QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
/// could send can be delivered; QosRItem carries the other receive outcomes.
template <typename V = AlVal>
struct QosRSent {
  int64_t ref;
  QosSendResult res;
};

template <typename V = AlVal>
struct QosRGot {
  int64_t ref;
  V val;
};

template <typename V = AlVal>
struct QosRCancelAck {
  int64_t ref;
  bool canceled;
};

template <typename V = AlVal>
struct QosRItem {
  int64_t ref;
  QosRecvResult<V> res;
};

template <typename V = AlVal>
struct QosRStats {
  int64_t ref;
  QosChanStats stats;
};

template <typename V = AlVal>
struct QosRBind {
  int64_t ref;
  bool ok;
};

template <typename V = AlVal>
struct QosRAck {
  int64_t ref;
};

template <typename V = AlVal>
using QosChanReply = std::variant<QosRSent<V>, QosRGot<V>, QosRCancelAck<V>, QosRItem<V>, QosRStats<V>, QosRBind<V>, QosRAck<V>>;

/// Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to).
template <typename V = AlVal>
struct QosPut {
  int64_t ref;
  V val;
  bool block;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosPutCancel {
  int64_t ref;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosTake {
  int64_t ref;
  bool block;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosTakeCancel {
  int64_t ref;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosBind {
  int64_t ref;
  AlPid<QosChanReply<V>> consumer;
};

template <typename V = AlVal>
struct QosCStats {
  int64_t ref;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosCClose {
  int64_t ref;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V = AlVal>
struct QosWatchDown {
  AlPid<QosChanReply<V>> who;
};

template <typename V = AlVal>
using QosChanCmd = std::variant<QosPut<V>, QosPutCancel<V>, QosTake<V>, QosTakeCancel<V>, QosBind<V>, QosCStats<V>, QosCClose<V>, QosWatchDown<V>>;

/// Commands for a channel's death watcher (reference-counted links to parked producers and the consumer).
template <typename V = AlVal>
struct QosWatch {
  AlPid<QosChanReply<V>> who;
};

template <typename V = AlVal>
struct QosUnwatch {
  AlPid<QosChanReply<V>> who;
};

template <typename V = AlVal>
using QosWatchCmd = std::variant<QosWatch<V>, QosUnwatch<V>>;

/// A blocked producer waiting for the depth to fall to the low watermark.
template <typename V = AlVal>
struct QosParked {
  int64_t ref;
  V val;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V>
[[nodiscard]] inline QosParked<V> make_qosparked(int64_t ref, V val, AlPid<QosChanReply<V>> reply_to) {
  return QosParked<V>{std::move(ref), std::move(val), std::move(reply_to)};
}

/// The bound consumer's blocked take.
template <typename V = AlVal>
struct QosWaiter {
  int64_t ref;
  AlPid<QosChanReply<V>> reply_to;
};

template <typename V>
[[nodiscard]] inline QosWaiter<V> make_qoswaiter(int64_t ref, AlPid<QosChanReply<V>> reply_to) {
  return QosWaiter<V>{std::move(ref), std::move(reply_to)};
}

/// Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
/// consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
template <typename V = AlVal>
struct QosChanSt {
  std::vector<V> front;
  std::vector<V> back;
  int64_t depth;
  int64_t high;
  int64_t low;
  bool bp;
  std::vector<QosParked<V>> pfront;
  std::vector<QosParked<V>> pback;
  int64_t npark;
  std::optional<QosWaiter<V>> waiter;
  std::optional<AlPid<QosChanReply<V>>> consumer;
  AlPid<QosWatchCmd<V>> watcher;
  bool dead;
  bool closed;
  std::unordered_map<std::string, int64_t> ctr;
};

template <typename V>
[[nodiscard]] inline QosChanSt<V> make_qoschanst(std::vector<V> front, std::vector<V> back, int64_t depth, int64_t high, int64_t low, bool bp, std::vector<QosParked<V>> pfront, std::vector<QosParked<V>> pback, int64_t npark, std::optional<QosWaiter<V>> waiter, std::optional<AlPid<QosChanReply<V>>> consumer, AlPid<QosWatchCmd<V>> watcher, bool dead, bool closed, std::unordered_map<std::string, int64_t> ctr) {
  return QosChanSt<V>{std::move(front), std::move(back), std::move(depth), std::move(high), std::move(low), std::move(bp), std::move(pfront), std::move(pback), std::move(npark), std::move(waiter), std::move(consumer), std::move(watcher), std::move(dead), std::move(closed), std::move(ctr)};
}

struct QosConfig;
template <typename A, typename R>
struct QosTask;
template <typename A, typename R>
struct QosQueue;
template <typename A, typename R>
struct QosSt;
struct QosMeter;
template <typename M>
struct QosHandle;
template <typename V>
struct QosParked;
template <typename V>
struct QosWaiter;
template <typename V>
struct QosChanSt;
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_assign(QosSt<A, R> st0, AlPid<QosWorkerCmd<A, R>> w, AlSym cls);
template <typename V = AlVal>
[[nodiscard]] AlSym qos_chan_loop(QosChanSt<V> st);
[[nodiscard]] int64_t qos_deadline(int64_t timeout_ms);

/// Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t.
// local
[[nodiscard]] bool qos_build_flag_p() {
  return false;
}

/// Build the effective configuration from a raw environ image and the compile-time stamp; the
/// knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
[[nodiscard]] QosConfig qos_config_from_environ(std::string env, bool build_flag) {
  const auto on_env = al_equal(qa::qos_environ_get(env, "ALIEN_ACR_RT_QOS"), "1");
  const auto enabled = al_or(build_flag, [&]() -> AlVal { return on_env; });
  const auto src = [&]() -> AlVal {
    if (build_flag) {
      return al_sym(":flag");
    } else if (al_truthy(on_env)) {
      return al_sym(":env");
    } else {
      return al_sym(":off");
    }
  }();
  const auto pin = al_and(
    enabled,
    [&]() -> AlVal {
      return al_equal(qa::qos_environ_get(env, "ALIEN_ACR_PIN_WORKERS"), "1");
    }
  );
  const auto qkb = qa::qos_parse_uint(qa::qos_environ_get(env, "ALIEN_ACR_HEAP_QUOTA_KB"));
  const auto wm = qa::qos_parse_uint(qa::qos_environ_get(env, "ALIEN_ACR_MBOX_WATERMARK"));
  return make_qosconfig(
    enabled,
    src,
    pin,
    al_if((al_truthy(enabled) && (qkb > int64_t{0})), [&]() { return qkb; }, [&]() { return int64_t{0}; }),
    al_if((al_truthy(enabled) && (wm > int64_t{0})), [&]() { return wm; }, [&]() { return int64_t{0}; })
  );
}

/// Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
/// non-regular path is trapped and reads as an empty environment instead of raising.
// effects: (!fs-ro !try)
[[nodiscard]] QosConfig qos_config_from_file(std::string path, bool build_flag) {
  const auto env = qa::qos_read_proc(path);
  return qos_config_from_environ((al_is_null(env) ? al_str("") : al_str(env)), build_flag);
}

/// Effective rt-qos configuration of the running process.
// effects: (!fs-ro !try)
[[nodiscard]] QosConfig qos_config() {
  return qos_config_from_file("/proc/self/environ", qos_build_flag_p());
}

/// True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1.
// effects: (!fs-ro !try)
[[nodiscard]] bool qos_enabled_p() {
  return al_truthy(qos_config().enabled);
}

/// Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
/// CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
[[nodiscard]] std::vector<int64_t> qos_parse_cpu_list(std::string s) {
  return qa::qos_parse_cpu_list(s);
}

/// Render a CPU id list as a comma-separated cpulist accepted by taskset -c.
[[nodiscard]] std::string qos_format_cpu_list(std::vector<int64_t> cpus) {
  return qa::qos_format_cpu_list(cpus);
}

/// Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
/// (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
[[nodiscard]] int64_t qos_affinity_syscall_nr(AlSym target, AlSym name) {
  return qa::qos_affinity_syscall_nr(target, name);
}

/// Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds).
// local
// effects: !io
[[nodiscard]] bool qos_tick_past(int64_t t0) {
  if (al_sys_time_ns() > t0) {
    return true;
  } else {
    return qos_tick_past(t0);
  }
}

/// Process-wide unique correlation ref via acr-make-ref (falling back to a moved CLOCK_MONOTONIC
/// tick only on stock runtime), eliminating busy-wait spinning and cross-call ref collisions.
// local
// effects: (!io !actors)
[[nodiscard]] int64_t qos_fresh_ref() {
  const auto r = ref::acr_make_ref();
  if (!al_is_null(r)) {
    return r;
  } else {
    const auto t0 = al_sys_time_ns();
    (void)(qos_tick_past(t0));
    return t0;
  }
}

/// Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
/// unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
// local
// effects: !actors
template <typename M = AlVal>
[[nodiscard]] bool qos_probe_body(AlPid<M> p, AlPid<QosProbeMsg> to, int64_t ref) {
  (void)(sup::trap_exit(true));
  (void)(sup::link(p));
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    (void)(sup::unlink(p));
    (void)(al_send(to, QosProbe{ref, true}));
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("exit")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto q = al_head(al_tail(xar_m));
      if (al_equal(q, p)) {
        (void)(al_send(to, QosProbe{ref, false}));
        return true;
      }
    }
    return false;
  }
}

/// True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths.
// local
// effects: (!io !actors)
template <typename M = AlVal>
[[nodiscard]] bool qos_alive_p(AlPid<M> p) {
  const auto ref_2 = qos_fresh_ref();
  const AlPid<QosProbeMsg> me = al_self();
  (void)(al_spawn([=]() -> AlVal {
    return qos_probe_body(p, me, ref_2);
  }, nullptr));
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return true;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<QosProbe>(xar_m)) {
      const auto r2 = xar_v->ref;
      const auto alive = xar_v->alive;
      if (r2 == ref_2) {
        return al_truthy(alive);
      }
    }
    return false;
  }
}

/// Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000.
// local
[[nodiscard]] int64_t qos_next_slice(int64_t s) {
  if (s >= int64_t{1000}) {
    return int64_t{2000};
  } else {
    return al_fx_mul(s, int64_t{2});
  }
}

/// Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
/// remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
// local
// effects: !io
[[nodiscard]] int64_t qos_ms_left(int64_t deadline) {
  const auto rem = al_fx_sub(deadline, al_sys_time_ns());
  if (rem <= int64_t{0}) {
    return int64_t{0};
  } else {
    return al_fx_add(int64_t{1}, al_fx_div(al_fx_sub(rem, int64_t{1}), int64_t{1000000}));
  }
}

/// Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none).
// local
// effects: !io
[[nodiscard]] int64_t qos_slice_wait(int64_t slice, int64_t deadline) {
  if (deadline < int64_t{0}) {
    return slice;
  } else {
    const auto left = qos_ms_left(deadline);
    if (left < slice) {
      return left;
    } else {
      return slice;
    }
  }
}

/// Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
/// depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
/// a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
// local
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] bool qos_send(AlPid<M> p, M msg) {
  const auto r = al_try([=]() -> bool {
    return al_truthy(al_send(p, msg));
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets).
// effects: (!fs-ro !try)
[[nodiscard]] res::Result<std::vector<int64_t>, AlSym> qos_get_affinity() {
  return qa::qos_get_affinity();
}

/// CPUs one OS thread of this process may run on, or Err :no_such_thread.
// effects: (!fs-ro !try)
[[nodiscard]] res::Result<std::vector<int64_t>, AlSym> qos_thread_affinity(int64_t tid) {
  return qa::qos_thread_affinity(tid);
}

/// Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1).
// effects: (!fs-ro !try)
[[nodiscard]] int64_t qos_cpu_count() {
  return qa::qos_cpu_count();
}

/// Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor).
// effects: (!fs-ro !try)
[[nodiscard]] std::vector<int64_t> qos_threads() {
  return qa::qos_threads();
}

/// CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1.
// effects: (!fs-ro !try)
[[nodiscard]] int64_t qos_thread_cpu(int64_t tid) {
  return qa::qos_thread_cpu(tid);
}

/// First executable regular taskset among the trusted system bin directories, or nil.
// effects: (!fs-ro !try)
[[nodiscard]] std::optional<std::string> qos_pin_tool() {
  return qa::qos_pin_tool();
}

/// Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
/// deduplicated) set through procfs.
// effects: (!fs-ro !exec !try)
[[nodiscard]] res::Result<std::vector<int64_t>, AlSym> qos_set_thread_affinity(int64_t tid, std::vector<int64_t> cpus0) {
  return qa::qos_set_thread_affinity(tid, cpus0);
}

/// Pin one OS thread (an ACR worker) to a single CPU.
// effects: (!fs-ro !exec !try)
[[nodiscard]] res::Result<int64_t, AlSym> qos_pin_worker(int64_t tid, int64_t cpu) {
  return qa::qos_pin_worker(tid, cpu);
}

/// Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
/// returning (tid . cpu) pairs; a failure leaves no thread partially pinned.
// effects: (!fs-ro !exec !try)
[[nodiscard]] res::Result<std::vector<std::pair<int64_t, int64_t>>, AlSym> qos_pin_workers() {
  return qa::qos_pin_workers();
}

/// Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal).
[[nodiscard]] AlSym qos_lane_norm(AlSym lane) {
  if (al_eq(lane, al_sym(":high"))) {
    return al_sym(":high");
  } else if (al_eq(lane, al_sym(":low"))) {
    return al_sym(":low");
  } else {
    return al_sym(":normal");
  }
}

/// Empty task queue.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosQueue<A, R> qos_q_empty() {
  return make_qosqueue(nullptr, nullptr, int64_t{0});
}

/// Append a task at the back of a queue.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosQueue<A, R> qos_q_push(QosQueue<A, R> q, QosTask<A, R> t0) {
  return make_qosqueue(q.front, al_cons(t0, q.back), al_fx_add(q.n, int64_t{1}));
}

/// Normalize a queue so a non-empty queue always has a non-empty front.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosQueue<A, R> qos_q_norm(QosQueue<A, R> q) {
  if (al_is_null(q.front) && (!al_is_null(q.back))) {
    return make_qosqueue(al_reverse(q.back), nullptr, q.n);
  } else {
    return q;
  }
}

/// Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm).
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<QosTask<A, R>> qos_q_head(QosQueue<A, R> q) {
  if (al_is_null(q.front)) {
    return std::nullopt;
  } else {
    return al_head(q.front);
  }
}

/// Normalized queue without its oldest task.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosQueue<A, R> qos_q_pop(QosQueue<A, R> q) {
  const auto q1 = qos_q_norm(q);
  if (al_is_null(q1.front)) {
    return q1;
  } else {
    return qos_q_norm(make_qosqueue(al_tail(q1.front), q1.back, al_fx_sub(q1.n, int64_t{1})));
  }
}

/// Remove the first task with id from a list, returning (pair found-task remaining-list).
/// Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
// local
[[nodiscard]] int64_t qos_bounded_ms(int64_t ms) {
  if (ms <= int64_t{0}) {
    return int64_t{0};
  } else if (ms > int64_t{1000000000}) {
    return int64_t{1000000000};
  } else {
    return ms;
  }
}

/// Remove the task with id owned by owner (when owner is non-nil) from xs.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<QosTask<A, R>>, std::vector<QosTask<A, R>>> qos_take_id_for(std::vector<QosTask<A, R>> xs, int64_t id, std::optional<AlPid<QosReply<R>>> owner, std::vector<QosTask<A, R>> pre) {
  if (al_list_empty(xs)) {
    return std::pair<std::optional<QosTask<A, R>>, std::vector<QosTask<A, R>>>{nullptr, al_reverse(pre)};
  } else if ((al_head(xs).id == id) && (al_is_null(owner) || al_equal(al_head(xs).reply_to, owner))) {
    return std::pair<std::optional<QosTask<A, R>>, std::vector<QosTask<A, R>>>{al_head(xs), al_append(al_reverse(pre), al_tail(xs))};
  } else {
    return qos_take_id_for(al_tail(xs), id, owner, al_cons(al_head(xs), pre));
  }
}

/// Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue).
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<QosTask<A, R>>, QosQueue<A, R>> qos_q_remove_for(QosQueue<A, R> q, int64_t id, std::optional<AlPid<QosReply<R>>> owner) {
  const auto all = al_append(q.front, al_reverse(q.back));
  const auto hit = qos_take_id_for(all, id, owner, {});
  if (al_is_null(al_head(hit))) {
    return std::pair<std::optional<QosTask<A, R>>, QosQueue<A, R>>{nullptr, q};
  } else {
    return std::pair<std::optional<QosTask<A, R>>, QosQueue<A, R>>{al_head(hit), make_qosqueue(al_tail(hit), nullptr, al_fx_sub(q.n, int64_t{1}))};
  }
}

/// Add delta to one named counter.
// local
[[nodiscard]] std::unordered_map<std::string, int64_t> qos_bump(std::unordered_map<std::string, int64_t> ctr, std::string k, int64_t delta) {
  return al_put(ctr, k, al_fx_add(al_map_get_or(ctr, k, int64_t{0}), delta));
}

/// Raise one named counter to at least v.
// local
[[nodiscard]] std::unordered_map<std::string, int64_t> qos_raise(std::unordered_map<std::string, int64_t> ctr, std::string k, int64_t v) {
  if (v > al_map_get_or(ctr, k, int64_t{0})) {
    return al_put(ctr, k, v);
  } else {
    return ctr;
  }
}

/// Short lane label used in counter keys.
// local
[[nodiscard]] std::string qos_lane_key(AlSym lane) {
  if (al_eq(lane, al_sym(":high"))) {
    return "high";
  } else if (al_eq(lane, al_sym(":low"))) {
    return "low";
  } else {
    return "normal";
  }
}

/// Queue of one lane.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosQueue<A, R> qos_st_queue(QosSt<A, R> st, AlSym lane) {
  if (al_eq(lane, al_sym(":high"))) {
    return st.hi;
  } else if (al_eq(lane, al_sym(":low"))) {
    return st.lo;
  } else {
    return st.nm;
  }
}

/// Emit a make-qosst expression replacing only the specified (:field expr) pairs on st.
// macro
[[nodiscard]] AlVal upd_qosst(auto st, const std::vector<AlVal>& updates) {
  const auto fields = al_list(
    al_cons(al_sym(":hi"), al_sym("qosst-hi")),
    al_cons(al_sym(":nm"), al_sym("qosst-nm")),
    al_cons(al_sym(":lo"), al_sym("qosst-lo")),
    al_cons(al_sym(":idle"), al_sym("qosst-idle")),
    al_cons(al_sym(":busy"), al_sym("qosst-busy")),
    al_cons(al_sym(":classes"), al_sym("qosst-classes")),
    al_cons(al_sym(":ctr"), al_sym("qosst-ctr")),
    al_cons(al_sym(":streak"), al_sym("qosst-streak")),
    al_cons(al_sym(":aging-ns"), al_sym("qosst-aging-ns")),
    al_cons(al_sym(":burst"), al_sym("qosst-burst")),
    al_cons(al_sym(":cap"), al_sym("qosst-cap")),
    al_cons(al_sym(":seq"), al_sym("qosst-seq")),
    al_cons(al_sym(":abandoned"), al_sym("qosst-abandoned"))
  );
  const auto find_u = [=](auto self, auto f, auto acc_fn, auto us) -> AlVal {
    if (al_is_null(us)) {
      return al_list(acc_fn, st);
    } else if (al_eq(al_head(al_head(us)), f)) {
      return al_head(al_tail(al_head(us)));
    } else {
      return self(self, f, acc_fn, al_tail(us));
    }
  };
  const auto args = [=](auto self, auto fs, auto acc) -> AlVal {
    if (al_is_null(fs)) {
      return al_reverse(acc);
    } else {
      return self(
        self,
        al_tail(fs),
        al_cons(find_u(find_u, al_head(al_head(fs)), al_tail(al_head(fs)), updates), acc)
      );
    }
  };
  return al_cons(al_sym("make-qosst"), args(args, fields, nullptr));
}

/// Replace all three lane queues.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_set_queues(QosSt<A, R> st, QosQueue<A, R> hi, QosQueue<A, R> nm, QosQueue<A, R> lo) {
  return upd_qosst(st, _hi(hi), _nm(nm), _lo(lo));
}

/// Replace the queue of one lane.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_set_queue(QosSt<A, R> st, AlSym lane, QosQueue<A, R> q) {
  return qos_st_set_queues(
    st,
    al_if(al_eq(lane, al_sym(":high")), [&]() { return q; }, [&]() { return st.hi; }),
    al_if(al_eq(lane, al_sym(":normal")), [&]() { return q; }, [&]() { return st.nm; }),
    al_if(al_eq(lane, al_sym(":low")), [&]() { return q; }, [&]() { return st.lo; })
  );
}

/// Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)).
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_norm(QosSt<A, R> st) {
  return qos_st_set_queues(st, qos_q_norm(st.hi), qos_q_norm(st.nm), qos_q_norm(st.lo));
}

/// Replace the worker bookkeeping maps.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_set_workers(QosSt<A, R> st, std::unordered_map<AlSym, std::vector<AlPid<QosWorkerCmd<A, R>>>> idle, std::unordered_map<AlPid<QosWorkerCmd<A, R>>, QosTask<A, R>> busy, std::unordered_map<AlPid<QosWorkerCmd<A, R>>, AlSym> classes) {
  return upd_qosst(st, _idle(idle), _busy(busy), _classes(classes));
}

/// Replace the counters and streak.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_set_ctr(QosSt<A, R> st, std::unordered_map<std::string, int64_t> ctr, int64_t streak) {
  return upd_qosst(st, _ctr(ctr), _streak(streak));
}

/// Replace the last assigned id and the abandoned set.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_set_ids(QosSt<A, R> st, int64_t seq, std::unordered_map<int64_t, bool> abandoned) {
  return upd_qosst(st, _seq(seq), _abandoned(abandoned));
}

/// Bump one counter, keeping the streak.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_st_bump(QosSt<A, R> st, std::string k) {
  return qos_st_set_ctr(st, qos_bump(st.ctr, k, int64_t{1}), st.streak);
}

/// Idle worker list of one class.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<AlPid<QosWorkerCmd<A, R>>> qos_idle_of(QosSt<A, R> st, AlSym cls) {
  return al_narrow<std::vector<AlPid<QosWorkerCmd<A, R>>>>(al_map_get_or(st.idle, cls, nullptr));
}

/// Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
/// never reads as empty), or -1 strictly for an empty queue.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] int64_t qos_head_wait(QosQueue<A, R> q, int64_t now) {
  const auto h = qos_q_head(q);
  if (al_is_null(h)) {
    return int64_t{-1};
  } else {
    const auto w = al_fx_sub(now, h.submit_ns);
    if (w < int64_t{0}) {
      return int64_t{0};
    } else {
      return w;
    }
  }
}

/// The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher).
// local
// effects: !actors
[[nodiscard]] AlPid<AlSym> qos_me() {
  return al_self();
}

/// Terminal failure reply for task tk.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_send_failed(QosTask<A, R> tk) {
  return qos_send(tk.reply_to, QosFailed{qos_me(), tk.id, tk.lane});
}

/// Choose the lane a general worker serves next (weighted round-robin with aging) from a state
/// whose queues are normalized. While :high work waits it wins, except that after `burst`
/// consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
/// so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
/// work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
/// :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
/// :strict, or a nil lane when every queue is empty.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<AlSym>, AlSym> qos_pick_lane(QosSt<A, R> st, int64_t now) {
  const auto wh = qos_head_wait(st.hi, now);
  const auto wn = qos_head_wait(st.nm, now);
  const auto wl = qos_head_wait(st.lo, now);
  const auto share = (st.streak >= st.burst);
  const std::optional<AlSym> lower = [&]() -> AlVal {
    if ((wl >= int64_t{0}) && (wl >= wn)) {
      return al_sym(":low");
    } else if (wn >= int64_t{0}) {
      return al_sym(":normal");
    } else {
      return nullptr;
    }
  }();
  if (wh >= int64_t{0}) {
    if (al_truthy(share) && (!al_is_null(lower))) {
      return std::pair<std::optional<AlSym>, AlSym>{lower, al_sym(":burst")};
    } else {
      return std::pair<std::optional<AlSym>, AlSym>{al_sym(":high"), al_sym(":strict")};
    }
  } else if ((wn >= int64_t{0}) && (wl >= int64_t{0})) {
    if ((wl >= st.aging_ns) && (st.streak >= int64_t{1})) {
      return std::pair<std::optional<AlSym>, AlSym>{al_sym(":low"), al_sym(":aged")};
    } else if (al_truthy(share)) {
      return std::pair<std::optional<AlSym>, AlSym>{al_sym(":low"), al_sym(":burst")};
    } else {
      return std::pair<std::optional<AlSym>, AlSym>{al_sym(":normal"), al_sym(":strict")};
    }
  } else if (wn >= int64_t{0}) {
    return std::pair<std::optional<AlSym>, AlSym>{al_sym(":normal"), al_sym(":strict")};
  } else if (wl >= int64_t{0}) {
    return std::pair<std::optional<AlSym>, AlSym>{al_sym(":low"), al_sym(":strict")};
  } else {
    return std::pair<std::optional<AlSym>, AlSym>{nullptr, al_sym(":strict")};
  }
}

/// Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
/// forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
/// "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_dispatch(QosSt<A, R> st, AlPid<QosWorkerCmd<A, R>> w, QosTask<A, R> task, int64_t now) {
  if (!(qos_send(w, QosRun{task}))) {
    (void)(qos_send_failed(task));
    return qos_assign(
      qos_st_bump(st, "undeliverable"),
      w,
      al_narrow<AlSym>(al_map_get_or(st.classes, w, al_sym(":any")))
    );
  } else {
    const auto lane = task.lane;
    const auto k = qos_lane_key(lane);
    const auto ctr = qos_raise(
      qos_bump(st.ctr, al_cat("dispatched.", k), int64_t{1}),
      al_cat("maxwait_us.", k),
      al_fx_div(al_fx_sub(now, task.submit_ns), int64_t{1000})
    );
    return qos_st_set_workers(
      qos_st_set_ctr(st, ctr, st.streak),
      st.idle,
      al_put(st.busy, w, task),
      st.classes
    );
  }
}

/// Park an idle worker of class cls on its idle list.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_park_idle(QosSt<A, R> st, AlPid<QosWorkerCmd<A, R>> w, AlSym cls) {
  const auto idle = st.idle;
  return qos_st_set_workers(
    st,
    al_put(idle, cls, al_cons(w, al_map_get_or(idle, cls, nullptr))),
    al_del(st.busy, w),
    st.classes
  );
}

/// Give an idle worker of class cls its next task, or park it on the idle list for its class.
// local
// effects: (!io !actors !try)
template <typename A, typename R>
[[nodiscard]] QosSt<A, R> qos_assign(QosSt<A, R> st0, AlPid<QosWorkerCmd<A, R>> w, AlSym cls) {
  const auto st = qos_st_norm(st0);
  const auto now = al_sys_time_ns();
  const auto pick = al_if(al_eq(cls, al_sym(":any")), [&]() { return qos_pick_lane(st, now); }, [&]() { return al_cons(cls, al_sym(":strict")); });
  const auto lane0 = al_head(pick);
  if (al_is_null(lane0)) {
    return qos_park_idle(st, w, cls);
  } else {
    const auto lane = qos_lane_norm(lane0);
    const auto q = qos_st_queue(st, lane);
    const auto task = qos_q_head(q);
    if (al_is_null(task)) {
      return qos_park_idle(st, w, cls);
    } else {
      const auto st1 = qos_st_set_queue(st, lane, qos_q_pop(q));
      const auto others = [&]() -> AlVal {
        if (al_eq(lane, al_sym(":high"))) {
          return al_fx_add(st1.nm.n, st1.lo.n);
        } else if (al_eq(lane, al_sym(":normal"))) {
          return st1.lo.n;
        } else {
          return int64_t{0};
        }
      }();
      const auto reason = al_tail(pick);
      const auto streak = [&]() -> AlVal {
        if (!(al_eq(cls, al_sym(":any")))) {
          return st1.streak;
        } else if (al_eq(reason, al_sym(":strict")) && (others > int64_t{0})) {
          return al_fx_add(st1.streak, int64_t{1});
        } else {
          return int64_t{0};
        }
      }();
      const auto ctr0 = st1.ctr;
      const auto ctr = [&]() -> AlVal {
        if (al_eq(reason, al_sym(":aged"))) {
          return qos_bump(ctr0, "aged", int64_t{1});
        } else if (al_eq(reason, al_sym(":burst"))) {
          return qos_bump(ctr0, "burst", int64_t{1});
        } else {
          return ctr0;
        }
      }();
      return qos_dispatch(qos_st_set_ctr(st1, ctr, streak), w, task, now);
    }
  }
}

/// Re-offer queued work to each worker in ws (each is parked again when nothing suits it).
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_assign_all(QosSt<A, R> st, std::vector<AlPid<QosWorkerCmd<A, R>>> ws, AlSym cls) {
  if (al_list_empty(ws)) {
    return st;
  } else {
    return qos_assign_all(qos_assign(st, al_head(ws), cls), al_tail(ws), cls);
  }
}

/// Re-offer queued work to every idle worker of the given classes, in order.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_pump_classes(QosSt<A, R> st, std::vector<AlSym> cs) {
  if (al_list_empty(cs)) {
    return st;
  } else {
    const auto cls = al_head(cs);
    const auto ws = qos_idle_of(st, cls);
    const auto st1 = qos_st_set_workers(st, al_put(st.idle, cls, nullptr), st.busy, st.classes);
    return qos_pump_classes(qos_assign_all(st1, ws, cls), al_tail(cs));
  }
}

/// Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
/// run after a task changes lane so an idle reserved worker picks it up at once.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_pump(QosSt<A, R> st) {
  return qos_pump_classes(
    st,
    std::vector<AlSym>{al_sym(":high"), al_sym(":normal"), al_sym(":low"), al_sym(":any")}
  );
}

/// Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
/// the dispatcher, which relays the single terminal reply to the submitter.
// local
// effects: (!io !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym qos_worker_loop(AlPid<QosCmd<A, R>> sched, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const AlPid<QosWorkerCmd<A, R>> me = al_self();
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<QosRun>(xar_msg)) {
    const auto task = xar_v->task;
    const auto t0 = al_sys_time_ns();
    const auto v = worker_fn(task.arg);
    const auto t1 = al_sys_time_ns();
    (void)(al_send(sched, QosResult{me, task.id, v, al_fx_sub(t0, task.submit_ns), al_fx_sub(t1, t0)}));
    return qos_worker_loop(sched, worker_fn);
  }
  return qos_worker_loop(sched, worker_fn);
}

/// Spawn one worker linked to the exit-trapping dispatcher.
// local
// effects: (!io !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<QosWorkerCmd<A, R>> qos_spawn_worker(AlPid<QosCmd<A, R>> sched, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const AlPid<QosWorkerCmd<A, R>> w = al_spawn([=]() -> AlVal {
    return qos_worker_loop(sched, worker_fn);
  }, nullptr);
  (void)(sup::link(w));
  return w;
}

/// Spawn n workers of class cls, registering each and offering it queued work.
// local
// effects: (!io !actors !try !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_add_workers(QosSt<A, R> st, AlPid<QosCmd<A, R>> sched, std::type_identity_t<std::function<R(A)>> worker_fn, AlSym cls, int64_t n) {
  if (n <= int64_t{0}) {
    return st;
  } else {
    const auto w = qos_spawn_worker(sched, worker_fn);
    const auto st1 = qos_st_set_workers(st, st.idle, st.busy, al_put(st.classes, w, cls));
    return qos_add_workers(
      qos_assign(st1, w, cls),
      sched,
      worker_fn,
      cls,
      al_fx_sub(n, int64_t{1})
    );
  }
}

/// Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
/// Returns (pair class-or-nil worker-list).
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<AlSym>, std::vector<AlPid<QosWorkerCmd<A, R>>>> qos_find_idle(QosSt<A, R> st, AlSym lane) {
  const auto ded = qos_idle_of(st, lane);
  if (!al_list_empty(ded)) {
    return std::pair<std::optional<AlSym>, std::vector<AlPid<QosWorkerCmd<A, R>>>>{lane, ded};
  } else {
    const auto gen = qos_idle_of(st, al_sym(":any"));
    if (al_list_empty(gen)) {
      return std::pair<std::optional<AlSym>, std::vector<AlPid<QosWorkerCmd<A, R>>>>{nullptr, nullptr};
    } else {
      return std::pair<std::optional<AlSym>, std::vector<AlPid<QosWorkerCmd<A, R>>>>{al_sym(":any"), gen};
    }
  }
}

/// Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
/// dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
/// (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
/// dispatcher's clock is clamped to now, so reported waits are never negative.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_admit(QosSt<A, R> st0, int64_t ref, QosTask<A, R> task0) {
  const auto now = al_sys_time_ns();
  const auto task = al_if((task0.submit_ns > now), [&]() { return make_qostask(task0.id, task0.lane, task0.arg, task0.reply_to, now); }, [&]() { return task0; });
  const auto lane = task.lane;
  const auto id = task.id;
  const auto from = task.reply_to;
  const auto st = qos_st_set_ids(
    qos_st_bump(st0, al_cat("submitted.", qos_lane_key(lane))),
    id,
    st0.abandoned
  );
  const auto hit = qos_find_idle(st, lane);
  const auto cls = al_head(hit);
  if (al_is_null(cls) && ((qos_st_queue(st, lane)).n >= st.cap)) {
    (void)(qos_send(from, QosSubmitted{ref, id, false}));
    (void)(qos_send_failed(task));
    return qos_st_bump(st, "rejected");
  } else if (al_is_null(cls)) {
    (void)(qos_send(from, QosSubmitted{ref, id, true}));
    return qos_st_set_queue(st, lane, qos_q_push(qos_st_queue(st, lane), task));
  } else {
    (void)(qos_send(from, QosSubmitted{ref, id, true}));
    const auto ws = al_tail(hit);
    const auto st2 = qos_st_set_workers(st, al_put(st.idle, cls, al_tail(ws)), st.busy, st.classes);
    return qos_dispatch(st2, al_head(ws), task, al_sys_time_ns());
  }
}

/// Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<std::optional<QosTask<A, R>>, QosSt<A, R>> qos_remove_any_for(QosSt<A, R> st, int64_t id, std::optional<AlPid<QosReply<R>>> owner) {
  const auto h = qos_q_remove_for(st.hi, id, owner);
  if (!al_is_null(al_head(h))) {
    return std::pair<std::optional<QosTask<A, R>>, QosSt<A, R>>{al_head(h), qos_st_set_queue(st, al_sym(":high"), al_tail(h))};
  } else {
    const auto n = qos_q_remove_for(st.nm, id, owner);
    if (!al_is_null(al_head(n))) {
      return std::pair<std::optional<QosTask<A, R>>, QosSt<A, R>>{al_head(n), qos_st_set_queue(st, al_sym(":normal"), al_tail(n))};
    } else {
      const auto l = qos_q_remove_for(st.lo, id, owner);
      if (!al_is_null(al_head(l))) {
        return std::pair<std::optional<QosTask<A, R>>, QosSt<A, R>>{al_head(l), qos_st_set_queue(st, al_sym(":low"), al_tail(l))};
      } else {
        return std::pair<std::optional<QosTask<A, R>>, QosSt<A, R>>{nullptr, st};
      }
    }
  }
}

/// Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
/// stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
/// :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<AlSym, QosSt<A, R>> qos_reprio(QosSt<A, R> st, int64_t id, AlSym lane, AlPid<QosReply<R>> from) {
  const auto rm = qos_remove_any_for(st, id, from);
  const auto found = al_head(rm);
  if (al_is_null(found)) {
    return std::pair<AlSym, QosSt<A, R>>{al_sym(":missing"), st};
  } else if (al_eq(found.lane, lane)) {
    return std::pair<AlSym, QosSt<A, R>>{al_sym(":same"), st};
  } else if ((qos_st_queue(st, lane)).n >= st.cap) {
    return std::pair<AlSym, QosSt<A, R>>{al_sym(":capped"), qos_st_bump(st, "reprio_rejected")};
  } else {
    const auto st1 = qos_st_bump(al_tail(rm), "reprioritized");
    const auto moved = make_qostask(found.id, lane, found.arg, found.reply_to, found.submit_ns);
    return std::pair<AlSym, QosSt<A, R>>{al_sym(":moved"), qos_st_set_queue(st1, lane, qos_q_push(qos_st_queue(st1, lane), moved))};
  }
}

/// True when some busy worker in ws runs the task with id owned by owner.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_busy_id_for_p(std::vector<AlPid<QosWorkerCmd<A, R>>> ws, std::unordered_map<AlPid<QosWorkerCmd<A, R>>, QosTask<A, R>> busy, int64_t id, AlPid<QosReply<R>> owner) {
  if (al_list_empty(ws)) {
    return false;
  } else if (al_truthy([&]() -> AlVal {
    const auto tsk = al_get(busy, al_head(ws));
    return ((tsk.id == id) && al_equal(tsk.reply_to, owner));
  }())) {
    return true;
  } else {
    return qos_busy_id_for_p(al_tail(ws), busy, id, owner);
  }
}

/// Count all idle workers across classes.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] int64_t qos_idle_count(std::unordered_map<AlSym, std::vector<AlPid<QosWorkerCmd<A, R>>>> idle) {
  return al_fx_add(al_fx_add(al_len(al_map_get_or(idle, al_sym(":any"), nullptr)), al_len(al_map_get_or(idle, al_sym(":high"), nullptr))), al_fx_add(al_len(al_map_get_or(idle, al_sym(":normal"), nullptr)), al_len(al_map_get_or(idle, al_sym(":low"), nullptr))));
}

/// Telemetry snapshot of the dispatcher state.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosStats qos_snapshot(QosSt<A, R> st) {
  return al_put(al_put(al_put(al_put(al_put(al_put(al_put(st.ctr, "queued.high", st.hi.n), "queued.normal", st.nm.n), "queued.low", st.lo.n), "workers", al_len(st.classes)), "idle", qos_idle_count(st.idle)), "abandoned", al_len(st.abandoned)), "cap", st.cap);
}

/// Reply QosFailed to every task in a list.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_fail_list(std::vector<QosTask<A, R>> xs) {
  if (al_list_empty(xs)) {
    return true;
  } else {
    (void)(qos_send_failed(al_head(xs)));
    return qos_fail_list(al_tail(xs));
  }
}

/// Fail every queued task of a queue.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_fail_queue(QosQueue<A, R> q) {
  (void)(qos_fail_list(q.front));
  return qos_fail_list(al_reverse(q.back));
}

/// Remove one pid from a worker list.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<AlPid<QosWorkerCmd<A, R>>> qos_remove_pid(std::vector<AlPid<QosWorkerCmd<A, R>>> ws, AlPid<QosWorkerCmd<A, R>> w, std::vector<AlPid<QosWorkerCmd<A, R>>> acc) {
  if (al_list_empty(ws)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(ws), w)) {
    return qos_remove_pid(al_tail(ws), w, acc);
  } else {
    return qos_remove_pid(al_tail(ws), w, al_cons(al_head(ws), acc));
  }
}

/// Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
/// it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<bool, QosSt<A, R>> qos_complete(QosSt<A, R> st, AlPid<QosWorkerCmd<A, R>> w, int64_t id, R v, int64_t wait, int64_t run) {
  const auto busy = st.busy;
  if (al_has(busy, w) && ((al_get(busy, w)).id == id)) {
    const auto tk = al_get(busy, w);
    const auto abd = st.abandoned;
    const auto lane = tk.lane;
    if (al_has(abd, id)) {
      (void)(nullptr);
    } else {
      (void)(qos_send(tk.reply_to, QosDone{qos_me(), id, lane, v, wait, run}));
    }
    return std::pair<bool, QosSt<A, R>>{true, qos_st_set_ids(
      qos_st_set_workers(
        qos_st_bump(st, al_cat("done.", qos_lane_key(lane))),
        st.idle,
        al_del(busy, w),
        st.classes
      ),
      st.seq,
      al_del(abd, id)
    )};
  } else {
    return std::pair<bool, QosSt<A, R>>{nullptr, st};
  }
}

/// Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
/// gave up, counted "failed"; w is no longer busy.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_fail_busy(QosSt<A, R> st, AlPid<QosWorkerCmd<A, R>> w) {
  const auto busy = st.busy;
  if (al_has(busy, w)) {
    const auto tk = al_get(busy, w);
    const auto id = tk.id;
    const auto abd = st.abandoned;
    if (al_has(abd, id)) {
      (void)(nullptr);
    } else {
      (void)(qos_send_failed(tk));
    }
    return qos_st_set_ids(
      qos_st_set_workers(qos_st_bump(st, "failed"), st.idle, al_del(busy, w), st.classes),
      st.seq,
      al_del(abd, id)
    );
  } else {
    return st;
  }
}

/// Forget a dead worker: drop it from its idle list and the class map.
// local
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_forget_worker(QosSt<A, R> st, AlPid<QosWorkerCmd<A, R>> w) {
  const auto cls = al_map_get_or(st.classes, w, al_sym(":any"));
  const auto idle = st.idle;
  return qos_st_set_workers(
    st,
    al_put(idle, cls, qos_remove_pid(al_map_get_or(idle, cls, nullptr), w, {})),
    st.busy,
    al_del(st.classes, w)
  );
}

/// Fail the tasks of every worker in ws.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_fail_all_busy(QosSt<A, R> st, std::vector<AlPid<QosWorkerCmd<A, R>>> ws) {
  if (al_list_empty(ws)) {
    return st;
  } else {
    return qos_fail_all_busy(qos_fail_busy(st, al_head(ws)), al_tail(ws));
  }
}

/// Send an untrappable kill to every worker (they stay linked, so each death is reported back).
// local
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_kill_all(std::vector<AlPid<QosWorkerCmd<A, R>>> ws) {
  if (al_list_empty(ws)) {
    return true;
  } else {
    (void)(sup::exit_actor(al_head(ws), al_sym("kill")));
    return qos_kill_all(al_tail(ws));
  }
}

/// Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
/// may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
/// result is discarded (:abandoned), anything else is :gone.
// local
// effects: (!actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosSt<A, R> qos_on_cancel(QosSt<A, R> st, int64_t ref, int64_t id, AlPid<QosReply<R>> from) {
  const auto rm = qos_remove_any_for(st, id, from);
  if (!al_is_null(al_head(rm))) {
    (void)(qos_send(from, QosCancelAck{ref, al_sym(":removed")}));
    return qos_st_bump(al_tail(rm), "canceled");
  } else if (qos_busy_id_for_p(al_map_keys(st.busy), st.busy, id, from)) {
    (void)(qos_send(from, QosCancelAck{ref, al_sym(":abandoned")}));
    return qos_st_set_ids(st, st.seq, al_put(st.abandoned, id, true));
  } else {
    (void)(qos_send(from, QosCancelAck{ref, al_sym(":gone")}));
    return st;
  }
}

/// After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
/// controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::vector<std::pair<int64_t, AlPid<QosReply<R>>>> qos_stop_drain(QosSt<A, R> st, std::vector<std::pair<int64_t, AlPid<QosReply<R>>>> stoppers) {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return stoppers;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<QosSubmit>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto lane = xar_v->lane;
      const auto from = xar_v->reply_to;
      const auto id = al_fx_add(st.seq, int64_t{1});
      (void)(qos_send(from, QosSubmitted{ref_2, id, false}));
      (void)(qos_send(from, QosFailed{qos_me(), id, qos_lane_norm(lane)}));
      return qos_stop_drain(qos_st_set_ids(st, id, st.abandoned), stoppers);
    }
    if (const auto* xar_v = al_get_if<QosSetPrio>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto from = xar_v->reply_to;
      (void)(qos_send(from, QosPrioAck{ref_2, false}));
      return qos_stop_drain(st, stoppers);
    }
    if (const auto* xar_v = al_get_if<QosCancel>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto from = xar_v->reply_to;
      (void)(qos_send(from, QosCancelAck{ref_2, al_sym(":gone")}));
      return qos_stop_drain(st, stoppers);
    }
    if (const auto* xar_v = al_get_if<QosAddLane>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto from = xar_v->reply_to;
      (void)(qos_send(from, QosLaneAck{ref_2, int64_t{-1}}));
      return qos_stop_drain(st, stoppers);
    }
    if (const auto* xar_v = al_get_if<QosStatsReq>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto from = xar_v->reply_to;
      (void)(qos_send(from, QosStatsAck{ref_2, qos_snapshot(st)}));
      return qos_stop_drain(st, stoppers);
    }
    if (const auto* xar_v = al_get_if<QosSchedStop>(xar_m)) {
      const auto ref_2 = xar_v->ref;
      const auto from = xar_v->reply_to;
      return qos_stop_drain(st, al_cons(al_cons(ref_2, from), stoppers));
    }
    return qos_stop_drain(st, stoppers);
  }
}

/// Acknowledge every stop requester with whether all workers were confirmed dead.
// local
// effects: (!actors !try)
template <typename R = AlVal>
[[nodiscard]] bool qos_ack_stoppers(std::vector<std::pair<int64_t, AlPid<QosReply<R>>>> xs, bool clean) {
  if (al_list_empty(xs)) {
    return true;
  } else {
    (void)(qos_send(al_tail(al_head(xs)), QosStopAck{al_head(al_head(xs)), clean}));
    return qos_ack_stoppers(al_tail(xs), clean);
  }
}

/// Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
/// kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym qos_stop_wait(QosSt<A, R> st, int64_t deadline, std::vector<std::pair<int64_t, AlPid<QosReply<R>>>> stoppers) {
  if (al_len(st.classes) == int64_t{0}) {
    (void)(qos_ack_stoppers(qos_stop_drain(st, stoppers), true));
    return al_sym("stopped");
  } else {
    const auto left = qos_ms_left(deadline);
    const auto xar_msg = al_recv_timeout(left); // recv-match
    if (al_is_null(xar_msg)) {
      const auto st1 = qos_fail_all_busy(st, al_map_keys(st.busy));
      (void)(qos_ack_stoppers(qos_stop_drain(st1, stoppers), false));
      return al_sym("stopped");
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<QosResult>(xar_m)) {
        const auto w = xar_v->worker;
        const auto id = xar_v->id;
        const auto v = xar_v->val;
        const auto wait = xar_v->wait_ns;
        const auto run = xar_v->run_ns;
        return qos_stop_wait(al_tail(qos_complete(st, w, id, v, wait, run)), deadline, stoppers);
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("exit")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto dead = al_head(al_tail(xar_m));
        if (al_is_pid(dead) && al_has(st.classes, dead)) {
          return qos_stop_wait(qos_forget_worker(qos_fail_busy(st, dead), dead), deadline, stoppers);
        }
      }
      if (const auto* xar_v = al_get_if<QosSchedStop>(xar_m)) {
        const auto ref_2 = xar_v->ref;
        const auto from = xar_v->reply_to;
        return qos_stop_wait(st, deadline, al_cons(al_cons(ref_2, from), stoppers));
      }
      return {};
    }
  }
}

/// Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits.
// local
// effects: (!io !actors !try)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym qos_stop_begin(QosSt<A, R> st, int64_t ref, AlPid<QosReply<R>> from) {
  (void)(qos_fail_queue(st.hi));
  (void)(qos_fail_queue(st.nm));
  (void)(qos_fail_queue(st.lo));
  (void)(qos_kill_all(al_map_keys(st.classes)));
  return qos_stop_wait(
    qos_st_set_queues(st, qos_q_empty(), qos_q_empty(), qos_q_empty()),
    al_fx_add(al_sys_time_ns(), int64_t{5000000000LL}),
    al_list(al_cons(ref, from))
  );
}

/// Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
/// cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
/// gets QosFailed), and stop.
// local
// effects: (!io !actors !try !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlSym qos_sched_loop(AlPid<QosCmd<A, R>> me, std::type_identity_t<std::function<R(A)>> worker_fn, QosSt<A, R> st) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<QosSubmit>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto lane = xar_v->lane;
    const auto arg = xar_v->arg;
    const auto from = xar_v->reply_to;
    const auto sub_ns = xar_v->submit_ns;
    return qos_sched_loop(
      me,
      worker_fn,
      qos_admit(
        st,
        ref_2,
        make_qostask(al_fx_add(st.seq, int64_t{1}), qos_lane_norm(lane), arg, from, sub_ns)
      )
    );
  }
  if (const auto* xar_v = al_get_if<QosResult>(xar_msg)) {
    const auto w = xar_v->worker;
    const auto id = xar_v->id;
    const auto v = xar_v->val;
    const auto wait = xar_v->wait_ns;
    const auto run = xar_v->run_ns;
    const auto c = qos_complete(st, w, id, v, wait, run);
    return qos_sched_loop(
      me,
      worker_fn,
      [&]() -> AlVal {
        if (al_truthy(al_head(c))) {
          return qos_assign(
            al_tail(c),
            w,
            al_narrow<AlSym>(al_map_get_or(st.classes, w, al_sym(":any")))
          );
        } else {
          return al_tail(c);
        }
      }()
    );
  }
  if (const auto* xar_v = al_get_if<QosSetPrio>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto id = xar_v->id;
    const auto lane = xar_v->lane;
    const auto from = xar_v->reply_to;
    const auto rp = qos_reprio(st, id, qos_lane_norm(lane), from);
    const auto out = al_head(rp);
    (void)(qos_send(
      from,
      QosPrioAck{ref_2, (al_eq(out, al_sym(":moved")) || al_eq(out, al_sym(":same")))}
    ));
    return qos_sched_loop(
      me,
      worker_fn,
      al_if(al_eq(out, al_sym(":moved")), [&]() { return qos_pump(al_tail(rp)); }, [&]() { return al_tail(rp); })
    );
  }
  if (const auto* xar_v = al_get_if<QosCancel>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto id = xar_v->id;
    const auto from = xar_v->reply_to;
    return qos_sched_loop(me, worker_fn, qos_on_cancel(st, ref_2, id, from));
  }
  if (const auto* xar_v = al_get_if<QosAddLane>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto lane = xar_v->lane;
    const auto n = xar_v->count;
    const auto from = xar_v->reply_to;
    const auto cls = al_if(al_eq(lane, al_sym(":any")), [&]() { return al_sym(":any"); }, [&]() { return qos_lane_norm(lane); });
    const auto st1 = qos_add_workers(st, me, worker_fn, cls, n);
    (void)(qos_send(from, QosLaneAck{ref_2, al_len(st1.classes)}));
    return qos_sched_loop(me, worker_fn, st1);
  }
  if (const auto* xar_v = al_get_if<QosStatsReq>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(qos_send(from, QosStatsAck{ref_2, qos_snapshot(st)}));
    return qos_sched_loop(me, worker_fn, st);
  }
  if (const auto* xar_v = al_get_if<QosSchedStop>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    return qos_stop_begin(st, ref_2, from);
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("exit")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto dead = al_head(al_tail(xar_msg));
    if (al_is_pid(dead) && al_has(st.classes, dead)) {
      const auto cls = al_get(st.classes, dead);
      const auto st1 = qos_forget_worker(qos_fail_busy(st, dead), dead);
      return qos_sched_loop(me, worker_fn, qos_add_workers(st1, me, worker_fn, cls, int64_t{1}));
    } else {
      return qos_sched_loop(me, worker_fn, st);
    }
  }
  return qos_sched_loop(me, worker_fn, st);
}

/// Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
/// dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
/// consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
/// per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
/// scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
// effects: (!io !fs-ro !exec !try !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<QosCmd<A, R>> qos_sched_start_capped(int64_t general, int64_t reserved, int64_t aging_ms, int64_t burst, int64_t cap, std::type_identity_t<std::function<R(A)>> worker_fn) {
  const auto cfg = qos_config();
  const auto ng = ((general < int64_t{1}) ? int64_t{1} : general);
  const auto nr = ((reserved < int64_t{0}) ? int64_t{0} : reserved);
  const auto age = al_fx_mul(qos_bounded_ms(((aging_ms < int64_t{1}) ? int64_t{1} : aging_ms)), int64_t{1000000});
  const auto bst = ((burst < int64_t{1}) ? int64_t{1} : burst);
  const auto lcap = ((cap < int64_t{1}) ? int64_t{1} : cap);
  return al_spawn([=]() -> AlVal {
    (void)(sup::trap_exit(true));
    const AlPid<QosCmd<A, R>> me = al_self();
    const auto pinned = [&]() -> AlVal {
      if (al_truthy(cfg.pin_workers)) {
        (void)(qos_pin_workers());
        if (false) {
          return al_len(ps);
        }
        if (false) {
          return int64_t{-1};
        }
        return nullptr;
      } else {
        return int64_t{0};
      }
    }();
    const auto st0 = make_qosst(
      qos_q_empty(),
      qos_q_empty(),
      qos_q_empty(),
      AlMap{},
      AlMap{},
      AlMap{},
      al_put(AlMap{}, "pinned", pinned),
      int64_t{0},
      age,
      bst,
      lcap,
      int64_t{0},
      AlMap{}
    );
    const auto st1 = qos_add_workers(st0, me, worker_fn, al_sym(":any"), ng);
    const auto st2 = qos_add_workers(st1, me, worker_fn, al_sym(":high"), nr);
    return qos_sched_loop(me, worker_fn, st2);
  }, nullptr);
}

/// qos-sched-start-capped with the default per-lane cap of 65536 queued tasks.
// effects: (!io !fs-ro !exec !try !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<QosCmd<A, R>> qos_sched_start_opts(int64_t general, int64_t reserved, int64_t aging_ms, int64_t burst, std::type_identity_t<std::function<R(A)>> worker_fn) {
  return qos_sched_start_capped(general, reserved, aging_ms, burst, int64_t{65536}, worker_fn);
}

/// Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8.
// effects: (!io !fs-ro !exec !try !actors !e)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] AlPid<QosCmd<A, R>> qos_sched_start(int64_t workers, std::type_identity_t<std::function<R(A)>> worker_fn) {
  return qos_sched_start_opts(workers, int64_t{1}, int64_t{5}, int64_t{8}, worker_fn);
}

/// Emit a recv-match over all 6 synchronous QosReply control variants matching ref with after-clause.
// macro
[[nodiscard]] AlVal qos_recv_ctl(auto ref, auto after_ms, auto after_body) {
  const auto ctors = al_list(
    al_list(al_sym("qossubmitted"), al_sym("r2"), al_sym("a"), al_sym("b")),
    al_list(al_sym("qosprioack"), al_sym("r2"), al_sym("a")),
    al_list(al_sym("qoscancelack"), al_sym("r2"), al_sym("a")),
    al_list(al_sym("qosstatsack"), al_sym("r2"), al_sym("a")),
    al_list(al_sym("qoslaneack"), al_sym("r2"), al_sym("a")),
    al_list(al_sym("qosstopack"), al_sym("r2"), al_sym("a"))
  );
  const auto mk = [=](auto self, auto xs, auto acc) -> AlVal {
    if (al_is_null(xs)) {
      return al_reverse(al_cons(al_list(al_list(al_sym(":after"), after_ms), after_body), acc));
    } else {
      return self(
        self,
        al_tail(xs),
        al_cons(al_list(
          al_head(xs),
          al_sym(":when"),
          al_list(al_sym("fx="), al_sym("r2"), ref),
          al_head(xs)
        ), acc)
      );
    }
  };
  return al_cons(al_sym("recv-match"), mk(mk, ctors, nullptr));
}

/// Emit a recv-match over terminal QosDone/QosFailed replies from sched matching id with after-clause.
// macro
[[nodiscard]] AlVal qos_recv_term(auto sched, auto id, auto after_ms, auto after_body) {
  const auto guard = al_list(
    al_sym("and"),
    al_list(al_sym("equal"), al_sym("s"), sched),
    al_list(
      al_sym("or"),
      al_list(al_sym("fx<"), id, int64_t{0}),
      al_list(al_sym("fx="), al_sym("i"), id)
    )
  );
  return al_list(
    al_sym("recv-match"),
    al_list(
      al_list(
        al_sym("qosdone"),
        al_sym("s"),
        al_sym("i"),
        al_sym("l"),
        al_sym("v"),
        al_sym("w"),
        al_sym("x")
      ),
      al_sym(":when"),
      guard,
      al_list(
        al_sym("cons"),
        sexp(al_sym("quote"), al_sym(":ok")),
        al_list(
          al_sym("qosdone"),
          al_sym("s"),
          al_sym("i"),
          al_sym("l"),
          al_sym("v"),
          al_sym("w"),
          al_sym("x")
        )
      )
    ),
    al_list(
      al_list(al_sym("qosfailed"), al_sym("s"), al_sym("i"), al_sym("l")),
      al_sym(":when"),
      guard,
      al_list(
        al_sym("cons"),
        sexp(al_sym("quote"), al_sym(":ok")),
        al_list(al_sym("qosfailed"), al_sym("s"), al_sym("i"), al_sym("l"))
      )
    ),
    al_list(al_list(al_sym(":after"), after_ms), after_body)
  );
}

/// Emit a synchronous dispatcher control RPC: send msg-form (using __ref and __me), await reply, extract pat.
// macro
[[nodiscard]] AlVal qos_sched_rpc(auto sched, auto msg_form, auto default_, auto pat, auto expr) {
  return al_list(
    al_sym("let*"),
    al_list(
      al_list(
        al_list(
          al_sym("__me"),
          al_list(al_sym("pid"), al_list(al_sym("qosreply"), al_sym("r")))
        ),
        sexp(al_sym("self"))
      ),
      al_list(al_sym("__ref"), al_list(al_sym("qos-fresh-ref")))
    ),
    al_list(al_sym("send"), sched, msg_form),
    al_list(
      al_sym("let"),
      al_list(
        al_list(
          al_list(al_sym("__rep"), al_list(al_sym("?"), al_list(al_sym("qosreply"), al_sym("r")))),
          al_list(al_sym("qos-ctl-wait"), sched, al_sym("__ref"), int64_t{25})
        )
      ),
      al_list(
        al_sym("if"),
        sexp(al_sym("null"), al_sym("__rep")),
        default_,
        al_list(
          al_sym("match"),
          al_sym("__rep"),
          al_list(pat, expr),
          al_list(al_sym("_"), default_)
        )
      )
    )
  );
}

/// Take an already-queued dispatcher reply for ref without waiting, or nil.
// local
// effects: !actors
template <typename R = AlVal>
[[nodiscard]] std::optional<QosReply<R>> qos_ctl_drain(int64_t ref) {
  return qos_recv_ctl(ref, int64_t{0}, nullptr);
}

/// Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
/// the dispatcher is gone with no reply queued (a live dispatcher always answers).
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<QosReply<R>> qos_ctl_wait(AlPid<QosCmd<A, R>> sched, int64_t ref, int64_t slice) {
  return qos_recv_ctl(
    ref,
    slice,
    al_if(qos_alive_p(sched), [&]() { return qos_ctl_wait(sched, ref, qos_next_slice(slice)); }, [&]() { return qos_ctl_drain(ref); })
  );
}

/// Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
/// -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
/// in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] int64_t qos_submit(AlPid<QosCmd<A, R>> sched, AlSym lane, A arg) {
  return qos_sched_rpc(
    sched,
    QosSubmit{_x_ref, qos_lane_norm(lane), arg, _x_me, al_sys_time_ns()},
    int64_t{-1},
    QosSubmitted{_, id, al_truthy(_)},
    id
  );
}

/// Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
/// (pair :ok reply), or (pair :dead nil) when there is none.
// local
// effects: !actors
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<AlSym, std::optional<QosReply<R>>> qos_await_drain(AlPid<QosCmd<A, R>> sched, int64_t id) {
  return qos_recv_term(sched, id, int64_t{0}, al_cons(al_sym(":dead"), nullptr));
}

/// Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
/// only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
/// (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::pair<AlSym, std::optional<QosReply<R>>> qos_await_loop(AlPid<QosCmd<A, R>> sched, int64_t id, int64_t slice, int64_t deadline) {
  return qos_recv_term(
    sched,
    id,
    qos_slice_wait(slice, deadline),
    [&]() -> AlVal {
      if ((deadline >= int64_t{0}) && (al_sys_time_ns() >= deadline)) {
        return al_cons(al_sym(":timeout"), nullptr);
      } else if (qos_alive_p(sched)) {
        return qos_await_loop(sched, id, qos_next_slice(slice), deadline);
      } else {
        return qos_await_drain(sched, id);
      }
    }()
  );
}

/// Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
/// dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
/// Replies from other schedulers are never taken, even when their ids collide.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<QosReply<R>> qos_await(AlPid<QosCmd<A, R>> sched, int64_t id, int64_t timeout_ms) {
  return al_tail(qos_await_loop(sched, id, int64_t{25}, qos_deadline(timeout_ms)));
}

/// Value of a QosDone reply, or nil.
// local
template <typename R = AlVal>
[[nodiscard]] std::optional<R> qos_reply_val(QosReply<R> rep) {
  const auto xar_m = rep;
  if (const auto* xar_v = std::get_if<QosDone<R>>(&xar_m)) {
    const auto v = xar_v->val;
    return v;
  }
  return std::nullopt;
}

/// After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
/// id can arrive later, so a completion that raced the timeout is collected here instead of leaking
/// into a later qos-await.
// local
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<R> qos_call_abandon(AlPid<QosCmd<A, R>> sched, int64_t id) {
  const AlPid<QosReply<R>> me = al_self();
  const auto ref_2 = qos_fresh_ref();
  (void)(al_send(sched, QosCancel{ref_2, id, me}));
  (void)(qos_ctl_wait(sched, ref_2, int64_t{25}));
  const std::optional<QosReply<R>> late = al_tail(qos_await_drain(sched, id));
  if (al_is_null(late)) {
    return std::nullopt;
  } else {
    return qos_reply_val(late);
  }
}

/// Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
/// leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] std::optional<R> qos_call(AlPid<QosCmd<A, R>> sched, AlSym lane, A arg, int64_t timeout_ms) {
  const auto id = qos_submit(sched, lane, arg);
  if (id < int64_t{0}) {
    return std::nullopt;
  } else {
    const auto w = qos_await_loop(sched, id, int64_t{25}, qos_deadline(timeout_ms));
    const std::optional<QosReply<R>> rep = al_tail(w);
    if (!al_is_null(rep)) {
      return qos_reply_val(rep);
    } else if (al_eq(al_head(w), al_sym(":dead"))) {
      return std::nullopt;
    } else {
      return qos_call_abandon(sched, id);
    }
  }
}

/// Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
/// returns the total worker count, or -1 when the scheduler is gone or stopping.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] int64_t qos_spawn_lane(AlPid<QosCmd<A, R>> sched, AlSym lane, int64_t count) {
  return qos_sched_rpc(
    sched,
    QosAddLane{_x_ref, lane, count, _x_me},
    int64_t{-1},
    QosLaneAck{_, c},
    c
  );
}

/// Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
/// t when it was found queued and the target lane had room.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_set_priority(AlPid<QosCmd<A, R>> sched, int64_t id, AlSym lane) {
  return al_truthy(qos_sched_rpc(
    sched,
    QosSetPrio{_x_ref, id, lane, _x_me},
    nullptr,
    QosPrioAck{_, al_truthy(f)},
    f
  ));
}

/// Dispatcher telemetry snapshot (an empty map when the scheduler is gone).
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] QosStats qos_stats(AlPid<QosCmd<A, R>> sched) {
  return qos_sched_rpc(sched, QosStatsReq{_x_ref, _x_me}, AlMap{}, QosStatsAck{_, s}, s);
}

/// Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
/// outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
/// every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
/// scheduler was already gone.
// effects: (!io !actors)
template <typename A = AlVal, typename R = AlVal>
[[nodiscard]] bool qos_sched_stop(AlPid<QosCmd<A, R>> sched) {
  return al_truthy(qos_sched_rpc(
    sched,
    QosSchedStop{_x_ref, _x_me},
    nullptr,
    QosStopAck{_, al_truthy(c)},
    c
  ));
}

/// Largest fixnum, the saturation point of usage telemetry.
// local
[[nodiscard]] int64_t qos_fix_max() {
  return int64_t{1152921504606846975LL};
}

/// Largest of three byte counts.
// local
[[nodiscard]] int64_t qos_max3(int64_t a, int64_t b, int64_t c) {
  const auto ab = ((a > b) ? a : b);
  if (ab > c) {
    return ab;
  } else {
    return c;
  }
}

/// Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
/// mailbox); a raised send failure never escapes. t once the runtime took the report.
// local
// effects: (!actors !try)
[[nodiscard]] bool qos_report(AlPid<QosGuardMsg> g, int64_t used, int64_t peak, bool over, int64_t tries) {
  if (qos_send(g, QosUsage{used, peak, over})) {
    return true;
  } else if (tries <= int64_t{0}) {
    return false;
  } else {
    {
      const auto xar_msg = al_recv_timeout(int64_t{1}); // recv-match
      if (al_is_null(xar_msg)) {
        (void)(true);
      } else {
      }
    }
    return qos_report(g, used, peak, over, al_fx_sub(tries, int64_t{1}));
  }
}

/// Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
/// before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
/// overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
/// catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
/// enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
/// untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
// effects: (!actors !try)
[[nodiscard]] QosMeter qos_charge(QosMeter m, int64_t bytes) {
  const auto used0 = m.used;
  const auto room = al_fx_sub(m.quota, used0);
  if (bytes < int64_t{0}) {
    throw std::runtime_error(al_str("qos: negative byte count"));
  } else if (bytes > room) {
    const auto sat = al_if((bytes > al_fx_sub(qos_fix_max(), used0)), [&]() { return qos_fix_max(); }, [&]() { return al_fx_add(used0, bytes); });
    (void)(qos_report(m.guard, sat, sat, true, int64_t{5000}));
    throw std::runtime_error(al_str("heap_quota_exceeded"));
  } else {
    const auto used = al_fx_add(used0, bytes);
    const auto peak = al_if((used > m.peak), [&]() { return used; }, [&]() { return m.peak; });
    if (bytes > int64_t{0}) {
      (void)(qos_report(m.guard, used, peak, false, int64_t{0}));
    }
    return make_qosmeter(m.guard, m.quota, used, peak, al_fx_add(m.charges, int64_t{1}));
  }
}

/// Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
/// the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
// effects: (!actors !try)
[[nodiscard]] QosMeter qos_release(QosMeter m, int64_t bytes) {
  if (bytes < int64_t{0}) {
    throw std::runtime_error(al_str("qos: negative byte count"));
  } else {
    const auto used = al_if((bytes > m.used), [&]() { return int64_t{0}; }, [&]() { return al_fx_sub(m.used, bytes); });
    if (used < m.used) {
      (void)(qos_report(m.guard, used, m.peak, false, int64_t{0}));
    }
    return make_qosmeter(m.guard, m.quota, used, m.peak, m.charges);
  }
}

/// True when charging bytes more would still fit the quota (nil for a negative count, matching
/// qos-charge); overflow-free because it compares against the remaining capacity.
[[nodiscard]] bool qos_check_quota(QosMeter m, int64_t bytes) {
  return ((bytes >= int64_t{0}) && (bytes <= al_fx_sub(m.quota, m.used)));
}

/// Meter telemetry: "used", "peak", "quota", "remaining", "charges".
[[nodiscard]] std::unordered_map<std::string, int64_t> qos_quota_stats(QosMeter m) {
  return al_put(al_put(al_put(al_put(al_put(AlMap{}, "used", m.used), "peak", m.peak), "quota", m.quota), "remaining", al_fx_sub(m.quota, m.used)), "charges", m.charges);
}

/// Map a local exit reason onto the notice reason vocabulary.
// local
[[nodiscard]] AlSym qos_down_reason(AlSym why, bool over) {
  if (over) {
    return al_sym(":heap_quota_exceeded");
  } else if (al_eq(why, al_sym("normal"))) {
    return al_sym(":normal");
  } else {
    return al_sym(":error");
  }
}

/// Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
/// which delivers it, so the notice still goes out exactly once if this guard dies right after.
// local
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] AlSym qos_guard_final(AlPid<M> w, int64_t quota, AlPid<QosNotifyMsg> nt, int64_t used, int64_t peak, bool over, AlSym why) {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    (void)(qos_send(nt, QosFinal{(over ? al_sym(":heap_quota_exceeded") : why), used, peak}));
    return al_sym("done");
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<QosUsage>(xar_m)) {
      const auto u = xar_v->used;
      const auto p = xar_v->peak;
      const auto o = xar_v->over;
      return qos_guard_final(
        w,
        quota,
        nt,
        u,
        qos_max3(peak, p, u),
        (over || al_truthy(o) || (u > quota)),
        why
      );
    }
    return {};
  }
}

/// Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
/// (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
/// liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
// local
// effects: (!io !actors !try)
template <typename M = AlVal>
[[nodiscard]] AlSym qos_guard_loop(AlPid<M> w, int64_t quota, AlPid<QosNotifyMsg> nt, int64_t used, int64_t peak, bool over) {
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    if (qos_alive_p(w)) {
      return qos_guard_loop(w, quota, nt, used, peak, over);
    } else {
      return qos_guard_final(w, quota, nt, used, peak, over, al_sym(":unknown"));
    }
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<QosUsage>(xar_m)) {
      const auto u = xar_v->used;
      const auto p = xar_v->peak;
      const auto o = xar_v->over;
      const auto now_over = al_or(over, [&]() -> AlVal { return al_or(o, [&]() -> AlVal { return (u > quota); }); });
      const auto pk = qos_max3(peak, p, u);
      if (al_truthy(now_over) && (!over)) {
        (void)(sup::exit_actor(w, al_sym("kill")));
      }
      (void)(qos_send(nt, QosShadow{u, pk}));
      return qos_guard_loop(w, quota, nt, u, pk, al_truthy(now_over));
    }
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("exit")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      const auto why = al_head(al_tail(al_tail(xar_m)));
      if (al_is_pid(p) && al_equal(p, w)) {
        return qos_guard_final(
          w,
          quota,
          nt,
          used,
          peak,
          over,
          qos_down_reason(
            al_if(al_is_sym(why), [&]() { return why; }, [&]() { return al_sym("error"); }),
            false
          )
        );
      }
    }
    return qos_guard_loop(w, quota, nt, used, peak, over);
  }
}

/// Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
/// final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
/// the guarded actor, which could otherwise keep running without a quota.
// local
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] AlSym qos_notify_loop(AlSym id, AlPid<M> w, AlPid<QosGuardMsg> g, int64_t quota, AlPid<QosNotice> sup_pid, int64_t used, int64_t peak, bool w_dead) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<QosShadow>(xar_msg)) {
    const auto u = xar_v->used;
    const auto p = xar_v->peak;
    return qos_notify_loop(id, w, g, quota, sup_pid, u, p, w_dead);
  }
  if (const auto* xar_v = al_get_if<QosFinal>(xar_msg)) {
    const auto why = xar_v->reason;
    const auto u = xar_v->used;
    const auto p = xar_v->peak;
    (void)(qos_send(sup_pid, QosDown{id, why, u, p, quota}));
    return al_sym("done");
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("down")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto q = al_head(al_tail(xar_msg));
    if (al_is_pid(q) && al_equal(q, w)) {
      return qos_notify_loop(id, w, g, quota, sup_pid, used, peak, true);
    }
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("exit")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto q = al_head(al_tail(xar_msg));
    if (al_is_pid(q) && al_equal(q, g)) {
      (void)(sup::exit_actor(w, al_sym("kill")));
      if (w_dead) {
        (void)(true);
      } else {
        const auto xar_msg_2 = al_recv_timeout(int64_t{5000}); // recv-match
        if (al_is_null(xar_msg_2)) {
          (void)(true);
        } else {
          const auto xar_m = al_at_c<1>(xar_msg_2);
          bool xar_mdone = false;
          if (!xar_mdone && ((al_is_pair(xar_m) &&
            al_eq(al_head(xar_m), al_sym("down")) &&
            (al_is_pair(al_tail(xar_m)) &&
              (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))))) {
            const auto q2 = al_head(al_tail(xar_m));
            if (al_is_pid(q2) && al_equal(q2, w)) {
              xar_mdone = true;
              (void)(true);
            }
          }
        }
      }
      (void)(qos_send(sup_pid, QosDown{id, al_sym(":guard_down"), used, peak, quota}));
      return al_sym("guard-down");
    }
  }
  return qos_notify_loop(id, w, g, quota, sup_pid, used, peak, w_dead);
}

/// Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
/// hidden notifier, then release the actor's start gate.
// local
// effects: (!io !actors !try)
template <typename M = AlVal>
[[nodiscard]] AlSym qos_guard_start(AlSym id, AlPid<M> w, AlPid<QosGuardMsg> gate, int64_t quota, AlPid<QosNotice> sup_pid) {
  (void)(sup::trap_exit(true));
  (void)(sup::link(w));
  const AlPid<QosGuardMsg> g = al_self();
  const AlPid<QosNotifyMsg> nt = al_spawn([=]() -> AlVal {
    (void)(sup::trap_exit(true));
    (void)(sup::link(g));
    (void)(al_monitor(w));
    return qos_notify_loop(id, w, g, quota, sup_pid, int64_t{0}, int64_t{0}, false);
  }, nullptr);
  (void)(qos_send(gate, QosUsage{int64_t{0}, int64_t{0}, false}));
  return qos_guard_loop(w, quota, nt, int64_t{0}, int64_t{0}, false);
}

/// Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
/// else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
/// receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
/// crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
// effects: (!io !fs-ro !actors !try !e)
template <typename M = AlVal, typename R = AlVal>
[[nodiscard]] QosHandle<M> qos_spawn_quota(AlPid<QosNotice> sup_pid, AlSym id, int64_t quota, std::type_identity_t<std::function<R(QosMeter)>> body) {
  const auto qkb = al_if((quota > int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return qos_config().heap_quota_kb; });
  const auto q = [&]() -> AlVal {
    if (quota > int64_t{0}) {
      return quota;
    } else if (qkb > int64_t{0}) {
      return al_fx_mul(qkb, int64_t{1024});
    } else {
      return int64_t{67108864};
    }
  }();
  const auto ref_2 = qos_fresh_ref();
  const AlPid<QosHandoff<M>> me = al_self();
  const AlPid<M> w0 = al_spawn([=]() -> AlVal {
    const AlPid<QosGuardMsg> wg = al_self();
    const AlPid<M> wm = al_self();
    const AlPid<QosGuardMsg> g = al_spawn([=]() -> AlVal {
      return qos_guard_start(id, wm, wg, q, sup_pid);
    }, nullptr);
    {
      const auto xar_msg = al_recv_timeout(int64_t{10000}); // recv-match
      if (al_is_null(xar_msg)) {
        throw std::runtime_error(al_str("qos-spawn-quota: guard failed to start"));
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (const auto* xar_v = al_get_if<QosUsage>(xar_m)) {
          (void)xar_v;
          (void)(true);
        }
      }
    }
    (void)(al_send(me, QosHandoffMsg{ref_2, wm, g}));
    return body(make_qosmeter(g, q, int64_t{0}, int64_t{0}, int64_t{0}));
  }, nullptr);
  const auto xar_msg = al_recv_timeout(int64_t{10000}); // recv-match
  if (al_is_null(xar_msg)) {
    throw std::runtime_error(al_str("qos-spawn-quota: actor failed to start"));
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<QosHandoffMsg>(xar_m)) {
      const auto r2 = xar_v->ref;
      const auto w = xar_v->worker;
      const auto g = xar_v->guard;
      if ((r2 == ref_2) && al_equal(w, w0)) {
        return make_qoshandle(id, w, g);
      }
    }
    return {};
  }
}

/// Emit a make-qoschanst expression replacing only the specified (:field expr) pairs on st.
// macro
[[nodiscard]] AlVal upd_qoschanst(auto st, const std::vector<AlVal>& updates) {
  const auto fields = al_list(
    al_cons(al_sym(":front"), al_sym("qoschanst-front")),
    al_cons(al_sym(":back"), al_sym("qoschanst-back")),
    al_cons(al_sym(":depth"), al_sym("qoschanst-depth")),
    al_cons(al_sym(":high"), al_sym("qoschanst-high")),
    al_cons(al_sym(":low"), al_sym("qoschanst-low")),
    al_cons(al_sym(":bp"), al_sym("qoschanst-bp")),
    al_cons(al_sym(":pfront"), al_sym("qoschanst-pfront")),
    al_cons(al_sym(":pback"), al_sym("qoschanst-pback")),
    al_cons(al_sym(":npark"), al_sym("qoschanst-npark")),
    al_cons(al_sym(":waiter"), al_sym("qoschanst-waiter")),
    al_cons(al_sym(":consumer"), al_sym("qoschanst-consumer")),
    al_cons(al_sym(":watcher"), al_sym("qoschanst-watcher")),
    al_cons(al_sym(":dead"), al_sym("qoschanst-dead")),
    al_cons(al_sym(":closed"), al_sym("qoschanst-closed")),
    al_cons(al_sym(":ctr"), al_sym("qoschanst-ctr"))
  );
  const auto find_u = [=](auto self, auto f, auto acc_fn, auto us) -> AlVal {
    if (al_is_null(us)) {
      return al_list(acc_fn, st);
    } else if (al_eq(al_head(al_head(us)), f)) {
      return al_head(al_tail(al_head(us)));
    } else {
      return self(self, f, acc_fn, al_tail(us));
    }
  };
  const auto args = [=](auto self, auto fs, auto acc) -> AlVal {
    if (al_is_null(fs)) {
      return al_reverse(acc);
    } else {
      return self(
        self,
        al_tail(fs),
        al_cons(find_u(find_u, al_head(al_head(fs)), al_tail(al_head(fs)), updates), acc)
      );
    }
  };
  return al_cons(al_sym("make-qoschanst"), args(args, fields, nullptr));
}

/// Replace the item FIFO and depth, tracking the depth high-water mark.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_items(QosChanSt<V> st, std::vector<V> front, std::vector<V> back, int64_t depth) {
  return upd_qoschanst(
    st,
    _front(front),
    _back(back),
    _depth(depth),
    _ctr(qos_raise(st.ctr, "max_depth", depth))
  );
}

/// Replace the back-pressure flag and counters.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_flow(QosChanSt<V> st, bool bp, std::unordered_map<std::string, int64_t> ctr) {
  return upd_qoschanst(st, _bp(bp), _ctr(ctr));
}

/// Replace the parked-producer FIFO.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_park(QosChanSt<V> st, std::vector<QosParked<V>> pf, std::vector<QosParked<V>> pb, int64_t n) {
  return upd_qoschanst(st, _pfront(pf), _pback(pb), _npark(n));
}

/// Replace the consumer's blocked take.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_wait(QosChanSt<V> st, std::optional<QosWaiter<V>> w) {
  return upd_qoschanst(st, _waiter(w));
}

/// Replace the bound consumer and terminal flags.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_term(QosChanSt<V> st, std::optional<AlPid<QosChanReply<V>>> consumer, bool dead, bool closed) {
  return upd_qoschanst(st, _consumer(consumer), _dead(dead), _closed(closed));
}

/// Bump one broker counter by delta.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_bump(QosChanSt<V> st, std::string k, int64_t delta) {
  return qos_cs_flow(st, al_truthy(st.bp), qos_bump(st.ctr, k, delta));
}

/// All parked producers in FIFO order.
// local
template <typename V = AlVal>
[[nodiscard]] std::vector<QosParked<V>> qos_cs_parked(QosChanSt<V> st) {
  return al_append(st.pfront, al_reverse(st.pback));
}

/// Append one item, engaging back-pressure when the depth reaches the high watermark.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_enqueue(QosChanSt<V> st, V x) {
  const auto d = al_fx_add(st.depth, int64_t{1});
  const auto st1 = qos_cs_items(st, st.front, al_cons(x, st.back), d);
  const auto engage = ((!al_truthy(st1.bp)) && (d >= st1.high));
  return qos_cs_flow(
    st1,
    (al_truthy(st1.bp) || al_truthy(engage)),
    qos_bump(
      al_if(al_truthy(engage), [&]() { return qos_bump(st1.ctr, "bp_episodes", int64_t{1}); }, [&]() { return st1.ctr; }),
      "sent",
      int64_t{1}
    )
  );
}

/// Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
/// so an accepted item is never lost).
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_offer(QosChanSt<V> st, V x) {
  const auto w = st.waiter;
  if (al_is_null(w)) {
    return qos_cs_enqueue(st, x);
  } else if (qos_send(w.reply_to, QosRGot{w.ref, x})) {
    return qos_cs_bump(
      qos_cs_bump(qos_cs_wait(st, std::nullopt), "sent", int64_t{1}),
      "received",
      int64_t{1}
    );
  } else {
    return qos_cs_enqueue(qos_cs_wait(st, std::nullopt), x);
  }
}

/// Admit parked producers in FIFO order while back-pressure is released, releasing their watch.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_admit(QosChanSt<V> st) {
  const auto pf0 = st.pfront;
  const auto pf = al_if(al_is_null(pf0), [&]() { return al_reverse(st.pback); }, [&]() { return pf0; });
  const auto pb = al_if(al_is_null(pf0), [&]() { return nullptr; }, [&]() { return st.pback; });
  if (al_is_null(pf) || al_truthy(st.bp)) {
    return st;
  } else {
    const auto p = al_head(pf);
    const auto st1 = qos_cs_offer(qos_cs_park(st, al_tail(pf), pb, al_fx_sub(st.npark, int64_t{1})), p.val);
    (void)(qos_send(p.reply_to, QosRSent{p.ref, QosAccepted{st1.depth}}));
    (void)(qos_send(st.watcher, QosUnwatch{p.reply_to}));
    return qos_cs_admit(st1);
  }
}

/// Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_norm(QosChanSt<V> st) {
  if (al_is_null(st.front) && (!al_is_null(st.back))) {
    return qos_cs_items(st, al_reverse(st.back), {}, st.depth);
  } else {
    return st;
  }
}

/// Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
/// nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] std::pair<std::vector<V>, QosChanSt<V>> qos_cs_pop(QosChanSt<V> st) {
  const auto front0 = st.front;
  const auto front = al_if(al_is_null(front0), [&]() { return al_reverse(st.back); }, [&]() { return front0; });
  const auto back = al_if(al_is_null(front0), [&]() { return nullptr; }, [&]() { return st.back; });
  if (al_is_null(front)) {
    return std::pair<std::vector<V>, QosChanSt<V>>{nullptr, st};
  } else {
    const auto d = al_fx_sub(st.depth, int64_t{1});
    const auto st1 = qos_cs_items(st, al_tail(front), back, d);
    const auto release = al_and(st1.bp, [&]() -> AlVal { return (d <= st1.low); });
    const auto st2 = qos_cs_flow(
      st1,
      (al_truthy(st1.bp) && (!al_truthy(release))),
      qos_bump(st1.ctr, "received", int64_t{1})
    );
    return std::pair<std::vector<V>, QosChanSt<V>>{al_list(al_head(front)), al_if(al_truthy(release), [&]() { return qos_cs_admit(st2); }, [&]() { return st2; })};
  }
}

/// Wake every parked producer with res and release its watch, returning how many were woken.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] int64_t qos_wake_parked(std::vector<QosParked<V>> ps, QosSendResult res, AlPid<QosWatchCmd<V>> watcher, int64_t n) {
  if (al_list_empty(ps)) {
    return n;
  } else {
    (void)(qos_send(al_head(ps).reply_to, QosRSent{al_head(ps).ref, res}));
    (void)(qos_send(watcher, QosUnwatch{al_head(ps).reply_to}));
    return qos_wake_parked(al_tail(ps), res, watcher, al_fx_add(n, int64_t{1}));
  }
}

/// Wake the consumer's blocked take, if any, with res.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] bool qos_wake_waiter(std::optional<QosWaiter<V>> w, QosRecvResult<V> res) {
  if (al_is_null(w)) {
    return false;
  } else {
    (void)(qos_send(w.reply_to, QosRItem{w.ref, res}));
    return true;
  }
}

/// Remove the parked producer matching (ref, from), returning (pair found new-list).
// local
template <typename V = AlVal>
[[nodiscard]] std::pair<bool, std::vector<QosParked<V>>> qos_unpark(std::vector<QosParked<V>> ps, int64_t ref, AlPid<QosChanReply<V>> from, std::vector<QosParked<V>> pre) {
  if (al_list_empty(ps)) {
    return std::pair<bool, std::vector<QosParked<V>>>{nullptr, al_reverse(pre)};
  } else if ((al_head(ps).ref == ref) && al_equal(al_head(ps).reply_to, from)) {
    return std::pair<bool, std::vector<QosParked<V>>>{true, al_append(al_reverse(pre), al_tail(ps))};
  } else {
    return qos_unpark(al_tail(ps), ref, from, al_cons(al_head(ps), pre));
  }
}

/// Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list).
// local
template <typename V = AlVal>
[[nodiscard]] std::pair<int64_t, std::vector<QosParked<V>>> qos_prune(std::vector<QosParked<V>> ps, AlPid<QosChanReply<V>> who, int64_t n, std::vector<QosParked<V>> acc) {
  if (al_list_empty(ps)) {
    return std::pair<int64_t, std::vector<QosParked<V>>>{n, al_reverse(acc)};
  } else if (al_equal(al_head(ps).reply_to, who)) {
    return qos_prune(al_tail(ps), who, al_fx_add(n, int64_t{1}), acc);
  } else {
    return qos_prune(al_tail(ps), who, n, al_cons(al_head(ps), acc));
  }
}

/// Bind c as the consumer and watch it so its death wakes blocked producers.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_bind(QosChanSt<V> st, AlPid<QosChanReply<V>> c) {
  (void)(qos_send(st.watcher, QosWatch{c}));
  return qos_cs_term(st, c, al_truthy(st.dead), al_truthy(st.closed));
}

/// Telemetry snapshot of a broker.
// local
template <typename V = AlVal>
[[nodiscard]] QosChanStats qos_cs_snapshot(QosChanSt<V> st) {
  return al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(st.ctr, "depth", st.depth), "high", st.high), "low", st.low), "backpressure", (al_truthy(st.bp) ? int64_t{1} : int64_t{0})), "blocked", st.npark), "waiting", (al_is_null(st.waiter) ? int64_t{0} : int64_t{1})), "dead", (al_truthy(st.dead) ? int64_t{1} : int64_t{0})), "closed", (al_truthy(st.closed) ? int64_t{1} : int64_t{0}));
}

/// Answer one put request according to the channel state; a blocking put that must wait is parked
/// and its producer watched, so a producer that dies while parked is pruned.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_put(QosChanSt<V> st, int64_t ref, V x, bool block, AlPid<QosChanReply<V>> from) {
  if (al_truthy(st.closed)) {
    (void)(qos_send(from, QosRSent{ref, QosClosed{}}));
    return st;
  } else if (al_truthy(st.dead)) {
    (void)(qos_send(from, QosRSent{ref, QosDeadConsumer{}}));
    return st;
  } else if (!al_truthy(st.bp)) {
    const auto st1 = qos_cs_offer(st, x);
    (void)(qos_send(from, QosRSent{ref, QosAccepted{st1.depth}}));
    return st1;
  } else if (block) {
    (void)(qos_send(st.watcher, QosWatch{from}));
    return qos_cs_park(
      st,
      st.pfront,
      al_cons(make_qosparked(ref, x, from), st.pback),
      al_fx_add(st.npark, int64_t{1})
    );
  } else {
    (void)(qos_send(from, QosRSent{ref, QosFull{st.depth}}));
    return qos_cs_bump(st, "full", int64_t{1});
  }
}

/// Answer one take request. Only the bound consumer may take (the first taker binds when nobody
/// is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
/// The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_take(QosChanSt<V> st0, int64_t ref, bool block, AlPid<QosChanReply<V>> from) {
  const auto c = st0.consumer;
  if (al_truthy(st0.dead)) {
    (void)(qos_send(from, QosRItem{ref, QosRecvClosed<V>{}}));
    return st0;
  } else if ((!al_is_null(c)) && (!(al_equal(c, from)))) {
    (void)(qos_send(from, QosRItem{ref, QosRecvDenied<V>{}}));
    return qos_cs_bump(st0, "denied", int64_t{1});
  } else {
    const auto st_n = qos_cs_norm(st0);
    const auto has_item = (!al_is_null(st_n.front));
    const auto st = al_if((al_is_null(c) && ((!al_truthy(st_n.closed)) || al_truthy(has_item))), [&]() { return qos_cs_bind(st_n, from); }, [&]() { return st_n; });
    const auto front = st.front;
    if (!al_is_null(front)) {
      if (qos_send(from, QosRGot{ref, al_head(front)})) {
        return al_tail(qos_cs_pop(st));
      } else {
        return st;
      }
    } else if (al_truthy(st.closed)) {
      (void)(qos_send(from, QosRItem{ref, QosRecvClosed<V>{}}));
      return st;
    } else if (block) {
      return qos_cs_wait(st, make_qoswaiter(ref, from));
    } else {
      (void)(qos_send(from, QosRItem{ref, QosEmpty<V>{}}));
      return st;
    }
  }
}

/// React to a watched actor's death: the consumer's death drops queued items and wakes parked
/// producers with QosDeadConsumer; a dead producer's parked puts are pruned.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_down(QosChanSt<V> st, AlPid<QosChanReply<V>> who) {
  const auto c = st.consumer;
  if ((!al_is_null(c)) && al_equal(c, who) && (!al_truthy(st.dead))) {
    const auto n = qos_wake_parked(qos_cs_parked(st), QosDeadConsumer{}, st.watcher, int64_t{0});
    const auto ctr = qos_bump(qos_bump(st.ctr, "dead_wakes", n), "dropped", st.depth);
    const auto st1 = qos_cs_wait(
      qos_cs_park(qos_cs_items(st, {}, {}, int64_t{0}), {}, {}, int64_t{0}),
      std::nullopt
    );
    return qos_cs_term(qos_cs_flow(st1, false, ctr), c, true, al_truthy(st1.closed));
  } else {
    const auto pr = qos_prune(qos_cs_parked(st), who, int64_t{0}, {});
    if (al_head(pr) == int64_t{0}) {
      return st;
    } else {
      return qos_cs_bump(
        qos_cs_park(st, al_tail(pr), {}, al_fx_sub(st.npark, al_head(pr))),
        "pruned",
        al_head(pr)
      );
    }
  }
}

/// Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
/// stay receivable and the broker exits once the FIFO is empty.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] QosChanSt<V> qos_cs_close(QosChanSt<V> st) {
  (void)(qos_wake_parked(qos_cs_parked(st), QosClosed{}, st.watcher, int64_t{0}));
  (void)(qos_wake_waiter(st.waiter, QosRecvClosed<AlVal>{}));
  return qos_cs_term(
    qos_cs_wait(qos_cs_park(st, {}, {}, int64_t{0}), std::nullopt),
    st.consumer,
    al_truthy(st.dead),
    true
  );
}

/// Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
/// once the channel is closed and drained.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] AlSym qos_chan_next(QosChanSt<V> st) {
  if (al_truthy(st.closed) && (st.depth == int64_t{0})) {
    return al_sym("closed");
  } else {
    return qos_chan_loop(st);
  }
}

/// Broker recv-match TCO loop.
// local
// effects: (!actors !try)
template <typename V>
[[nodiscard]] AlSym qos_chan_loop(QosChanSt<V> st) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<QosPut>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto x = xar_v->val;
    const auto block = xar_v->block;
    const auto from = xar_v->reply_to;
    return qos_chan_next(qos_cs_put(st, ref_2, x, al_truthy(block), from));
  }
  if (const auto* xar_v = al_get_if<QosPutCancel>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto hit = qos_unpark(qos_cs_parked(st), ref_2, from, {});
    (void)(qos_send(from, QosRCancelAck{ref_2, al_truthy(al_head(hit))}));
    if (al_truthy(al_head(hit))) {
      (void)(qos_send(st.watcher, QosUnwatch{from}));
      return qos_chan_next(
        qos_cs_bump(
          qos_cs_park(st, al_tail(hit), {}, al_fx_sub(st.npark, int64_t{1})),
          "timeouts",
          int64_t{1}
        )
      );
    } else {
      return qos_chan_next(st);
    }
  }
  if (const auto* xar_v = al_get_if<QosTake>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto block = xar_v->block;
    const auto from = xar_v->reply_to;
    return qos_chan_next(qos_cs_take(st, ref_2, al_truthy(block), from));
  }
  if (const auto* xar_v = al_get_if<QosTakeCancel>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto w = st.waiter;
    const auto hit = ((!al_is_null(w)) && (w.ref == ref_2) && al_equal(w.reply_to, from));
    (void)(qos_send(from, QosRCancelAck{ref_2, al_truthy(hit)}));
    return qos_chan_next(al_if(al_truthy(hit), [&]() { return qos_cs_bump(qos_cs_wait(st, std::nullopt), "timeouts", int64_t{1}); }, [&]() { return st; }));
  }
  if (const auto* xar_v = al_get_if<QosBind>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto c = xar_v->consumer;
    const auto cur = st.consumer;
    if (al_truthy(st.dead) || al_truthy(st.closed)) {
      (void)(qos_send(c, QosRBind{ref_2, false}));
      return qos_chan_next(st);
    } else if (al_is_null(cur)) {
      (void)(qos_send(c, QosRBind{ref_2, true}));
      return qos_chan_next(qos_cs_bind(st, c));
    } else if (al_equal(cur, c)) {
      (void)(qos_send(c, QosRBind{ref_2, true}));
      return qos_chan_next(st);
    } else {
      (void)(qos_send(c, QosRBind{ref_2, false}));
      return qos_chan_next(qos_cs_bump(st, "bind_rejected", int64_t{1}));
    }
  }
  if (const auto* xar_v = al_get_if<QosCStats>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    (void)(qos_send(from, QosRStats{ref_2, qos_cs_snapshot(st)}));
    return qos_chan_next(st);
  }
  if (const auto* xar_v = al_get_if<QosCClose>(xar_msg)) {
    const auto ref_2 = xar_v->ref;
    const auto from = xar_v->reply_to;
    const auto st1 = qos_cs_close(st);
    (void)(qos_send(from, QosRAck{ref_2}));
    return qos_chan_next(st1);
  }
  if (const auto* xar_v = al_get_if<QosWatchDown>(xar_msg)) {
    const auto who = xar_v->who;
    return qos_chan_next(qos_cs_down(st, who));
  }
  return qos_chan_next(st);
}

/// Unlink every watched actor.
// local
// effects: !actors
template <typename V = AlVal>
[[nodiscard]] bool qos_unlink_all(std::vector<AlPid<QosChanReply<V>>> ps) {
  if (al_list_empty(ps)) {
    return true;
  } else {
    (void)(sup::unlink(al_head(ps)));
    return qos_unlink_all(al_tail(ps));
  }
}

/// Death watcher loop: reference-counted trapped links to the consumer and parked producers report
/// each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
/// closed channel leaves no actor, link, or monitor behind.
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] AlSym qos_watch_loop(AlPid<QosChanCmd<V>> broker, std::unordered_map<AlPid<QosChanReply<V>>, int64_t> cnt) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<QosWatch>(xar_msg)) {
    const auto p = xar_v->who;
    const auto c = al_map_get_or(cnt, p, int64_t{0});
    if (c == int64_t{0}) {
      (void)(sup::link(p));
    }
    return qos_watch_loop(broker, al_put(cnt, p, al_fx_add(c, int64_t{1})));
  }
  if (const auto* xar_v = al_get_if<QosUnwatch>(xar_msg)) {
    const auto p = xar_v->who;
    const auto c = al_map_get_or(cnt, p, int64_t{0});
    if (c <= int64_t{0}) {
      return qos_watch_loop(broker, cnt);
    } else if (c == int64_t{1}) {
      (void)(sup::unlink(p));
      return qos_watch_loop(broker, al_del(cnt, p));
    } else {
      return qos_watch_loop(broker, al_put(cnt, p, al_fx_sub(c, int64_t{1})));
    }
  }
  if (al_is_pair(xar_msg) &&
    al_eq(al_head(xar_msg), al_sym("exit")) &&
    (al_is_pair(al_tail(xar_msg)) &&
      (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
    const auto q = al_head(al_tail(xar_msg));
    if (al_is_pid(q)) {
      if (al_equal(q, broker)) {
        (void)(qos_unlink_all(al_map_keys(cnt)));
        return al_sym("done");
      } else if (al_has(cnt, q)) {
        (void)(qos_send(broker, QosWatchDown{q}));
        return qos_watch_loop(broker, al_del(cnt, q));
      } else {
        return qos_watch_loop(broker, cnt);
      }
    }
  }
  return qos_watch_loop(broker, cnt);
}

/// Watcher entry: trap exits and link the broker (a broker that already exited reports noproc).
// local
// effects: (!actors !try)
template <typename V = AlVal>
[[nodiscard]] AlSym qos_watch_start(AlPid<QosChanCmd<V>> broker) {
  (void)(sup::trap_exit(true));
  (void)(sup::link(broker));
  return qos_watch_loop(broker, AlMap{});
}

/// Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
/// ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
// effects: (!fs-ro !actors !try)
template <typename V = AlVal>
[[nodiscard]] AlPid<QosChanCmd<V>> qos_chan_new(int64_t high, int64_t low) {
  const auto wm = al_if((high > int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return qos_config().mbox_watermark; });
  const auto h = [&]() -> AlVal {
    if (high > int64_t{0}) {
      return high;
    } else if (wm > int64_t{0}) {
      return wm;
    } else {
      return int64_t{1024};
    }
  }();
  const auto l = [&]() -> AlVal {
    if (low < int64_t{0}) {
      return int64_t{0};
    } else if (low >= h) {
      return al_fx_sub(h, int64_t{1});
    } else {
      return low;
    }
  }();
  return al_spawn([=]() -> AlVal {
    const AlPid<QosChanCmd<V>> me = al_self();
    const AlPid<QosWatchCmd<V>> w = al_spawn([=]() -> AlVal {
      return qos_watch_start(me);
    }, nullptr);
    return qos_chan_loop(
      make_qoschanst(
        nullptr,
        nullptr,
        int64_t{0},
        h,
        l,
        nullptr,
        nullptr,
        nullptr,
        int64_t{0},
        nullptr,
        nullptr,
        w,
        nullptr,
        nullptr,
        AlMap{}
      )
    );
  }, nullptr);
}

/// Emit a recv-match over all 7 QosChanReply variants matching ref with after-clause.
// macro
[[nodiscard]] AlVal qos_recv_chan(auto ref, auto after_ms, auto after_body) {
  const auto ctors = al_list(
    al_list(al_sym("qosrsent"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosrgot"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosrcancelack"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosritem"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosrstats"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosrbind"), al_sym("r2"), al_sym("x")),
    al_list(al_sym("qosrack"), al_sym("r2"))
  );
  const auto mk = [=](auto self, auto xs, auto acc) -> AlVal {
    if (al_is_null(xs)) {
      return al_reverse(al_cons(al_list(al_list(al_sym(":after"), after_ms), after_body), acc));
    } else {
      return self(
        self,
        al_tail(xs),
        al_cons(al_list(
          al_head(xs),
          al_sym(":when"),
          al_list(al_sym("fx="), al_sym("r2"), ref),
          al_list(al_sym("cons"), sexp(al_sym("quote"), al_sym(":ok")), al_head(xs))
        ), acc)
      );
    }
  };
  return al_cons(al_sym("recv-match"), mk(mk, ctors, nullptr));
}

/// Emit a synchronous channel broker RPC: send msg-form (using __ref and __me), await reply, extract pat.
// macro
[[nodiscard]] AlVal qos_chan_rpc(auto ch, auto msg_form, auto default_, auto pat, auto expr) {
  return al_list(
    al_sym("let*"),
    al_list(
      al_list(
        al_list(
          al_sym("__me"),
          al_list(al_sym("pid"), al_list(al_sym("qoschanreply"), al_sym("v")))
        ),
        sexp(al_sym("self"))
      ),
      al_list(al_sym("__ref"), al_list(al_sym("qos-fresh-ref")))
    ),
    al_list(al_sym("send"), ch, msg_form),
    al_list(
      al_sym("let"),
      al_list(
        al_list(
          al_sym("__rep"),
          al_list(
            al_sym("cdr"),
            al_list(al_sym("qos-cw-wait"), ch, al_sym("__ref"), int64_t{25}, int64_t{-1})
          )
        )
      ),
      al_list(
        al_sym("if"),
        sexp(al_sym("null"), al_sym("__rep")),
        default_,
        al_list(
          al_sym("match"),
          al_sym("__rep"),
          al_list(pat, expr),
          al_list(al_sym("_"), default_)
        )
      )
    )
  );
}

/// Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil).
// local
// effects: !actors
template <typename V = AlVal>
[[nodiscard]] std::pair<AlSym, std::optional<QosChanReply<V>>> qos_cw_drain(int64_t ref) {
  return qos_recv_chan(ref, int64_t{0}, al_cons(al_sym(":dead"), nullptr));
}

/// Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
/// liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
/// never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
/// :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
// local
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] std::pair<AlSym, std::optional<QosChanReply<V>>> qos_cw_wait(AlPid<QosChanCmd<V>> ch, int64_t ref, int64_t slice, int64_t deadline) {
  return qos_recv_chan(
    ref,
    qos_slice_wait(slice, deadline),
    [&]() -> AlVal {
      if ((deadline >= int64_t{0}) && (al_sys_time_ns() >= deadline)) {
        if (qos_alive_p(ch)) {
          return al_cons(al_sym(":timeout"), nullptr);
        } else {
          return qos_cw_drain(ref);
        }
      } else if (qos_alive_p(ch)) {
        return qos_cw_wait(ch, ref, qos_next_slice(slice), deadline);
      } else {
        return qos_cw_drain(ref);
      }
    }()
  );
}

/// Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one.
// local
// effects: !io
[[nodiscard]] int64_t qos_deadline(int64_t timeout_ms) {
  if (timeout_ms < int64_t{0}) {
    return int64_t{-1};
  } else {
    return al_fx_add(al_sys_time_ns(), al_fx_mul(qos_bounded_ms(timeout_ms), int64_t{1000000}));
  }
}

/// Send result carried by a reply, or QosClosed for anything else.
// local
template <typename V = AlVal>
[[nodiscard]] QosSendResult qos_sent_of(std::optional<QosChanReply<V>> rep) {
  if (al_is_null(rep)) {
    return QosClosed{};
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<QosRSent>(xar_m)) {
      const auto x = xar_v->res;
      return x;
    }
    return QosClosed{};
  }
}

/// Receive result carried by a reply, or QosRecvClosed for anything else.
// local
template <typename V = AlVal>
[[nodiscard]] QosRecvResult<V> qos_item_of(std::optional<QosChanReply<V>> rep) {
  if (al_is_null(rep)) {
    return QosRecvClosed<V>{};
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<QosRGot>(xar_m)) {
      const auto x = xar_v->val;
      return QosGot<V>{x};
    }
    if (const auto* xar_v = al_get_if<QosRItem>(xar_m)) {
      const auto x = xar_v->res;
      return x;
    }
    return QosRecvClosed<V>{};
  }
}

/// Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
/// first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
/// the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
/// timed-out value is never admitted behind the caller's back.
// local
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosSendResult qos_send_settle(AlPid<QosChanCmd<V>> ch, int64_t ref, std::optional<QosSendResult> got, bool acked) {
  const auto w = qos_cw_wait(ch, ref, int64_t{25}, int64_t{-1});
  const auto rep = al_tail(w);
  if ((!(al_eq(al_head(w), al_sym(":ok")))) || al_is_null(rep)) {
    if (al_is_null(got)) {
      return QosClosed{};
    } else {
      return (*got);
    }
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<QosRSent>(xar_m)) {
      const auto x = xar_v->res;
      if (acked) {
        return x;
      } else {
        return qos_send_settle(ch, ref, x, false);
      }
    }
    if (const auto* xar_v = al_get_if<QosRCancelAck>(xar_m)) {
      const auto canceled = xar_v->canceled;
      if (al_truthy(canceled)) {
        return QosTimedOut{};
      } else if (!al_is_null(got)) {
        return (*got);
      } else {
        return qos_send_settle(ch, ref, std::nullopt, true);
      }
    }
    return qos_send_settle(ch, ref, got, acked);
  }
}

/// Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
/// is returned, never silently consumed.
// local
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosRecvResult<V> qos_recv_settle(AlPid<QosChanCmd<V>> ch, int64_t ref, std::optional<QosRecvResult<V>> got, bool acked) {
  const auto w = qos_cw_wait(ch, ref, int64_t{25}, int64_t{-1});
  const auto rep = al_tail(w);
  if ((!(al_eq(al_head(w), al_sym(":ok")))) || al_is_null(rep)) {
    if (al_is_null(got)) {
      return QosRecvClosed<V>{};
    } else {
      return (*got);
    }
  } else {
    const auto xar_m = rep;
    if (const auto* xar_v = al_get_if<QosRGot>(xar_m)) {
      const auto x = xar_v->val;
      if (acked) {
        return QosGot<V>{x};
      } else {
        return qos_recv_settle(ch, ref, QosGot{x}, false);
      }
    }
    if (const auto* xar_v = al_get_if<QosRItem>(xar_m)) {
      const auto x = xar_v->res;
      if (acked) {
        return x;
      } else {
        return qos_recv_settle(ch, ref, x, false);
      }
    }
    if (const auto* xar_v = al_get_if<QosRCancelAck>(xar_m)) {
      const auto canceled = xar_v->canceled;
      if (al_truthy(canceled)) {
        return QosRecvTimedOut<V>{};
      } else if (!al_is_null(got)) {
        return (*got);
      } else {
        return qos_recv_settle(ch, ref, std::nullopt, true);
      }
    }
    return qos_recv_settle(ch, ref, got, acked);
  }
}

/// Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
/// QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
/// is closed or dead, or the broker is gone.
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] bool qos_chan_bind(AlPid<QosChanCmd<V>> ch) {
  return al_truthy(qos_chan_rpc(ch, QosBind{_x_ref, _x_me}, nullptr, QosRBind{_, al_truthy(ok)}, ok));
}

/// Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
/// QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosSendResult qos_try_send(AlPid<QosChanCmd<V>> ch, V x) {
  const AlPid<QosChanReply<V>> me = al_self();
  const auto ref_2 = qos_fresh_ref();
  (void)(al_send(ch, QosPut{ref_2, x, false, me}));
  return qos_sent_of(al_tail(qos_cw_wait(ch, ref_2, int64_t{25}, int64_t{-1})));
}

/// Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
/// falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
/// means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosSendResult qos_send_backpressure(AlPid<QosChanCmd<V>> ch, V x, int64_t timeout_ms) {
  const AlPid<QosChanReply<V>> me = al_self();
  const auto ref_2 = qos_fresh_ref();
  (void)(al_send(ch, QosPut{ref_2, x, true, me}));
  const auto w = qos_cw_wait(ch, ref_2, int64_t{25}, qos_deadline(timeout_ms));
  if (al_eq(al_head(w), al_sym(":timeout"))) {
    (void)(al_send(ch, QosPutCancel{ref_2, me}));
    return qos_send_settle(ch, ref_2, std::nullopt, false);
  } else {
    return qos_sent_of(al_tail(w));
  }
}

/// Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
/// timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
/// the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosRecvResult<V> qos_recv(AlPid<QosChanCmd<V>> ch, int64_t timeout_ms) {
  const AlPid<QosChanReply<V>> me = al_self();
  const auto ref_2 = qos_fresh_ref();
  (void)(al_send(ch, QosTake{ref_2, (!(timeout_ms == int64_t{0})), me}));
  const auto w = qos_cw_wait(
    ch,
    ref_2,
    int64_t{25},
    al_if((timeout_ms > int64_t{0}), [&]() { return qos_deadline(timeout_ms); }, [&]() { return int64_t{-1}; })
  );
  if (al_eq(al_head(w), al_sym(":timeout"))) {
    (void)(al_send(ch, QosTakeCancel{ref_2, me}));
    return qos_recv_settle(ch, ref_2, std::nullopt, false);
  } else {
    return qos_item_of(al_tail(w));
  }
}

/// Channel telemetry snapshot (an empty map when the broker is gone).
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] QosChanStats qos_chan_stats(AlPid<QosChanCmd<V>> ch) {
  return qos_chan_rpc(ch, QosCStats{_x_ref, _x_me}, AlMap{}, QosRStats{_, s}, s);
}

/// Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
/// fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
/// t once closed (including when the broker was already gone).
// effects: (!io !actors)
template <typename V = AlVal>
[[nodiscard]] bool qos_chan_close(AlPid<QosChanCmd<V>> ch) {
  const AlPid<QosChanReply<V>> me = al_self();
  const auto ref_2 = qos_fresh_ref();
  (void)(al_send(ch, QosCClose{ref_2, me}));
  (void)(qos_cw_wait(ch, ref_2, int64_t{25}, int64_t{-1}));
  return true;
}

}  // namespace acr_qos

