// [Alien pure view (cpp) | 130 fns, 23 structs | 79 effectful]
// effects: spawn=5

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
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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
template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {
  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;
  const auto k = static_cast<std::size_t>(i);
  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |
    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }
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

namespace acr_reload {

// export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

// namespace res = result  (import result)
// namespace sup = acr_supervisor  (import acr_supervisor)
// namespace otp = acr_otp  (import acr_otp)

/// Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact.
struct XaoInfo {
  AlSym format;
  std::string obj_id;
  AlSym arch;
  int64_t flags;
  int64_t text_len;
  int64_t gdata_len;
  int64_t cdata_len;
  std::string sha256_hex;
  int64_t byte_len;
};

[[nodiscard]] inline XaoInfo make_xaoinfo(AlSym format, std::string obj_id, AlSym arch, int64_t flags, int64_t text_len, int64_t gdata_len, int64_t cdata_len, std::string sha256_hex, int64_t byte_len) {
  return XaoInfo{std::move(format), std::move(obj_id), std::move(arch), std::move(flags), std::move(text_len), std::move(gdata_len), std::move(cdata_len), std::move(sha256_hex), std::move(byte_len)};
}

/// Keep section lengths and definition/relocation bounds for final cross-checks.
struct Xao1Bound {
  std::string section;
  int64_t offset;
  int64_t width;
  std::optional<AlSym> arch;
  std::optional<std::string> reference;
};

[[nodiscard]] inline Xao1Bound make_xao1bound(std::string section, int64_t offset, int64_t width, std::optional<AlSym> arch, std::optional<std::string> reference) {
  return Xao1Bound{std::move(section), std::move(offset), std::move(width), std::move(arch), std::move(reference)};
}

/// Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
/// The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
/// invokes them through statically checked calls instead of dynamic dispatch.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct VersionSpecE {
  AlSym version;
  std::function<std::pair<S, R>(S, Q)> handle_call;
  std::function<S(S, K)> handle_cast;
  std::function<res::Result<S, std::string>(AlSym, S, X)> code_change;
  std::optional<std::function<S(AlSym, AlSym, S)>> rollback_fn;
  std::optional<std::function<res::Result<bool, std::string>(S)>> health_check;
  std::unordered_map<AlSym, std::string> metadata;
  std::optional<XaoInfo> xao_info;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline VersionSpecE<S, Q, R, K, X> make_versionspece(AlSym version, std::function<std::pair<S, R>(S, Q)> handle_call, std::function<S(S, K)> handle_cast, std::function<res::Result<S, std::string>(AlSym, S, X)> code_change, std::optional<std::function<S(AlSym, AlSym, S)>> rollback_fn, std::optional<std::function<res::Result<bool, std::string>(S)>> health_check, std::unordered_map<AlSym, std::string> metadata, std::optional<XaoInfo> xao_info) {
  return VersionSpecE<S, Q, R, K, X>{std::move(version), std::move(handle_call), std::move(handle_cast), std::move(code_change), std::move(rollback_fn), std::move(health_check), std::move(metadata), std::move(xao_info)};
}

/// Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
/// only this instantiation pays for dynamic invocation.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using VersionSpec = VersionSpecE<S, Q, R, K, X>;

/// Structured audit record capturing every registry and lifecycle reload transition.
struct ReloadAuditEntry {
  int64_t seq;
  int64_t timestamp_ns;
  AlSym action;
  std::optional<AlSym> from_vsn;
  AlSym to_vsn;
  AlSym outcome;
  std::string detail;
};

[[nodiscard]] inline ReloadAuditEntry make_reloadauditentry(int64_t seq, int64_t timestamp_ns, AlSym action, std::optional<AlSym> from_vsn, AlSym to_vsn, AlSym outcome, std::string detail) {
  return ReloadAuditEntry{std::move(seq), std::move(timestamp_ns), std::move(action), std::move(from_vsn), std::move(to_vsn), std::move(outcome), std::move(detail)};
}

/// Point-in-time status snapshot returned by reload-status.
struct ReloadStatus {
  AlSym version;
  bool suspended;
  int64_t queued_count;
  int64_t upgrade_count;
  int64_t downgrade_count;
  int64_t rollback_count;
  bool canary_active;
  std::string last_error;
  int64_t shadow_divergences;
};

[[nodiscard]] inline ReloadStatus make_reloadstatus(AlSym version, bool suspended, int64_t queued_count, int64_t upgrade_count, int64_t downgrade_count, int64_t rollback_count, bool canary_active, std::string last_error, int64_t shadow_divergences) {
  return ReloadStatus{std::move(version), std::move(suspended), std::move(queued_count), std::move(upgrade_count), std::move(downgrade_count), std::move(rollback_count), std::move(canary_active), std::move(last_error), std::move(shadow_divergences)};
}

/// Per-worker result in input order, including unconfirmed status/restore/resume.
struct FleetWorkerOutcome {
  std::optional<AlSym> version;
  AlSym upgrade;
  AlSym rollback;
  AlSym resume;
  std::string error;
};

[[nodiscard]] inline FleetWorkerOutcome make_fleetworkeroutcome(std::optional<AlSym> version, AlSym upgrade, AlSym rollback, AlSym resume, std::string error) {
  return FleetWorkerOutcome{std::move(version), std::move(upgrade), std::move(rollback), std::move(resume), std::move(error)};
}

/// Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout.
struct FleetUpgradeReport {
  AlSym strategy;
  AlSym target_vsn;
  int64_t upgraded_count;
  int64_t rolled_back_count;
  bool committed;
  bool completed;
  std::string error;
  std::vector<FleetWorkerOutcome> workers;
};

[[nodiscard]] inline FleetUpgradeReport make_fleetupgradereport(AlSym strategy, AlSym target_vsn, int64_t upgraded_count, int64_t rolled_back_count, bool committed, bool completed, std::string error, std::vector<FleetWorkerOutcome> workers) {
  return FleetUpgradeReport{std::move(strategy), std::move(target_vsn), std::move(upgraded_count), std::move(rolled_back_count), std::move(committed), std::move(completed), std::move(error), std::move(workers)};
}

/// Correlated replies use a one-shot inbox for each public operation.
template <typename R = AlVal>
struct SrvCallReply;
template <typename R = AlVal>
struct SrvCallFailed;
template <typename R = AlVal>
struct SrvUpgradeReply;
template <typename R = AlVal>
struct SrvBoolReply;
template <typename R = AlVal>
struct SrvStatusReply;
template <typename R = AlVal>
struct SrvRestored;
template <typename R = AlVal>
struct SrvStopped;
template <typename R = AlVal>
struct SrvRpcDone;
template <typename R = AlVal>
using ReloadSrvReply = std::variant<SrvCallReply<R>, SrvCallFailed<R>, SrvUpgradeReply<R>, SrvBoolReply<R>, SrvStatusReply<R>, SrvRestored<R>, SrvStopped<R>, SrvRpcDone<R>>;

template <typename R>
struct SrvCallReply {
  int64_t ref;
  R val;
};

template <typename R>
struct SrvCallFailed {
  int64_t ref;
  std::string reason;
};

template <typename R>
struct SrvUpgradeReply {
  int64_t ref;
  res::Result<AlSym, std::string> res;
};

template <typename R>
struct SrvBoolReply {
  int64_t ref;
  bool ok;
};

template <typename R>
struct SrvStatusReply {
  int64_t ref;
  ReloadStatus status;
};

template <typename R>
struct SrvRestored {
  int64_t ref;
  AlSym outcome;
};

template <typename R>
struct SrvStopped {
  int64_t ref;
};

template <typename R>
struct SrvRpcDone {
  AlPid<AlSym> proxy;
  std::optional<AlBox<ReloadSrvReply<R>>> reply;
};

/// A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
/// only by the server itself, when an operation could not be forwarded and no user code ran.
template <typename S = AlVal, typename R = AlVal>
struct WorkCall {
  S state;
  R reply;
};

template <typename S = AlVal, typename R = AlVal>
struct WorkState {
  S state;
};

template <typename S = AlVal, typename R = AlVal>
struct WorkHealth {};

template <typename S = AlVal, typename R = AlVal>
struct WorkRefused {
  std::string reason;
};

template <typename S = AlVal, typename R = AlVal>
using WorkValue = std::variant<WorkCall<S, R>, WorkState<S, R>, WorkHealth<S, R>, WorkRefused<S, R>>;

/// Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvCall {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  Q req;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvCast {
  K msg;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvUpgrade {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  AlSym target_vsn;
  X extra;
  int64_t deadline;
  int64_t canary_ms;
  std::optional<AlPid<AlSym>> owner;
  bool downgrade;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvSuspend {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  int64_t deadline;
  int64_t lease;
  std::optional<AlPid<AlSym>> owner;
  bool hold;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvResume {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  std::optional<AlPid<AlSym>> owner;
  bool commit;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvRestoreSnapshot {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  AlPid<AlSym> owner;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvGetStatus {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvGetFleetStatus {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  AlPid<AlSym> owner;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvStop {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvDrain {};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvWorkStarted {
  int64_t ref;
  AlPid<AlSym> worker;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvWorkDone {
  int64_t ref;
  res::Result<WorkValue<S, R>, std::string> outcome;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ReloadSrvMsg = std::variant<SrvCall<S, Q, R, K, X>, SrvCast<S, Q, R, K, X>, SrvUpgrade<S, Q, R, K, X>, SrvSuspend<S, Q, R, K, X>, SrvResume<S, Q, R, K, X>, SrvRestoreSnapshot<S, Q, R, K, X>, SrvGetStatus<S, Q, R, K, X>, SrvGetFleetStatus<S, Q, R, K, X>, SrvStop<S, Q, R, K, X>, SrvDrain<S, Q, R, K, X>, SrvWorkStarted<S, Q, R, K, X>, SrvWorkDone<S, Q, R, K, X>>;

/// Typed address for servers carrying the same behavior schema.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ReloadSrvPid = AlPid<ReloadSrvMsg<S, Q, R, K, X>>;

/// Serializable behavior invocation, executed only inside an isolated worker.
template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
struct DoCall {
  S state;
  Q req;
};

template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
struct DoCast {
  S state;
  K msg;
};

template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
struct DoChange {
  AlSym old_vsn;
  S state;
  X extra;
};

template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
struct DoHealth {
  S state;
};

template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
struct DoRollback {
  AlSym failed_vsn;
  AlSym old_vsn;
  S live_state;
};

template <typename S = AlVal, typename Q = AlVal, typename K = AlVal, typename X = AlVal>
using WorkOp = std::variant<DoCall<S, Q, K, X>, DoCast<S, Q, K, X>, DoChange<S, Q, K, X>, DoHealth<S, Q, K, X>, DoRollback<S, Q, K, X>>;

/// A module actor owns the closures but never executes application code itself.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct ModWork {
  int64_t ref;
  ReloadSrvPid<S, Q, R, K, X> reply_to;
  int64_t deadline;
  WorkOp<S, Q, K, X> op;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct ModStop {};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ModActorMsg = std::variant<ModWork<S, Q, R, K, X>, ModStop<S, Q, R, K, X>>;

/// Typed address for the dispatch-only module actor.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ModActorPid = AlPid<ModActorMsg<S, Q, R, K, X>>;

/// Serializable registry entry referencing a stable behavior module actor.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegModEntry {
  AlSym version;
  ModActorPid<S, Q, R, K, X> mod_pid;
  std::unordered_map<AlSym, std::string> metadata;
  std::optional<XaoInfo> xao_info;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline RegModEntry<S, Q, R, K, X> make_regmodentry(AlSym version, ModActorPid<S, Q, R, K, X> mod_pid, std::unordered_map<AlSym, std::string> metadata, std::optional<XaoInfo> xao_info) {
  return RegModEntry<S, Q, R, K, X>{std::move(version), std::move(mod_pid), std::move(metadata), std::move(xao_info)};
}

/// Startup handshake from a newly spawned module actor after trap-exit is armed.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct ModReadyAck {
  ModActorPid<S, Q, R, K, X> who;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ModActorReady = std::variant<ModReadyAck<S, Q, R, K, X>>;

/// Synchronous request protocol for the versioned code registry GenServer.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegRegister {
  RegModEntry<S, Q, R, K, X> entry;
  AlSym action;
  std::string detail;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegGetEntry {
  AlSym vsn;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegSetCurrent {
  AlSym vsn;
  int64_t deadline;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegCommitFleet {
  AlPid<AlSym> owner;
  AlSym vsn;
  int64_t deadline;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegFleetCommitted {
  AlPid<AlSym> owner;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegForgetFleet {
  AlPid<AlSym> owner;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegGetCurrent {};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegRecordAudit {
  AlSym action;
  std::optional<AlSym> from_vsn;
  AlSym to_vsn;
  AlSym outcome;
  std::string detail;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegGetHistory {};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegShutdownMods {};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ReloadRegReq = std::variant<RegRegister<S, Q, R, K, X>, RegGetEntry<S, Q, R, K, X>, RegSetCurrent<S, Q, R, K, X>, RegCommitFleet<S, Q, R, K, X>, RegFleetCommitted<S, Q, R, K, X>, RegForgetFleet<S, Q, R, K, X>, RegGetCurrent<S, Q, R, K, X>, RegRecordAudit<S, Q, R, K, X>, RegGetHistory<S, Q, R, K, X>, RegShutdownMods<S, Q, R, K, X>>;

/// Synchronous reply protocol returned by the versioned code registry GenServer.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegOk {
  AlSym vsn;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegErr {
  std::string reason;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegEntry {
  std::optional<RegModEntry<S, Q, R, K, X>> entry;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegCurrent {
  std::optional<AlSym> vsn;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegHistory {
  std::vector<ReloadAuditEntry> entries;
};

template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ReloadRegResp = std::variant<RegOk<S, Q, R, K, X>, RegErr<S, Q, R, K, X>, RegEntry<S, Q, R, K, X>, RegCurrent<S, Q, R, K, X>, RegHistory<S, Q, R, K, X>>;

/// Typed pid alias for a versioned code registry actor.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
using ReloadRegPid = AlPid<otp::Genmsg<ReloadRegReq<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>, ReloadRegReq<S, Q, R, K, X>>>;

/// Internal state maintained by the versioned code registry GenServer.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RegState {
  std::unordered_map<AlSym, RegModEntry<S, Q, R, K, X>> entries;
  std::optional<AlSym> current;
  std::vector<ReloadAuditEntry> history_rev;
  int64_t next_seq;
  std::vector<AlPid<AlSym>> committed;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline RegState<S, Q, R, K, X> make_regstate(std::unordered_map<AlSym, RegModEntry<S, Q, R, K, X>> entries, std::optional<AlSym> current, std::vector<ReloadAuditEntry> history_rev, int64_t next_seq, std::vector<AlPid<AlSym>> committed) {
  return RegState<S, Q, R, K, X>{std::move(entries), std::move(current), std::move(history_rev), std::move(next_seq), std::move(committed)};
}

/// Buffered business traffic is separate from control messages, with a fixed capacity.
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct PendCall {
  int64_t ref;
  AlPid<ReloadSrvReply<R>> from;
  Q req;
};

template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct PendCast {
  K msg;
};

template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
using ReloadPending = std::variant<PendCall<Q, R, K>, PendCast<Q, R, K>>;

/// Two-list FIFO keeps takes and pushes amortized constant time.
template <typename Q = AlVal, typename R = AlVal, typename K = AlVal>
struct ReloadQueue {
  std::vector<ReloadPending<Q, R, K>> front;
  std::vector<ReloadPending<Q, R, K>> back;
  int64_t count;
};

template <typename Q, typename R, typename K>
[[nodiscard]] inline ReloadQueue<Q, R, K> make_reloadqueue(std::vector<ReloadPending<Q, R, K>> front, std::vector<ReloadPending<Q, R, K>> back, int64_t count) {
  return ReloadQueue<Q, R, K>{std::move(front), std::move(back), std::move(count)};
}

/// Keep the exact old behavior and state plus a continuously replayed old-schema state.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct RollbackSnap {
  RegModEntry<S, Q, R, K, X> old_entry;
  S old_state;
  S replayed_state;
  int64_t canary_deadline;
  bool restored;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline RollbackSnap<S, Q, R, K, X> make_rollbacksnap(RegModEntry<S, Q, R, K, X> old_entry, S old_state, S replayed_state, int64_t canary_deadline, bool restored) {
  return RollbackSnap<S, Q, R, K, X>{std::move(old_entry), std::move(old_state), std::move(replayed_state), std::move(canary_deadline), std::move(restored)};
}

/// Reserve a server for a coordinator and release it automatically when its lease expires.
struct Lease {
  std::optional<AlPid<AlSym>> owner;
  int64_t deadline;
  bool hold;
};

[[nodiscard]] inline Lease make_lease(std::optional<AlPid<AlSym>> owner, int64_t deadline, bool hold) {
  return Lease{std::move(owner), std::move(deadline), std::move(hold)};
}

/// Complete server state; the receive loop serializes all changes to these fields.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct SrvState {
  ReloadRegPid<S, Q, R, K, X> reg;
  RegModEntry<S, Q, R, K, X> entry;
  S app;
  std::optional<Lease> lease;
  ReloadQueue<Q, R, K> queue;
  std::optional<RollbackSnap<S, Q, R, K, X>> snap;
  int64_t ups;
  int64_t downs;
  int64_t rollbacks;
  std::string last_error;
  int64_t divergences;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline SrvState<S, Q, R, K, X> make_srvstate(ReloadRegPid<S, Q, R, K, X> reg, RegModEntry<S, Q, R, K, X> entry, S app, std::optional<Lease> lease, ReloadQueue<Q, R, K> queue, std::optional<RollbackSnap<S, Q, R, K, X>> snap, int64_t ups, int64_t downs, int64_t rollbacks, std::string last_error, int64_t divergences) {
  return SrvState<S, Q, R, K, X>{std::move(reg), std::move(entry), std::move(app), std::move(lease), std::move(queue), std::move(snap), std::move(ups), std::move(downs), std::move(rollbacks), std::move(last_error), std::move(divergences)};
}

/// Pair each worker with its rollout state, preserving input order in the final report.
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
struct FleetItem {
  ReloadSrvPid<S, Q, R, K, X> worker;
  bool reserved;
  AlSym upgrade;
  std::string error;
};

template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] inline FleetItem<S, Q, R, K, X> make_fleetitem(ReloadSrvPid<S, Q, R, K, X> worker, bool reserved, AlSym upgrade, std::string error) {
  return FleetItem<S, Q, R, K, X>{std::move(worker), std::move(reserved), std::move(upgrade), std::move(error)};
}

struct XaoInfo;
struct Xao1Bound;
template <typename S, typename Q, typename R, typename K, typename X>
struct VersionSpecE;
struct ReloadAuditEntry;
struct ReloadStatus;
struct FleetWorkerOutcome;
struct FleetUpgradeReport;
template <typename S, typename Q, typename R, typename K, typename X>
struct RegModEntry;
template <typename S, typename Q, typename R, typename K, typename X>
struct RegState;
template <typename Q, typename R, typename K>
struct ReloadQueue;
template <typename S, typename Q, typename R, typename K, typename X>
struct RollbackSnap;
struct Lease;
template <typename S, typename Q, typename R, typename K, typename X>
struct SrvState;
template <typename S, typename Q, typename R, typename K, typename X>
struct FleetItem;
[[nodiscard]] int64_t acr_monotonic_ns();
[[nodiscard]] std::vector<AlPid<AlSym>> forget_fleet(std::vector<AlPid<AlSym>> xs, AlPid<AlSym> owner, std::vector<AlPid<AlSym>> rev);
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>> reg_publish(RegState<S, Q, R, K, X> st, AlSym vsn, int64_t deadline, std::vector<AlPid<AlSym>> owners);
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<AlSym> reload_current_version(ReloadRegPid<S, Q, R, K, X> reg);
template <typename M = AlVal>
[[nodiscard]] bool srv_send(AlPid<M> p, M msg);
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] RollbackSnap<S, Q, R, K, X> srv_replayed(RollbackSnap<S, Q, R, K, X> snap, S replayed);
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_reject(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item, std::string reason);
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_accept(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item, WorkValue<S, R> value, std::optional<RollbackSnap<S, Q, R, K, X>> snap);

/// Convert a 0..15 nibble integer to its lowercase ASCII hex character code.
// local
[[nodiscard]] int64_t hex_nibble(int64_t n) {
  if (n < int64_t{10}) {
    return al_fx_add(int64_t{48}, n);
  } else {
    return al_fx_add(int64_t{87}, n);
  }
}

/// Tail-recursively encode a binary byte string into lowercase hexadecimal.
// local
[[nodiscard]] std::string bytes_to_hex_loop(std::string raw, int64_t pos, int64_t n, std::vector<std::string> acc) {
  if (pos >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto b = al_at(raw, pos);
    const auto hi = al_bytes_byte(hex_nibble(al_shr(b, int64_t{4})));
    const auto lo = al_bytes_byte(hex_nibble((b & int64_t{15})));
    return bytes_to_hex_loop(raw, al_fx_add(pos, int64_t{1}), n, al_cons(lo, al_cons(hi, acc)));
  }
}

/// Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string.
[[nodiscard]] std::string reload_sha256_hex(std::string raw) {
  const auto digest = al_sha256(raw);
  return bytes_to_hex_loop(digest, int64_t{0}, al_len(digest), {});
}

/// Return true when section length v is non-negative and within the 256 MiB XAO cap.
// local
[[nodiscard]] bool xao_sec_len_ok(int64_t v) {
  return ((v >= int64_t{0}) && (v <= int64_t{268435456}));
}

/// Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error.
// local
[[nodiscard]] int64_t xao_btbl_field_end(std::string bin, int64_t pos, int64_t n, int64_t clen, int64_t need) {
  const auto p1 = al_fx_add(pos, int64_t{4});
  if (p1 > n) {
    return int64_t{-1};
  } else {
    const auto off = al_bytes_u32_at(bin, pos);
    if (off == int64_t{4294967295LL}) {
      const auto p2 = al_fx_add(p1, int64_t{4});
      if (p2 > n) {
        return int64_t{-1};
      } else {
        const auto end = al_fx_add(p2, al_bytes_u32_at(bin, p1));
        if (end <= n) {
          return end;
        } else {
          return int64_t{-1};
        }
      }
    } else if (al_fx_add(off, need) <= clen) {
      return p1;
    } else {
      return int64_t{-1};
    }
  }
}

/// Validate packed XAO7 BTBL framing and .cdata offset bounds without raising.
// local
[[nodiscard]] bool xao_validate_btbl(std::string bin, int64_t pos, int64_t n, int64_t clen) {
  if (pos == n) {
    return true;
  } else if (al_fx_add(pos, int64_t{8}) > n) {
    return false;
  } else {
    const auto clo = al_bytes_u32_at(bin, pos);
    const auto name = al_bytes_u32_at(bin, al_fx_add(pos, int64_t{4}));
    if ((!(clo == int64_t{4294967295LL})) && (!(name == int64_t{4294967295LL}))) {
      return ((al_fx_add(clo, int64_t{16}) <= clen) &&
        (name < clen) &&
        xao_validate_btbl(bin, al_fx_add(pos, int64_t{8}), n, clen));
    } else {
      const auto p1 = xao_btbl_field_end(bin, pos, n, clen, int64_t{16});
      if (p1 < int64_t{0}) {
        return false;
      } else {
        const auto p2 = xao_btbl_field_end(bin, p1, n, clen, int64_t{1});
        return ((p2 >= int64_t{0}) && xao_validate_btbl(bin, p2, n, clen));
      }
    }
  }
}

/// Check that a CAP_CHECKED capability bitmask uses only defined capability bits.
// local
[[nodiscard]] bool xao_cchk_mask_ok(int64_t v) {
  return ((v >= int64_t{0}) &&
    (v <= int64_t{131071}) &&
    ((v & int64_t{66559}) == v) &&
    (((v & int64_t{65536}) == int64_t{0}) || ((v & int64_t{1023}) > int64_t{0})));
}

/// Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks.
// local
[[nodiscard]] bool xao_validate_cchk(std::string bin, int64_t pos, int64_t end) {
  if (pos >= end) {
    return (pos == end);
  } else if (al_fx_add(pos, int64_t{4}) > end) {
    return false;
  } else {
    const auto slen = al_bytes_u32_at(bin, pos);
    if ((slen > int64_t{268435456}) || (slen > al_fx_sub(end, al_fx_add(pos, int64_t{4})))) {
      return false;
    } else {
      const auto vpos = al_fx_add(al_fx_add(pos, int64_t{4}), slen);
      const auto npos = al_fx_add(vpos, int64_t{8});
      if (npos > end) {
        return false;
      } else {
        return ((al_bytes_u32_at(bin, al_fx_add(vpos, int64_t{4})) == int64_t{0}) &&
          xao_cchk_mask_ok(al_bytes_u32_at(bin, vpos)) &&
          xao_validate_cchk(bin, npos, end));
      }
    }
  }
}

/// Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap.
// local
[[nodiscard]] int64_t xao7_sum_sections(std::string raw, int64_t idx, int64_t acc) {
  if (idx >= int64_t{20}) {
    return acc;
  } else {
    const auto v = al_bytes_u32_at(raw, al_fx_add(int64_t{8}, al_fx_mul(idx, int64_t{4})));
    if (!xao_sec_len_ok(v)) {
      return int64_t{-1};
    } else {
      return xao7_sum_sections(raw, al_fx_add(idx, int64_t{1}), al_fx_add(acc, v));
    }
  }
}

/// Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
/// [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
// local
[[nodiscard]] bool xao7_defs_ok(std::string bin, int64_t pos, int64_t end, int64_t sec_len, bool data) {
  if (pos == end) {
    return true;
  } else if (al_fx_add(pos, int64_t{8}) > end) {
    return false;
  } else {
    const auto off = al_bytes_u32_at(bin, pos);
    const auto slen = al_bytes_u32_at(bin, al_fx_add(pos, int64_t{4}));
    return ((off <= sec_len) &&
      (off < int64_t{536870912}) &&
      (!(data && (sec_len == int64_t{0}))) &&
      (slen <= al_fx_sub(end, al_fx_add(pos, int64_t{8}))) &&
      xao7_defs_ok(bin, al_fx_add(al_fx_add(pos, int64_t{8}), slen), end, sec_len, data));
  }
}

/// Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1.
// local
[[nodiscard]] int64_t xao7_syms_count(std::string bin, int64_t pos, int64_t end, int64_t n) {
  if (pos == end) {
    return n;
  } else if (al_fx_add(pos, int64_t{4}) > end) {
    return int64_t{-1};
  } else {
    const auto slen = al_bytes_u32_at(bin, pos);
    if (slen > al_fx_sub(end, al_fx_add(pos, int64_t{4}))) {
      return int64_t{-1};
    } else {
      return xao7_syms_count(
        bin,
        al_fx_add(al_fx_add(pos, int64_t{4}), slen),
        end,
        al_fx_add(n, int64_t{1})
      );
    }
  }
}

/// A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
/// offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
// local
[[nodiscard]] bool xao7_target_ok(int64_t target, int64_t nsyms, std::vector<int64_t> lens) {
  if ((target & int64_t{2147483648LL}) == int64_t{0}) {
    return (target < nsyms);
  } else {
    return ((target & int64_t{536870911}) <= al_at(lens, (al_shr(target, int64_t{29}) & int64_t{3})));
  }
}

/// Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
/// 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
// local
[[nodiscard]] bool xao7_rels_ok(std::string bin, int64_t pos, int64_t end, int64_t sec_len, int64_t mode, int64_t nsyms, std::vector<int64_t> lens) {
  if (pos >= end) {
    return (pos == end);
  } else {
    const auto site = al_bytes_u32_at(bin, pos);
    const auto a64 = (mode == int64_t{2});
    const auto kind = al_if(al_truthy(a64), [&]() { return al_shr(site, int64_t{29}); }, [&]() { return int64_t{0}; });
    const auto off = al_if(al_truthy(a64), [&]() { return (site & int64_t{536870911}); }, [&]() { return site; });
    const auto need = (((mode == int64_t{0}) || (kind == int64_t{3})) ? int64_t{8} : int64_t{4});
    return ((kind <= int64_t{3}) &&
      ((!al_truthy(a64)) || (kind == int64_t{3}) || ((off & int64_t{3}) == int64_t{0})) &&
      (al_fx_add(off, need) <= sec_len) &&
      xao7_target_ok(al_bytes_u32_at(bin, al_fx_add(pos, int64_t{4})), nsyms, lens) &&
      xao7_rels_ok(bin, al_fx_add(pos, int64_t{8}), end, sec_len, mode, nsyms, lens));
  }
}

/// Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
/// (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
// local
[[nodiscard]] bool xao7_exports_ok(std::string bin, int64_t pos, int64_t end, int64_t clen) {
  if (pos == end) {
    return true;
  } else if (al_fx_add(pos, int64_t{4}) > end) {
    return false;
  } else {
    const auto slen = al_bytes_u32_at(bin, pos);
    if (slen > al_fx_sub(end, al_fx_add(pos, int64_t{4}))) {
      return false;
    } else {
      const auto p1 = xao_btbl_field_end(
        bin,
        al_fx_add(al_fx_add(pos, int64_t{4}), slen),
        end,
        clen,
        int64_t{16}
      );
      const auto p2 = al_if((p1 < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xao_btbl_field_end(bin, p1, end, clen, int64_t{8}); });
      return ((p2 >= int64_t{0}) &&
        (al_fx_add(p2, int64_t{4}) <= end) &&
        xao7_exports_ok(bin, al_fx_add(p2, int64_t{4}), end, clen));
    }
  }
}

/// Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end).
// local
[[nodiscard]] bool xao7_u64map_ok(std::string bin, int64_t pos, int64_t end) {
  if (pos == end) {
    return true;
  } else if (al_fx_add(pos, int64_t{12}) > end) {
    return false;
  } else {
    const auto slen = al_bytes_u32_at(bin, pos);
    return ((slen <= al_fx_sub(end, al_fx_add(pos, int64_t{12}))) &&
      xao7_u64map_ok(bin, al_fx_add(al_fx_add(pos, int64_t{12}), slen), end));
  }
}

/// Validate the internal framing the linker parses after decoding: definition tables, relocation
/// tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
// local
[[nodiscard]] bool xao7_tables_ok(std::string raw, std::vector<int64_t> pos, std::vector<int64_t> lens, bool is_a64) {
  const auto nsyms = xao7_syms_count(raw, al_at_c<12>(pos), al_at_c<13>(pos), int64_t{0});
  return (xao7_defs_ok(raw, al_at_c<6>(pos), al_at_c<7>(pos), al_at_c<0>(lens), false) &&
    xao7_defs_ok(raw, al_at_c<7>(pos), al_at_c<8>(pos), al_at_c<1>(lens), true) &&
    xao7_defs_ok(raw, al_at_c<8>(pos), al_at_c<9>(pos), al_at_c<2>(lens), true) &&
    xao7_defs_ok(raw, al_at_c<9>(pos), al_at_c<10>(pos), al_at_c<3>(lens), true) &&
    xao7_defs_ok(raw, al_at_c<14>(pos), al_at_c<15>(pos), al_at_c<3>(lens), true) &&
    (nsyms >= int64_t{0}) &&
    xao7_rels_ok(
      raw,
      al_at_c<10>(pos),
      al_at_c<11>(pos),
      al_at_c<0>(lens),
      (is_a64 ? int64_t{2} : int64_t{1}),
      nsyms,
      lens
    ) &&
    xao7_rels_ok(
      raw,
      al_at_c<11>(pos),
      al_at_c<12>(pos),
      al_at_c<3>(lens),
      int64_t{0},
      nsyms,
      lens
    ) &&
    xao7_exports_ok(raw, al_at_c<13>(pos), al_at_c<14>(pos), al_at_c<3>(lens)) &&
    xao7_u64map_ok(raw, al_at_c<15>(pos), al_at_c<16>(pos)) &&
    xao7_u64map_ok(raw, al_at_c<16>(pos), al_at_c<17>(pos)) &&
    xao7_u64map_ok(raw, al_at_c<17>(pos), al_at_c<18>(pos)));
}

/// Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths.
// local
[[nodiscard]] std::vector<int64_t> xao7_positions(std::string raw, int64_t idx, int64_t p, std::vector<int64_t> acc) {
  if (idx > int64_t{20}) {
    return al_i64_vec_from_list(al_reverse(acc));
  } else {
    return xao7_positions(
      raw,
      al_fx_add(idx, int64_t{1}),
      al_if((idx < int64_t{20}), [&]() { return al_fx_add(p, al_bytes_u32_at(raw, al_fx_add(int64_t{8}, al_fx_mul(idx, int64_t{4})))); }, [&]() { return p; }),
      al_cons(p, acc)
    );
  }
}

/// Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules.
// local
[[nodiscard]] res::Result<XaoInfo, std::string> validate_xao7_bytes(std::string raw, std::string actual_sha, std::optional<AlSym> expected_arch) {
  const auto n = al_len(raw);
  if (n < int64_t{92}) {
    return res::err("xao7: truncated header (< 92 bytes)");
  } else {
    const auto flags = al_bytes_u32_at(raw, int64_t{4});
    const auto is_a64 = (!((flags & int64_t{16}) == int64_t{0}));
    const auto arch = (al_truthy(is_a64) ? al_sym("aarch64") : al_sym("x86-64"));
    const auto sec_sum = xao7_sum_sections(raw, int64_t{0}, int64_t{0});
    if (!((flags & int64_t{-32}) == int64_t{0})) {
      return res::err("xao7: reserved header flag bits set");
    } else if (sec_sum < int64_t{0}) {
      return res::err("xao7: section length exceeds 256 MiB cap");
    } else if (!(al_fx_add(int64_t{92}, sec_sum) == n)) {
      return res::err("xao7: payload length mismatch or truncated");
    } else {
      const auto l_id = al_bytes_u32_at(raw, int64_t{8});
      const auto l_in = al_bytes_u32_at(raw, int64_t{12});
      const auto l_tb = al_bytes_u32_at(raw, int64_t{16});
      const auto l_gb = al_bytes_u32_at(raw, int64_t{20});
      const auto l_mb = al_bytes_u32_at(raw, int64_t{24});
      const auto l_cb = al_bytes_u32_at(raw, int64_t{28});
      const auto l_tr = al_bytes_u32_at(raw, int64_t{48});
      const auto l_cr = al_bytes_u32_at(raw, int64_t{52});
      const auto ute_raw = al_bytes_u32_at(raw, int64_t{88});
      const auto has_ute = (!(ute_raw == int64_t{4294967295LL}));
      const auto pos = xao7_positions(raw, int64_t{0}, int64_t{92}, {});
      const auto p_cc = al_at_c<18>(pos);
      const auto p_bt = al_at_c<19>(pos);
      if (l_id == int64_t{0}) {
        return res::err("xao7: empty obj_id");
      } else if (!(al_eq(((flags & int64_t{2}) == int64_t{0}), (l_in == int64_t{0})))) {
        return res::err("xao7: init flag does not match init_sym length");
      } else if (al_truthy(is_a64) && (!((l_tb & int64_t{3}) == int64_t{0}))) {
        return res::err("xao7: AArch64 .text length is not 4-byte aligned");
      } else if ((!((l_tr & int64_t{7}) == int64_t{0})) || (!((l_cr & int64_t{7}) == int64_t{0}))) {
        return res::err("xao7: relocation table length not a multiple of 8");
      } else if (al_truthy(has_ute) &&
        ((ute_raw < int64_t{0}) ||
          (ute_raw > l_tb) ||
          (al_truthy(is_a64) && (!((ute_raw & int64_t{3}) == int64_t{0}))))) {
        return res::err("xao7: invalid user_text_end");
      } else if (!(xao_validate_cchk(raw, p_cc, p_bt))) {
        return res::err("xao7: malformed cchk capability section");
      } else if (!(xao_validate_btbl(raw, p_bt, n, l_cb))) {
        return res::err("xao7: malformed btbl section");
      } else if (!(xao7_tables_ok(
        raw,
        pos,
        al_i64_vec_from_list(al_list(l_tb, l_gb, l_mb, l_cb)),
        al_truthy(is_a64)
      ))) {
        return res::err("xao7: malformed definition, relocation, symbol, export or table section");
      } else if ((!al_is_null(expected_arch)) && (!(al_eq(arch, expected_arch)))) {
        return res::err(al_cat("xao7: arch mismatch (got ", al_str(arch), ", expected ", al_str(expected_arch), ")"));
      } else {
        return res::ok(
          make_xaoinfo(
            al_sym("xao7"),
            al_sub(raw, int64_t{92}, al_fx_add(int64_t{92}, l_id)),
            arch,
            flags,
            l_tb,
            l_gb,
            l_cb,
            actual_sha,
            n
          )
        );
      }
    }
  }
}

/// Return true when every character in s[pos..end) is an ASCII hexadecimal digit.
// local
[[nodiscard]] bool hex_chars_ok(std::string s, int64_t pos, int64_t end) {
  if (pos >= end) {
    return true;
  } else {
    const auto c = al_at(s, pos);
    if (((c >= int64_t{48}) && (c <= int64_t{57})) ||
      ((c >= int64_t{97}) && (c <= int64_t{102})) ||
      ((c >= int64_t{65}) && (c <= int64_t{70}))) {
      return hex_chars_ok(s, al_fx_add(pos, int64_t{1}), end);
    } else {
      return false;
    }
  }
}

/// Parse a decimal bounded by cap, checking each digit before multiplying.
// local
[[nodiscard]] int64_t parse_nonneg_dec(std::string s, int64_t pos, int64_t acc, int64_t cap) {
  if (pos == al_len(s)) {
    return acc;
  } else {
    const auto d = al_fx_sub(al_at(s, pos), int64_t{48});
    if ((d < int64_t{0}) ||
      (d > int64_t{9}) ||
      (d > cap) ||
      (acc > al_div(al_fx_sub(cap, d), int64_t{10}))) {
      return int64_t{-1};
    } else {
      return parse_nonneg_dec(
        s,
        al_fx_add(pos, int64_t{1}),
        al_fx_add(al_fx_mul(acc, int64_t{10}), d),
        cap
      );
    }
  }
}

/// Match the linker's horizontal whitespace when tokenizing directives.
// local
[[nodiscard]] bool xao_space(int64_t c) {
  return ((c == int64_t{32}) || (c == int64_t{9}) || (c == int64_t{13}));
}

/// Walk to the next whitespace/non-whitespace transition within a line.
// local
[[nodiscard]] int64_t xao_token_end(std::string s, int64_t i, int64_t end, bool space) {
  if ((i >= end) || (!(al_eq(xao_space(al_at(s, i)), space)))) {
    return i;
  } else {
    return xao_token_end(s, al_fx_add(i, int64_t{1}), end, space);
  }
}

/// Read up to the largest legal directive arity, using an extra token to detect overflow.
// local
[[nodiscard]] std::vector<std::string> xao_tokens(std::string s, int64_t i, int64_t end, int64_t left, std::vector<std::string> rev) {
  const auto start = xao_token_end(s, i, end, true);
  if ((start == end) || (left == int64_t{0})) {
    return al_reverse(rev);
  } else {
    const auto stop = xao_token_end(s, start, end, false);
    return xao_tokens(
      s,
      stop,
      end,
      al_fx_sub(left, int64_t{1}),
      al_cons(al_sub(s, start, stop), rev)
    );
  }
}

/// Accept the same name escapes as the linker without allocating a decoded name.
// local
[[nodiscard]] bool xao1_name_ok(std::string s, int64_t pos) {
  if (pos == al_len(s)) {
    return true;
  } else if (!(al_at(s, pos) == int64_t{92})) {
    return xao1_name_ok(s, al_fx_add(pos, int64_t{1}));
  } else if (al_equal(s, "\\e")) {
    return true;
  } else if (al_fx_add(pos, int64_t{1}) >= al_len(s)) {
    return false;
  } else {
    const auto c = al_at(s, al_fx_add(pos, int64_t{1}));
    return (((c == int64_t{92}) ||
        (c == int64_t{115}) ||
        (c == int64_t{116}) ||
        (c == int64_t{110}) ||
        (c == int64_t{114})) &&
      xao1_name_ok(s, al_fx_add(pos, int64_t{2})));
  }
}

/// Classify section offsets so definitions and relocations are checked after scanning.
// local
[[nodiscard]] std::optional<Xao1Bound> xao1_bound(std::string tag, std::string a, std::string b) {
  if (al_equal(tag, "TEXT_DEF") ||
    al_equal(tag, "GDATA_DEF") ||
    al_equal(tag, "CDATA_DEF") ||
    al_equal(tag, "MDATA_DEF")) {
    if (xao1_name_ok(a, int64_t{0})) {
      return make_xao1bound(
        al_cat(al_sub(tag, int64_t{0}, al_fx_sub(al_len(tag), int64_t{3})), "HEX"),
        parse_nonneg_dec(b, int64_t{0}, int64_t{0}, int64_t{268435456}),
        int64_t{0},
        nullptr,
        nullptr
      );
    } else {
      return std::nullopt;
    }
  } else if (al_equal(tag, "CDATA_REL64")) {
    if (xao1_name_ok(b, int64_t{0})) {
      return make_xao1bound(
        "CDATA_HEX",
        parse_nonneg_dec(a, int64_t{0}, int64_t{0}, int64_t{268435456}),
        int64_t{8},
        nullptr,
        nullptr
      );
    } else {
      return std::nullopt;
    }
  } else if (al_equal(tag, "TEXT_REL32")) {
    if (xao1_name_ok(b, int64_t{0})) {
      return make_xao1bound(
        "TEXT_HEX",
        parse_nonneg_dec(a, int64_t{0}, int64_t{0}, int64_t{268435456}),
        int64_t{4},
        al_sym("x86-64"),
        nullptr
      );
    } else {
      return std::nullopt;
    }
  } else if (al_equal(tag, "TEXT_REL_A64_CALL26") ||
    al_equal(tag, "TEXT_REL_A64_JUMP26") ||
    al_equal(tag, "TEXT_REL_A64_ADR21") ||
    al_equal(tag, "TEXT_REL_A64_ABS64")) {
    const auto off = parse_nonneg_dec(a, int64_t{0}, int64_t{0}, int64_t{268435456});
    const auto abs64 = al_equal(tag, "TEXT_REL_A64_ABS64");
    if (xao1_name_ok(b, int64_t{0}) && (al_truthy(abs64) || ((off & int64_t{3}) == int64_t{0}))) {
      return make_xao1bound(
        "TEXT_HEX",
        off,
        (al_truthy(abs64) ? int64_t{8} : int64_t{4}),
        al_sym("aarch64"),
        nullptr
      );
    } else {
      return std::nullopt;
    }
  } else {
    return std::nullopt;
  }
}

/// Reject unknown directives, bad arities, and invalid numeric metadata arguments.
// local
[[nodiscard]] bool xao1_metadata_ok(std::string tag, int64_t n, std::string a, std::string b, std::vector<std::string> args) {
  if (al_equal(tag, "INIT")) {
    return (n <= int64_t{1});
  } else if (al_equal(tag, "BTBL")) {
    return ((n == int64_t{2}) && xao1_name_ok(a, int64_t{0}) && xao1_name_ok(b, int64_t{0}));
  } else if (al_equal(tag, "EXPORT")) {
    return ((n == int64_t{4}) &&
      xao1_name_ok(a, int64_t{0}) &&
      xao1_name_ok(b, int64_t{0}) &&
      xao1_name_ok(al_nth(int64_t{2}, args), int64_t{0}) &&
      (parse_nonneg_dec(
        al_nth(int64_t{3}, args),
        int64_t{0},
        int64_t{0},
        int64_t{1000000000000000LL}
      ) >= int64_t{0}));
  } else if (al_equal(tag, "EFF_ESCAPE") || al_equal(tag, "PURE_IND_CALL")) {
    return ((n == int64_t{1}) && (al_equal(a, "0") || al_equal(a, "1")));
  } else if (al_equal(tag, "UNIQ_EXPORT") ||
    al_equal(tag, "UNIQ_CHECKED") ||
    al_equal(tag, "CAP_EXPORT") ||
    al_equal(tag, "CAP_CHECKED")) {
    return ((n == int64_t{2}) &&
      xao1_name_ok(a, int64_t{0}) &&
      al_truthy([&]() -> AlVal {
        const auto v = parse_nonneg_dec(b, int64_t{0}, int64_t{0}, int64_t{1152921504606846975LL});
        return al_and(
          (v >= int64_t{0}),
          [&]() -> AlVal {
            return ((!(al_equal(tag, "CAP_CHECKED"))) || xao_cchk_mask_ok(v));
          }
        );
      }()));
  } else {
    return false;
  }
}

/// Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally.
// local
[[nodiscard]] int64_t xao1_ref_offset(std::string name, std::unordered_map<std::string, int64_t> sizes) {
  if (al_string_eq_at(name, int64_t{0}, "@cdata+")) {
    if (al_len(name) == int64_t{7}) {
      return int64_t{-1};
    } else {
      return parse_nonneg_dec(name, int64_t{7}, int64_t{0}, int64_t{268435456});
    }
  } else {
    return al_narrow<int64_t>(al_map_get_or(sizes, al_cat("CDATA_DEF:", name), int64_t{-2}));
  }
}

/// Key of a directive or definition name that may appear only once, since the linker silently keeps
/// the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
// local
[[nodiscard]] std::optional<std::string> xao1_once_key(std::string tag, std::string a) {
  if (al_equal(tag, "INIT") || al_equal(tag, "EFF_ESCAPE") || al_equal(tag, "PURE_IND_CALL")) {
    return tag;
  } else if (al_equal(tag, "TEXT_DEF") ||
    al_equal(tag, "GDATA_DEF") ||
    al_equal(tag, "CDATA_DEF") ||
    al_equal(tag, "MDATA_DEF")) {
    return al_cat("DEF:", a);
  } else if (al_equal(tag, "UNIQ_EXPORT") ||
    al_equal(tag, "UNIQ_CHECKED") ||
    al_equal(tag, "CAP_EXPORT") ||
    al_equal(tag, "CAP_CHECKED")) {
    return al_cat(tag, ":", al_string_downcase(a));
  } else {
    return std::nullopt;
  }
}

/// Record a once-only key in the scan table.
// local
[[nodiscard]] std::unordered_map<std::string, int64_t> xao1_mark(std::unordered_map<std::string, int64_t> sizes, std::optional<std::string> key) {
  if (al_is_null(key)) {
    return sizes;
  } else {
    return al_put(sizes, key, int64_t{1});
  }
}

/// Check deferred section offset bounds and relocation/architecture consistency.
// local
[[nodiscard]] bool xao1_bounds_ok(std::vector<Xao1Bound> bounds, std::unordered_map<std::string, int64_t> sizes, AlSym arch) {
  if (al_list_empty(bounds)) {
    return true;
  } else {
    const auto b = al_head(bounds);
    const auto sec = b.section;
    const auto size = al_map_get_or(sizes, sec, int64_t{0});
    const auto ref = b.reference;
    const auto off = al_if(al_is_null(ref), [&]() { return b.offset; }, [&]() { return xao1_ref_offset(ref, sizes); });
    const auto kind = b.arch;
    return (((off == int64_t{-2}) ||
        ((off >= int64_t{0}) &&
          (al_fx_add(off, b.width) <= size) &&
          ((size > int64_t{0}) || al_equal(sec, "TEXT_HEX")))) &&
      (al_is_null(kind) || al_eq(kind, arch)) &&
      xao1_bounds_ok(al_tail(bounds), sizes, arch));
  }
}

/// Compare decoded byte counts to declarations, allowing omitted empty data sections.
// local
[[nodiscard]] bool xao1_section_ok(std::unordered_map<std::string, int64_t> sizes, std::string decl, std::string hex) {
  return (al_map_get_or(sizes, decl, al_map_get_or(sizes, hex, int64_t{0})) == al_map_get_or(sizes, hex, int64_t{0}));
}

/// Scan XAO1 directives through EOF, rejecting any non-whitespace after END.
// local
[[nodiscard]] res::Result<XaoInfo, std::string> scan_xao1_lines(std::string raw, int64_t pos, std::string id, std::optional<AlSym> arch, std::unordered_map<std::string, int64_t> sizes, std::vector<Xao1Bound> bounds, bool done, std::string sha, std::optional<AlSym> expected) {
  const auto n = al_len(raw);
  if (pos >= n) {
    const auto target = al_if(al_is_null(arch), [&]() { return al_sym("x86-64"); }, [&]() { return arch; });
    const auto text = al_map_get_or(sizes, "TEXT_HEX", int64_t{-1});
    const auto ute = al_map_get_or(sizes, "USER_TEXT_END", int64_t{0});
    if (!done) {
      return res::err("xao1: missing END terminator");
    } else if ((text < int64_t{0}) ||
      (!(al_has(sizes, "TEXT_LEN"))) ||
      (!(xao1_section_ok(sizes, "TEXT_LEN", "TEXT_HEX"))) ||
      (!(xao1_section_ok(sizes, "GDATA_LEN", "GDATA_HEX"))) ||
      (!(xao1_section_ok(sizes, "MDATA_LEN", "MDATA_HEX"))) ||
      (!(xao1_section_ok(sizes, "CDATA_LEN", "CDATA_HEX")))) {
      return res::err("xao1: section length mismatch");
    } else if ((ute > text) ||
      (al_eq(target, al_sym("aarch64")) &&
        ((!((text & int64_t{3}) == int64_t{0})) || (!((ute & int64_t{3}) == int64_t{0}))))) {
      return res::err("xao1: invalid text alignment or USER_TEXT_END");
    } else if (!(xao1_bounds_ok(bounds, sizes, target))) {
      return res::err("xao1: invalid section offset");
    } else if ((!al_is_null(expected)) && (!(al_eq(target, expected)))) {
      return res::err("xao1: arch mismatch");
    } else {
      return res::ok(
        make_xaoinfo(
          al_sym("xao1"),
          id,
          target,
          int64_t{0},
          text,
          al_map_get_or(sizes, "GDATA_HEX", int64_t{0}),
          al_map_get_or(sizes, "CDATA_HEX", int64_t{0}),
          sha,
          n
        )
      );
    }
  } else {
    const auto nl = al_string_find(raw, "\n", pos);
    const auto end = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return nl; });
    const auto next = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nl, int64_t{1}); });
    const auto tokens = xao_tokens(raw, pos, end, int64_t{6}, {});
    if (al_list_empty(tokens)) {
      return scan_xao1_lines(raw, next, id, arch, sizes, bounds, done, sha, expected);
    } else {
      const auto tag = al_head(tokens);
      const auto args = al_tail(tokens);
      const auto argc = al_len(args);
      const auto a = al_if(al_list_empty(args), [&]() { return ""; }, [&]() { return al_head(args); });
      const auto b = al_if((argc < int64_t{2}), [&]() { return ""; }, [&]() { return al_nth(int64_t{1}, args); });
      if (done) {
        return res::err("xao1: trailing tokens after END");
      } else if (al_equal(tag, "END") && (argc == int64_t{0})) {
        return scan_xao1_lines(raw, next, id, arch, sizes, bounds, true, sha, expected);
      } else if (al_equal(tag, "ARCH")) {
        if (al_truthy(arch) || (!(argc == int64_t{1}))) {
          return res::err("xao1: duplicate or malformed ARCH");
        } else if (al_equal(a, "aarch64")) {
          return scan_xao1_lines(raw, next, id, al_sym("aarch64"), sizes, bounds, false, sha, expected);
        } else if (al_equal(a, "x86_64")) {
          return scan_xao1_lines(raw, next, id, al_sym("x86-64"), sizes, bounds, false, sha, expected);
        } else {
          return res::err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)");
        }
      } else if (al_equal(tag, "TEXT_LEN") ||
        al_equal(tag, "GDATA_LEN") ||
        al_equal(tag, "CDATA_LEN") ||
        al_equal(tag, "MDATA_LEN") ||
        al_equal(tag, "USER_TEXT_END")) {
        const auto v = parse_nonneg_dec(a, int64_t{0}, int64_t{0}, int64_t{268435456});
        if (al_has(sizes, tag) || (!(argc == int64_t{1})) || (v < int64_t{0})) {
          return res::err(al_cat("xao1: duplicate or invalid ", tag));
        } else {
          return scan_xao1_lines(
            raw,
            next,
            id,
            arch,
            al_put(sizes, tag, v),
            bounds,
            false,
            sha,
            expected
          );
        }
      } else if (al_equal(tag, "TEXT_HEX") ||
        al_equal(tag, "GDATA_HEX") ||
        al_equal(tag, "CDATA_HEX") ||
        al_equal(tag, "MDATA_HEX")) {
        const auto h = al_len(a);
        if (al_has(sizes, tag) ||
          (argc > int64_t{1}) ||
          (h > int64_t{536870912}) ||
          (!((h & int64_t{1}) == int64_t{0})) ||
          (!(hex_chars_ok(a, int64_t{0}, h)))) {
          return res::err(al_cat("xao1: duplicate or invalid ", tag));
        } else {
          return scan_xao1_lines(
            raw,
            next,
            id,
            arch,
            al_put(sizes, tag, al_shr(h, int64_t{1})),
            bounds,
            false,
            sha,
            expected
          );
        }
      } else {
        const auto bound = al_if((argc == int64_t{2}), [&]() { return xao1_bound(tag, a, b); }, [&]() { return nullptr; });
        const auto once = xao1_once_key(tag, a);
        if ((!al_is_null(once)) && al_has(sizes, once)) {
          return res::err(al_cat("xao1: duplicate ", tag, " ", a));
        } else if (al_truthy(bound)) {
          const auto table = al_if(al_equal(tag, "CDATA_DEF"), [&]() { return al_put(sizes, al_cat("CDATA_DEF:", a), bound.offset); }, [&]() { return sizes; });
          return scan_xao1_lines(
            raw,
            next,
            id,
            arch,
            xao1_mark(table, once),
            al_cons(bound, bounds),
            false,
            sha,
            expected
          );
        } else if (xao1_metadata_ok(tag, argc, a, b, args)) {
          const auto export_ = al_equal(tag, "EXPORT");
          const auto checked = [&]() -> AlVal {
            if (al_truthy(export_) || al_equal(tag, "BTBL")) {
              return al_cons(make_xao1bound(
                "CDATA_HEX",
                int64_t{0},
                int64_t{16},
                nullptr,
                al_if(al_truthy(export_), [&]() { return b; }, [&]() { return a; })
              ), al_cons(make_xao1bound(
                "CDATA_HEX",
                int64_t{0},
                (al_truthy(export_) ? int64_t{8} : int64_t{1}),
                nullptr,
                al_if(al_truthy(export_), [&]() { return al_nth(int64_t{2}, args); }, [&]() { return b; })
              ), bounds));
            } else {
              return bounds;
            }
          }();
          return scan_xao1_lines(
            raw,
            next,
            id,
            arch,
            xao1_mark(sizes, once),
            checked,
            false,
            sha,
            expected
          );
        } else {
          return res::err(al_cat("xao1: unknown or malformed directive ", tag));
        }
      }
    }
  }
}

/// Validate an XAO1 manifest without decoding or loading executable sections.
// local
[[nodiscard]] res::Result<XaoInfo, std::string> validate_xao1_bytes(std::string raw, std::string sha, std::optional<AlSym> expected_arch) {
  const auto nl = al_string_find(raw, "\n", int64_t{0});
  const auto header = al_if((nl < int64_t{0}), [&]() { return nullptr; }, [&]() { return xao_tokens(raw, int64_t{0}, nl, int64_t{3}, {}); });
  const std::unordered_map<std::string, int64_t> sizes = {};
  if ((al_len(header) == int64_t{2}) && al_equal(al_head(header), "XAO1")) {
    return scan_xao1_lines(
      raw,
      al_fx_add(nl, int64_t{1}),
      al_nth(int64_t{1}, header),
      std::nullopt,
      sizes,
      {},
      false,
      sha,
      expected_arch
    );
  } else {
    return res::err("xao1: malformed header");
  }
}

/// Verify an XAO manifest against a required SHA-256 digest and optional target architecture.
[[nodiscard]] res::Result<XaoInfo, std::string> reload_validate_xao_bytes(std::string raw, std::optional<std::string> expected_sha256, std::optional<AlSym> expected_arch) {
  if (al_is_null(expected_sha256) || (al_len(expected_sha256) == int64_t{0})) {
    return res::err("xao: expected sha256 is required");
  } else {
    const auto actual_sha = reload_sha256_hex(raw);
    if (!(al_equal(actual_sha, expected_sha256))) {
      return res::err("xao: sha256 mismatch");
    } else if (al_string_eq_at(raw, int64_t{0}, "XAO7")) {
      return validate_xao7_bytes(raw, actual_sha, expected_arch);
    } else if (al_string_eq_at(raw, int64_t{0}, "XAO1")) {
      return validate_xao1_bytes(raw, actual_sha, expected_arch);
    } else {
      return res::err("xao: unrecognized magic (expected XAO7 or XAO1)");
    }
  }
}

/// Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
/// the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
// effects: (!fs-ro !try)
[[nodiscard]] res::Result<XaoInfo, std::string> reload_validate_xao_file(std::string path, std::optional<std::string> expected_sha256, std::optional<AlSym> expected_arch) {
  if (al_is_null(expected_sha256) || (al_len(expected_sha256) == int64_t{0})) {
    return res::err("xao: expected sha256 is required");
  } else {
    const auto r = al_try([=]() -> std::optional<std::string> {
      const auto st = al_sys_stat(path);
      if ((!al_is_null(st)) &&
        ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{32768}) &&
        (al_head(st) > int64_t{0}) &&
        (al_head(st) <= int64_t{67108864})) {
        return al_read_file(path);
      } else {
        return std::nullopt;
      }
    });
    if (al_is_vec(r) &&
      al_eq(al_at_c<0>(r), al_sym("ok")) &&
      al_is_str(al_at_c<1>(r)) &&
      (al_len(al_at_c<1>(r)) <= int64_t{67108864})) {
      return reload_validate_xao_bytes(al_at_c<1>(r), expected_sha256, expected_arch);
    } else {
      return res::err(al_cat("xao: expected a readable regular file of 1 to 67108864 bytes: ", path));
    }
  }
}

/// Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes.
[[nodiscard]] std::string reload_build_xao7_bytes(std::string obj_id, AlSym arch, std::string text_bytes, std::string gdata_bytes, std::string cdata_bytes) {
  const auto flags = (al_eq(arch, al_sym("aarch64")) ? int64_t{16} : int64_t{0});
  return al_bytes_concat(al_list(
    "XAO7",
    al_bytes_u32(flags),
    al_bytes_u32(al_len(obj_id)),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(al_len(text_bytes)),
    al_bytes_u32(al_len(gdata_bytes)),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(al_len(cdata_bytes)),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{0}),
    al_bytes_u32(int64_t{4294967295LL}),
    obj_id,
    text_bytes,
    gdata_bytes,
    cdata_bytes
  ));
}

/// Stable accessor name for the version symbol at any effect instantiation. Reading a field runs no
/// callback, so it stays pure like the pre-port struct accessor (a !dyn spec must not demand !dyn here).
// effects: !e
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym versionspec_version(VersionSpecE<S, Q, R, K, X> spec) {
  return spec.version;
}

/// Stable, pure accessor name for the release metadata at any effect instantiation.
// effects: !e
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::unordered_map<AlSym, std::string> versionspec_metadata(VersionSpecE<S, Q, R, K, X> spec) {
  return spec.metadata;
}

/// Stable, pure accessor name for the attached artifact record at any effect instantiation.
// effects: !e
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<XaoInfo> versionspec_xao_info(VersionSpecE<S, Q, R, K, X> spec) {
  return spec.xao_info;
}

/// Convenience constructor for a VersionSpecE without an attached XAO artifact.
// effects: !e
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] VersionSpecE<S, Q, R, K, X> make_version_spec(AlSym version, std::type_identity_t<std::function<std::pair<S, R>(S, Q)>> handle_call, std::type_identity_t<std::function<S(S, K)>> handle_cast, std::type_identity_t<std::function<res::Result<S, std::string>(AlSym, S, X)>> code_change, std::optional<std::function<S(AlSym, AlSym, S)>> rollback_fn, std::optional<std::function<res::Result<bool, std::string>(S)>> health_check, std::unordered_map<AlSym, std::string> metadata) {
  return make_versionspece(
    version,
    handle_call,
    handle_cast,
    code_change,
    rollback_fn,
    health_check,
    metadata,
    nullptr
  );
}

/// Format a caught xa-try error vector into a human-readable error string.
// local
template <typename A = AlVal>
[[nodiscard]] std::string try_err_str(A r) {
  if (al_is_vec(r) && (al_len(r) >= int64_t{2})) {
    const auto payload = al_at_c<1>(r);
    if (al_is_str(payload)) {
      return payload;
    } else {
      return al_format_sexp(payload);
    }
  } else {
    return "unknown exception";
  }
}

/// Round up the remaining budget so a positive sub-millisecond budget is not lost.
// local
// effects: !io
[[nodiscard]] int64_t remaining_ms(int64_t deadline) {
  const auto left = al_fx_sub(deadline, acr_monotonic_ns());
  if (left <= int64_t{0}) {
    return int64_t{0};
  } else {
    return al_fx_add(int64_t{1}, al_div(al_fx_sub(left, int64_t{1}), int64_t{1000000}));
  }
}

/// Clamp public budgets before converting to nanoseconds to avoid integer wraparound.
// local
[[nodiscard]] int64_t bounded_ms(int64_t ms, int64_t fallback) {
  if (ms < int64_t{0}) {
    return fallback;
  } else if (ms > int64_t{86400000}) {
    return int64_t{86400000};
  } else {
    return ms;
  }
}

/// Convert a bounded millisecond budget into an absolute monotonic deadline.
// local
// effects: !io
[[nodiscard]] int64_t deadline_in(int64_t ms) {
  return al_fx_add(acr_monotonic_ns(), al_fx_mul(ms, int64_t{1000000}));
}

/// Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub.
// local
// effects: !io
[[nodiscard]] int64_t _x_acr_rt_monotonic_ns(int64_t unused) {
  return al_fx_add(al_sys_time_ns(), unused);
}

/// Use the same monotonic clock as ACR timers, not the audit timestamp clock.
// local
// effects: !io
[[nodiscard]] int64_t acr_monotonic_ns() {
  return _x_acr_rt_monotonic_ns(int64_t{0});
}

/// Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
/// publishes exactly what the behavior callbacks may do, so every call here is statically checked
/// and the module composes with programs holding escaping effectful closures.
// local
// effects: !e
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<WorkValue<S, R>, std::string> run_work(VersionSpecE<S, Q, R, K, X> spec, WorkOp<S, Q, K, X> op) {
  const auto xar_m = op;
  if (const auto* xar_v = std::get_if<DoCall<S, Q, K, X>>(&xar_m)) {
    const auto st = xar_v->state;
    const auto req = xar_v->req;
    const auto p = spec.handle_call(st, req);
    return res::ok(WorkCall{al_head(p), al_tail(p)});
  }
  if (const auto* xar_v = std::get_if<DoCast<S, Q, K, X>>(&xar_m)) {
    const auto st = xar_v->state;
    const auto msg = xar_v->msg;
    return res::ok(WorkState{spec.handle_cast(st, msg)});
  }
  if (const auto* xar_v = std::get_if<DoChange<S, Q, K, X>>(&xar_m)) {
    const auto vsn = xar_v->old_vsn;
    const auto st = xar_v->state;
    const auto extra = xar_v->extra;
    (void)(spec.code_change(vsn, st, extra));
    if (false) {
      return res::ok(WorkState{migrated});
    }
    if (false) {
      return res::err(e);
    }
    return {};
  }
  if (const auto* xar_v = std::get_if<DoHealth<S, Q, K, X>>(&xar_m)) {
    const auto st = xar_v->state;
    const auto check = spec.health_check;
    if (al_is_null(check)) {
      return res::ok(WorkHealth<AlVal, AlVal>{});
    } else {
      (void)(check(st));
      if (false) {
        if (al_truthy(ok)) {
          return res::ok(WorkHealth<AlVal, AlVal>{});
        } else {
          return res::err("health-check returned false");
        }
      }
      if (false) {
        return res::err(e);
      }
      return {};
    }
  }
  if (const auto* xar_v = std::get_if<DoRollback<S, Q, K, X>>(&xar_m)) {
    const auto failed = xar_v->failed_vsn;
    const auto old = xar_v->old_vsn;
    const auto live = xar_v->live_state;
    const auto hook = spec.rollback_fn;
    if (al_is_null(hook)) {
      return res::err("no rollback hook");
    } else {
      return res::ok(WorkState{hook(failed, old, live)});
    }
  }
  return {};
}

/// Run the operation once the server sent 'run, unless its exit was already queued, and report back.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym work_run(VersionSpecE<S, Q, R, K, X> spec, WorkOp<S, Q, K, X> op, ReloadSrvPid<S, Q, R, K, X> to, int64_t ref, int64_t deadline) {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    if (remaining_ms(deadline) > int64_t{0}) {
      const auto tr = al_try([=]() -> AlVal {
        return run_work(spec, op);
      });
      (void)(al_send(to, SrvWorkDone{ref, al_if(al_eq(al_at_c<0>(tr), al_sym("ok")), [&]() { return al_at_c<1>(tr); }, [&]() { return res::err(try_err_str(tr)); })}));
    }
    return al_sym("done");
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("exit")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      if (al_equal(p, to)) {
        return al_sym("dead");
      }
    }
    return {};
  }
}

/// Park until the server has the pid and monitors it; late workers never enter user code. The worker
/// links the server before parking, trapping exits only while parked, so a server that is already dead
/// (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
/// once running, the untrapped link kills it with its server.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym work_loop(VersionSpecE<S, Q, R, K, X> spec, WorkOp<S, Q, K, X> op, ReloadSrvPid<S, Q, R, K, X> to, int64_t ref, int64_t deadline) {
  (void)(sup::trap_exit(true));
  (void)(sup::link(to));
  const auto xar_msg = al_recv_timeout(remaining_ms(deadline)); // recv-match
  if (al_is_null(xar_msg)) {
    return al_sym("expired");
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (al_eq(xar_m, al_sym("run"))) {
      (void)(sup::trap_exit(nullptr));
      return work_run(spec, op, to, ref, deadline);
    }
    if (al_is_pair(xar_m) &&
      al_eq(al_head(xar_m), al_sym("exit")) &&
      (al_is_pair(al_tail(xar_m)) &&
        (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
      const auto p = al_head(al_tail(xar_m));
      if (al_equal(p, to)) {
        return al_sym("dead");
      }
    }
    return {};
  }
}

/// Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
/// caught by the worker's own link); a failed spawn or send never escapes, since every server of this
/// version shares the dispatcher.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool mod_dispatch(VersionSpecE<S, Q, R, K, X> spec, WorkOp<S, Q, K, X> op, ReloadSrvPid<S, Q, R, K, X> to, int64_t ref, int64_t deadline) {
  const auto r = al_try([=]() -> bool {
    const AlPid<AlSym> worker = al_spawn([=]() -> AlVal {
      return work_loop(spec, op, to, ref, deadline);
    }, nullptr);
    if (srv_send(to, SrvWorkStarted{ref, worker})) {
      return true;
    } else {
      return al_truthy(sup::exit_actor(worker, al_sym("kill")));
    }
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Dispatch without invoking user code or waiting for another server's worker.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym mod_actor_loop(VersionSpecE<S, Q, R, K, X> spec) {
  const auto xar_msg = al_recv(); // recv-match
  if (const auto* xar_v = al_get_if<ModWork>(xar_msg)) {
    const auto ref = xar_v->ref;
    const auto to = xar_v->reply_to;
    const auto deadline = xar_v->deadline;
    const auto op = xar_v->op;
    if (remaining_ms(deadline) > int64_t{0}) {
      (void)(mod_dispatch(spec, op, to, ref, deadline));
    }
    return mod_actor_loop(spec);
  }
  if (const auto* xar_v = al_get_if<ModStop>(xar_msg)) {
    (void)xar_v;
    return al_sym("stopped");
  }
  return mod_actor_loop(spec);
}

/// Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
/// servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
/// dispatcher (and with it every other server on the version) down; the exit notices are discarded.
/// Waits for ModReadyAck so no server can link and kill the dispatcher before trap-exit is armed.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] ModActorPid<S, Q, R, K, X> spawn_mod_actor(VersionSpecE<S, Q, R, K, X> spec) {
  const AlPid<ModActorReady<S, Q, R, K, X>> caller = al_self();
  const auto mp = al_spawn([=]() -> AlVal {
    (void)(sup::trap_exit(true));
    {
      const ModActorPid<S, Q, R, K, X> me = al_self();
      (void)(al_send(caller, ModReadyAck{me}));
    }
    return mod_actor_loop(spec);
  }, nullptr);
  const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
  if (al_is_null(xar_msg)) {
    return mp;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<ModReadyAck>(xar_m)) {
      const auto who = xar_v->who;
      if (al_equal(who, mp)) {
        return mp;
      }
    }
    return {};
  }
}

/// Emit a synchronous registry gen-call extracting one ReloadRegResp variant, returning default on nil/other.
// macro
[[nodiscard]] AlVal reg_rpc(auto reg, auto msg_form, auto timeout_expr, auto default_, auto pat, auto expr) {
  return al_list(
    al_sym("let"),
    al_list(al_list(al_sym("__resp"), al_list(al_sym("otp/gen-call"), reg, msg_form, timeout_expr))),
    al_list(
      al_sym("if"),
      sexp(al_sym("null"), al_sym("__resp")),
      default_,
      al_list(
        al_sym("match"),
        al_sym("__resp"),
        al_list(pat, expr),
        al_list(al_sym("_"), default_)
      )
    )
  );
}

/// Append a timestamped audit entry to the registry state.
// local
// effects: !io
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] RegState<S, Q, R, K, X> reg_append_audit(RegState<S, Q, R, K, X> st, AlSym action, std::optional<AlSym> from_vsn, AlSym to_vsn, AlSym outcome, std::string detail) {
  const auto seq = st.next_seq;
  const auto entry = make_reloadauditentry(seq, al_sys_time_ns(), action, from_vsn, to_vsn, outcome, detail);
  return make_regstate(
    st.entries,
    st.current,
    al_cons(entry, st.history_rev),
    al_fx_add(seq, int64_t{1}),
    st.committed
  );
}

/// Stop all behavior module actors registered in entries.
// local
// effects: !actors
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reg_stop_mods_loop(std::vector<AlSym> ks, std::unordered_map<AlSym, RegModEntry<S, Q, R, K, X>> entries) {
  if (al_list_empty(ks)) {
    return true;
  } else {
    const auto ent = al_map_get_or(entries, al_head(ks), nullptr);
    if (!al_is_null(ent)) {
      (void)(al_send(ent.mod_pid, ModStop<AlVal, AlVal, AlVal, AlVal, AlVal>{}));
    }
    return reg_stop_mods_loop(al_tail(ks), entries);
  }
}

/// Handle synchronous registry requests inside the acr_otp GenServer loop.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>> reg_handle_call(RegState<S, Q, R, K, X> st, ReloadRegReq<S, Q, R, K, X> req) {
  const auto xar_m = req;
  if (const auto* xar_v = std::get_if<RegRegister<S, Q, R, K, X>>(&xar_m)) {
    const auto entry = xar_v->entry;
    const auto action = xar_v->action;
    const auto detail = xar_v->detail;
    const auto vsn = entry.version;
    if (al_has(st.entries, vsn)) {
      return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegErr{"reload: version already registered"}};
    } else {
      const auto entries = al_put(st.entries, vsn, entry);
      const auto cur = al_if(al_is_null(st.current), [&]() { return vsn; }, [&]() { return st.current; });
      const auto next = make_regstate(entries, cur, st.history_rev, st.next_seq, st.committed);
      return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{reg_append_audit(next, action, st.current, vsn, al_sym("ok"), detail), RegOk{vsn}};
    }
  }
  if (const auto* xar_v = std::get_if<RegGetEntry<S, Q, R, K, X>>(&xar_m)) {
    const auto vsn = xar_v->vsn;
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegEntry{al_narrow<std::optional<RegModEntry<S, Q, R, K, X>>>(al_map_get_or(st.entries, vsn, nullptr))}};
  }
  if (const auto* xar_v = std::get_if<RegSetCurrent<S, Q, R, K, X>>(&xar_m)) {
    const auto vsn = xar_v->vsn;
    const auto deadline = xar_v->deadline;
    return reg_publish(st, vsn, deadline, st.committed);
  }
  if (const auto* xar_v = std::get_if<RegCommitFleet<S, Q, R, K, X>>(&xar_m)) {
    const auto owner = xar_v->owner;
    const auto vsn = xar_v->vsn;
    const auto deadline = xar_v->deadline;
    return reg_publish(st, vsn, deadline, al_cons(owner, st.committed));
  }
  if (const auto* xar_v = std::get_if<RegFleetCommitted<S, Q, R, K, X>>(&xar_m)) {
    const auto owner = xar_v->owner;
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, al_if(al_truthy(al_member(owner, st.committed)), [&]() { return RegOk{al_sym("committed")}; }, [&]() { return RegErr{"not committed"}; })};
  }
  if (const auto* xar_v = std::get_if<RegForgetFleet<S, Q, R, K, X>>(&xar_m)) {
    const auto owner = xar_v->owner;
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{make_regstate(
      st.entries,
      st.current,
      st.history_rev,
      st.next_seq,
      forget_fleet(st.committed, owner, {})
    ), RegOk{al_sym("forgotten")}};
  }
  if (const auto* xar_v = std::get_if<RegGetCurrent<S, Q, R, K, X>>(&xar_m)) {
    (void)xar_v;
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegCurrent{st.current}};
  }
  if (const auto* xar_v = std::get_if<RegRecordAudit<S, Q, R, K, X>>(&xar_m)) {
    const auto action = xar_v->action;
    const auto from_vsn = xar_v->from_vsn;
    const auto to_vsn = xar_v->to_vsn;
    const auto outcome = xar_v->outcome;
    const auto detail = xar_v->detail;
    const auto st2 = reg_append_audit(st, action, from_vsn, to_vsn, outcome, detail);
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st2, RegOk{to_vsn}};
  }
  if (const auto* xar_v = std::get_if<RegGetHistory<S, Q, R, K, X>>(&xar_m)) {
    (void)xar_v;
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegHistory{al_reverse(st.history_rev)}};
  }
  if (const auto* xar_v = std::get_if<RegShutdownMods<S, Q, R, K, X>>(&xar_m)) {
    (void)xar_v;
    (void)(reg_stop_mods_loop(al_map_keys(st.entries), st.entries));
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegOk{al_sym("stopped")}};
  }
  return {};
}

