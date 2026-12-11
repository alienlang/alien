// [Alien pure view (cpp) | 22 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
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
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xao_t21_parse_len(auto x, auto tpset, auto subst, int64_t sdepth, int64_t depth, int64_t nodes, std::unordered_map<std::string, bool> vars);
[[nodiscard]] bool xao_t21_len_mentions_loop(auto stk, std::string target, int64_t fuel);
[[nodiscard]] AlVal xao_t21_tyuse_len_loop(auto stk, auto subst, auto tpset, auto lset, int64_t fuel);

/// Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot.
[[nodiscard]] bool xao_t21_bor_typed_vec_ctor_p(std::string s) {
  return (al_equal(s, "&i64-vec") ||
    al_equal(s, "&f64-vec") ||
    al_equal(s, "&f32-vec") ||
    al_equal(s, "&i32-vec") ||
    al_equal(s, "&u8-vec"));
}

/// Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head.
[[nodiscard]] bool xao_t21_any_packed_vec_ctor_p(std::string s) {
  return (al_truthy(xao_typed_vec_ctor_p(s)) ||
    al_truthy(xao_uniq_typed_vec_ctor_p(s)) ||
    xao_t21_bor_typed_vec_ctor_p(s));
}

/// Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30].
// local
[[nodiscard]] bool xao_t21_work_ok_p(int64_t n) {
  return ((n >= int64_t{-1073741824}) && (n <= int64_t{1073741824}));
}

/// Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576].
// local
[[nodiscard]] bool xao_t21_canon_ok_p(int64_t n) {
  return ((n >= int64_t{-1048576}) && (n <= int64_t{1048576}));
}

/// Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576.
// local
[[nodiscard]] bool xao_t21_lit_ok_p(auto x) {
  return (al_is_int(x) && (!al_is_f64(x)) && (x >= int64_t{0}) && (x <= int64_t{1048576}));
}

/// Check whether a list head is one of the three linear length operators (+, -, *).
// local
[[nodiscard]] bool xao_t21_len_op_sym_p(auto hd) {
  return (al_truthy(xao_non_nil_sym_p(hd)) &&
    al_truthy([&]() -> AlVal {
      const auto s = al_string_downcase(al_str(hd));
      return (al_equal(s, "+") || al_equal(s, "-") || al_equal(s, "*"));
    }()));
}

/// Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
/// coefficient bound and the 16-term work cap; returns `(ok . map)`.
// local
[[nodiscard]] std::pair<bool, AlVal> xao_t21_merge_terms(std::vector<std::string> ks, std::unordered_map<std::string, int64_t> m1, std::unordered_map<std::string, int64_t> m2, int64_t sgn) {
  if (al_list_empty(ks)) {
    return std::pair<bool, AlVal>{(al_len(m1) <= int64_t{16}), m1};
  } else {
    const auto k = al_head(ks);
    const auto v2 = al_get(m2, k);
    const auto v1 = al_map_get_or(m1, k, int64_t{0});
    const auto nv = (v1 + (sgn * v2));
    if (!xao_t21_work_ok_p(nv)) {
      return std::pair<bool, AlVal>{nullptr, nullptr};
    } else {
      const auto next = al_if((nv == int64_t{0}), [&]() { return al_del(m1, k); }, [&]() { return al_put(m1, k, nv); });
      if (al_len(next) > int64_t{16}) {
        return std::pair<bool, AlVal>{nullptr, nullptr};
      } else {
        return xao_t21_merge_terms(al_tail(ks), next, m2, sgn);
      }
    }
  }
}

/// Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound.
// local
[[nodiscard]] std::pair<bool, AlVal> xao_t21_scale_terms(std::vector<std::string> ks, std::unordered_map<std::string, int64_t> m, int64_t k, std::unordered_map<std::string, int64_t> acc) {
  if (al_list_empty(ks)) {
    return std::pair<bool, AlVal>{true, acc};
  } else {
    const auto nm = al_head(ks);
    const auto nv = (al_get(m, nm) * k);
    if (!xao_t21_work_ok_p(nv)) {
      return std::pair<bool, AlVal>{nullptr, nullptr};
    } else {
      return xao_t21_scale_terms(
        al_tail(ks),
        m,
        k,
        al_if((nv == int64_t{0}), [&]() { return acc; }, [&]() { return al_put(acc, nm, nv); })
      );
    }
  }
}

/// Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1).
// local
[[nodiscard]] AlVal xao_t21_lin_combine(std::vector<AlVal> t1, std::vector<AlVal> t2, int64_t sgn) {
  const auto nc0 = (al_at_c<0>(t1) + (sgn * al_at_c<0>(t2)));
  if (!xao_t21_work_ok_p(nc0)) {
    return nullptr;
  } else {
    const auto mr = xao_t21_merge_terms(al_map_keys(al_at_c<1>(t2)), al_at_c<1>(t1), al_at_c<1>(t2), sgn);
    if (al_is_null(al_head(mr))) {
      return nullptr;
    } else {
      return std::vector<AlVal>{nc0, al_tail(mr)};
    }
  }
}

/// Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`.
// local
[[nodiscard]] AlVal xao_t21_lin_scale(std::vector<AlVal> t0, int64_t k) {
  const auto nc0 = (al_at_c<0>(t0) * k);
  if (!xao_t21_work_ok_p(nc0)) {
    return nullptr;
  } else if (k == int64_t{0}) {
    return std::vector<AlVal>{int64_t{0}, AlMap{}};
  } else {
    const auto sr = xao_t21_scale_terms(al_map_keys(al_at_c<1>(t0)), al_at_c<1>(t0), k, {});
    if (al_is_null(al_head(sr))) {
      return nullptr;
    } else {
      return std::vector<AlVal>{nc0, al_tail(sr)};
    }
  }
}

/// Verify every coefficient in the final canonical term lies within [-1048576, 1048576].
// local
[[nodiscard]] bool xao_t21_terms_canon_ok_p(std::vector<std::string> ks, std::unordered_map<std::string, int64_t> m) {
  if (al_list_empty(ks)) {
    return true;
  } else if (xao_t21_canon_ok_p(al_narrow<int64_t>(al_get(m, al_head(ks))))) {
    return xao_t21_terms_canon_ok_p(al_tail(ks), m);
  } else {
    return false;
  }
}

/// Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xao_t21_parse_plus_loop(auto args, auto acc, auto tpset, auto subst, int64_t sdepth, int64_t depth, int64_t nodes, std::unordered_map<std::string, bool> vars) {
  if (al_is_null(args)) {
    return std::make_tuple(true, acc, nodes, vars);
  } else {
    const auto [ok1, t1, n1, v1] = xao_t21_parse_len(al_head(args), tpset, subst, sdepth, depth, nodes, vars);
    if (al_is_null(ok1)) {
      return std::make_tuple(nullptr, nullptr, n1, v1);
    } else {
      const auto comb = xao_t21_lin_combine(al_narrow<std::vector<AlVal>>(acc), t1, int64_t{1});
      if (al_is_null(comb)) {
        return std::make_tuple(nullptr, nullptr, n1, v1);
      } else {
        return xao_t21_parse_plus_loop(al_tail(args), comb, tpset, subst, sdepth, depth, n1, v1);
      }
    }
  }
}

/// Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xao_t21_parse_len_app(auto x, auto tpset, auto subst, int64_t sdepth, int64_t depth, int64_t nodes, std::unordered_map<std::string, bool> vars) {
  const auto hd = al_head(x);
  const auto args = al_tail(x);
  const auto argc = xao_proper_list_len(args);
  const auto op = al_if(al_truthy(xao_non_nil_sym_p(hd)), [&]() { return al_string_downcase(al_str(hd)); }, [&]() { return ""; });
  const auto nd1 = al_fx_add(depth, int64_t{1});
  if (al_equal(op, "+")) {
    if ((argc < int64_t{2}) || (argc > int64_t{8})) {
      return std::make_tuple(nullptr, nullptr, nodes, vars);
    } else {
      const auto [ok0, t0, n0, v0] = xao_t21_parse_len(al_head(args), tpset, subst, sdepth, nd1, nodes, vars);
      if (al_is_null(ok0)) {
        return std::make_tuple(nullptr, nullptr, n0, v0);
      } else {
        return xao_t21_parse_plus_loop(al_tail(args), t0, tpset, subst, sdepth, nd1, n0, v0);
      }
    }
  } else if (al_equal(op, "-")) {
    if (!(argc == int64_t{2})) {
      return std::make_tuple(nullptr, nullptr, nodes, vars);
    } else {
      const auto [ok1, t1, n1, v1] = xao_t21_parse_len(al_head(args), tpset, subst, sdepth, nd1, nodes, vars);
      if (al_is_null(ok1)) {
        return std::make_tuple(nullptr, nullptr, n1, v1);
      } else {
        const auto [ok2, t2, n2, v2] = xao_t21_parse_len(al_head(al_tail(args)), tpset, subst, sdepth, nd1, n1, v1);
        if (al_is_null(ok2)) {
          return std::make_tuple(nullptr, nullptr, n2, v2);
        } else {
          const auto comb = xao_t21_lin_combine(t1, t2, int64_t{-1});
          return std::make_tuple((!al_is_null(comb)), comb, n2, v2);
        }
      }
    }
  } else if (al_equal(op, "*")) {
    if (!(argc == int64_t{2})) {
      return std::make_tuple(nullptr, nullptr, nodes, vars);
    } else {
      const auto a = al_head(args);
      const auto b = al_head(al_tail(args));
      if (xao_t21_lit_ok_p(a)) {
        if (al_fx_add(nodes, int64_t{1}) > int64_t{32}) {
          return std::make_tuple(nullptr, nullptr, al_fx_add(nodes, int64_t{1}), vars);
        } else {
          const auto [okb, tb, nb, vb] = xao_t21_parse_len(b, tpset, subst, sdepth, nd1, al_fx_add(nodes, int64_t{1}), vars);
          if (al_is_null(okb)) {
            return std::make_tuple(nullptr, nullptr, nb, vb);
          } else {
            const auto sc = xao_t21_lin_scale(tb, a);
            return std::make_tuple((!al_is_null(sc)), sc, nb, vb);
          }
        }
      } else if (xao_t21_lit_ok_p(b)) {
        if (al_fx_add(nodes, int64_t{1}) > int64_t{32}) {
          return std::make_tuple(nullptr, nullptr, al_fx_add(nodes, int64_t{1}), vars);
        } else {
          const auto [oka, ta, na, va] = xao_t21_parse_len(a, tpset, subst, sdepth, nd1, al_fx_add(nodes, int64_t{1}), vars);
          if (al_is_null(oka)) {
            return std::make_tuple(nullptr, nullptr, na, va);
          } else {
            const auto sc = xao_t21_lin_scale(ta, b);
            return std::make_tuple((!al_is_null(sc)), sc, na, va);
          }
        }
      } else {
        return std::make_tuple(nullptr, nullptr, nodes, vars);
      }
    }
  } else {
    return std::make_tuple(nullptr, nullptr, nodes, vars);
  }
}

/// Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xao_t21_parse_len(auto x, auto tpset, auto subst, int64_t sdepth, int64_t depth, int64_t nodes, std::unordered_map<std::string, bool> vars) {
  const auto n1 = al_fx_add(nodes, int64_t{1});
  if ((depth > int64_t{8}) || (n1 > int64_t{32}) || al_truthy(xao_fl_form_p(x))) {
    return std::make_tuple(nullptr, nullptr, n1, vars);
  } else if (xao_t21_lit_ok_p(x)) {
    return std::make_tuple(true, std::vector<AlVal>{x, AlMap{}}, n1, vars);
  } else if (al_truthy(xao_non_nil_sym_p(x))) {
    const auto s = al_string_downcase(al_str(x));
    if ((!al_is_null(subst)) && al_has(subst, s)) {
      if (sdepth >= int64_t{32}) {
        return std::make_tuple(nullptr, nullptr, n1, vars);
      } else {
        const auto bnd = al_get(subst, s);
        return xao_t21_parse_len(
          al_at_c<0>(bnd),
          tpset,
          al_at_c<1>(bnd),
          al_fx_add(sdepth, int64_t{1}),
          depth,
          nodes,
          vars
        );
      }
    } else if ((!al_is_null(tpset)) && al_has(tpset, s)) {
      const auto v2 = al_put(vars, s, true);
      if (al_len(v2) > int64_t{8}) {
        return std::make_tuple(nullptr, nullptr, n1, v2);
      } else {
        return std::make_tuple(true, std::vector<AlVal>{int64_t{0}, al_put(AlMap{}, s, int64_t{1})}, n1, v2);
      }
    } else {
      return std::make_tuple(nullptr, nullptr, n1, vars);
    }
  } else if (al_is_pair(x) &&
    al_truthy(xao_proper_list_p(x)) &&
    al_truthy(xao_non_nil_sym_p(al_head(x)))) {
    return xao_t21_parse_len_app(x, tpset, subst, sdepth, depth, n1, vars);
  } else {
    return std::make_tuple(nullptr, nullptr, n1, vars);
  }
}

/// Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression).
[[nodiscard]] bool xao_t21_vec_len_ctx_p(auto x, auto tpset, auto subst, int64_t depth) {
  if (xao_t21_lit_ok_p(x)) {
    return true;
  } else if (al_truthy(xao_non_nil_sym_p(x)) && (depth < int64_t{32})) {
    const auto s = al_string_downcase(al_str(x));
    if ((!al_is_null(subst)) && al_has(subst, s)) {
      const auto bnd = al_get(subst, s);
      return xao_t21_vec_len_ctx_p(
        al_at_c<0>(bnd),
        tpset,
        al_at_c<1>(bnd),
        al_fx_add(depth, int64_t{1})
      );
    } else if ((!al_is_null(tpset)) && al_has(tpset, s)) {
      return true;
    } else {
      return false;
    }
  } else if (al_is_pair(x) &&
    al_truthy(xao_proper_list_p(x)) &&
    al_truthy(xao_non_nil_sym_p(al_head(x)))) {
    const auto [ok, term, _nodes, _vars] = xao_t21_parse_len(x, tpset, subst, depth, int64_t{0}, int64_t{0}, {});
    if (al_is_null(ok) || al_is_null(term)) {
      return false;
    } else {
      const auto c0 = al_at_c<0>(term);
      const auto tm = al_at_c<1>(term);
      return (xao_t21_canon_ok_p(c0) &&
        xao_t21_terms_canon_ok_p(al_map_keys(tm), tm) &&
        ((al_len(tm) > int64_t{0}) || (c0 >= int64_t{0})));
    }
  } else {
    return false;
  }
}

/// Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
/// record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
[[nodiscard]] bool xao_t21_len_pos_ok_p(auto x, auto intarg) {
  if (al_is_null(intarg) || al_eq(intarg, al_sym("opt")) || al_eq(intarg, al_sym("fn"))) {
    return true;
  } else if (al_eq(intarg, al_sym("field"))) {
    return (!al_is_pair(x));
  } else {
    return xao_t21_lit_ok_p(x);
  }
}

/// Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash).
[[nodiscard]] bool xao_t21_len_mentions_p(auto elem, auto lenx) {
  if (!al_truthy(xao_non_nil_sym_p(elem))) {
    return false;
  } else {
    return xao_t21_len_mentions_loop(al_list(lenx), al_string_downcase(al_str(elem)), int64_t{64});
  }
}

/// Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression.
// local
[[nodiscard]] bool xao_t21_len_mentions_loop(auto stk, std::string target, int64_t fuel) {
  if (al_is_null(stk) || (fuel <= int64_t{0})) {
    return false;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_truthy(xao_non_nil_sym_p(x))) {
      if (al_equal(al_string_downcase(al_str(x)), target)) {
        return true;
      } else {
        return xao_t21_len_mentions_loop(rem, target, al_fx_sub(fuel, int64_t{1}));
      }
    } else if (al_is_pair(x) && al_truthy(xao_proper_list_p(x))) {
      return xao_t21_len_mentions_loop(
        xao_append_fast(al_tail(x), rem),
        target,
        al_fx_sub(fuel, int64_t{1})
      );
    } else {
      return xao_t21_len_mentions_loop(rem, target, al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`.
[[nodiscard]] AlVal xao_t21_tyuse_len_note(auto x, auto subst, auto tpset, auto lset) {
  return xao_t21_tyuse_len_loop(al_list(x), subst, tpset, lset, int64_t{64});
}

/// Explicit-stack walk recording all length-variable occurrences inside a linear length expression.
// local
[[nodiscard]] AlVal xao_t21_tyuse_len_loop(auto stk, auto subst, auto tpset, auto lset, int64_t fuel) {
  if (al_is_null(stk) || (fuel <= int64_t{0})) {
    return lset;
  } else {
    const auto cur = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_truthy(xao_non_nil_sym_p(cur))) {
      const auto r = xao_tyuse_resolve(cur, subst, int64_t{0});
      if (al_truthy(xao_non_nil_sym_p(r))) {
        return xao_t21_tyuse_len_loop(
          rem,
          subst,
          tpset,
          xao_tyuse_note(al_string_downcase(al_str(r)), tpset, lset),
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xao_t21_tyuse_len_loop(al_cons(r, rem), subst, tpset, lset, al_fx_sub(fuel, int64_t{1}));
      }
    } else if (al_is_pair(cur) && al_truthy(xao_proper_list_p(cur)) && xao_t21_len_op_sym_p(al_head(cur))) {
      return xao_t21_tyuse_len_loop(
        xao_append_fast(al_tail(cur), rem),
        subst,
        tpset,
        lset,
        al_fx_sub(fuel, int64_t{1})
      );
    } else {
      return xao_t21_tyuse_len_loop(rem, subst, tpset, lset, al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
/// so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
[[nodiscard]] bool xao_t21_len_head_p(auto p0, auto tpset, auto epset) {
  return (al_is_pair(p0) &&
    al_truthy(xao_proper_list_p(p0)) &&
    xao_t21_len_op_sym_p(al_head(p0)) &&
    (!(al_truthy(xao_ret_mentions_result_with_p(p0, tpset, epset)))));
}

/// Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation.
[[nodiscard]] bool xao_t21_len_shape_p(auto x) {
  return (xao_t21_lit_ok_p(x) ||
    al_truthy(xao_non_nil_sym_p(x)) ||
    (al_is_pair(x) && al_truthy(xao_proper_list_p(x)) && xao_t21_len_op_sym_p(al_head(x))));
}

