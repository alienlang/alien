// [Alien pure view (cpp) | 34 fns, 3 structs | 21 effectful]
// effects: spawn=2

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
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }
inline AlVal al_recv() { return nullptr; }
inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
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

namespace acr_grpc_tls {

// export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

// namespace net = acr_net  (import acr_net)
// namespace h2 = acr_h2  (import acr_h2)
// namespace tls = acr_tls  (import acr_tls)
// namespace tpq = acr_tls_pqc  (import acr_tls_pqc)
// namespace gc = acr_grpc_codec  (import acr_grpc_codec)
// namespace sup = acr_supervisor  (import acr_supervisor)

/// A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence.
struct GrpcTlsDir {
  std::string secret;
  std::string key;
  std::string iv;
  int64_t seq_hi;
  int64_t seq_lo;
  int64_t cipher;
  int64_t key_slot;
  int64_t sec_slot;
};

[[nodiscard]] inline GrpcTlsDir make_grpctlsdir(std::string secret, std::string key, std::string iv, int64_t seq_hi, int64_t seq_lo, int64_t cipher, int64_t key_slot, int64_t sec_slot) {
  return GrpcTlsDir{std::move(secret), std::move(key), std::move(iv), std::move(seq_hi), std::move(seq_lo), std::move(cipher), std::move(key_slot), std::move(sec_slot)};
}

/// A bounded in-progress post-handshake message, with fragments held newest first.
struct GrpcTlsPost {
  std::vector<std::string> parts;
  int64_t have;
  int64_t need;
};

[[nodiscard]] inline GrpcTlsPost make_grpctlspost(std::vector<std::string> parts, int64_t have, int64_t need) {
  return GrpcTlsPost{std::move(parts), std::move(have), std::move(need)};
}

/// Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
/// KeyUpdate, or the reader's report that the peer requested one.
struct GrpcTlsKeyUpdate {
  bool request_peer;
};

struct GrpcTlsPeerUpdated {};

using GrpcTlsCtl = std::variant<GrpcTlsKeyUpdate, GrpcTlsPeerUpdated>;

struct GrpcTlsDir;
struct GrpcTlsPost;
[[nodiscard]] AlSym tls_writer_update(int64_t fd, std::optional<GrpcTlsDir> d, bool closed, bool request);

/// Catch mailbox-full errors on control paths that must still release ownership.
// effects: (!actors !try)
template <typename M = AlVal>
[[nodiscard]] bool grpc_send(AlPid<M> to, M msg) {
  const auto r = al_try([=]() -> bool {
    (void)(al_send(to, msg));
    return true;
  });
  return (al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")));
}

/// Create an I/O deadline once, not once per record or TCP wait.
// effects: !io
[[nodiscard]] int64_t tls_until(int64_t ms) {
  if (ms < int64_t{0}) {
    return int64_t{-1};
  } else {
    return al_fx_add(net::acr_monotonic_ns(), al_fx_mul(gc::imin(ms, int64_t{86400000}), int64_t{1000000}));
  }
}

/// Get the remaining budget for a record-layer socket operation.
// effects: !io
[[nodiscard]] int64_t tls_left(int64_t until) {
  if (until < int64_t{0}) {
    return int64_t{-1};
  } else {
    return gc::ms_until(until, net::acr_monotonic_ns());
  }
}

/// Reserve the final record number to detect exhaustion before nonce reuse.
[[nodiscard]] bool tls_dir_live(GrpcTlsDir d) {
  return (!((d.seq_hi == int64_t{4294967295LL}) && (d.seq_lo == int64_t{4294967295LL})));
}

/// Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum.
// local
[[nodiscard]] bool tls_dir_count_ge(GrpcTlsDir d, int64_t n) {
  const auto hi = al_shr(n, int64_t{32});
  return ((d.seq_hi > hi) || ((d.seq_hi == hi) && (d.seq_lo >= (n & int64_t{4294967295LL}))));
}

/// Effective key-length tag of a direction for RFC 8446 5.5 record budgets.
// local
[[nodiscard]] int64_t tls_dir_klen(GrpcTlsDir d) {
  if (d.key_slot > int64_t{0}) {
    return tpq::tls_slot_klen_tag(d.cipher);
  } else {
    return al_len(d.key);
  }
}

/// Wipe a direction's SecretSlots deterministically on actor exit/teardown.
// local
[[nodiscard]] bool tls_dir_wipe_bang(GrpcTlsDir d) {
  return al_truthy(tpq::tls_slot_wipe_all_bang(d.key_slot, d.sec_slot, int64_t{0}, int64_t{0}));
}

/// The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit).
// local
[[nodiscard]] bool tls_dir_tx_full(GrpcTlsDir d) {
  return tls_dir_count_ge(
    d,
    al_fx_sub(tls::acr_tls_record_limit(tls_dir_klen(d), nullptr), int64_t{1})
  );
}

/// Advance after exactly one successfully authenticated or transmitted record.
[[nodiscard]] GrpcTlsDir tls_dir_next(GrpcTlsDir d) {
  const auto lo = al_fx_add(d.seq_lo, int64_t{1});
  if (lo > int64_t{4294967295LL}) {
    return grpctlsdir_with_seq_hi(
      grpctlsdir_with_seq_lo(d, int64_t{0}),
      al_fx_add(d.seq_hi, int64_t{1})
    );
  } else {
    return grpctlsdir_with_seq_lo(d, lo);
  }
}

/// KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0.
[[nodiscard]] GrpcTlsDir tls_dir_rotate(GrpcTlsDir d) {
  if (d.sec_slot > int64_t{0}) {
    const auto nx = tpq::tls_slot_next_traffic(d.cipher, d.sec_slot, d.key_slot);
    return make_grpctlsdir(
      "",
      "",
      al_at_c<2>(nx),
      int64_t{0},
      int64_t{0},
      d.cipher,
      al_at_c<1>(nx),
      al_at_c<0>(nx)
    );
  } else {
    const auto nx = tpq::tls_next_traffic(d.secret, d.key);
    return make_grpctlsdir(
      al_at_c<0>(nx),
      al_at_c<1>(nx),
      al_at_c<2>(nx),
      int64_t{0},
      int64_t{0},
      d.cipher,
      int64_t{0},
      int64_t{0}
    );
  }
}

/// XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
[[nodiscard]] std::string tls_nonce_xor(std::string iv, std::string seq, int64_t i, Strbuf sb) {
  if (i >= int64_t{12}) {
    return strbuf_to_str(sb);
  } else {
    return tls_nonce_xor(
      iv,
      seq,
      al_fx_add(i, int64_t{1}),
      strbuf_push_byte_bang(sb, (al_at(iv, i) ^ al_at(seq, i)))
    );
  }
}

/// Derive the nonce from the current direction's record sequence.
// local
[[nodiscard]] std::string tls_dir_nonce(GrpcTlsDir d) {
  return tls_nonce_xor(
    d.iv,
    al_cat(gc::u32_be(int64_t{0}), gc::u32_be(d.seq_hi), gc::u32_be(d.seq_lo)),
    int64_t{0},
    strbuf_new(int64_t{12})
  );
}

/// Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD.
// effects: !io
[[nodiscard]] bool tls_record_write(int64_t fd, GrpcTlsDir d, int64_t typ, std::string body, int64_t until) {
  if ((!tls_dir_live(d)) ||
    tls_dir_count_ge(d, tls::acr_tls_record_limit(tls_dir_klen(d), nullptr))) {
    return false;
  } else {
    const auto nonce = tls_dir_nonce(d);
    const auto header = al_cat(al_bytes_byte(int64_t{23}), gc::u16_be(int64_t{771}), gc::u16_be(al_fx_add(al_len(body), int64_t{17})));
    const auto inner = al_cat(body, al_bytes_byte(typ));
    const auto ct = al_if((d.key_slot > int64_t{0}), [&]() { return tpq::tls_slot_seal(d.cipher, d.key_slot, nonce, header, inner); }, [&]() { return tpq::tls_record_seal(d.key, nonce, header, inner); });
    const auto wire = al_cat(header, ct);
    const auto left = tls_left(until);
    return ((!(left == int64_t{0})) && al_equal(net::acr_tcp_write_opt(fd, wire, left), al_len(wire)));
  }
}

/// Emit one KeyUpdate under the old key; return the next write epoch only on success.
// effects: !io
[[nodiscard]] std::optional<GrpcTlsDir> tls_write_update(int64_t fd, GrpcTlsDir d, bool request, int64_t until) {
  if (tls_record_write(
    fd,
    d,
    int64_t{22},
    al_cat(al_bytes_byte(int64_t{24}), gc::u32_be((request ? int64_t{257} : int64_t{256}))),
    until
  )) {
    return tls_dir_rotate(d);
  } else {
    return std::nullopt;
  }
}

/// Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
/// temporary buffer every call).
// local
[[nodiscard]] int64_t tls_read_chunk() {
  return int64_t{4096};
}

/// Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
/// once; nil on EOF, error or deadline.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tls_fill_loop(int64_t fd, int64_t have, int64_t n, int64_t until, std::vector<std::string> acc) {
  if (have >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto left = tls_left(until);
    const auto c = al_if((left == int64_t{0}), [&]() { return nullptr; }, [&]() { return net::acr_tcp_read_opt(fd, tls_read_chunk(), left); });
    if (al_is_null(c) || (al_len(c) == int64_t{0})) {
      return std::nullopt;
    } else {
      return tls_fill_loop(fd, al_fx_add(have, al_len(c)), n, until, al_cons(c, acc));
    }
  }
}

/// Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
/// (or several queued ones) costs one read instead of two.
// local
// effects: !io
[[nodiscard]] std::optional<std::string> tls_fill(int64_t fd, std::string raw, int64_t n, int64_t until) {
  if (al_len(raw) >= n) {
    return raw;
  } else {
    return tls_fill_loop(fd, al_len(raw), n, until, std::vector<std::string>{raw});
  }
}

/// Remove authenticated padding and reject invalid inner types or oversized content.
// local
[[nodiscard]] std::optional<std::pair<int64_t, std::string>> tls_inner(std::string s, int64_t i) {
  if (i < int64_t{0}) {
    return std::nullopt;
  } else {
    const auto typ = al_at(s, i);
    if (typ == int64_t{0}) {
      return tls_inner(s, al_fx_sub(i, int64_t{1}));
    } else if ((i <= int64_t{16384}) &&
      ((typ == int64_t{23}) ||
        ((i > int64_t{0}) && ((typ == int64_t{21}) || (typ == int64_t{22}))))) {
      return al_cons(typ, al_sub(s, int64_t{0}, i));
    } else {
      return std::nullopt;
    }
  }
}

/// Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
/// needed), returning its (type . content) and the unconsumed input, or nil.
// effects: !io
[[nodiscard]] std::optional<std::pair<std::pair<int64_t, std::string>, std::string>> tls_record_read(int64_t fd, GrpcTlsDir d, std::string raw, int64_t until) {
  const auto buf = [&]() -> AlVal {
    if (tls_dir_live(d) &&
      (!(tls_dir_count_ge(d, tls::acr_tls_record_limit(tls_dir_klen(d), true))))) {
      return tls_fill(fd, raw, int64_t{5}, until);
    } else {
      return nullptr;
    }
  }();
  if (al_is_null(buf) ||
    (!(al_at_c<0>(buf) == int64_t{23})) ||
    (!(gc::rd_u16(buf, int64_t{1}) == int64_t{771}))) {
    return std::nullopt;
  } else {
    const auto n = gc::rd_u16(buf, int64_t{3});
    const auto all = al_if(((n >= int64_t{17}) && (n <= int64_t{16640})), [&]() { return tls_fill(fd, buf, al_fx_add(int64_t{5}, n), until); }, [&]() { return nullptr; });
    if (al_is_null(all)) {
      return std::nullopt;
    } else {
      const auto header = al_sub(all, int64_t{0}, int64_t{5});
      const auto wire = al_sub(all, int64_t{5}, al_fx_add(int64_t{5}, n));
      const auto nonce = tls_dir_nonce(d);
      const auto inner = al_if((d.key_slot > int64_t{0}), [&]() { return tpq::tls_slot_open(d.cipher, d.key_slot, nonce, header, wire); }, [&]() { return tpq::tls_record_open(d.key, nonce, header, wire); });
      const auto rec = al_if(al_is_null(inner), [&]() { return nullptr; }, [&]() { return tls_inner(inner, al_fx_sub(al_len(inner), int64_t{1})); });
      if (al_is_null(rec)) {
        return std::nullopt;
      } else {
        return al_cons(rec, al_sub(all, al_fx_add(int64_t{5}, n), al_len(all)));
      }
    }
  }
}

/// Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
// local
[[nodiscard]] bool tls_ticket_extensions(std::string msg, int64_t off, int64_t end) {
  if (off == end) {
    return true;
  } else if (al_fx_add(off, int64_t{4}) > end) {
    return false;
  } else {
    return tls_ticket_extensions(
      msg,
      al_fx_add(al_fx_add(off, int64_t{4}), gc::rd_u16(msg, al_fx_add(off, int64_t{2}))),
      end
    );
  }
}

/// Tickets are deliberately not cached, but must still have well-formed vectors.
[[nodiscard]] bool tls_ticket_ok(std::string msg) {
  const auto end = al_len(msg);
  return ((end >= int64_t{17}) &&
    al_truthy([&]() -> AlVal {
      const auto ticket = al_fx_add(int64_t{13}, al_at_c<12>(msg));
      return al_and(
        (al_fx_add(ticket, int64_t{2}) <= end),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto n = gc::rd_u16(msg, ticket);
            const auto ext = al_fx_add(al_fx_add(ticket, int64_t{2}), n);
            return ((n > int64_t{0}) &&
              (al_fx_add(ext, int64_t{2}) <= end) &&
              (al_fx_add(al_fx_add(ext, int64_t{2}), gc::rd_u16(msg, ext)) == end) &&
              tls_ticket_extensions(msg, al_fx_add(ext, int64_t{2}), end));
          }();
        }
      );
    }()));
}

/// Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
// effects: !actors
[[nodiscard]] bool tr_watch(h2::H2transport tr) {
  (void)(tr);
  if (false) {
    (void)(al_monitor(reader));
    return true;
  }
  return false;
}

/// Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
// effects: (!io !actors)
[[nodiscard]] std::optional<std::string> tr_read(h2::H2transport tr, int64_t max_bytes) {
  const auto xar_m = tr;
  if (false) {
    return net::acr_tcp_read_opt(fd, max_bytes, int64_t{-1});
  }
  if (false) {
    const AlPid<h2::H2transportreply> me = al_self();
    (void)(al_send(reader, h2::h2trread(me, max_bytes, int64_t{-1})));
    const auto xar_msg = al_recv(); // recv-match
    if (false) {
      if (al_equal(from, reader)) {
        return data;
      }
    }
    if (al_is_pair(xar_msg) &&
      al_eq(al_head(xar_msg), al_sym("down")) &&
      (al_is_pair(al_tail(xar_msg)) &&
        (al_is_pair(al_tail(al_tail(xar_msg))) && al_is_null(al_tail(al_tail(al_tail(xar_msg))))))) {
      const auto p = al_head(al_tail(xar_msg));
      if (al_equal(p, reader)) {
        return std::nullopt;
      }
    }
    return std::nullopt;
  }
  return std::nullopt;
}