/// Remove a resolved fleet decision after all of its workers acknowledged release.
// local
[[nodiscard]] std::vector<AlPid<AlSym>> forget_fleet(std::vector<AlPid<AlSym>> xs, AlPid<AlSym> owner, std::vector<AlPid<AlSym>> rev) {
  if (al_list_empty(xs)) {
    return al_reverse(rev);
  } else if (al_equal(al_head(xs), owner)) {
    return al_append(al_reverse(rev), al_tail(xs));
  } else {
    return forget_fleet(al_tail(xs), owner, al_cons(al_head(xs), rev));
  }
}

/// Publish only a registered version before the request deadline.
// local
// effects: !io
template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>> reg_publish(RegState<S, Q, R, K, X> st, AlSym vsn, int64_t deadline, std::vector<AlPid<AlSym>> owners) {
  if ((deadline > int64_t{0}) && (remaining_ms(deadline) == int64_t{0})) {
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegErr{"registry deadline expired"}};
  } else if (!(al_has(st.entries, vsn))) {
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{st, RegErr{"unknown version"}};
  } else {
    return std::pair<RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>>{make_regstate(st.entries, vsn, st.history_rev, st.next_seq, owners), RegOk{vsn}};
  }
}

/// Send local audit events without waiting on the registry from inside the server loop.
// local
// effects: (!actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reg_audit_async(ReloadRegPid<S, Q, R, K, X> reg, AlSym action, std::optional<AlSym> from, AlSym to, AlSym outcome, std::string detail) {
  const auto r = al_try([=]() -> bool {
    return al_truthy(otp::gen_cast(reg, RegRecordAudit{action, from, to, outcome, detail}));
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Apply fire-and-forget registry messages through the same state transition as calls.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] RegState<S, Q, R, K, X> reg_handle_cast(RegState<S, Q, R, K, X> st, ReloadRegReq<S, Q, R, K, X> msg) {
  return al_head(reg_handle_call(st, msg));
}

/// Start a new versioned code registry actor backed by acr_otp GenServer.
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] ReloadRegPid<S, Q, R, K, X> reload_registry_start() {
  const std::unordered_map<AlSym, RegModEntry<S, Q, R, K, X>> empty_entries = {};
  const std::vector<ReloadAuditEntry> empty_hist = {};
  const auto init = make_regstate(empty_entries, nullptr, empty_hist, int64_t{1}, nullptr);
  return otp::gen_start(init, reg_handle_call, reg_handle_cast);
}

