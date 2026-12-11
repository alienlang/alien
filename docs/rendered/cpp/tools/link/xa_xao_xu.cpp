// [Alien pure view (cpp) | 52 fns, 0 structs | 0 effectful]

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
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }

[[nodiscard]] std::string xal_xu_zenc_loop(std::string s, int64_t i, int64_t n, XalStrlist acc);
[[nodiscard]] std::string xal_xu_hex(int64_t v);
[[nodiscard]] bool xal_xu_modname_p(std::string s);
[[nodiscard]] int64_t xal_xu_count_byte(std::string s, int64_t b, int64_t i, int64_t acc);
[[nodiscard]] bool xal_xu_modname_loop(std::string s, int64_t i, int64_t n, bool start);
[[nodiscard]] bool xal_xu_comp_loop(std::string s, int64_t i, int64_t n);
[[nodiscard]] bool xal_xu_lstrs_p(auto xs);
[[nodiscard]] bool xal_xu_tps_p(auto xs);
[[nodiscard]] XalStrset xal_xu_mangled(auto ps, XalStrset acc);
[[nodiscard]] std::vector<AlVal> xal_xu_pats(auto ts, XalStrlist ivs, std::vector<AlVal> acc);
[[nodiscard]] AlVal xal_xu_tgen_err(auto f, XalStrset mods, XalStrset sn);
[[nodiscard]] AlVal xal_xu_own_err(std::string h, auto f, XalStrlist all, int64_t idx, std::unordered_map<std::string, AlVal> tm, XalStrset mods, XalStrset sn);
[[nodiscard]] bool xal_xu_tmpl_names_ok_p(auto ds, std::string pfx, XalStrlist ms);
[[nodiscard]] bool xal_xu_zenc_member_p(std::string c, XalStrlist ms);
[[nodiscard]] bool xal_xu_pfx_named_p(XalStrlist ns, std::string pfx);
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_xu_unit_traits(XalStrlist ms, int64_t idx, std::unordered_map<std::string, AlVal> acc);
[[nodiscard]] XalStrlist xal_xu_meth_bases(auto ms, XalStrlist acc);
[[nodiscard]] XalStrlist xal_xu_str_bases(auto xs, XalStrlist acc);
[[nodiscard]] std::vector<AlVal> xal_xu_unit_targets(XalStrlist ms, int64_t idx, std::vector<AlVal> acc);
[[nodiscard]] std::string xal_xu_first_valid(XalStrlist ms);

/// Tests whether a lowercase head names a Wave-T18E record.
[[nodiscard]] bool xal_xu_head_p(std::string h) {
  return al_truthy(xal_t15_member_p(
    h,
    al_list("__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none")
  ));
}

/// The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
/// digits stay and every other byte becomes `z<hh>`.
[[nodiscard]] std::string xal_xu_zenc(std::string s) {
  const auto low = al_string_downcase(s);
  return xal_xu_zenc_loop(low, int64_t{0}, al_len(low), nullptr);
}

/// Byte loop of `xal-xu-zenc`.
[[nodiscard]] std::string xal_xu_zenc_loop(std::string s, int64_t i, int64_t n, XalStrlist acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto c = al_at(s, i);
    return xal_xu_zenc_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons([&]() -> AlVal {
        if (c == int64_t{122}) {
          return "zz";
        } else if (((c >= int64_t{97}) && (c <= int64_t{122})) || ((c >= int64_t{48}) && (c <= int64_t{57}))) {
          return al_sub(s, i, al_fx_add(i, int64_t{1}));
        } else {
          return al_cat("z", al_cat(xal_xu_hex(al_shr(c, int64_t{4})), xal_xu_hex((c & int64_t{15}))));
        }
      }(), acc)
    );
  }
}

/// Lowercase hex digit of a nibble.
[[nodiscard]] std::string xal_xu_hex(int64_t v) {
  return al_sub("0123456789abcdef", v, al_fx_add(v, int64_t{1}));
}

/// Base name of a possibly module-qualified name.
[[nodiscard]] std::string xal_xu_base(std::string nm) {
  const auto sl = xal_xif_last_slash(nm, int64_t{0}, al_len(nm), int64_t{-1});
  if (sl < int64_t{0}) {
    return nm;
  } else {
    return al_sub(nm, al_fx_add(sl, int64_t{1}), al_len(nm));
  }
}

/// Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`.
[[nodiscard]] std::string xal_xu_bimpl_pfx(std::string tlow, std::string comp) {
  return al_cat("__xat_bimpl_", al_cat(xal_xu_zenc(tlow), al_cat("_", al_cat(comp, "_"))));
}

/// Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`.
[[nodiscard]] std::string xal_xu_tdef_name(std::string tlow, std::string m) {
  return al_cat("__xat_tdef_", al_cat(xal_xu_zenc(tlow), al_cat("_", xal_xu_zenc(xal_xu_base(m)))));
}

/// A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
/// `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
[[nodiscard]] bool xal_xu_tname_p(auto s) {
  return (al_is_str(s) &&
    (al_len(s) > int64_t{0}) &&
    al_equal(s, al_string_downcase(s)) &&
    (al_string_find(s, "__xat_", int64_t{0}) < int64_t{0}) &&
    (al_string_find(s, " ", int64_t{0}) < int64_t{0}) &&
    al_truthy([&]() -> AlVal {
      const auto sl = al_string_find(s, "/", int64_t{0});
      return al_or(
        (sl < int64_t{0}),
        [&]() -> AlVal {
          return ((sl > int64_t{0}) &&
            (sl < al_fx_sub(al_len(s), int64_t{1})) &&
            (al_string_find(s, "/", al_fx_add(sl, int64_t{1})) < int64_t{0}) &&
            xal_xu_modname_p(al_sub(s, int64_t{0}, sl)));
        }
      );
    }()));
}