/// Write all bytes under one budget, treating a full writer mailbox as a transport failure.
// effects: (!io !actors !try)
[[nodiscard]] bool tr_write_all(h2::H2transport tr, std::string data, int64_t tmo) {
  const auto xar_m = tr;
  if (false) {
    const auto w = net::acr_tcp_write_opt(fd, data, tmo);
    return ((!al_is_null(w)) && (w >= al_len(data)));
  }
  if (false) {
    const AlPid<h2::H2transportreply> me = al_self();
    return (grpc_send(writer, h2::h2trwrite(me, data, tmo)) &&
      al_truthy([&]() -> AlVal {
        const auto w = [&]() -> AlVal {
          const auto xar_msg = al_recv_timeout(tmo); // recv-match
          if (al_is_null(xar_msg)) {
            return nullptr;
          } else {
            const auto xar_m_2 = al_at_c<1>(xar_msg);
            if (false) {
              if (al_equal(from, writer)) {
                return wrote;
              }
            }
            return nullptr;
          }
        }();
        return ((!al_is_null(w)) && (w >= al_len(data)));
      }()));
  }
  return false;
}

/// Close the transport and report success only when its socket closure is confirmed.
// effects: (!io !actors !try)
[[nodiscard]] bool tr_close(h2::H2transport tr) {
  const auto xar_m = tr;
  if (false) {
    return al_truthy(net::acr_tcp_close(fd));
  }
  if (false) {
    const AlPid<h2::H2transportreply> me = al_self();
    const auto ok = al_and(
      grpc_send(writer, h2::h2trclose(me)),
      [&]() -> AlVal {
        return [&]() -> AlVal {
          const auto xar_msg = al_recv_timeout(int64_t{5000}); // recv-match
          if (al_is_null(xar_msg)) {
            return nullptr;
          } else {
            const auto xar_m_2 = al_at_c<1>(xar_msg);
            if (false) {
              if (al_equal(from, writer)) {
                return res;
              }
            }
            return nullptr;
          }
        }();
      }
    );
    (void)(grpc_send(reader, h2::h2trclose(me)));
    return al_truthy(ok);
  }
  return false;
}