/// Append a lifecycle audit event to the registry.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reg_record_audit(ReloadRegPid<S, Q, R, K, X> reg, AlSym action, std::optional<AlSym> from_vsn, AlSym to_vsn, AlSym outcome, std::string detail) {
  const auto resp = otp::gen_call(
    reg,
    RegRecordAudit{action, from_vsn, to_vsn, outcome, detail},
    int64_t{5000}
  );
  return (!al_is_null(resp));
}

/// Spawn a behavior actor for spec and register it under action/detail, stopping the actor on rejection.
// local
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<AlSym, std::string> reg_install_version(ReloadRegPid<S, Q, R, K, X> reg, VersionSpecE<S, Q, R, K, X> spec, std::optional<XaoInfo> xao, AlSym action, std::string detail) {
  const auto vsn = spec.version;
  const auto mpid = spawn_mod_actor(spec);
  const auto ent = make_regmodentry(vsn, mpid, spec.metadata, xao);
  const auto resp = otp::gen_call(reg, RegRegister{ent, action, detail}, int64_t{5000});
  if (al_is_null(resp)) {
    (void)(al_send(mpid, ModStop<AlVal, AlVal, AlVal, AlVal, AlVal>{}));
    return res::err("registry call failed");
  } else {
    const auto xar_m = resp;
    if (const auto* xar_v = al_get_if<RegOk>(xar_m)) {
      const auto v = xar_v->vsn;
      return res::ok(v);
    }
    if (const auto* xar_v = al_get_if<RegErr>(xar_m)) {
      const auto reason = xar_v->reason;
      (void)(al_send(mpid, ModStop<AlVal, AlVal, AlVal, AlVal, AlVal>{}));
      return res::err(reason);
    }
    (void)(al_send(mpid, ModStop<AlVal, AlVal, AlVal, AlVal, AlVal>{}));
    return res::err("unexpected registry reply");
  }
}