/// A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
/// `-` (the compiler's `xa-mod-valid-name-p`).
[[nodiscard]] bool xal_xu_modname_p(std::string s) {
  return ((al_len(s) >= int64_t{1}) &&
    (al_len(s) <= int64_t{64}) &&
    (xal_xu_count_byte(s, int64_t{46}, int64_t{0}, int64_t{0}) <= int64_t{7}) &&
    xal_xu_modname_loop(s, int64_t{0}, al_len(s), true));
}

/// Number of bytes `b` in `s` from `i`.
[[nodiscard]] int64_t xal_xu_count_byte(std::string s, int64_t b, int64_t i, int64_t acc) {
  if (i >= al_len(s)) {
    return acc;
  } else {
    return xal_xu_count_byte(
      s,
      b,
      al_fx_add(i, int64_t{1}),
      al_if((al_at(s, i) == b), [&]() { return al_fx_add(acc, int64_t{1}); }, [&]() { return acc; })
    );
  }
}

/// Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment.
[[nodiscard]] bool xal_xu_modname_loop(std::string s, int64_t i, int64_t n, bool start) {
  if (i >= n) {
    return (!start);
  } else {
    const auto c = al_at(s, i);
    if (c == int64_t{46}) {
      if (start) {
        return false;
      } else {
        return xal_xu_modname_loop(s, al_fx_add(i, int64_t{1}), n, true);
      }
    } else if (((c >= int64_t{97}) && (c <= int64_t{122})) || (c == int64_t{95})) {
      return xal_xu_modname_loop(s, al_fx_add(i, int64_t{1}), n, false);
    } else if ((!start) && (((c >= int64_t{48}) && (c <= int64_t{57})) || (c == int64_t{45}))) {
      return xal_xu_modname_loop(s, al_fx_add(i, int64_t{1}), n, false);
    } else {
      return false;
    }
  }
}

/// Every string of a list is a valid published trait name.
[[nodiscard]] bool xal_xu_tnames_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) && xal_xu_tname_p(al_head(xs))) {
    return xal_xu_tnames_p(al_tail(xs));
  } else {
    return false;
  }
}

/// The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
/// variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
/// for any other shape.
[[nodiscard]] AlVal xal_xu_targets_comp(auto ts, XalStrlist ivs, auto acc) {
  if (!al_is_pair(ts)) {
    return acc;
  } else {
    const auto t0 = al_head(ts);
    const auto c = [&]() -> AlVal {
      if (al_is_sym(t0) &&
        (!al_is_null(t0)) &&
        al_truthy(xal_t15_member_p(al_string_downcase(al_str(t0)), ivs))) {
        return "zv";
      } else if (al_is_sym(t0) && (!al_is_null(t0))) {
        return xal_xu_zenc(al_str(t0));
      } else if (al_is_pair(t0) && al_is_sym(al_head(t0)) && (!al_is_null(al_head(t0)))) {
        return xal_xu_zenc(al_str(al_head(t0)));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(c)) {
      return nullptr;
    } else {
      return xal_xu_targets_comp(
        al_tail(ts),
        ivs,
        al_if(al_is_null(acc), [&]() { return c; }, [&]() { return al_cat(acc, al_cat("__", c)); })
      );
    }
  }
}

/// A mangled component: non-empty lowercase letters, digits and `_`.
[[nodiscard]] bool xal_xu_comp_p(auto s) {
  return (al_is_str(s) &&
    (al_len(s) > int64_t{0}) &&
    xal_xu_comp_loop(al_narrow<std::string>(s), int64_t{0}, al_len(s)));
}

/// Byte loop of `xal-xu-comp-p`.
[[nodiscard]] bool xal_xu_comp_loop(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto c = al_at(s, i);
    return (((c >= int64_t{97}) && (c <= int64_t{122})) ||
      ((c >= int64_t{48}) && (c <= int64_t{57})) ||
      (c == int64_t{95}));
  }())) {
    return xal_xu_comp_loop(s, al_fx_add(i, int64_t{1}), n);
  } else {
    return false;
  }
}

/// A default-method name: a non-empty lowercase base name outside `__xat_`.
[[nodiscard]] bool xal_xu_meth_p(auto s) {
  return (al_is_str(s) &&
    (al_len(s) > int64_t{0}) &&
    al_equal(s, al_string_downcase(s)) &&
    (al_string_find(s, "/", int64_t{0}) < int64_t{0}) &&
    (al_string_find(s, "__xat_", int64_t{0}) < int64_t{0}));
}

/// An owner slot: "" (a top-level impl) or a lowercase module name.
[[nodiscard]] bool xal_xu_owner_p(auto s) {
  return (al_is_str(s) &&
    (al_equal(s, "") ||
      (al_equal(s, al_string_downcase(s)) && xal_xu_modname_p(al_narrow<std::string>(s)))));
}

/// Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
/// constraint a valid trait name.
[[nodiscard]] bool xal_xu_ivars_p(auto es, XalStrset seen) {
  if (al_is_null(es)) {
    return true;
  } else if (!al_is_pair(es)) {
    return false;
  } else if (al_is_pair(al_head(es)) &&
    al_truthy(xal_xif_proper_list_p(al_head(es))) &&
    xal_xu_lstrs_p(al_head(es)) &&
    (!(al_has(seen, al_head(al_head(es))))) &&
    xal_xu_meth_p(al_head(al_head(es))) &&
    xal_xu_tnames_p(al_tail(al_head(es)))) {
    return xal_xu_ivars_p(al_tail(es), al_put(seen, al_head(al_head(es)), true));
  } else {
    return false;
  }
}

/// A proper list of non-empty lowercase strings.
[[nodiscard]] bool xal_xu_lstrs_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) &&
    al_is_str(al_head(xs)) &&
    (al_len(al_head(xs)) > int64_t{0}) &&
    al_equal(al_head(xs), al_string_downcase(al_head(xs)))) {
    return xal_xu_lstrs_p(al_tail(xs));
  } else {
    return false;
  }
}