/// Give each authenticated requested KeyUpdate priority over the next application record.
// local
// effects: (!io !actors)
[[nodiscard]] std::optional<GrpcTlsDir> tls_write_owed(int64_t fd, GrpcTlsDir d, int64_t until) {
  const auto xar_msg = al_recv_timeout(int64_t{0}); // recv-match
  if (al_is_null(xar_msg)) {
    return d;
  } else {
    const auto xar_m = al_at_c<1>(xar_msg);
    if (const auto* xar_v = al_get_if<GrpcTlsPeerUpdated>(xar_m)) {
      (void)xar_v;
      const auto next = tls_write_update(fd, d, false, until);
      const auto res = al_if(al_is_null(next), [&]() { return nullptr; }, [&]() { return tls_write_owed(fd, (*next), until); });
      if ((!al_is_null(next)) && al_is_null(res)) {
        (void)(tls_dir_wipe_bang((*next)));
      }
      return res;
    }
    return std::nullopt;
  }
}

/// Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
/// KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
// local
// effects: (!io !actors)
[[nodiscard]] std::optional<GrpcTlsDir> tls_write_data(int64_t fd, GrpcTlsDir d, std::string data, int64_t off, int64_t until) {
  if (off == al_len(data)) {
    return d;
  } else {
    const auto end = gc::imin(al_len(data), al_fx_add(off, int64_t{16384}));
    const auto owed = tls_write_owed(fd, d, until);
    const auto ready = [&]() -> AlVal {
      if (al_is_null(owed) || (!tls_dir_tx_full((*owed)))) {
        return owed;
      } else {
        const auto r = tls_write_update(fd, (*owed), false, until);
        if (al_is_null(r)) {
          (void)(tls_dir_wipe_bang((*owed)));
          return nullptr;
        } else {
          return r;
        }
      }
    }();
    if (al_is_null(ready)) {
      return std::nullopt;
    } else if (!(tls_record_write(fd, ready, int64_t{23}, al_sub(data, off, end), until))) {
      (void)(tls_dir_wipe_bang(ready));
      return std::nullopt;
    } else {
      const auto res = tls_write_data(fd, tls_dir_next(ready), data, end, until);
      if (al_is_null(res)) {
        (void)(tls_dir_wipe_bang(ready));
        return std::nullopt;
      } else {
        return al_narrow<std::optional<GrpcTlsDir>>(res);
      }
    }
  }
}