/// Register an immutable version identity. Reusing a version name would invalidate saved entries.
/// The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
/// needs no dynamic dispatch.
// effects: (!io !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<AlSym, std::string> reload_register_version(ReloadRegPid<S, Q, R, K, X> reg, VersionSpecE<S, Q, R, K, X> spec) {
  return reg_install_version(reg, spec, spec.xao_info, al_sym("register"), "registered");
}

/// Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
/// This neither loads the XAO's code nor proves that the behavior was built from the artifact.
// effects: (!io !fs-ro !actors !try !e)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<XaoInfo, std::string> reload_load_xao_version(ReloadRegPid<S, Q, R, K, X> reg, VersionSpecE<S, Q, R, K, X> spec, std::string xao_path, std::optional<std::string> expected_sha256, std::optional<AlSym> expected_arch) {
  const auto vsn = spec.version;
  (void)(reload_validate_xao_file(xao_path, expected_sha256, expected_arch));
  if (false) {
    (void)(reg_record_audit(
      reg,
      al_sym("load-xao"),
      reload_current_version(reg),
      vsn,
      al_sym("rejected"),
      reason
    ));
    return res::err(reason);
  }
  if (false) {
    const auto detail = al_cat("manifest-only (behavior registered separately): xao=", info.obj_id, " sha256=", info.sha256_hex);
    (void)(reg_install_version(reg, spec, info, al_sym("load-xao"), detail));
    if (false) {
      return res::ok(info);
    }
    if (false) {
      return res::err(e);
    }
    return {};
  }
  return {};
}