/// One parameterized-impl method template: a proper definition whose header names a template of this impl over
/// valid generic parameters (constrained or not), with proper parameters and a body.
[[nodiscard]] bool xal_xu_bdef_p(auto f, std::string pfx) {
  return (al_is_pair(f) &&
    al_truthy(xal_xif_proper_list_p(f)) &&
    (xal_list_len(f) >= int64_t{4}) &&
    al_is_sym(al_head(f)) &&
    (!al_is_null(al_head(f))) &&
    al_truthy(xal_t15_member_p(
      al_string_downcase(al_str(al_head(f))),
      al_list("def", "def-", "defun", "defun-local")
    )) &&
    al_truthy([&]() -> AlVal {
      const auto hdr = al_nth(int64_t{1}, f);
      return al_and(
        al_is_pair(hdr),
        [&]() -> AlVal {
          return al_and(
            xal_xif_proper_list_p(hdr),
            [&]() -> AlVal {
              return al_and(
                al_is_sym(al_head(hdr)),
                [&]() -> AlVal {
                  return al_and(
                    (!al_is_null(al_head(hdr))),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_pair(al_tail(hdr)),
                        [&]() -> AlVal {
                          return al_and(
                            [&]() -> AlVal {
                              const auto nm = al_string_downcase(al_str(al_head(hdr)));
                              return ((al_len(nm) > al_len(pfx)) &&
                                al_string_eq_at(nm, int64_t{0}, pfx) &&
                                xal_xu_comp_p(al_sub(nm, al_len(pfx), al_len(nm))));
                            }(),
                            [&]() -> AlVal {
                              return xal_xu_tps_p(al_tail(hdr));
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
    }()) &&
    al_truthy(xal_xif_proper_list_p(al_nth(int64_t{2}, f))) &&
    al_truthy(xal_tgen_has_body_p(al_tail(al_tail(al_tail(f))))));
}

/// Generic parameters of a method template header: bare or constrained entries, or a `:where` tail.
[[nodiscard]] bool xal_xu_tps_p(auto xs) {
  if (al_is_null(xs)) {
    return true;
  } else if (al_is_pair(xs) &&
    al_is_sym(al_head(xs)) &&
    al_equal(al_string_downcase(al_str(al_head(xs))), ":where")) {
    return al_truthy(xal_t15_where_p(al_tail(xs)));
  } else if (al_is_pair(xs) && al_truthy(xal_tgen_tp_p(al_head(xs)))) {
    return xal_xu_tps_p(al_tail(xs));
  } else {
    return false;
  }
}

/// Every template of a group, with distinct names.
[[nodiscard]] bool xal_xu_bdefs_p(auto ds, std::string pfx, XalStrset seen) {
  if (al_is_null(ds)) {
    return true;
  } else if (!al_is_pair(ds)) {
    return false;
  } else if (xal_xu_bdef_p(al_head(ds), pfx) &&
    (!(al_has(seen, al_string_downcase(al_str(al_head(al_nth(int64_t{1}, al_head(ds))))))))) {
    return xal_xu_bdefs_p(
      al_tail(ds),
      pfx,
      al_put(seen, al_string_downcase(al_str(al_head(al_nth(int64_t{1}, al_head(ds))))), true)
    );
  } else {
    return false;
  }
}

/// A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
/// private entry only for a module-qualified function of the owning module.
[[nodiscard]] bool xal_xu_links_p(auto ls, std::string own) {
  if (al_is_null(ls)) {
    return true;
  } else if (!al_is_pair(ls)) {
    return false;
  } else if (al_is_pair(al_head(ls)) &&
    al_truthy(xal_xif_proper_list_p(al_head(ls))) &&
    (xal_list_len(al_head(ls)) == int64_t{6}) &&
    al_truthy(xal_tgen_name_p(al_nth(int64_t{0}, al_head(ls)))) &&
    al_truthy(xal_tgen_links_p(al_list(al_head(ls)), xal_tgen_mod_of(al_nth(int64_t{0}, al_head(ls))))) &&
    (al_eq(al_nth(int64_t{4}, al_head(ls)), true) ||
      ((al_len(own) > int64_t{0}) &&
        al_equal(xal_tgen_mod_of(al_nth(int64_t{0}, al_head(ls))), own)))) {
    return xal_xu_links_p(al_tail(ls), own);
  } else {
    return false;
  }
}

/// A non-empty proper list of type expressions.
[[nodiscard]] bool xal_xu_targets_p(auto ts) {
  return (al_is_pair(ts) &&
    al_truthy(xal_xif_proper_list_p(ts)) &&
    al_truthy(xal_t15_tyx_p(al_list(ts))));
}

/// `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
/// record must be spelled in the compiler's lowercase.
[[nodiscard]] bool xal_xu_valid_p(std::string h, std::string m, auto f) {
  return (al_string_eq_at(m, int64_t{0}, al_cat("(", al_cat(h, " "))) &&
    xal_xu_tname_p(al_nth(int64_t{1}, f)) &&
    al_truthy([&]() -> AlVal {
      if (al_equal(h, "__xa_pimpl_meta")) {
        return al_and(
          (xal_list_len(f) == int64_t{9}),
          [&]() -> AlVal {
            return al_and(
              xal_xu_comp_p(al_nth(int64_t{2}, f)),
              [&]() -> AlVal {
                return al_and(
                  xal_xu_targets_p(al_nth(int64_t{3}, f)),
                  [&]() -> AlVal {
                    return al_and(
                      xal_xif_proper_list_p(al_nth(int64_t{4}, f)),
                      [&]() -> AlVal {
                        return al_and(
                          xal_xu_ivars_p(al_nth(int64_t{4}, f), AlMap{}),
                          [&]() -> AlVal {
                            return al_and(
                              xal_xu_owner_p(al_nth(int64_t{5}, f)),
                              [&]() -> AlVal {
                                return al_and(
                                  xal_t15_ivars_used_p(
                                    xal_t15_ivar_names(al_nth(int64_t{4}, f), nullptr),
                                    al_nth(int64_t{3}, f)
                                  ),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_equal(xal_xu_targets_comp(
                                        al_nth(int64_t{3}, f),
                                        xal_t15_ivar_names(al_nth(int64_t{4}, f), nullptr),
                                        nullptr
                                      ), al_nth(int64_t{2}, f)),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_is_pair(al_nth(int64_t{6}, f)),
                                          [&]() -> AlVal {
                                            return al_and(
                                              xal_xu_bdefs_p(
                                                al_nth(int64_t{6}, f),
                                                xal_xu_bimpl_pfx(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f)),
                                                AlMap{}
                                              ),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  xal_xu_links_p(al_nth(int64_t{7}, f), al_nth(int64_t{5}, f)),
                                                  [&]() -> AlVal {
                                                    return xal_tgen_frees_p(al_nth(int64_t{8}, f));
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
      } else if (al_equal(h, "__xa_tdef_meta")) {
        return al_and(
          (xal_list_len(f) == int64_t{7}),
          [&]() -> AlVal {
            return al_and(
              xal_xu_meth_p(al_nth(int64_t{2}, f)),
              [&]() -> AlVal {
                return al_and(
                  xal_xu_owner_p(al_nth(int64_t{3}, f)),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_nth(int64_t{3}, f), xal_tgen_mod_of(al_nth(int64_t{1}, f))),
                      [&]() -> AlVal {
                        return al_and(
                          xal_tgen_def_p(
                            al_nth(int64_t{4}, f),
                            xal_xu_tdef_name(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f))
                          ),
                          [&]() -> AlVal {
                            return al_and(
                              xal_xu_links_p(al_nth(int64_t{5}, f), al_nth(int64_t{3}, f)),
                              [&]() -> AlVal {
                                return xal_tgen_frees_p(al_nth(int64_t{6}, f));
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
      } else if (al_equal(h, "__xa_pimpl_none")) {
        return ((xal_list_len(f) == int64_t{4}) &&
          xal_xu_comp_p(al_nth(int64_t{2}, f)) &&
          al_is_str(al_nth(int64_t{3}, f)) &&
          (al_len(al_nth(int64_t{3}, f)) > int64_t{0}));
      } else if (al_equal(h, "__xa_tdef_none")) {
        return ((xal_list_len(f) == int64_t{4}) &&
          xal_xu_meth_p(al_nth(int64_t{2}, f)) &&
          al_is_str(al_nth(int64_t{3}, f)) &&
          (al_len(al_nth(int64_t{3}, f)) > int64_t{0}));
      } else {
        return nullptr;
      }
    }()));
}

/// Parses one metadata text into its form, or nil.
[[nodiscard]] AlVal xal_xu_parse(std::string m) {
  const auto r = al_try_parse_lisp(m);
  if (al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_pair(al_at_c<1>(r))) {
    return al_head(al_at_c<1>(r));
  } else {
    return nullptr;
  }
}

/// The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
/// record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
[[nodiscard]] std::vector<AlVal> xal_xu_tgen_forms(std::string m, std::vector<AlVal> acc) {
  const auto h = xal_t15_meta_head(m);
  const auto f = al_if((al_equal(h, "__xa_pimpl_meta") || al_equal(h, "__xa_tdef_meta")), [&]() { return xal_xu_parse(m); }, [&]() { return nullptr; });
  if (!al_is_pair(f)) {
    return acc;
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return al_cons(al_list(
      al_sym("__xa_tgen_meta"),
      "",
      true,
      al_nth(int64_t{4}, f),
      al_nth(int64_t{5}, f),
      al_nth(int64_t{6}, f)
    ), acc);
  } else {
    return al_cons(al_list(
      al_sym("__xa_tgen_meta"),
      "",
      true,
      nullptr,
      al_nth(int64_t{7}, f),
      al_nth(int64_t{8}, f)
    ), acc);
  }
}

/// Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
/// default method in the manifest.
[[nodiscard]] AlVal xal_xu_dup_key(std::string m) {
  const auto h = xal_t15_meta_head(m);
  const auto f = xal_xu_parse(m);
  if (!(al_is_pair(f) &&
    (xal_list_len(f) >= int64_t{3}) &&
    al_is_str(al_nth(int64_t{1}, f)) &&
    al_is_str(al_nth(int64_t{2}, f)))) {
    return nullptr;
  } else if (al_equal(h, "__xa_pimpl_meta") || al_equal(h, "__xa_pimpl_none")) {
    return al_cons("pimpl", al_cat(al_nth(int64_t{1}, f), al_cat(" at ", al_nth(int64_t{2}, f))));
  } else {
    return al_cons("tdef", al_cat(al_nth(int64_t{1}, f), al_cat(" method ", al_nth(int64_t{2}, f))));
  }
}

/// Mangled method names of the impl records of one trait in one unit's metadata texts.
[[nodiscard]] XalStrset xal_xu_impl_names(XalStrlist ms, std::string tlow, XalStrset acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto h = xal_t15_meta_head(al_head(ms));
    const auto f = al_if((al_equal(h, "__xa_impl_meta") || al_equal(h, "__xa_impl_meta2")), [&]() { return xal_xu_parse(al_head(ms)); }, [&]() { return nullptr; });
    return xal_xu_impl_names(
      al_tail(ms),
      tlow,
      al_if((al_is_pair(f) && (xal_list_len(f) >= int64_t{4}) && al_equal(al_nth(int64_t{1}, f), tlow)), [&]() { return xal_xu_mangled(al_nth(int64_t{3}, f), acc); }, [&]() { return acc; })
    );
  }
}

/// Adds the mangled names of a `(("<m>" "<mangled>") ...)` list.
[[nodiscard]] XalStrset xal_xu_mangled(auto ps, XalStrset acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else if (al_is_pair(al_head(ps)) &&
    al_is_pair(al_tail(al_head(ps))) &&
    al_is_str(al_nth(int64_t{1}, al_head(ps)))) {
    return xal_xu_mangled(al_tail(ps), al_put(acc, al_nth(int64_t{1}, al_head(ps)), true));
  } else {
    return xal_xu_mangled(al_tail(ps), acc);
  }
}

/// Tests whether some template of a group is named by an impl record of the same unit.
[[nodiscard]] bool xal_xu_some_named_p(auto ds, XalStrset names) {
  if (!al_is_pair(ds)) {
    return false;
  } else if (al_has(names, al_string_downcase(al_str(al_head(al_nth(int64_t{1}, al_head(ds))))))) {
    return true;
  } else {
    return xal_xu_some_named_p(al_tail(ds), names);
  }
}

/// One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
/// targets with every declared variable as a pattern variable and every other position a constructor pattern or
/// a concrete key, the shape `xal-t15-overlap-p` compares.
[[nodiscard]] AlVal xal_xu_target(AlVal f, int64_t idx) {
  return std::vector<AlVal>{
    al_nth(int64_t{1}, f),
    xal_xu_pats(
      al_nth(int64_t{3}, f),
      xal_t15_ivar_names(al_nth(int64_t{4}, f), nullptr),
      {}
    ),
    xal_t15_pats_show(al_nth(int64_t{3}, f), nullptr),
    idx,
  };
}

/// Pattern form of a target list.
[[nodiscard]] std::vector<AlVal> xal_xu_pats(auto ts, XalStrlist ivs, std::vector<AlVal> acc) {
  if (!al_is_pair(ts)) {
    return al_reverse(acc);
  } else {
    const auto t0 = al_head(ts);
    return xal_xu_pats(
      al_tail(ts),
      ivs,
      al_cons([&]() -> AlVal {
        if (al_is_sym(t0) &&
          (!al_is_null(t0)) &&
          al_truthy(xal_t15_member_p(al_string_downcase(al_str(t0)), ivs))) {
          return t0;
        } else if (al_is_pair(t0) && al_is_sym(al_head(t0))) {
          return t0;
        } else if (al_is_sym(t0)) {
          return al_string_downcase(al_str(t0));
        } else {
          return al_format_sexp(t0);
        }
      }(), acc)
    );
  }
}

/// Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
/// another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
/// trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
/// module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
/// record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
/// `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
[[nodiscard]] AlVal xal_xu_unit(XalStrlist ms, XalStrlist all, int64_t idx, std::vector<AlVal> prev, XalStrlist paths, std::unordered_map<std::string, AlVal> tm, XalStrset mods, XalStrset sn) {
  if (al_is_null(ms)) {
    return al_cons(nullptr, prev);
  } else {
    const auto h = xal_t15_meta_head(al_head(ms));
    const auto f = al_if((xal_xu_head_p(h) || al_equal(h, "__xa_tgen_meta")), [&]() { return xal_xu_parse(al_head(ms)); }, [&]() { return nullptr; });
    const auto e = [&]() -> AlVal {
      if (!al_is_pair(f)) {
        return nullptr;
      } else if (al_equal(h, "__xa_tgen_meta")) {
        return xal_xu_tgen_err(f, mods, sn);
      } else {
        return xal_xu_own_err(h, f, all, idx, tm, mods, sn);
      }
    }();
    if (!al_is_pair(f)) {
      return xal_xu_unit(al_tail(ms), all, idx, prev, paths, tm, mods, sn);
    } else if (al_truthy(e)) {
      return al_cons(al_cat("Link error: ", al_cat(h, al_cat(" record of ", al_cat(al_nth(int64_t{1}, f), al_cat(" in ", al_cat(al_nth(idx, paths), al_cat(": ", e))))))), prev);
    } else if (!(al_equal(h, "__xa_pimpl_meta"))) {
      return xal_xu_unit(al_tail(ms), all, idx, prev, paths, tm, mods, sn);
    } else {
      const auto tg = xal_xu_target(f, idx);
      const auto oe = xal_t15_overlap_one(tg, prev, paths);
      if (al_truthy(oe)) {
        return al_cons(oe, prev);
      } else {
        return xal_xu_unit(al_tail(ms), all, idx, al_cons(tg, prev), paths, tm, mods, sn);
      }
    }
  }
}

/// Ownership error of the link list of a template record published by one unit, or nil. Every function a template
/// of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
/// `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
/// must define: a forged entry can name no other unit's function, public flag or not.
[[nodiscard]] AlVal xal_xu_links_err(auto ls, std::string home, XalStrset mods, XalStrset sn) {
  if (!al_is_pair(ls)) {
    return nullptr;
  } else if (al_eq(al_nth(int64_t{4}, al_head(ls)), true)) {
    if (al_has(sn, al_nth(int64_t{0}, al_head(ls)))) {
      return xal_xu_links_err(al_tail(ls), home, mods, sn);
    } else {
      return al_cat("link entry ", al_cat(al_nth(int64_t{0}, al_head(ls)), " is not a public function of that unit"));
    }
  } else if ((al_len(home) > int64_t{0}) &&
    al_has(mods, home) &&
    al_equal(xal_tgen_mod_of(al_nth(int64_t{0}, al_head(ls))), home)) {
    return xal_xu_links_err(al_tail(ls), home, mods, sn);
  } else {
    return al_cat("link entry ", al_cat(al_nth(int64_t{0}, al_head(ls)), " is not a function of a module that unit defines"));
  }
}

/// Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
/// unit defines, and its link list obeys `xal-xu-links-err`.
[[nodiscard]] AlVal xal_xu_tgen_err(auto f, XalStrset mods, XalStrset sn) {
  const auto home = xal_tgen_mod_of(al_nth(int64_t{1}, f));
  if ((al_len(home) > int64_t{0}) && (!(al_has(mods, home)))) {
    return "its module is not defined by that unit";
  } else {
    return xal_xu_links_err(al_nth(int64_t{4}, f), home, mods, sn);
  }
}

/// Lowercase names of a unit's `S` signatures.
[[nodiscard]] XalStrset xal_xu_sig_names(XalVeclist sigs, XalStrset acc) {
  if (al_is_null(sigs)) {
    return acc;
  } else {
    return xal_xu_sig_names(
      al_tail(sigs),
      al_put(acc, al_string_downcase(al_at_c<0>(al_head(sigs))), true)
    );
  }
}

/// Ownership error of one parsed Wave-T18E record of unit `idx`, or nil.
[[nodiscard]] AlVal xal_xu_own_err(std::string h, auto f, XalStrlist all, int64_t idx, std::unordered_map<std::string, AlVal> tm, XalStrset mods, XalStrset sn) {
  const auto tr = al_get(tm, al_nth(int64_t{1}, f));
  if (al_equal(h, "__xa_pimpl_meta")) {
    if (!(al_equal(al_nth(int64_t{5}, f), "") || al_has(mods, al_nth(int64_t{5}, f)))) {
      return "its owner module is not defined by that unit";
    } else if (al_truthy(xal_xu_links_err(al_nth(int64_t{7}, f), al_nth(int64_t{5}, f), mods, sn))) {
      return xal_xu_links_err(al_nth(int64_t{7}, f), al_nth(int64_t{5}, f), mods, sn);
    } else if (al_is_null(tr)) {
      return "no unit publishes the trait";
    } else if (!(xal_xu_tmpl_names_ok_p(
      al_nth(int64_t{6}, f),
      xal_xu_bimpl_pfx(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f)),
      al_at_c<1>(tr)
    ))) {
      return "a template is not a method of the trait at that impl";
    } else if (!(xal_xu_some_named_p(
      al_nth(int64_t{6}, f),
      xal_xu_impl_names(all, al_nth(int64_t{1}, f), AlMap{})
    ))) {
      return "it matches no impl record of that unit";
    } else {
      return nullptr;
    }
  } else if (al_equal(h, "__xa_pimpl_none")) {
    if (xal_xu_pfx_named_p(
      al_map_keys(xal_xu_impl_names(all, al_nth(int64_t{1}, f), AlMap{})),
      xal_xu_bimpl_pfx(al_nth(int64_t{1}, f), al_nth(int64_t{2}, f))
    )) {
      return nullptr;
    } else {
      return "it matches no impl record of that unit";
    }
  } else if (al_is_null(tr) || (!(al_at_c<0>(tr) == idx))) {
    return "that unit does not publish the trait";
  } else if (!(al_truthy(xal_t15_member_p(al_nth(int64_t{2}, f), al_at_c<1>(tr))))) {
    return "the trait declares no such method";
  } else if (al_equal(h, "__xa_tdef_meta") &&
    (!(al_eq(al_at_c<2>(tr), al_sym("any")))) &&
    (!(al_truthy(xal_t15_member_p(al_nth(int64_t{2}, f), al_at_c<2>(tr)))))) {
    return "the trait declares no default for that method";
  } else if (al_equal(h, "__xa_tdef_meta")) {
    return xal_xu_links_err(al_nth(int64_t{5}, f), al_nth(int64_t{3}, f), mods, sn);
  } else {
    return nullptr;
  }
}

/// Tests whether every template of a group is named `<prefix><method>` for a method of the trait.
[[nodiscard]] bool xal_xu_tmpl_names_ok_p(auto ds, std::string pfx, XalStrlist ms) {
  if (!al_is_pair(ds)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto nm = al_string_downcase(al_str(al_head(al_nth(int64_t{1}, al_head(ds)))));
    return (al_string_eq_at(nm, int64_t{0}, pfx) &&
      xal_xu_zenc_member_p(al_sub(nm, al_len(pfx), al_len(nm)), ms));
  }())) {
    return xal_xu_tmpl_names_ok_p(al_tail(ds), pfx, ms);
  } else {
    return false;
  }
}

/// Tests whether a mangled method component is the z-encoding of a method base name of a list.
[[nodiscard]] bool xal_xu_zenc_member_p(std::string c, XalStrlist ms) {
  if (al_is_null(ms)) {
    return false;
  } else if (al_equal(xal_xu_zenc(al_head(ms)), c)) {
    return true;
  } else {
    return xal_xu_zenc_member_p(c, al_tail(ms));
  }
}

/// Tests whether some name of a list starts with `pfx`.
[[nodiscard]] bool xal_xu_pfx_named_p(XalStrlist ns, std::string pfx) {
  if (al_is_null(ns)) {
    return false;
  } else if (al_string_eq_at(al_head(ns), int64_t{0}, pfx)) {
    return true;
  } else {
    return xal_xu_pfx_named_p(al_tail(ns), pfx);
  }
}

/// Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
/// a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_xu_trait_map(int64_t i, int64_t n, XalIdxvecmap imap, std::unordered_map<std::string, AlVal> acc) {
  if (i >= n) {
    return acc;
  } else {
    return xal_xu_trait_map(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      xal_xu_unit_traits(al_at_c<1>(al_get(imap, i)), i, acc)
    );
  }
}

/// Adds one unit's trait records to a trait map.
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_xu_unit_traits(XalStrlist ms, int64_t idx, std::unordered_map<std::string, AlVal> acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto h = xal_t15_meta_head(al_head(ms));
    const auto f = al_if((al_equal(h, "__xa_trait_meta") || al_equal(h, "__xa_trait_meta2")), [&]() { return xal_xu_parse(al_head(ms)); }, [&]() { return nullptr; });
    return xal_xu_unit_traits(
      al_tail(ms),
      idx,
      [&]() -> AlVal {
        if (al_is_pair(f) && (xal_list_len(f) >= int64_t{5}) && al_is_str(al_nth(int64_t{1}, f))) {
          return al_put(acc, al_nth(int64_t{1}, f), std::vector<AlVal>{
            idx,
            xal_xu_meth_bases(al_nth(int64_t{4}, f), nullptr),
            al_if(al_equal(h, "__xa_trait_meta2"), [&]() { return xal_xu_str_bases(al_nth(int64_t{7}, f), nullptr); }, [&]() { return al_sym("any"); }),
          });
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Lowercase base names of the method tuples of a trait record.
[[nodiscard]] XalStrlist xal_xu_meth_bases(auto ms, XalStrlist acc) {
  if (!al_is_pair(ms)) {
    return acc;
  } else if (al_is_pair(al_head(ms)) && al_is_str(al_head(al_head(ms)))) {
    return xal_xu_meth_bases(
      al_tail(ms),
      al_cons(al_string_downcase(xal_xu_base(al_head(al_head(ms)))), acc)
    );
  } else {
    return xal_xu_meth_bases(al_tail(ms), acc);
  }
}

/// Lowercase base names of a list of strings.
[[nodiscard]] XalStrlist xal_xu_str_bases(auto xs, XalStrlist acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else if (al_is_str(al_head(xs))) {
    return xal_xu_str_bases(
      al_tail(xs),
      al_cons(al_string_downcase(xal_xu_base(al_head(xs))), acc)
    );
  } else {
    return xal_xu_str_bases(al_tail(xs), acc);
  }
}

/// Names of the modules a unit defines (its `__xa_mod_meta` records).
[[nodiscard]] XalStrset xal_xu_unit_mods(XalStrlist ms, XalStrset acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto f = al_if(al_equal(xal_t15_meta_head(al_head(ms)), "__xa_mod_meta"), [&]() { return xal_xu_parse(al_head(ms)); }, [&]() { return nullptr; });
    return xal_xu_unit_mods(
      al_tail(ms),
      al_if((al_is_pair(f) && al_is_str(al_nth(int64_t{1}, f))), [&]() { return al_put(acc, al_string_downcase(al_nth(int64_t{1}, f)), true); }, [&]() { return acc; })
    );
  }
}

/// Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list.
[[nodiscard]] std::vector<AlVal> xal_xu_all_targets(int64_t i, int64_t n, XalIdxvecmap imap, std::vector<AlVal> acc) {
  if (i >= n) {
    return acc;
  } else {
    return xal_xu_all_targets(
      al_fx_add(i, int64_t{1}),
      n,
      imap,
      xal_xu_unit_targets(al_at_c<1>(al_get(imap, i)), i, acc)
    );
  }
}

/// Adds one unit's impl targets.
[[nodiscard]] std::vector<AlVal> xal_xu_unit_targets(XalStrlist ms, int64_t idx, std::vector<AlVal> acc) {
  if (al_is_null(ms)) {
    return acc;
  } else {
    const auto tg = xal_t15_impl_target(al_head(ms), idx);
    return xal_xu_unit_targets(
      al_tail(ms),
      idx,
      al_if(al_is_null(tg), [&]() { return acc; }, [&]() { return al_cons(tg, acc); })
    );
  }
}

/// Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
/// that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
/// transport targets included) of another unit. Returns an error string or nil.
[[nodiscard]] AlVal xal_xu_check(int64_t i, int64_t n, XalIdxvecmap imap, XalStrlist paths, std::vector<AlVal> prev, std::unordered_map<std::string, AlVal> tm) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ms = al_at_c<1>(al_get(imap, i));
    const auto r = xal_xu_unit(
      ms,
      ms,
      i,
      prev,
      paths,
      tm,
      xal_xu_unit_mods(ms, AlMap{}),
      xal_xu_sig_names(
        al_if((al_len(al_get(imap, i)) > int64_t{2}), [&]() { return al_at_c<2>(al_get(imap, i)); }, [&]() { return nullptr; }),
        AlMap{}
      )
    );
    if (al_truthy(al_head(r))) {
      return al_head(r);
    } else {
      return xal_xu_check(al_fx_add(i, int64_t{1}), n, imap, paths, al_tail(r), tm);
    }
  }
}

/// Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`).
[[nodiscard]] AlVal xal_xu_coherence(int64_t n, XalIdxvecmap imap, XalStrlist paths) {
  const auto e = xal_t15_overlap_check(int64_t{0}, n, imap, paths, nullptr);
  if (al_truthy(e)) {
    return e;
  } else {
    return xal_xu_check(
      int64_t{0},
      n,
      imap,
      paths,
      xal_xu_all_targets(int64_t{0}, n, imap, {}),
      xal_xu_trait_map(int64_t{0}, n, imap, {})
    );
  }
}

/// Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
/// components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
/// duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
/// a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
/// transported instances (equal identities fold, a differing member identity fails the link).
[[nodiscard]] std::optional<std::string> xal_run_self_test_xu() {
  const auto def1 = "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))";
  const auto stub = "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)";
  const auto lk = al_cat("((\"m/count\" 2 0 0 nil ", stub, "))");
  const auto pm = al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " (\"null\"))");
  const auto tdef = "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))";
  const auto td = al_cat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " () (\">\"))");
  const auto ok = al_list(
    pm,
    td,
    "(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
    "(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")"
  );
  const auto bad = al_list(
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, ")"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " ", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) ", lk, " ())"),
    al_cat("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" ", tdef, " () ())"),
    al_cat("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" ", tdef, " () ())"),
    al_cat("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" ", tdef, " () ())"),
    "(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())",
    al_cat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (", def1, ") ", lk, " ())"),
    al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (", def1, ") ", lk, " ())"),
    "(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
    "(__xa_tdef_none \"m/ord\" \"gt\")"
  );
  const auto fs = xal_tgen_forms(al_list(pm, td), nullptr);
  const auto im = "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
  const auto tr = "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))";
  const auto md = "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)";
  const auto sq = "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))";
  const auto tdl = "(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())";
  const auto rogue = al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) ", lk, " ())");
  const auto u0 = al_list(tr, md, im, pm, td);
  const auto pubq = al_cat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())");
  const auto tg = "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())";
  const auto imv = "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
  const auto paths = al_list("a.xao", "b.xao");
  const auto inst = "xfn:__xat_impl_mz2ford_list_p_cmp";
  const auto gid = al_put(AlMap{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", int64_t{41});
  const auto o1 = xal_st_dup_obj("o11111111_", al_list(inst), gid);
  const auto o2 = xal_st_dup_obj("o22222222_", al_list(inst), gid);
  const auto o3 = xal_st_dup_obj(
    "o33333333_",
    al_list(inst),
    al_put(AlMap{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", int64_t{42})
  );
  if (!(al_equal(xal_xu_zenc("m/ord"), "mz2ford") && al_equal(xal_xu_zenc("zed"), "zzed"))) {
    return "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract";
  } else if (!(al_truthy(xal_xif_valid_meta_p(al_nth(int64_t{0}, ok))) &&
    al_truthy(xal_xif_valid_meta_p(al_nth(int64_t{1}, ok))) &&
    al_truthy(xal_xif_valid_meta_p(al_nth(int64_t{2}, ok))) &&
    al_truthy(xal_xif_valid_meta_p(al_nth(int64_t{3}, ok))))) {
    return "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record";
  } else if (al_truthy(xal_st_any_valid_meta_p(bad))) {
    return al_cat("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record ", xal_xu_first_valid(bad));
  } else if (!((xal_list_len(fs) == int64_t{2}) &&
    al_has(xal_tgen_link_map(fs, AlMap{}), "m/count") &&
    al_has(xal_tgen_tokens(fs, AlMap{}, AlMap{}), ">") &&
    al_has(xal_tgen_tokens(fs, AlMap{}, AlMap{}), "null"))) {
    return "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references";
  } else if (!(al_equal(xal_xif_meta_dup_key(pm), al_cons("pimpl", "m/ord at list")))) {
    return "Self-test failed: Wave-T18E duplicate key";
  } else if (!(al_is_null(xal_xu_coherence(
    int64_t{1},
    al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, u0}),
    paths
  )))) {
    return al_cat("Self-test failed: records owned by their unit were rejected: ", al_str(xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, u0}),
      paths
    )));
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md, pm)}),
      paths
    ),
    "matches no impl record"
  )))) {
    return "Self-test failed: a transport without an impl record of its unit was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{2},
      al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md, imv, pm)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(im)}),
      paths
    ),
    "overlapping impls of trait m/ord"
  )))) {
    return "Self-test failed: a transport overlapping another unit's impl was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{2},
      al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(im, pm)}),
      paths
    ),
    "owner module is not defined by that unit"
  )))) {
    return "Self-test failed: a transport naming another unit's module as its owner was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{2},
      al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(td)}),
      paths
    ),
    "does not publish the trait"
  )))) {
    return "Self-test failed: a default-method record published by a unit that does not own the trait was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{2},
      al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(al_nth(int64_t{3}, ok))}),
      paths
    ),
    "does not publish the trait"
  )))) {
    return "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{2},
      al_put(al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md, im)}), int64_t{1}, std::vector<AlVal>{nullptr, al_list(al_nth(int64_t{2}, ok))}),
      paths
    ),
    "matches no impl record"
  )))) {
    return "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(sq, md, tdl)}),
      paths
    ),
    "declares no default"
  )))) {
    return "Self-test failed: a default-method record for a method without a default was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md, im, rogue)}),
      paths
    ),
    "not a method of the trait"
  )))) {
    return "Self-test failed: a transport smuggling a template that is no method of the trait was accepted";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(tr, md, im, pubq)}),
      paths
    ),
    "q/count is not a public function"
  )))) {
    return "Self-test failed: a transport link entry claiming another unit's function public was accepted";
  } else if (!(al_is_null(xal_xu_coherence(
    int64_t{1},
    al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{
      nullptr,
      al_list(tr, md, im, pubq),
      al_list(std::vector<AlVal>{"q/count", int64_t{2}, ""}),
    }),
    paths
  )))) {
    return "Self-test failed: a transport link entry naming a public function of its unit was rejected";
  } else if (!(al_truthy(xal_st_has_p(
    xal_xu_coherence(
      int64_t{1},
      al_put(AlMap{}, int64_t{0}, std::vector<AlVal>{nullptr, al_list(md, tg)}),
      paths
    ),
    "its module is not defined by that unit"
  )))) {
    return "Self-test failed: a template record of a module its unit does not define was accepted";
  } else if (!(al_is_null(xal_check_dup_syms(al_list(al_cons(int64_t{0}, o1), al_cons(int64_t{1}, o2)))))) {
    return "Self-test failed: equal transported impl instances in two units were not folded";
  } else if (!(al_truthy(xal_st_has_p(
    xal_check_dup_syms(al_list(al_cons(int64_t{0}, o1), al_cons(int64_t{1}, o3))),
    "differs between"
  )))) {
    return "Self-test failed: transported impl instances with different identities were folded";
  } else {
    return std::nullopt;
  }
}

/// First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics).
[[nodiscard]] std::string xal_xu_first_valid(XalStrlist ms) {
  if (al_is_null(ms)) {
    return "";
  } else if (al_truthy(xal_xif_valid_meta_p(al_head(ms)))) {
    return al_head(ms);
  } else {
    return xal_xu_first_valid(al_tail(ms));
  }
}