/// Serialize all writes and close_notify. A failed or partial record write closes the socket
/// without attempting another encrypted record at that record number.
// local
// effects: (!io !actors !try)
[[nodiscard]] AlSym tls_writer_loop(int64_t fd, std::optional<GrpcTlsDir> d, bool closed) {
  const auto me = al_self();
  const auto xar_msg = al_recv(); // recv-match
  if (false) {
    const auto next = al_if(al_is_null(d), [&]() { return nullptr; }, [&]() { return tls_write_data(fd, (*d), data, int64_t{0}, tls_until(ms)); });
    [[maybe_unused]] const auto _w = al_if(((!al_is_null(d)) && al_is_null(next)), [&]() { return tls_dir_wipe_bang((*d)); }, [&]() { return nullptr; });
    const auto done = al_if((al_is_null(d) || (!al_is_null(next))), [&]() { return closed; }, [&]() { return net::acr_tcp_close(fd); });
    if (grpc_send(
      reply,
      h2::h2trwriteres(
        me,
        al_if(al_is_null(next), [&]() { return nullptr; }, [&]() { return al_len(data); })
      )
    )) {
      return tls_writer_loop(fd, next, al_truthy(done));
    } else {
      if (al_is_null(next)) {
        (void)(nullptr);
      } else {
        (void)(tls_dir_wipe_bang(next));
        (void)(net::acr_tcp_close(fd));
      }
      return al_sym("reply-failed");
    }
  }
  if (const auto* xar_v = al_get_if<GrpcTlsKeyUpdate>(xar_msg)) {
    const auto request = xar_v->request_peer;
    return tls_writer_update(fd, d, closed, al_truthy(request));
  }
  if (const auto* xar_v = al_get_if<GrpcTlsPeerUpdated>(xar_msg)) {
    (void)xar_v;
    return tls_writer_update(fd, d, closed, false);
  }
  if (false) {
    (void)(grpc_send(reply, h2::h2trreadres(me, nullptr)));
    return tls_writer_loop(fd, d, closed);
  }
  if (false) {
    const auto done = [&]() -> AlVal {
      if (al_is_null(d)) {
        return closed;
      } else {
        (void)(tls_record_write(
          fd,
          (*d),
          int64_t{21},
          gc::u16_be(int64_t{256}),
          tls_until(int64_t{500})
        ));
        (void)(tls_dir_wipe_bang((*d)));
        return net::acr_tcp_close(fd);
      }
    }();
    (void)(grpc_send(reply, h2::h2trcloseres(me, done)));
    if (al_truthy(done)) {
      return al_sym("closed");
    } else {
      throw std::runtime_error(al_str("TLS socket close unconfirmed"));
    }
  }
  return tls_writer_loop(fd, d, closed);
}