/// Look up a registered module entry by version symbol, returning nil if absent.
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<RegModEntry<S, Q, R, K, X>> reload_get_version(ReloadRegPid<S, Q, R, K, X> reg, AlSym vsn) {
  return reg_rpc(reg, RegGetEntry{vsn}, int64_t{5000}, nullptr, RegEntry{ent}, ent);
}

/// Query the registry's current active version symbol.
// effects: (!io !actors)
template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] std::optional<AlSym> reload_current_version(ReloadRegPid<S, Q, R, K, X> reg) {
  return reg_rpc(
    reg,
    RegGetCurrent<AlVal, AlVal, AlVal, AlVal, AlVal>{},
    int64_t{5000},
    nullptr,
    RegCurrent{vsn},
    vsn
  );
}

/// Return the chronological audit history of all registry and reload events.
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::vector<ReloadAuditEntry> reload_history(ReloadRegPid<S, Q, R, K, X> reg) {
  return reg_rpc(
    reg,
    RegGetHistory<AlVal, AlVal, AlVal, AlVal, AlVal>{},
    int64_t{5000},
    nullptr,
    RegHistory{entries},
    entries
  );
}

/// Read the entry using only the remaining shared transition budget.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<RegModEntry<S, Q, R, K, X>> reg_get_before(ReloadRegPid<S, Q, R, K, X> reg, AlSym vsn, int64_t deadline) {
  return reg_rpc(reg, RegGetEntry{vsn}, remaining_ms(deadline), nullptr, RegEntry{ent}, ent);
}

/// Recover the fleet decision, keeping absence distinct from a failed registry query.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym reg_fleet_decision(ReloadRegPid<S, Q, R, K, X> reg, AlPid<AlSym> owner) {
  const auto answer = otp::gen_call(reg, RegFleetCommitted{owner}, int64_t{500});
  if (al_is_null(answer)) {
    return al_sym("unknown");
  } else {
    const auto xar_m = answer;
    if (const auto* xar_v = al_get_if<RegOk>(xar_m)) {
      (void)xar_v;
      return al_sym("committed");
    }
    return al_sym("aborted");
  }
}

/// Record the commit decision atomically with publication. On missing reply, re-read it.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym reg_commit_fleet(ReloadRegPid<S, Q, R, K, X> reg, AlPid<AlSym> owner, AlSym vsn, int64_t timeout) {
  const auto answer = otp::gen_call(reg, RegCommitFleet{owner, vsn, deadline_in(timeout)}, timeout);
  if (al_is_null(answer)) {
    return reg_fleet_decision(reg, owner);
  } else {
    const auto xar_m = answer;
    if (const auto* xar_v = al_get_if<RegOk>(xar_m)) {
      (void)xar_v;
      return al_sym("committed");
    }
    return al_sym("aborted");
  }
}

/// Stop all registered behavior module actors and cleanly stop the registry GenServer.
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_registry_stop(ReloadRegPid<S, Q, R, K, X> reg) {
  (void)(otp::gen_call(reg, RegShutdownMods<AlVal, AlVal, AlVal, AlVal, AlVal>{}, int64_t{5000}));
  return al_truthy(otp::gen_stop(reg, int64_t{5000}));
}

/// Check whether this lease currently holds business traffic.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool srv_held(SrvState<S, Q, R, K, X> st) {
  const auto lease = st.lease;
  return ((!al_is_null(lease)) && al_truthy(lease.hold));
}

/// Identify a fleet reservation without treating a manual lease as a transaction.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<AlPid<AlSym>> srv_owner(SrvState<S, Q, R, K, X> st) {
  const auto lease = st.lease;
  if (al_is_null(lease)) {
    return std::nullopt;
  } else {
    return lease.owner;
  }
}

/// A local canary can expire; a fleet canary protects writes until the transaction decides.
// local
// effects: !io
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool srv_canary_active(SrvState<S, Q, R, K, X> st) {
  const auto snap = st.snap;
  return ((!al_is_null(snap)) &&
    (!al_truthy(snap.restored)) &&
    ((!al_is_null(srv_owner(st))) || (remaining_ms(snap.canary_deadline) > int64_t{0})));
}

/// Report committed state, including while an isolated rollback hook is still running.
// local
// effects: !io
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] ReloadStatus srv_make_status(SrvState<S, Q, R, K, X> st) {
  return make_reloadstatus(
    st.entry.version,
    srv_held(st),
    st.queue.count,
    st.ups,
    st.downs,
    st.rollbacks,
    srv_canary_active(st),
    st.last_error,
    st.divergences
  );
}

/// Emit a make-SrvState expression replacing only the specified (:field expr) pairs on st.
// macro
[[nodiscard]] AlVal upd_srvstate(auto st, const std::vector<AlVal>& updates) {
  const auto fields = al_list(
    al_cons(al_sym(":reg"), al_sym("srvstate-reg")),
    al_cons(al_sym(":entry"), al_sym("srvstate-entry")),
    al_cons(al_sym(":app"), al_sym("srvstate-app")),
    al_cons(al_sym(":lease"), al_sym("srvstate-lease")),
    al_cons(al_sym(":queue"), al_sym("srvstate-queue")),
    al_cons(al_sym(":snap"), al_sym("srvstate-snap")),
    al_cons(al_sym(":ups"), al_sym("srvstate-ups")),
    al_cons(al_sym(":downs"), al_sym("srvstate-downs")),
    al_cons(al_sym(":rollbacks"), al_sym("srvstate-rollbacks")),
    al_cons(al_sym(":last-error"), al_sym("srvstate-last-error")),
    al_cons(al_sym(":divergences"), al_sym("srvstate-divergences"))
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
  return al_cons(al_sym("make-srvstate"), args(args, fields, nullptr));
}

/// Emit a synchronous server RPC via srv-rpc (using __from in msg-form), returning default on nil/mismatch.
// macro
[[nodiscard]] AlVal srv_call_rpc(auto srv, auto msg_form, auto deadline_expr, auto default_, auto pat, auto expr) {
  return al_list(
    al_sym("let"),
    al_list(
      al_list(
        al_sym("__reply"),
        al_list(
          al_sym("srv-rpc"),
          srv,
          al_list(
            al_sym("lambda"),
            sexp(al_sym("__from")),
            al_list(al_sym("send"), srv, msg_form)
          ),
          deadline_expr
        )
      )
    ),
    al_list(
      al_sym("if"),
      sexp(al_sym("null"), al_sym("__reply")),
      default_,
      al_list(
        al_sym("match"),
        al_sym("__reply"),
        al_list(pat, expr),
        al_list(al_sym("_"), default_)
      )
    )
  );
}

/// Change only the lease and queue, preserving the exact committed application state.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_flow(SrvState<S, Q, R, K, X> st, std::optional<Lease> lease, ReloadQueue<Q, R, K> qu) {
  return upd_srvstate(st, _lease(lease), _queue(qu));
}

/// Commit application state or update the rollback shadow without changing queue order.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_app(SrvState<S, Q, R, K, X> st, S app, std::optional<RollbackSnap<S, Q, R, K, X>> snap, std::string err) {
  return upd_srvstate(st, _app(app), _snap(snap), _last_error(err));
}

/// Count one canary request the old version could not replay and record why as the last error.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_diverged(SrvState<S, Q, R, K, X> st, std::string why) {
  return upd_srvstate(
    st,
    _last_error(al_cat("canary shadow diverged: ", why)),
    _divergences(al_fx_add(st.divergences, int64_t{1}))
  );
}