/// An explicit or peer-requested update follows the same failure-to-close rule as application writes.
// local
// effects: (!io !actors !try)
[[nodiscard]] AlSym tls_writer_update(int64_t fd, std::optional<GrpcTlsDir> d, bool closed, bool request) {
  if (al_is_null(d)) {
    return tls_writer_loop(fd, std::nullopt, closed);
  } else {
    const auto next = tls_write_update(fd, (*d), request, tls_until(int64_t{1500}));
    if (al_is_null(next)) {
      (void)(tls_dir_wipe_bang((*d)));
    }
    return tls_writer_loop(
      fd,
      next,
      al_if(al_is_null(next), [&]() { return net::acr_tcp_close(fd); }, [&]() { return nullptr; })
    );
  }
}

/// Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
/// queues exactly one write notification for each update_requested, never for an unrequested update.
// local
// effects: (!actors !try)
[[nodiscard]] std::optional<std::pair<GrpcTlsDir, GrpcTlsPost>> tls_post_read(GrpcTlsDir d, std::string body, int64_t off, GrpcTlsPost p, bool client, AlPid<GrpcTlsCtl> writer) {
  if (off == al_len(body)) {
    return al_cons(d, p);
  } else {
    const auto have = p.have;
    const auto need = p.need;
    const auto n = gc::imin(al_fx_sub(need, have), al_fx_sub(al_len(body), off));
    const auto end = al_fx_add(off, n);
    const auto parts = al_cons(al_sub(body, off, end), p.parts);
    const auto total = al_fx_add(have, n);
    if (total < need) {
      return al_cons(d, make_grpctlspost(parts, total, need));
    } else if (need == int64_t{4}) {
      const auto hdr = al_bytes_concat(al_reverse(parts));
      const auto typ = al_at_c<0>(hdr);
      const auto size = al_fx_add(int64_t{4}, (gc::rd_u32(hdr, int64_t{0}) & int64_t{16777215}));
      if ((client && (typ == int64_t{4}) && (size >= int64_t{17}) && (size <= int64_t{131850})) ||
        ((typ == int64_t{24}) && (size == int64_t{5}))) {
        return tls_post_read(
          d,
          body,
          end,
          make_grpctlspost(al_list(hdr), int64_t{4}, size),
          client,
          writer
        );
      } else {
        return std::nullopt;
      }
    } else {
      const auto msg = al_bytes_concat(al_reverse(parts));
      const auto empty = make_grpctlspost(nullptr, int64_t{0}, int64_t{4});
      if (al_at_c<0>(msg) == int64_t{4}) {
        if (tls_ticket_ok(msg)) {
          return tls_post_read(d, body, end, empty, client, writer);
        } else {
          return std::nullopt;
        }
      } else {
        const auto request = al_at_c<4>(msg);
        if ((end == al_len(body)) &&
          (request <= int64_t{1}) &&
          ((request == int64_t{0}) || grpc_send(writer, GrpcTlsPeerUpdated{}))) {
          return al_cons(tls_dir_rotate(d), empty);
        } else {
          return std::nullopt;
        }
      }
    }
  }
}

/// Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
/// Returns the next read epoch, the application data and the input read ahead past it.
// local
// effects: (!io !actors !try)
[[nodiscard]] std::optional<std::tuple<GrpcTlsDir, std::string, std::string>> tls_read_data(int64_t fd, GrpcTlsDir d, std::string raw, bool client, AlPid<GrpcTlsCtl> writer, int64_t until, GrpcTlsPost p, int64_t budget) {
  const auto rr = al_if((budget > int64_t{0}), [&]() { return tls_record_read(fd, d, raw, until); }, [&]() { return nullptr; });
  if (al_is_null(rr)) {
    return std::nullopt;
  } else {
    const auto next = tls_dir_next(d);
    const auto typ = al_head(al_head(rr));
    const auto body = al_tail(al_head(rr));
    const auto rest = al_tail(rr);
    if (typ == int64_t{22}) {
      const auto up = tls_post_read(next, body, int64_t{0}, p, client, writer);
      if (al_is_null(up)) {
        return std::nullopt;
      } else {
        const auto r2 = tls_read_data(
          fd,
          al_head(up),
          rest,
          client,
          writer,
          until,
          al_tail(up),
          al_fx_sub(budget, int64_t{1})
        );
        if (al_is_null(r2)) {
          (void)(tls_dir_wipe_bang(al_head(up)));
          return std::nullopt;
        } else {
          return al_narrow<std::optional<std::tuple<GrpcTlsDir, std::string, std::string>>>(r2);
        }
      }
    } else if (!(p.have == int64_t{0})) {
      return std::nullopt;
    } else if ((typ == int64_t{23}) && (al_len(body) > int64_t{0})) {
      return std::vector<AlVal>{next, body, rest};
    } else if (typ == int64_t{23}) {
      return tls_read_data(fd, next, rest, client, writer, until, p, al_fx_sub(budget, int64_t{1}));
    } else if (al_equal(body, gc::u16_be(int64_t{256}))) {
      return std::vector<AlVal>{next, "", rest};
    } else {
      return std::nullopt;
    }
  }
}

/// Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
/// decrypted bytes not yet delivered, raw the ciphertext read ahead.
// local
// effects: (!io !actors !try)
[[nodiscard]] AlSym tls_reader_loop(int64_t fd, GrpcTlsDir d, std::string buf, std::string raw, bool client, AlPid<GrpcTlsCtl> writer) {
  const auto me = al_self();
  const auto xar_msg = al_recv(); // recv-match
  if (false) {
    const auto r = [&]() -> AlVal {
      if (al_len(buf) > int64_t{0}) {
        return std::vector<AlVal>{d, buf, raw};
      } else {
        return tls_read_data(
          fd,
          d,
          raw,
          client,
          writer,
          tls_until(ms),
          make_grpctlspost(nullptr, int64_t{0}, int64_t{4}),
          int64_t{32}
        );
      }
    }();
    if (al_is_null(r) || (al_len(al_at_c<1>(r)) == int64_t{0})) {
      (void)(tls_dir_wipe_bang(d));
      if (al_is_null(r)) {
        (void)(net::acr_tcp_close(fd));
      }
      (void)(grpc_send(
        reply,
        h2::h2trreadres(
          me,
          al_if(al_is_null(r), [&]() { return nullptr; }, [&]() { return ""; })
        )
      ));
      return al_sym("input-ended");
    } else {
      const auto data = al_at_c<1>(r);
      const auto n = al_len(data);
      const auto take = al_if((max_bytes > int64_t{0}), [&]() { return gc::imin(n, max_bytes); }, [&]() { return n; });
      if (grpc_send(reply, h2::h2trreadres(me, al_sub(data, int64_t{0}, take)))) {
        return tls_reader_loop(fd, al_at_c<0>(r), al_sub(data, take, n), al_at_c<2>(r), client, writer);
      } else {
        (void)(tls_dir_wipe_bang(al_at_c<0>(r)));
        return al_sym("reply-failed");
      }
    }
  }
  if (false) {
    (void)(tls_dir_wipe_bang(d));
    (void)(grpc_send(reply, h2::h2trcloseres(me, true)));
    return al_sym("closed");
  }
  if (false) {
    (void)(grpc_send(reply, h2::h2trwriteres(me, nullptr)));
    return tls_reader_loop(fd, d, buf, raw, client, writer);
  }
  return tls_reader_loop(fd, d, buf, raw, client, writer);
}