/// Send from a long-lived server without letting a failed send (a message nested past the wire
/// encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
/// when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
// local
// effects: (!actors !try)
template <typename M>
[[nodiscard]] bool srv_send(AlPid<M> p, M msg) {
  const auto r = al_try([=]() -> bool {
    return al_truthy(al_send(p, msg));
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Fire-and-forget registry update that can never raise inside the server loop.
// local
// effects: (!actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool srv_reg_cast(ReloadRegPid<S, Q, R, K, X> reg, ReloadRegReq<S, Q, R, K, X> msg) {
  const auto r = al_try([=]() -> bool {
    return al_truthy(otp::gen_cast(reg, msg));
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error.
// local
// effects: (!actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_enqueue(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item) {
  const auto qu = st.queue;
  if (qu.count >= int64_t{4096}) {
    const auto err = "reload: suspended queue full";
    {
      const auto xar_m = item;
      bool xar_mdone = false;
      if (const auto* xar_v = std::get_if<PendCall<Q, R, K>>(&xar_m); !xar_mdone && xar_v != nullptr) {
        const auto ref = xar_v->ref;
        const auto from = xar_v->from;
        xar_mdone = true;
        (void)(srv_send(from, SrvCallFailed{ref, err}));
      }
      if (!xar_mdone) {
        xar_mdone = true;
        (void)(nullptr);
      }
    }
    return srv_app(st, st.app, st.snap, err);
  } else {
    return srv_flow(
      st,
      st.lease,
      make_reloadqueue(qu.front, al_cons(item, qu.back), al_fx_add(qu.count, int64_t{1}))
    );
  }
}

/// The worker is monitored only once and is always killed on timeout.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<WorkValue<S, R>, std::string> srv_await_work(SrvState<S, Q, R, K, X> st, int64_t ref, AlPid<AlSym> worker, int64_t deadline, std::string phase, bool status_ok) {
  const auto ms = remaining_ms(deadline);
  const auto timeout = al_cat(phase, " timed out");
  if (ms == int64_t{0}) {
    return res::err(timeout);
  } else {
    const auto xar_msg = al_recv_timeout(ms); // recv-match
    if (al_is_null(xar_msg)) {
      return res::err(timeout);
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SrvWorkDone>(xar_m)) {
        const auto got = xar_v->ref;
        const auto outcome = xar_v->outcome;
        if (got == ref) {
          return outcome;
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_equal(p, worker)) {
          const auto xar_msg_2 = al_recv_timeout(int64_t{0}); // recv-match
          if (al_is_null(xar_msg_2)) {
            return res::err(al_cat(phase, " worker exited"));
          } else {
            const auto xar_m_2 = al_at_c<1>(xar_msg_2);
            if (const auto* xar_v = al_get_if<SrvWorkDone>(xar_m_2)) {
              const auto got = xar_v->ref;
              const auto outcome = xar_v->outcome;
              if (got == ref) {
                return outcome;
              }
            }
            return {};
          }
        }
      }
      if (const auto* xar_v = al_get_if<SrvGetStatus>(xar_m)) {
        const auto ticket = xar_v->ref;
        const auto from = xar_v->from;
        if (status_ok) {
          (void)(srv_send(from, SrvStatusReply{ticket, srv_make_status(st)}));
          return srv_await_work(st, ref, worker, deadline, phase, status_ok);
        }
      }
      return {};
    }
  }
}

/// Watch the dispatcher through a removable link until its parked worker has been announced.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<AlPid<AlSym>> srv_await_worker(SrvState<S, Q, R, K, X> st, int64_t ref, ModActorPid<S, Q, R, K, X> mp, int64_t deadline, bool status_ok) {
  const auto ms = remaining_ms(deadline);
  if (ms == int64_t{0}) {
    return std::nullopt;
  } else {
    const auto xar_msg = al_recv_timeout(ms); // recv-match
    if (al_is_null(xar_msg)) {
      return std::nullopt;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (const auto* xar_v = al_get_if<SrvWorkStarted>(xar_m)) {
        const auto got = xar_v->ref;
        const auto worker = xar_v->worker;
        if (got == ref) {
          return worker;
        }
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("exit")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        const auto p = al_head(al_tail(xar_m));
        if (al_equal(p, mp)) {
          return std::nullopt;
        }
      }
      if (const auto* xar_v = al_get_if<SrvGetStatus>(xar_m)) {
        const auto ticket = xar_v->ref;
        const auto from = xar_v->from;
        if (status_ok) {
          (void)(srv_send(from, SrvStatusReply{ticket, srv_make_status(st)}));
          return srv_await_worker(st, ref, mp, deadline, status_ok);
        }
      }
      return std::nullopt;
    }
  }
}

/// Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
/// the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<WorkValue<S, R>, std::string> srv_work(SrvState<S, Q, R, K, X> st, RegModEntry<S, Q, R, K, X> ent, int64_t ref, WorkOp<S, Q, K, X> op, int64_t deadline, std::string phase, bool status_ok) {
  if (remaining_ms(deadline) == int64_t{0}) {
    return res::err(al_cat(phase, " timed out"));
  } else {
    const ReloadSrvPid<S, Q, R, K, X> me = al_self();
    const auto mp = ent.mod_pid;
    [[maybe_unused]] const auto _watch = sup::link(mp);
    const auto sent = al_try([=]() -> bool {
      return al_truthy(al_send(mp, ModWork{ref, me, deadline, op}));
    });
    const auto refused = (!(al_is_vec(sent) && al_eq(al_at_c<0>(sent), al_sym("ok"))));
    const auto worker = al_if(al_truthy(refused), [&]() { return nullptr; }, [&]() { return srv_await_worker(st, ref, mp, deadline, status_ok); });
    (void)(sup::unlink(mp));
    if (al_truthy(refused)) {
      return res::ok(WorkRefused{al_cat(phase, " request not deliverable: ", try_err_str(sent))});
    } else if (al_is_null(worker)) {
      return res::err(al_cat(phase, ((remaining_ms(deadline) == int64_t{0}) ? " timed out" : " module unavailable")));
    } else if (remaining_ms(deadline) == int64_t{0}) {
      (void)(sup::exit_actor(worker, al_sym("kill")));
      return res::err(al_cat(phase, " timed out"));
    } else {
      (void)(al_monitor(worker));
      (void)(al_send(worker, al_sym("run")));
      const auto outcome = srv_await_work(st, ref, worker, deadline, phase, status_ok);
      (void)(sup::exit_actor(worker, al_sym("kill")));
      if (remaining_ms(deadline) == int64_t{0}) {
        return res::err(al_cat(phase, " timed out"));
      } else {
        return outcome;
      }
    }
  }
}

/// Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
/// sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
/// a successful hook the pre-ack replay shadow is restored.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_restore(SrvState<S, Q, R, K, X> st, RollbackSnap<S, Q, R, K, X> snap, int64_t ref, std::string reason) {
  const auto ent = st.entry;
  const auto old = snap.old_entry;
  const auto failed = ent.version;
  const auto vsn = old.version;
  const auto fallback = snap.replayed_state;
  const auto app = [&]() -> AlVal {
    (void)(srv_work(
      st,
      ent,
      ref,
      DoRollback{failed, vsn, st.app},
      deadline_in(int64_t{2000}),
      "rollback hook",
      true
    ));
    if (false) {
      return v;
    }
    return fallback;
  }();
  const auto reg = st.reg;
  const auto owner = srv_owner(st);
  const auto saved = al_if(al_is_null(owner), [&]() { return nullptr; }, [&]() { return make_rollbacksnap(old, snap.old_state, app, snap.canary_deadline, true); });
  if (al_is_null(owner)) {
    (void)(srv_reg_cast(reg, RegSetCurrent{vsn, int64_t{0}}));
  }
  (void)(reg_audit_async(reg, al_sym("rollback"), failed, vsn, al_sym("rolled-back"), reason));
  return upd_srvstate(
    st,
    _entry(old),
    _app(app),
    _snap(saved),
    _rollbacks(al_fx_add(st.rollbacks, int64_t{1})),
    _last_error(reason)
  );
}

/// Replay an operation the new version already served on the old version, advancing the rollback
/// shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
/// reported (second) and the shadow keeps its last replayed state.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>> srv_shadow(SrvState<S, Q, R, K, X> st, RollbackSnap<S, Q, R, K, X> snap, ReloadPending<Q, R, K> item, int64_t ref, int64_t deadline) {
  const auto old_app = snap.replayed_state;
  const auto old_op = [&]() -> AlVal {
    const auto xar_m = item;
    if (const auto* xar_v = std::get_if<PendCall<Q, R, K>>(&xar_m)) {
      const auto req = xar_v->req;
      return DoCall{old_app, req};
    }
    if (const auto* xar_v = std::get_if<PendCast<Q, R, K>>(&xar_m)) {
      const auto msg = xar_v->msg;
      return DoCast{old_app, msg};
    }
    return nullptr;
  }();
  const auto shadow = srv_work(st, snap.old_entry, ref, old_op, deadline, "canary replay", false);
  (void)(shadow);
  if (false) {
    return std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>>{srv_replayed(snap, v), nullptr};
  }
  if (false) {
    return std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>>{srv_replayed(snap, v), nullptr};
  }
  if (false) {
    return std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>>{snap, why};
  }
  if (false) {
    return std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>>{snap, "unexpected replay reply"};
  }
  if (false) {
    return std::pair<RollbackSnap<S, Q, R, K, X>, std::optional<std::string>>{snap, why};
  }
  return {};
}

/// Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window.
// local
template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] RollbackSnap<S, Q, R, K, X> srv_replayed(RollbackSnap<S, Q, R, K, X> snap, S replayed) {
  return make_rollbacksnap(
    snap.old_entry,
    snap.old_state,
    replayed,
    snap.canary_deadline,
    nullptr
  );
}

/// Run on the new behavior, then replay each successful operation on the old behavior before
/// acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
/// A handler failure during the canary rolls back and retries on the old version; an operation that
/// could not be forwarded is rejected without a rollback (the new version never saw it).
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_business(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item, int64_t ref, bool retry) {
  const auto ent = st.entry;
  const auto app = st.app;
  const auto snap = st.snap;
  const auto canary = ((!al_is_null(snap)) && srv_canary_active(st));
  const auto deadline = deadline_in(int64_t{5000});
  const auto op = [&]() -> AlVal {
    const auto xar_m = item;
    if (const auto* xar_v = std::get_if<PendCall<Q, R, K>>(&xar_m)) {
      const auto req = xar_v->req;
      return DoCall{app, req};
    }
    if (const auto* xar_v = std::get_if<PendCast<Q, R, K>>(&xar_m)) {
      const auto msg = xar_v->msg;
      return DoCast{app, msg};
    }
    return nullptr;
  }();
  const auto result = srv_work(st, ent, ref, op, deadline, "handler", false);
  (void)(result);
  if (false) {
    return srv_reject(st, item, why);
  }
  if (false) {
    if (retry && al_truthy(canary) && (!al_is_null(snap))) {
      return srv_business(
        srv_restore(st, snap, al_fx_add(ref, int64_t{1}), al_cat("canary-crash: ", reason)),
        item,
        al_fx_add(ref, int64_t{2}),
        false
      );
    } else {
      return srv_reject(st, item, reason);
    }
  }
  if (false) {
    if (al_truthy(canary) && (!al_is_null(snap))) {
      const auto sh = srv_shadow(st, snap, item, al_fx_add(ref, int64_t{1}), deadline);
      const auto why = al_tail(sh);
      return srv_accept(
        al_if(al_is_null(why), [&]() { return st; }, [&]() { return srv_diverged(st, why); }),
        item,
        value,
        al_head(sh)
      );
    } else {
      return srv_accept(st, item, value, snap);
    }
  }
  return {};
}

/// Report a rejected operation without changing either application state.
// local
// effects: (!actors !try)
template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_reject(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item, std::string reason) {
  {
    const auto xar_m = item;
    bool xar_mdone = false;
    if (const auto* xar_v = std::get_if<PendCall<Q, R, K>>(&xar_m); !xar_mdone && xar_v != nullptr) {
      const auto ref = xar_v->ref;
      const auto from = xar_v->from;
      xar_mdone = true;
      (void)(srv_send(from, SrvCallFailed{ref, reason}));
    }
    if (!xar_mdone) {
      xar_mdone = true;
      (void)(nullptr);
    }
  }
  return srv_app(st, st.app, st.snap, reason);
}

/// Publish the result only after both new and rollback states have been computed.
// local
// effects: (!actors !try)
template <typename S, typename Q, typename R, typename K, typename X>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_accept(SrvState<S, Q, R, K, X> st, ReloadPending<Q, R, K> item, WorkValue<S, R> value, std::optional<RollbackSnap<S, Q, R, K, X>> snap) {
  const auto xar_m = value;
  if (const auto* xar_v = std::get_if<WorkCall<S, R>>(&xar_m)) {
    const auto app = xar_v->state;
    const auto answer = xar_v->reply;
    {
      const auto xar_m_2 = item;
      bool xar_mdone = false;
      if (const auto* xar_v_2 = std::get_if<PendCall<Q, R, K>>(&xar_m_2); !xar_mdone && xar_v_2 != nullptr) {
        const auto ref = xar_v_2->ref;
        const auto from = xar_v_2->from;
        xar_mdone = true;
        (void)(srv_send(from, SrvCallReply{ref, answer}));
      }
      if (!xar_mdone) {
        xar_mdone = true;
        (void)(nullptr);
      }
    }
    return srv_app(st, app, snap, st.last_error);
  }
  if (const auto* xar_v = std::get_if<WorkState<S, R>>(&xar_m)) {
    const auto app = xar_v->state;
    return srv_app(st, app, snap, st.last_error);
  }
  return srv_reject(st, item, "reload: unexpected handler reply");
}

/// Keep the original state on failed validation and record the reason without blocking the server.
// local
// effects: (!actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>> srv_transition_error(SrvState<S, Q, R, K, X> st, AlSym vsn, std::string reason) {
  (void)(reg_audit_async(
    st.reg,
    al_sym("rollback"),
    st.entry.version,
    vsn,
    al_sym("rolled-back"),
    reason
  ));
  return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{upd_srvstate(st, _rollbacks(al_fx_add(st.rollbacks, int64_t{1})), _last_error(reason)), res::err(reason)};
}

/// Registry lookup, migration and health check all share the caller's absolute deadline.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>> srv_run_transition(SrvState<S, Q, R, K, X> st, AlSym target, X extra, int64_t deadline, int64_t canary_ms, std::optional<AlPid<AlSym>> owner, bool down, int64_t ref) {
  const auto lease = st.lease;
  const auto limit = al_if((al_truthy(owner) && al_truthy(lease) && (lease.deadline < deadline)), [&]() { return lease.deadline; }, [&]() { return deadline; });
  const auto old = st.entry;
  const auto old_vsn = old.version;
  const auto app = st.app;
  const auto reg = st.reg;
  if (!(al_equal(owner, srv_owner(st)))) {
    return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{st, res::err("reload: another fleet owns the server")};
  } else if (remaining_ms(limit) == int64_t{0}) {
    return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{st, res::err("reload: upgrade deadline expired")};
  } else if (al_truthy(owner) && al_truthy(st.snap)) {
    return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{st, res::err("reload: fleet already upgraded this server")};
  } else {
    const auto ent = reg_get_before(reg, target, limit);
    if (al_is_null(ent)) {
      return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{st, res::err(al_cat("reload: target version unavailable: ", al_str(target)))};
    } else {
      (void)(srv_work(st, ent, ref, DoChange{old_vsn, app, extra}, limit, "code-change", false));
      if (false) {
        return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{st, res::err(why)};
      }
      if (false) {
        return srv_transition_error(st, target, err);
      }
      if (false) {
        (void)(srv_work(
          st,
          ent,
          al_fx_add(ref, int64_t{1}),
          DoHealth{migrated},
          limit,
          "health-check",
          false
        ));
        if (false) {
          return srv_transition_error(st, target, err);
        }
        if (false) {
          return srv_transition_error(st, target, why);
        }
        if (false) {
          const auto snap = make_rollbacksnap(old, app, app, deadline_in(canary_ms), nullptr);
          const auto next = upd_srvstate(
            st,
            _entry(ent),
            _app(migrated),
            _snap(snap),
            _ups(al_fx_add(st.ups, (down ? int64_t{0} : int64_t{1}))),
            _downs(al_fx_add(st.downs, (down ? int64_t{1} : int64_t{0}))),
            _last_error("")
          );
          if (remaining_ms(limit) == int64_t{0}) {
            return srv_transition_error(st, target, "reload: upgrade deadline expired");
          } else {
            if (al_is_null(owner)) {
              (void)(srv_reg_cast(reg, RegSetCurrent{target, int64_t{0}}));
            }
            (void)(reg_audit_async(
              reg,
              (down ? al_sym("downgrade") : al_sym("upgrade")),
              old_vsn,
              target,
              al_sym("ok"),
              "transition committed"
            ));
            return std::pair<SrvState<S, Q, R, K, X>, res::Result<AlSym, std::string>>{next, res::ok(target)};
          }
        }
        return srv_transition_error(st, target, "invalid health reply");
      }
      return srv_transition_error(st, target, "invalid migration reply");
    }
  }
}

/// A single self-tick drains one pending item, then yields to FIFO mailbox controls.
// local
// effects: (!actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool srv_kick(SrvState<S, Q, R, K, X> st) {
  if (srv_held(st) || (st.queue.count == int64_t{0})) {
    return false;
  } else {
    const ReloadSrvPid<S, Q, R, K, X> me = al_self();
    return srv_send(me, SrvDrain<AlVal, AlVal, AlVal, AlVal, AlVal>{});
  }
}

/// With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
/// snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
// local
// effects: !io
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_hold_unconfirmed(SrvState<S, Q, R, K, X> st, Lease lease) {
  return srv_app(
    srv_flow(st, make_lease(lease.owner, deadline_in(int64_t{1000}), lease.hold), st.queue),
    st.app,
    st.snap,
    "reload: fleet decision unconfirmed; holding staged version"
  );
}