/// Publish a transport only after both actors have started. Partial startup closes the owned socket and
/// terminates the unpublished writer, which cannot have received a write request yet.
// local
// effects: (!io !actors !try)
[[nodiscard]] P tls_start_split(int64_t fd, GrpcTlsDir out, GrpcTlsDir in, std::string raw, bool client) {
  const P result = [&]() -> P {
    const auto w = al_try([=]() -> AlVal {
      return al_spawn([=]() -> AlVal {
        return tls_writer_loop(fd, out, false);
      }, nullptr);
    });
    if (!(al_is_vec(w) && al_eq(al_at_c<0>(w), al_sym("ok")))) {
      (void)(tls_dir_wipe_bang(out));
      (void)(tls_dir_wipe_bang(in));
      (void)(net::acr_tcp_close(fd));
      return nullptr;
    } else {
      const AlPid<GrpcTlsCtl> w_ctl = al_at_c<1>(w);
      const AlPid<h2::H2transportcmd> w_cmd = al_at_c<1>(w);
      const auto r = al_try([=]() -> AlVal {
        return al_spawn([=]() -> AlVal {
          return tls_reader_loop(fd, in, "", raw, client, w_ctl);
        }, nullptr);
      });
      if (!(al_is_vec(r) && al_eq(al_at_c<0>(r), al_sym("ok")))) {
        (void)(tls_dir_wipe_bang(out));
        (void)(tls_dir_wipe_bang(in));
        (void)(net::acr_tcp_close(fd));
        (void)(sup::exit_actor(w_cmd, al_sym("kill")));
        return nullptr;
      } else {
        return al_cons(h2::h2actortransport(al_at_c<1>(r), w_cmd), w_ctl);
      }
    }
  }();
  al_assert(al_truthy(pair(h2::h2transport, pid(grpctlsctl))), "ensures");
  return result;
}

/// Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
/// acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
/// connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
/// two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
// effects: (!io !actors !try)
[[nodiscard]] P tls_split(tls::Tlsconnection conn) {
  const P result = [&]() -> P {
    const auto owned = tls::acr_tls_handoff(conn);
    if (al_is_null(owned)) {
      return nullptr;
    } else {
      (void)(owned);
      if (false) {
        const auto sl = tls::acr_tls_dir_slots(owned);
        const auto c = make_grpctlsdir(
          cs,
          ck,
          ci,
          al_at_c<1>(cq),
          al_at_c<2>(cq),
          al_at_c<0>(sl),
          al_at_c<1>(sl),
          al_at_c<3>(sl)
        );
        const auto s = make_grpctlsdir(
          ss,
          sk,
          si,
          al_at_c<1>(sq),
          al_at_c<2>(sq),
          al_at_c<0>(sl),
          al_at_c<2>(sl),
          al_at_c<4>(sl)
        );
        const auto raw = tls::acr_tls_read_ahead(owned);
        const auto out = al_if(al_truthy(client), [&]() { return c; }, [&]() { return s; });
        const auto in = al_if(al_truthy(client), [&]() { return s; }, [&]() { return c; });
        const auto ready = al_if(al_truthy(tls::acr_tls_update_owed(owned)), [&]() { return tls_write_update(fd, out, false, tls_until(int64_t{1500})); }, [&]() { return out; });
        if (al_is_null(ready)) {
          (void)(tls_dir_wipe_bang(out));
          (void)(tls_dir_wipe_bang(in));
          (void)(net::acr_tcp_close(fd));
          return nullptr;
        } else {
          return tls_start_split(fd, ready, in, raw, al_truthy(client));
        }
      }
      return {};
    }
  }();
  al_assert(al_truthy(pair(h2::h2transport, pid(grpctlsctl))), "ensures");
  return result;
}

}  // namespace acr_grpc_tls