/// An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
/// staged version on 'committed, and keeps holding while the registry answer is 'unknown.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] SrvState<S, Q, R, K, X> srv_expire(SrvState<S, Q, R, K, X> st, int64_t ref) {
  const auto lease = st.lease;
  const auto snap = st.snap;
  if (al_truthy(lease) && (remaining_ms(lease.deadline) == int64_t{0})) {
    const auto owner = lease.owner;
    const auto decision = al_if((al_truthy(owner) && al_truthy(snap) && (!al_truthy(snap.restored))), [&]() { return reg_fleet_decision(st.reg, owner); }, [&]() { return al_sym("released"); });
    if (al_eq(decision, al_sym("unknown"))) {
      return srv_hold_unconfirmed(st, lease);
    } else {
      const auto old = al_if((al_truthy(snap) && al_eq(decision, al_sym("aborted"))), [&]() { return srv_restore(st, snap, ref, "fleet lease expired"); }, [&]() { return st; });
      const auto released = srv_flow(old, std::nullopt, old.queue);
      const auto next = al_if(al_truthy(owner), [&]() { return srv_app(released, old.app, std::nullopt, old.last_error); }, [&]() { return released; });
      (void)(srv_kick(next));
      return next;
    }
  } else if (al_truthy(snap) && al_is_null(srv_owner(st)) && (!srv_canary_active(st))) {
    return srv_app(st, st.app, std::nullopt, st.last_error);
  } else {
    return st;
  }
}

/// Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
/// or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
// local
// effects: (!io !actors)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<ReloadSrvMsg<S, Q, R, K, X>> srv_next_msg(std::optional<Lease> lease) {
  if (al_is_null(lease)) {
    const auto xar_msg = al_recv(); // recv-match
    if (al_is_pair(xar_msg) &&
      al_eq(al_head(xar_msg), al_sym("exit")) &&
      (al_is_pair(al_tail(xar_msg)) &&
        (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
      return std::nullopt;
    }
    if (al_is_pair(xar_msg) &&
      al_eq(al_head(xar_msg), al_sym("down")) &&
      (al_is_pair(al_tail(xar_msg)) &&
        (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
      return std::nullopt;
    }
    const auto m = xar_msg;
    return m;
  } else {
    const auto xar_msg = al_recv_timeout(remaining_ms(lease.deadline)); // recv-match
    if (al_is_null(xar_msg)) {
      return std::nullopt;
    } else {
      const auto xar_m = al_at_c<1>(xar_msg);
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("exit")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        return std::nullopt;
      }
      if (al_is_pair(xar_m) &&
        al_eq(al_head(xar_m), al_sym("down")) &&
        (al_is_pair(al_tail(xar_m)) &&
          (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
        return std::nullopt;
      }
      const auto m = xar_m;
      return m;
    }
  }
}

/// Receive all public messages in order; only isolated worker completions use selective receive.
/// Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym srv_loop(SrvState<S, Q, R, K, X> st0, int64_t ref) {
  const auto st = srv_expire(st0, ref);
  const auto next = al_fx_add(ref, int64_t{8});
  const auto lease = st.lease;
  const auto qu = st.queue;
  const auto hold = srv_held(st);
  const auto msg = srv_next_msg(lease);
  if (al_is_null(msg)) {
    return srv_loop(st, next);
  } else {
    const auto xar_m = msg;
    if (const auto* xar_v = al_get_if<SrvCall>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto req = xar_v->req;
      const auto item = PendCall{ticket, from, req};
      return srv_loop(
        al_if((al_truthy(hold) || (qu.count > int64_t{0})), [&]() { return srv_enqueue(st, item); }, [&]() { return srv_business(st, item, al_fx_add(ref, int64_t{1}), true); }),
        next
      );
    }
    if (const auto* xar_v = al_get_if<SrvCast>(xar_m)) {
      const auto msg_2 = xar_v->msg;
      const auto item = PendCast{msg_2};
      return srv_loop(
        al_if((al_truthy(hold) || (qu.count > int64_t{0})), [&]() { return srv_enqueue(st, item); }, [&]() { return srv_business(st, item, al_fx_add(ref, int64_t{1}), true); }),
        next
      );
    }
    if (const auto* xar_v = al_get_if<SrvDrain>(xar_m)) {
      (void)xar_v;
      if (al_truthy(hold) || (qu.count == int64_t{0})) {
        return srv_loop(st, next);
      } else {
        const auto front = al_if(al_is_null(qu.front), [&]() { return al_reverse(qu.back); }, [&]() { return qu.front; });
        const auto back = al_if(al_is_null(qu.front), [&]() { return nullptr; }, [&]() { return qu.back; });
        const auto rest = make_reloadqueue(al_tail(front), back, al_fx_sub(qu.count, int64_t{1}));
        const auto after = srv_business(
          srv_flow(st, lease, rest),
          al_head(front),
          al_fx_add(ref, int64_t{1}),
          true
        );
        (void)(srv_kick(after));
        return srv_loop(after, next);
      }
    }
    if (const auto* xar_v = al_get_if<SrvUpgrade>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto target = xar_v->target_vsn;
      const auto extra = xar_v->extra;
      const auto deadline = xar_v->deadline;
      const auto canary = xar_v->canary_ms;
      const auto owner = xar_v->owner;
      const auto down = xar_v->downgrade;
      const auto tr = srv_run_transition(
        st,
        target,
        extra,
        deadline,
        canary,
        owner,
        al_truthy(down),
        al_fx_add(ref, int64_t{1})
      );
      (void)(srv_send(from, SrvUpgradeReply{ticket, al_tail(tr)}));
      return srv_loop(al_head(tr), next);
    }
    if (const auto* xar_v = al_get_if<SrvSuspend>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto deadline = xar_v->deadline;
      const auto expires = xar_v->lease;
      const auto owner = xar_v->owner;
      const auto new_hold = xar_v->hold;
      const auto ok = ((remaining_ms(deadline) > int64_t{0}) &&
        (remaining_ms(expires) > int64_t{0}) &&
        (al_is_null(lease) || al_equal(owner, lease.owner)));
      const auto base = al_if((al_truthy(ok) && al_truthy(owner) && al_is_null(lease)), [&]() { return srv_app(st, st.app, std::nullopt, st.last_error); }, [&]() { return st; });
      const auto after = al_if(al_truthy(ok), [&]() { return srv_flow(base, make_lease(owner, expires, new_hold), qu); }, [&]() { return st; });
      (void)(srv_send(from, SrvBoolReply{ticket, al_truthy(ok)}));
      if (al_truthy(ok) && al_truthy(hold) && (!al_truthy(new_hold))) {
        (void)(srv_kick(after));
      }
      return srv_loop(after, next);
    }
    if (const auto* xar_v = al_get_if<SrvRestoreSnapshot>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto owner = xar_v->owner;
      const auto snap = st.snap;
      const auto belongs = al_equal(owner, srv_owner(st));
      const auto outcome = [&]() -> AlVal {
        if (!al_truthy(belongs)) {
          return al_sym("restore-failed");
        } else if (al_is_null(snap)) {
          return al_sym("unchanged");
        } else if (al_truthy(snap.restored)) {
          return al_sym("already-restored");
        } else {
          return al_sym("restored");
        }
      }();
      const auto after = al_if((al_truthy(snap) && al_eq(outcome, al_sym("restored"))), [&]() { return srv_restore(st, snap, al_fx_add(ref, int64_t{1}), "fleet aborted"); }, [&]() { return st; });
      (void)(srv_send(from, SrvRestored{ticket, outcome}));
      return srv_loop(after, next);
    }
    if (const auto* xar_v = al_get_if<SrvResume>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto owner = xar_v->owner;
      const auto commit = xar_v->commit;
      const auto snap = st.snap;
      const auto ok = al_and(
        al_equal(owner, srv_owner(st)),
        [&]() -> AlVal {
          return al_or(
            al_is_null(owner),
            [&]() -> AlVal {
              return al_or(
                commit,
                [&]() -> AlVal {
                  return al_or(al_is_null(snap), [&]() -> AlVal { return snap.restored; });
                }
              );
            }
          );
        }
      );
      const auto base = al_if((al_truthy(ok) && al_truthy(owner)), [&]() { return srv_app(st, st.app, std::nullopt, st.last_error); }, [&]() { return st; });
      const auto after = al_if(al_truthy(ok), [&]() { return srv_flow(base, std::nullopt, qu); }, [&]() { return st; });
      (void)(srv_send(from, SrvBoolReply{ticket, al_truthy(ok)}));
      if (al_truthy(ok) && al_truthy(hold)) {
        (void)(srv_kick(after));
      }
      return srv_loop(after, next);
    }
    if (const auto* xar_v = al_get_if<SrvGetStatus>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      (void)(srv_send(from, SrvStatusReply{ticket, srv_make_status(st)}));
      return srv_loop(st, next);
    }
    if (const auto* xar_v = al_get_if<SrvGetFleetStatus>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      const auto owner = xar_v->owner;
      if (al_equal(owner, srv_owner(st))) {
        (void)(srv_send(from, SrvStatusReply{ticket, srv_make_status(st)}));
      } else {
        (void)(srv_send(from, SrvBoolReply{ticket, false}));
      }
      return srv_loop(st, next);
    }
    if (const auto* xar_v = al_get_if<SrvStop>(xar_m)) {
      const auto ticket = xar_v->ref;
      const auto from = xar_v->from;
      (void)(srv_send(from, SrvStopped{ticket}));
      return al_sym("stopped");
    }
    if (const auto* xar_v = al_get_if<SrvWorkStarted>(xar_m)) {
      const auto worker = xar_v->worker;
      (void)(sup::exit_actor(worker, al_sym("kill")));
      return srv_loop(st, next);
    }
    return srv_loop(st, next);
  }
}

/// Start a server using the registered version and an empty bounded queue.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<ReloadSrvPid<S, Q, R, K, X>, std::string> reload_server_start(ReloadRegPid<S, Q, R, K, X> reg, AlSym init_vsn, S app) {
  const auto ent = reload_get_version(reg, init_vsn);
  if (al_is_null(ent)) {
    return res::err(al_cat("reload-server-start: unknown version ", al_str(init_vsn)));
  } else {
    const ReloadQueue<Q, R, K> qu = make_reloadqueue(nullptr, nullptr, int64_t{0});
    const auto st = make_srvstate(
      reg,
      ent,
      app,
      nullptr,
      qu,
      nullptr,
      int64_t{0},
      int64_t{0},
      int64_t{0},
      "",
      int64_t{0}
    );
    const ReloadSrvPid<S, Q, R, K, X> srv = al_spawn([=]() -> AlVal {
      (void)(sup::trap_exit(true));
      return srv_loop(st, int64_t{1});
    }, nullptr);
    return res::ok(srv);
  }
}

/// A one-shot proxy watches the server through a removable link, absorbs late replies and
/// identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
/// the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym srv_rpc_proxy(ReloadSrvPid<S, Q, R, K, X> srv, std::type_identity_t<std::function<bool(AlPid<ReloadSrvReply<R>>)>> request, AlPid<ReloadSrvReply<R>> caller, int64_t deadline) {
  (void)(sup::trap_exit(true));
  (void)(sup::link(srv));
  const AlPid<ReloadSrvReply<R>> me = al_self();
  const AlPid<AlSym> tag = al_self();
  const auto sent = al_try([=]() -> bool {
    return al_truthy(request(me));
  });
  const auto answer = [&]() -> AlVal {
    if (al_is_vec(sent) && al_eq(al_at_c<0>(sent), al_sym("ok"))) {
      const auto xar_msg = al_recv_timeout(remaining_ms(deadline)); // recv-match
      if (al_is_null(xar_msg)) {
        return nullptr;
      } else {
        const auto xar_m = al_at_c<1>(xar_msg);
        if (al_is_pair(xar_m) &&
          al_eq(al_head(xar_m), al_sym("exit")) &&
          (al_is_pair(al_tail(xar_m)) &&
            (al_is_pair(al_tail(al_tail(xar_m))) && al_is_null(al_tail(al_tail(al_tail(xar_m))))))) {
          const auto p = al_head(al_tail(xar_m));
          if (al_equal(p, srv)) {
            return nullptr;
          }
        }
        const auto message = xar_m;
        return message;
      }
    } else {
      return SrvCallFailed{int64_t{0}, al_cat("reload: request not deliverable: ", try_err_str(sent))};
    }
  }();
  (void)(sup::unlink(srv));
  (void)(al_send(caller, SrvRpcDone{tag, answer}));
  return al_sym("done");
}

/// Drain stale proxy completions without mistaking one for this operation or resetting its timer.
// local
// effects: (!io !actors)
template <typename R = AlVal>
[[nodiscard]] std::optional<ReloadSrvReply<R>> srv_await_rpc(AlPid<AlSym> proxy, int64_t deadline) {
  const auto xar_msg = al_recv_timeout(remaining_ms(deadline)); // recv-match
  if (al_is_null(xar_msg)) {
    return std::nullopt;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<SrvRpcDone>(xar_m)) {
      const auto p = xar_v->proxy;
      const auto answer = xar_v->reply;
      if (al_equal(p, proxy)) {
        return answer;
      } else if (remaining_ms(deadline) == int64_t{0}) {
        return std::nullopt;
      } else {
        return srv_await_rpc(proxy, deadline);
      }
    }
    return std::nullopt;
  }
}

/// Use a small bounded grace for scheduling the proxy's final reply.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<ReloadSrvReply<R>> srv_rpc(ReloadSrvPid<S, Q, R, K, X> srv, std::type_identity_t<std::function<bool(AlPid<ReloadSrvReply<R>>)>> request, int64_t deadline) {
  const AlPid<ReloadSrvReply<R>> me = al_self();
  const AlPid<AlSym> proxy = al_spawn([=]() -> AlVal {
    return srv_rpc_proxy(srv, request, me, deadline);
  }, nullptr);
  return srv_await_rpc(proxy, al_fx_add(deadline, int64_t{100000000}));
}

/// Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
/// timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<R, std::string> reload_call_result(ReloadSrvPid<S, Q, R, K, X> srv, Q req, int64_t timeout_ms) {
  if (timeout_ms < int64_t{0}) {
    return res::err("reload: call timeout must be non-negative");
  } else if (timeout_ms == int64_t{0}) {
    return res::err("reload: call timed out (zero timeout; request not sent)");
  } else {
    const auto reply = srv_rpc(
      srv,
      [=](auto from) -> AlVal {
        return al_send(srv, SrvCall{int64_t{0}, al_narrow<AlPid<ReloadSrvReply<R>>>(from), req});
      },
      deadline_in(bounded_ms(timeout_ms, int64_t{0}))
    );
    const auto err = "reload: call timed out or server unavailable";
    if (al_is_null(reply)) {
      return res::err(err);
    } else {
      const auto xar_m = reply;
      if (const auto* xar_v = al_get_if<SrvCallReply>(xar_m)) {
        const auto val = xar_v->val;
        return res::ok(val);
      }
      if (const auto* xar_v = al_get_if<SrvCallFailed>(xar_m)) {
        const auto reason = xar_v->reason;
        return res::err(reason);
      }
      return res::err(err);
    }
  }
}

/// Preserve the optional-value call API, rejecting negative timeouts without sending anything.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<R> reload_call(ReloadSrvPid<S, Q, R, K, X> srv, Q req, int64_t timeout_ms) {
  (void)(reload_call_result(srv, req, timeout_ms));
  if (false) {
    return val;
  }
  return std::nullopt;
}

/// Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering.
// effects: !actors
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_cast(ReloadSrvPid<S, Q, R, K, X> srv, K msg) {
  return al_truthy(al_send(srv, SrvCast{msg}));
}

/// Use the deadline computed before enqueue for both the server and its caller.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<AlSym, std::string> request_upgrade(ReloadSrvPid<S, Q, R, K, X> srv, AlSym vsn, X extra, int64_t timeout_ms, int64_t canary, std::optional<AlPid<AlSym>> owner, bool down) {
  const auto deadline = deadline_in(bounded_ms(timeout_ms, int64_t{5000}));
  const auto window = bounded_ms(canary, int64_t{0});
  const auto err = res::err("reload: upgrade reply timed out or server unavailable");
  return srv_call_rpc(
    srv,
    SrvUpgrade{int64_t{0}, _x_from, vsn, extra, deadline, window, owner, down},
    al_fx_add(deadline, int64_t{100000000}),
    err,
    SrvUpgradeReply{_, outcome},
    outcome
  );
}

/// Migrate and health-check under one caller deadline, optionally protecting canary writes.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<AlSym, std::string> reload_upgrade(ReloadSrvPid<S, Q, R, K, X> srv, AlSym vsn, X extra, int64_t timeout_ms, int64_t canary_ms) {
  return request_upgrade(srv, vsn, extra, timeout_ms, canary_ms, std::nullopt, false);
}

/// Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<AlSym, std::string> reload_downgrade(ReloadSrvPid<S, Q, R, K, X> srv, AlSym vsn, X extra, int64_t timeout_ms) {
  return request_upgrade(srv, vsn, extra, timeout_ms, int64_t{0}, std::nullopt, true);
}

/// Reserve or suspend only while this request's deadline and requested lease are still live.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool request_suspend(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms, int64_t lease_ms, std::optional<AlPid<AlSym>> owner, bool hold) {
  const auto deadline = deadline_in(bounded_ms(timeout_ms, int64_t{5000}));
  const auto lease = deadline_in(lease_ms);
  return al_truthy(srv_call_rpc(
    srv,
    SrvSuspend{int64_t{0}, _x_from, deadline, lease, owner, hold},
    deadline,
    nullptr,
    SrvBoolReply{_, al_truthy(ok)},
    ok
  ));
}

/// Buffer business traffic until explicitly resumed or the positive suspend lease elapses.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_suspend_lease(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms, int64_t lease_ms) {
  return ((lease_ms > int64_t{0}) &&
    request_suspend(
      srv,
      timeout_ms,
      bounded_ms(lease_ms, int64_t{30000}),
      std::nullopt,
      true
    ));
}

/// Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_suspend(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms) {
  return reload_suspend_lease(srv, timeout_ms, int64_t{30000});
}

/// End a reservation only for its owner and never release an unrestored abort snapshot.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool request_resume(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms, std::optional<AlPid<AlSym>> owner, bool commit) {
  return al_truthy(srv_call_rpc(
    srv,
    SrvResume{int64_t{0}, _x_from, owner, commit},
    deadline_in(bounded_ms(timeout_ms, int64_t{5000})),
    nullptr,
    SrvBoolReply{_, al_truthy(ok)},
    ok
  ));
}

/// Resume pending work in FIFO order without waiting for handlers to finish.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_resume(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms) {
  return request_resume(srv, timeout_ms, std::nullopt, false);
}

/// Query committed live status, or return nil if the server does not respond.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<ReloadStatus> reload_status(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms) {
  return srv_call_rpc(
    srv,
    SrvGetStatus{int64_t{0}, _x_from},
    deadline_in(bounded_ms(timeout_ms, int64_t{5000})),
    nullptr,
    SrvStatusReply{_, st},
    st
  );
}

/// Stop at the next FIFO control opportunity, even when business traffic is suspended.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_server_stop(ReloadSrvPid<S, Q, R, K, X> srv, int64_t timeout_ms) {
  return al_truthy(srv_call_rpc(
    srv,
    SrvStop{int64_t{0}, _x_from},
    deadline_in(bounded_ms(timeout_ms, int64_t{5000})),
    nullptr,
    SrvStopped{_},
    true
  ));
}

/// Kill servers started by a fleet start that failed part-way, so no orphan keeps running.
// local
// effects: !actors
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool fleet_kill_all(std::vector<ReloadSrvPid<S, Q, R, K, X>> srvs) {
  if (al_list_empty(srvs)) {
    return true;
  } else {
    (void)(sup::exit_actor(al_head(srvs), al_sym("kill")));
    return fleet_kill_all(al_tail(srvs));
  }
}

/// Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
/// started are killed before the error is returned.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<std::vector<ReloadSrvPid<S, Q, R, K, X>>, std::string> fleet_start_loop(ReloadRegPid<S, Q, R, K, X> reg, AlSym init_vsn, S init_state, int64_t rem, std::vector<ReloadSrvPid<S, Q, R, K, X>> acc) {
  if (rem <= int64_t{0}) {
    return res::ok(al_reverse(acc));
  } else {
    (void)(reload_server_start(reg, init_vsn, init_state));
    if (false) {
      (void)(fleet_kill_all(acc));
      return res::err(e);
    }
    if (false) {
      return fleet_start_loop(
        reg,
        init_vsn,
        init_state,
        al_fx_sub(rem, int64_t{1}),
        al_cons(srv, acc)
      );
    }
    return {};
  }
}

/// Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none).
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<std::vector<ReloadSrvPid<S, Q, R, K, X>>, std::string> reload_fleet_start(ReloadRegPid<S, Q, R, K, X> reg, AlSym init_vsn, S init_state, int64_t count) {
  if (count <= int64_t{0}) {
    return res::err("reload-fleet-start: count must be positive");
  } else {
    return fleet_start_loop(reg, init_vsn, init_state, count, {});
  }
}

/// Stop all worker actors in a fleet.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool reload_fleet_stop(std::vector<ReloadSrvPid<S, Q, R, K, X>> workers, int64_t timeout_ms) {
  if (al_list_empty(workers)) {
    return true;
  } else {
    (void)(reload_server_stop(al_head(workers), timeout_ms));
    return reload_fleet_stop(al_tail(workers), timeout_ms);
  }
}

/// Scan workers against seen map in O(N) to detect duplicate pids.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool fleet_dup_go(std::vector<ReloadSrvPid<S, Q, R, K, X>> workers, std::unordered_map<ReloadSrvPid<S, Q, R, K, X>, bool> seen) {
  if (al_list_empty(workers)) {
    return false;
  } else {
    const auto w = al_head(workers);
    if (al_has(seen, w)) {
      return true;
    } else {
      return fleet_dup_go(al_tail(workers), al_put(seen, w, true));
    }
  }
}

/// True when some pid occurs twice in the worker list in O(N).
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] bool fleet_dup_p(std::vector<ReloadSrvPid<S, Q, R, K, X>> workers) {
  return fleet_dup_go(workers, AlMap{});
}

/// Reserve and query every worker before starting migration; nil status is a failure, not a skip.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::vector<FleetItem<S, Q, R, K, X>> fleet_reserve(std::vector<ReloadSrvPid<S, Q, R, K, X>> workers, AlPid<AlSym> owner, int64_t timeout, int64_t lease_ms, bool probe_first, bool blocked, std::vector<FleetItem<S, Q, R, K, X>> rev) {
  if (al_list_empty(workers)) {
    return al_reverse(rev);
  } else {
    const auto w = al_head(workers);
    const auto status = al_if(blocked, [&]() { return nullptr; }, [&]() { return reload_status(w, timeout); });
    const auto reserved = ((!al_is_null(status)) && request_suspend(w, timeout, lease_ms, owner, (!probe_first)));
    const auto err = [&]() -> AlVal {
      if (blocked) {
        return "";
      } else if (al_is_null(status)) {
        return "worker status unavailable";
      } else if (!al_truthy(reserved)) {
        return "worker reservation failed";
      } else {
        return "";
      }
    }();
    const auto row = make_fleetitem(w, reserved, al_sym("not-attempted"), err);
    return fleet_reserve(
      al_tail(workers),
      owner,
      timeout,
      lease_ms,
      false,
      (blocked || (!al_truthy(reserved))),
      al_cons(row, rev)
    );
  }
}

/// Find the first failed phase, retaining other workers' independent outcomes in the report.
// local
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::string fleet_first_error(std::vector<FleetItem<S, Q, R, K, X>> items) {
  if (al_list_empty(items)) {
    return "";
  } else if (!(al_equal(al_head(items).error, ""))) {
    return al_head(items).error;
  } else {
    return fleet_first_error(al_tail(items));
  }
}

/// Catch probe exceptions and verify the canary still serves the new version after the probe.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::string fleet_probe(ReloadSrvPid<S, Q, R, K, X> w, AlSym target, int64_t timeout, std::optional<std::function<res::Result<bool, std::string>(ReloadSrvPid<S, Q, R, K, X>)>> probe) {
  const auto err = [&]() -> AlVal {
    if (al_is_null(probe)) {
      return "";
    } else {
      const auto tr = al_try([=]() -> AlVal {
        return probe(w);
      });
      if (al_eq(al_at_c<0>(tr), al_sym("ok"))) {
        (void)(al_at_c<1>(tr));
        if (false) {
          if (al_truthy(ok)) {
            return "";
          } else {
            return "canary probe returned false";
          }
        }
        if (false) {
          return e;
        }
        return nullptr;
      } else {
        return try_err_str(tr);
      }
    }
  }();
  if (!(al_equal(err, ""))) {
    return err;
  } else {
    const auto status = reload_status(w, timeout);
    if (al_is_null(status)) {
      return "canary status unavailable";
    } else if (!(al_eq(target, status.version))) {
      return "canary rolled back";
    } else {
      return "";
    }
  }
}

/// Upgrade held workers; only the first canary is allowed to serve traffic before the decision.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::vector<FleetItem<S, Q, R, K, X>> fleet_migrate(std::vector<FleetItem<S, Q, R, K, X>> items, AlPid<AlSym> owner, AlSym target, X extra, int64_t timeout, int64_t lease_ms, int64_t canary_ms, bool probe_first, std::optional<std::function<res::Result<bool, std::string>(ReloadSrvPid<S, Q, R, K, X>)>> probe, std::vector<FleetItem<S, Q, R, K, X>> rev) {
  if (al_list_empty(items)) {
    return al_reverse(rev);
  } else {
    const auto row = al_head(items);
    const auto w = row.worker;
    (void)(request_upgrade(w, target, extra, timeout, canary_ms, owner, false));
    if (false) {
      return al_append(al_reverse(al_cons(make_fleetitem(w, true, al_sym("failed"), e), rev)), al_tail(items));
    }
    if (false) {
      const auto probe_err = al_if(probe_first, [&]() { return fleet_probe(w, target, timeout, probe); }, [&]() { return ""; });
      const auto err = [&]() -> AlVal {
        if (probe_first &&
          (!(request_suspend(w, timeout, lease_ms, owner, true))) &&
          al_equal(probe_err, "")) {
          return "canary could not be held";
        } else {
          return probe_err;
        }
      }();
      const auto next = make_fleetitem(w, true, al_sym("upgraded"), err);
      if (al_equal(err, "")) {
        return fleet_migrate(
          al_tail(items),
          owner,
          target,
          extra,
          timeout,
          lease_ms,
          canary_ms,
          false,
          probe,
          al_cons(next, rev)
        );
      } else {
        return al_append(al_reverse(al_cons(next, rev)), al_tail(items));
      }
    }
    return {};
  }
}

/// Ensure the held worker still belongs to this transaction when checking its version.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::optional<ReloadStatus> request_fleet_status(ReloadSrvPid<S, Q, R, K, X> srv, AlPid<AlSym> owner, int64_t timeout) {
  return srv_call_rpc(
    srv,
    SrvGetFleetStatus{int64_t{0}, _x_from, owner},
    deadline_in(timeout),
    nullptr,
    SrvStatusReply{_, st},
    st
  );
}

/// Check every held worker and reject missing status or uncommitted versions before publication.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::vector<FleetItem<S, Q, R, K, X>> fleet_ready(std::vector<FleetItem<S, Q, R, K, X>> items, AlPid<AlSym> owner, AlSym target, int64_t timeout, std::vector<FleetItem<S, Q, R, K, X>> rev) {
  if (al_list_empty(items)) {
    return al_reverse(rev);
  } else {
    const auto row = al_head(items);
    const auto w = row.worker;
    const auto st = request_fleet_status(w, owner, timeout);
    const auto err = [&]() -> AlVal {
      if (al_is_null(st)) {
        return "worker status unavailable before commit";
      } else if (!al_truthy(st.suspended)) {
        return "worker lost its suspension before commit";
      } else if ((!(al_eq(st.version, target))) || (!al_truthy(st.canary_active))) {
        return "worker did not retain staged target version";
      } else {
        return "";
      }
    }();
    return fleet_ready(
      al_tail(items),
      owner,
      target,
      timeout,
      al_cons(make_fleetitem(w, true, row.upgrade, err), rev)
    );
  }
}

/// Ask the worker to restore its own saved entry and state, and distinguish failure from no-op.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] AlSym request_restore(ReloadSrvPid<S, Q, R, K, X> srv, AlPid<AlSym> owner, int64_t timeout) {
  return srv_call_rpc(
    srv,
    SrvRestoreSnapshot{int64_t{0}, _x_from, owner},
    deadline_in(timeout),
    al_sym("restore-failed"),
    SrvRestored{_, outcome},
    outcome
  );
}

/// Verify restore and resume independently, and report unavailable versions explicitly as nil.
// local
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] std::vector<FleetWorkerOutcome> fleet_finish(std::vector<FleetItem<S, Q, R, K, X>> items, AlPid<AlSym> owner, int64_t timeout, AlSym decision, std::vector<FleetWorkerOutcome> rev) {
  if (al_list_empty(items)) {
    return al_reverse(rev);
  } else {
    const auto row = al_head(items);
    const auto w = row.worker;
    const auto reserved = row.reserved;
    const auto rollback = al_if((al_truthy(reserved) && al_eq(decision, al_sym("aborted"))), [&]() { return request_restore(w, owner, timeout); }, [&]() { return al_sym("not-requested"); });
    const auto status = reload_status(w, timeout);
    const auto version = al_if(al_is_null(status), [&]() { return nullptr; }, [&]() { return status.version; });
    const auto resumed = [&]() -> AlVal {
      if (!al_truthy(reserved)) {
        return al_sym("not-requested");
      } else if (al_eq(decision, al_sym("unknown"))) {
        return al_sym("deferred-to-lease");
      } else if (request_resume(w, timeout, owner, al_eq(decision, al_sym("committed")))) {
        return al_sym("resumed");
      } else {
        return al_sym("resume-failed");
      }
    }();
    const auto outcome = make_fleetworkeroutcome(version, row.upgrade, rollback, resumed, row.error);
    return fleet_finish(al_tail(items), owner, timeout, decision, al_cons(outcome, rev));
  }
}

/// Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report.
// local
[[nodiscard]] std::tuple<int64_t, int64_t, bool> fleet_summary(std::vector<FleetWorkerOutcome> rows, int64_t ups, int64_t backs, bool clean) {
  if (al_list_empty(rows)) {
    return std::make_tuple(ups, backs, clean);
  } else {
    const auto row = al_head(rows);
    const auto rb = row.rollback;
    const auto resume = row.resume;
    return fleet_summary(
      al_tail(rows),
      al_fx_add(ups, (al_eq(row.upgrade, al_sym("upgraded")) ? int64_t{1} : int64_t{0})),
      al_fx_add(backs, ((al_eq(rb, al_sym("restored")) || al_eq(rb, al_sym("already-restored"))) ? int64_t{1} : int64_t{0})),
      (clean &&
        (!(al_eq(rb, al_sym("restore-failed")))) &&
        (!(al_eq(resume, al_sym("resume-failed")))) &&
        (!al_is_null(row.version)))
    );
  }
}

/// Roll out atomically or canary-first. The fleet canary protects writes through the decision;
/// once committed, individual workers do not roll back independently. Invalid requests return Err.
/// Attempted rollouts return a report in input order. Committed and completed differ if registry
/// publication succeeded but a worker's resume could not be confirmed.
// effects: (!io !actors !try)
template <typename S = AlVal, typename Q = AlVal, typename R = AlVal, typename K = AlVal, typename X = AlVal>
[[nodiscard]] res::Result<FleetUpgradeReport, std::string> reload_fleet_upgrade(ReloadRegPid<S, Q, R, K, X> reg, std::vector<ReloadSrvPid<S, Q, R, K, X>> workers, AlSym target, X extra, AlSym strategy, int64_t timeout_ms, int64_t canary_ms, std::optional<std::function<res::Result<bool, std::string>(ReloadSrvPid<S, Q, R, K, X>)>> probe) {
  if (al_list_empty(workers)) {
    return res::err("reload-fleet-upgrade: empty worker fleet");
  } else if (!(al_eq(strategy, al_sym("atomic")) || al_eq(strategy, al_sym("canary")))) {
    return res::err("reload-fleet-upgrade: unknown strategy");
  } else if (fleet_dup_p(workers)) {
    return res::err("reload-fleet-upgrade: duplicate worker pid");
  } else {
    const AlPid<AlSym> owner = al_spawn([=]() -> AlVal {
      return al_sym("fleet-token");
    }, nullptr);
    const auto timeout = al_if((timeout_ms <= int64_t{0}), [&]() { return int64_t{5000}; }, [&]() { return bounded_ms(timeout_ms, int64_t{5000}); });
    const auto lease_ms = bounded_ms(
      (int64_t{30000} + ((int64_t{8} + (int64_t{10} * al_len(workers))) * timeout)),
      int64_t{86400000}
    );
    const auto canary = al_eq(strategy, al_sym("canary"));
    const auto old = reload_current_version(reg);
    const auto reserved = fleet_reserve(workers, owner, timeout, lease_ms, al_truthy(canary), false, {});
    const auto migrated = [&]() -> AlVal {
      if (al_equal(fleet_first_error(reserved), "")) {
        return fleet_migrate(
          reserved,
          owner,
          target,
          extra,
          timeout,
          lease_ms,
          canary_ms,
          al_truthy(canary),
          probe,
          {}
        );
      } else {
        return reserved;
      }
    }();
    const auto ready = al_if(al_equal(fleet_first_error(migrated), ""), [&]() { return fleet_ready(migrated, owner, target, timeout, {}); }, [&]() { return migrated; });
    const auto reason = fleet_first_error(ready);
    const auto decision = al_if(al_equal(reason, ""), [&]() { return reg_commit_fleet(reg, owner, target, timeout); }, [&]() { return al_sym("aborted"); });
    const auto committed = al_eq(decision, al_sym("committed"));
    const auto rows = fleet_finish(ready, owner, timeout, decision, {});
    const auto [up, back, clean] = fleet_summary(rows, int64_t{0}, int64_t{0}, true);
    const auto err = [&]() -> AlVal {
      if (!(al_equal(reason, ""))) {
        return reason;
      } else if (al_eq(decision, al_sym("unknown"))) {
        return "registry decision unconfirmed; cleanup deferred to lease";
      } else if (!al_truthy(committed)) {
        return "registry rejected commit";
      } else if (!al_truthy(clean)) {
        return "worker cleanup unconfirmed";
      } else {
        return "";
      }
    }();
    if (al_truthy(committed) && al_truthy(clean)) {
      (void)(otp::gen_cast(reg, RegForgetFleet{owner}));
    }
    (void)(reg_record_audit(
      reg,
      (al_truthy(committed) ? al_sym("fleet-upgrade") : al_sym("fleet-abort")),
      old,
      target,
      (al_truthy(committed) ? al_sym("ok") : al_sym("aborted")),
      al_cat(err, "; restored=", al_str(back))
    ));
    return res::ok(
      make_fleetupgradereport(
        strategy,
        target,
        up,
        back,
        committed,
        al_and(committed, [&]() -> AlVal { return clean; }),
        err,
        rows
      )
    );
  }
}

}  // namespace acr_reload

