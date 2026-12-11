// [Alien pure view (cpp) | 19 fns, 0 structs | 6 effectful]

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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

[[nodiscard]] AlVal xal_st_t15_lmap_items(auto kvs, auto acc);

/// The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
/// declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
/// a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
/// constrained generics with an equality constraint.
// local
[[nodiscard]] std::string xal_st_t15_pos_src() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n", "(type Opn (record (:host str) &open))\n", "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n", "(def endpoint ((c Cfg)) -> str (get c ':host))\n", "(def portof ((c Cfg)) -> i64 (get c ':port))\n", "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n", "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n", "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n", "(def mk ((c Cfg)) -> Cfg c)\n", "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n", "(def opn-host ((o Opn)) -> str (get o ':host))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n", "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n", "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n", "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n", "(def demo3 () -> bool (to2 5))\n", "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n", "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n", "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n", "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n", "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n", "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n", "(def demo5 () -> i64 (refret-ok 3 1))\n", "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n", "(struct Box2 (v i64))\n", "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n", "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n", "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n", "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n");
}

/// Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path).
// local
[[nodiscard]] AlVal xal_st_t15_extract_negs() {
  const auto cfg = "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))";
  const auto cv = al_cat("(trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))");
  return al_list(
    al_cat(cfg, " (def g ((c Config) (k sym)) -> any (get c k))"),
    al_cat(cfg, " (def g ((c Config)) -> any (get c ':prot))"),
    al_cat(cfg, " (def g ((c Config)) -> Config (put c ':prot 1))"),
    al_cat(cfg, " (def g ((c Config)) -> Config (del c ':host))"),
    al_cat(cfg, " (def g ((c Config)) -> any (map-keys c))"),
    al_cat(cfg, " (def g ((f (fn () any))) -> any (let (((c Config) (funcall f))) (get c ':host)))"),
    al_cat(cfg, " (def g ((x any)) -> any (let (((c Config) x)) (get c ':host)))"),
    al_cat(cfg, " (def g () -> Config (map ':host \"h\"))"),
    al_cat(cfg, " (def g () -> Config (map ':host \"h\" ':port 1 ':x 2))"),
    "(def g ((o (record (:a i64) &open))) -> any (get o ':b))",
    "(def g ((o (record (:a i64) &open))) -> i64 (len o))",
    "(def g ((c (record (:a i64) (:a i64)))) -> i64 1)",
    "(def g ((c (record (a i64)))) -> i64 1)",
    "(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)",
    "(type P (i64 p (> p 0))) (def g ((c (record (:a (list P))))) -> i64 1)",
    "(def g ((c (record (:a i64) &open r))) -> i64 1)",
    "(def g ((c (record (:a (fn (i64) i64))))) -> i64 1)",
    "(trait (| c| a) (f ((x a)) -> a))",
    al_cat(cv, " (def demo () -> any (convert 42))"),
    al_cat(cv, " (trait (D a b) (dd ((x a)) -> b)) (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
    "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
    "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
    "(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
    "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))", " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))", " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
    "(def f ((x |__xal_rec_00 x|)) -> i64 1)",
    "(def f ((x |__xal_recref_00|)) -> i64 1)",
    "(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def use-o ((o Outer)) -> i64 1)",
    al_cat(cfg, " (def g ((c Config)) -> Config (del (put c ':port 443) ':host))"),
    "(type Opn (record (:host str) &open)) (def g ((o Opn)) -> i64 (len (put o ':host \"x\")))",
    al_cat(cfg, " (def id ((x any)) -> any x) (def g ((x any)) -> str (let (((c Config) (id x))) (get c ':host)))"),
    "(trait (T a b) (def m ((x a) (y b)) -> i64 0)) (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 999)) (def demo () -> i64 (m 1 t))",
    "(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1)) (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2))",
    al_cat("(trait (T1 a b) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (foo ((x a) (y b)) -> i64))", " (impl (T1 i64 bool) (def foo ((x i64) (y bool)) -> i64 1)) (impl (T2 i64 bool) (def foo ((x i64) (y bool)) -> i64 2))"),
    al_cat("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))", " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))", " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
    al_cat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
    al_cat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
    al_cat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
    al_cat("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))", " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))", " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)")
  );
}

/// Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
/// boundary guard `aIsRecRef_<h>`).
// local
[[nodiscard]] std::string xal_st_t15_pred_name(std::string alias, bool ref, auto forms) {
  const auto aliases = xal_t15_collect_aliases(forms, AlMap{});
  const auto ra = xal_t15_reg_aliases(
    al_map_keys(aliases),
    xal_t15_rctx(AlMap{}, AlMap{}, AlMap{}, AlMap{}, aliases, nullptr)
  );
  const auto sn = al_map_get_or(al_at_c<0>(al_at_c<2>(ra)), alias, "");
  return al_cat((ref ? "aIsRecRef_" : "aIsRec_"), al_sub(sn, al_len(xal_t15_rec_pfx()), al_len(sn)));
}

/// Lean map literal text over `(key . value-text)` entries.
// local
[[nodiscard]] std::string xal_st_t15_lmap(auto kvs) {
  return al_cat("(AVal.map [", xal_join(xal_st_t15_lmap_items(kvs, nullptr), ", "), "])");
}

/// Entries of xal-st-t15-lmap.
// local
[[nodiscard]] AlVal xal_st_t15_lmap_items(auto kvs, auto acc) {
  if (al_is_null(kvs)) {
    return al_reverse(acc);
  } else {
    return xal_st_t15_lmap_items(
      al_tail(kvs),
      al_cons(al_cat("(AVal.sym \"", al_head(al_head(kvs)), "\", ", al_tail(al_head(kvs)), ")"), acc)
    );
  }
}

/// A valid Config value (host, port, tls; timeout absent).
// local
[[nodiscard]] std::string xal_st_t15_good_cfg() {
  return xal_st_t15_lmap(
    al_list(
      al_cons(":host", "AVal.str ([104] : List UInt8)"),
      al_cons(":port", "AVal.int 8080"),
      al_cons(":tls", "AVal.nil")
    )
  );
}

/// Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
/// absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
// local
[[nodiscard]] std::string xal_st_t15_pos_thms(std::string rec, std::string ref, std::string opn) {
  return al_cat("theorem t15_rec_ok : ", rec, " ", xal_st_t15_good_cfg(), " = true := by simp\n", "theorem t15_ref_ok : ", ref, " ", xal_st_t15_good_cfg(), " = true := by simp\n", "theorem t15_rec_opt_present : ", rec, " ", xal_st_t15_lmap(
    al_list(
      al_cons(":host", "AVal.str ([104] : List UInt8)"),
      al_cons(":port", "AVal.int 1"),
      al_cons(":tls", "AVal.nil"),
      al_cons(":timeout", "AVal.int 5")
    )
  ), " = true := by simp\n", "theorem t15_open_extra_ok : ", opn, " ", xal_st_t15_lmap(al_list(al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":x", "AVal.int 1"))), " = true := by simp\n", "theorem t15_getor_trap : aMapGetOr ", xal_st_t15_lmap(al_list(al_cons(":a", "AVal.int 1"))), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n", "theorem t15_getor_present : aMapGetOr ", xal_st_t15_lmap(al_list(al_cons(":a", "AVal.int 1"))), " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n", "theorem t15_nodup_dup : aMapNoDup ", xal_st_t15_lmap(al_list(al_cons(":a", "AVal.int 1"), al_cons(":a", "AVal.int 2"))), " = false := by simp\n", "theorem t15_rec_missing_false : ", rec, " ", xal_st_t15_lmap(al_list(al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":tls", "AVal.nil"))), " = false := by simp\n", "theorem t15_ref_zero_false : ", ref, " ", xal_st_t15_lmap(
    al_list(
      al_cons(":host", "AVal.str ([104] : List UInt8)"),
      al_cons(":port", "AVal.int 0"),
      al_cons(":tls", "AVal.nil")
    )
  ), " = false := by simp\n", "theorem t15_open_dup_false : ", opn, " ", xal_st_t15_lmap(
    al_list(
      al_cons(":host", "AVal.str ([104] : List UInt8)"),
      al_cons(":host", "AVal.int 2")
    )
  ), " = false := by simp\n");
}

/// Kernel negatives: each false theorem appended to the extracted program must be refuted.
// local
[[nodiscard]] std::vector<std::string> xal_st_t15_neg_thms(std::string rec, std::string ref, std::string opn) {
  return std::vector<std::string>{
    al_cat("theorem t15_neg_trap : aMapGetOr ", xal_st_t15_lmap(al_list(al_cons(":a", "AVal.int 1"))), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
    al_cat("theorem t15_neg_ref : ", ref, " ", xal_st_t15_lmap(
      al_list(
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":port", "AVal.int 0"),
        al_cons(":tls", "AVal.nil")
      )
    ), " = true := by simp"),
    al_cat("theorem t15_neg_missing : ", rec, " ", xal_st_t15_lmap(al_list(al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":tls", "AVal.nil"))), " = true := by simp"),
    al_cat("theorem t15_neg_extra : ", rec, " ", xal_st_t15_lmap(
      al_list(
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":port", "AVal.int 1"),
        al_cons(":tls", "AVal.nil"),
        al_cons(":x", "AVal.int 2")
      )
    ), " = true := by simp"),
    al_cat("theorem t15_neg_kind : ", rec, " ", xal_st_t15_lmap(
      al_list(
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":port", "AVal.str ([56, 48] : List UInt8)"),
        al_cons(":tls", "AVal.nil")
      )
    ), " = true := by simp"),
    al_cat("theorem t15_neg_dupkey : ", opn, " ", xal_st_t15_lmap(
      al_list(
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":host", "AVal.int 2")
      )
    ), " = true := by simp"),
  };
}

/// Insert theorem text before the namespace's closing `end <mod>` line.
// local
[[nodiscard]] std::string xal_st_t15_insert(std::string code, std::string mod, std::string thms) {
  const auto tail = al_cat("end ", mod, "\n");
  if ((al_len(code) >= al_len(tail)) &&
    al_equal(al_sub(code, al_fx_sub(al_len(code), al_len(tail)), al_len(code)), tail)) {
    return al_cat(al_sub(code, int64_t{0}, al_fx_sub(al_len(code), al_len(tail))), thms, "\n", tail);
  } else {
    return al_cat(code, "\n", thms, "\n");
  }
}

/// Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t15_write_negs(auto negs, std::string code, std::string tmp_dir, int64_t i, auto jobs, auto keys) {
  if (al_is_null(negs)) {
    return al_cons(al_reverse(jobs), al_reverse(keys));
  } else {
    const auto key = al_cat("t15_neg_", al_str(i));
    const auto p = al_cat(tmp_dir, "/", key, ".lean");
    (void)(al_write_file(p, xal_st_t15_insert(code, "T15Test", al_head(negs))));
    return xal_st_t15_write_negs(
      al_tail(negs),
      code,
      tmp_dir,
      al_fx_add(i, int64_t{1}),
      al_cons(al_list(key, p), jobs),
      al_cons(al_cons(key, p), keys)
    );
  }
}

/// The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
/// concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
/// an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
// local
[[nodiscard]] std::string xal_st_t15_mod_pos_src() {
  return al_cat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n", "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n", "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n", "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n", "(import cv)\n", "(import sq)\n", "(import bj)\n", "(import m2)\n", "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n", "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n", "(def demo4 () -> bool (back 3 t))\n", "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n");
}

/// Shared module prelude of the module negatives: an associated type declared, bound and exported in a module.
// local
[[nodiscard]] std::string xal_st_t15_msq() {
  return al_cat("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))");
}

/// Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
/// the flat passes refuse, and module visibility still applies to traits and associated types.
// local
[[nodiscard]] AlVal xal_st_t15_mod_extract_negs() {
  const auto s = xal_st_t15_msq();
  const auto cv = al_cat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))");
  return al_list(
    al_cat(cv, " (import cv) (def demo () -> any (convert 42))"),
    al_cat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
    al_cat(s, " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
    al_cat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
    al_cat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
    "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
    "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
    "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))"
  );
}

/// Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem.
// local
[[nodiscard]] AlVal xal_st_t15_mod_kernel_negs() {
  const auto s = xal_st_t15_msq();
  return al_list(
    al_cat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))", " (def f () -> i64 (ensures (= result 4)) (g 3))"),
    al_cat("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))", " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))", " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)", " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
    al_cat(s, " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))", " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)")
  );
}

/// Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t15_write_mod_negs(auto srcs, std::string tmp_dir, auto use_pre, int64_t i, auto jobs, auto keys) {
  if (al_is_null(srcs)) {
    return al_cons(true, al_cons(al_reverse(jobs), al_reverse(keys)));
  } else {
    const auto pr = xal_parse_lisp(al_head(srcs));
    if (al_is_null(al_head(pr))) {
      return al_cons(al_tail(pr), nullptr);
    } else {
      const auto [ok, code, _dc, _lc] = xal_translate_program_opts(al_tail(pr), "T15ModNeg", use_pre);
      if (al_is_null(ok)) {
        return al_cons(al_cat("T15 module kernel negative failed to extract: ", code), nullptr);
      } else {
        const auto key = al_cat("t15_mneg_", al_str(i));
        const auto p = al_cat(tmp_dir, "/", key, ".lean");
        (void)(al_write_file(p, code));
        return xal_st_t15_write_mod_negs(
          al_tail(srcs),
          tmp_dir,
          use_pre,
          al_fx_add(i, int64_t{1}),
          al_cons(al_list(key, p), jobs),
          al_cons(al_cons(key, p), keys)
        );
      }
    }
  }
}

/// Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t15_prep_mods(std::string tmp_dir, auto use_pre) {
  const auto pres = xal_parse_lisp(xal_st_t15_mod_pos_src());
  if (al_is_null(xal_st_all_rejected_p(xal_st_t15_mod_extract_negs()))) {
    return std::vector<AlVal>{"T15 module negative extraction case was not rejected"};
  } else if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{al_tail(pres)};
  } else {
    const auto [ok, code, _dc, _lc] = xal_translate_program_opts(al_tail(pres), "T15ModTest", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{al_cat("T15 module positive failed to extract: ", code)};
    } else {
      const auto p = al_cat(tmp_dir, "/t15_mods.lean");
      const auto has_model = al_and(
        (!(al_truthy(xal_str_contains_p(code, "sorry")))),
        [&]() -> AlVal {
          return al_and(
            xal_str_contains_p(code, "theorem demo1_spec"),
            [&]() -> AlVal {
              return al_and(
                xal_str_contains_p(code, "theorem demo2_spec"),
                [&]() -> AlVal {
                  return al_and(
                    xal_str_contains_p(code, "theorem m2_z_spec"),
                    [&]() -> AlVal {
                      return xal_str_contains_p(code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen");
                    }
                  );
                }
              );
            }
          );
        }
      );
      const auto nr = [&]() -> AlVal {
        (void)(al_write_file(p, code));
        return xal_st_t15_write_mod_negs(
          xal_st_t15_mod_kernel_negs(),
          tmp_dir,
          use_pre,
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      if (!(al_eq(al_head(nr), true))) {
        return std::vector<AlVal>{al_head(nr)};
      } else {
        return std::vector<AlVal>{
          nullptr,
          al_cons(al_list("t15_mods", p), al_head(al_tail(nr))),
          p,
          has_model,
          al_tail(al_tail(nr)),
        };
      }
    }
  }
}

/// Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
/// rejections, and one file per kernel negative.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t15(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto negs = xal_st_t15_extract_negs();
  const auto all_rej = xal_st_all_rejected_p(negs);
  const auto pres = xal_parse_lisp(xal_st_t15_pos_src());
  if (al_is_null(all_rej)) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      "T15 negative extraction case was not rejected",
    };
  } else if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(pres)};
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto [ok, lean_code, dcnt, _lcnt] = xal_translate_program_opts(al_tail(pres), "T15Test", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        al_cat("T15 positive suite failed to extract: ", lean_code),
      };
    } else {
      const auto forms = al_tail(pres);
      const auto rec = xal_st_t15_pred_name("config", false, forms);
      const auto ref = xal_st_t15_pred_name("config", true, forms);
      const auto opn = xal_st_t15_pred_name("opn", false, forms);
      const auto p = al_cat(tmp_dir, "/t15_types.lean");
      const auto full = xal_st_t15_insert(lean_code, "T15Test", xal_st_t15_pos_thms(rec, ref, opn));
      const auto has_model = al_and(
        xal_str_contains_p(lean_code, al_cat("def ", rec, " (v : AVal) : Bool")),
        [&]() -> AlVal {
          return al_and(
            xal_str_contains_p(lean_code, "aMapNoDup v"),
            [&]() -> AlVal {
              return al_and(
                xal_str_contains_p(
                  lean_code,
                  "decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xal_str_contains_p(lean_code, al_cat("def ", ref, " (v : AVal) : Bool")),
                    [&]() -> AlVal {
                      return al_and(
                        xal_str_contains_p(lean_code, "def __xt15_impl_convert_i64__bool_convert"),
                        [&]() -> AlVal {
                          return al_and(
                            xal_str_contains_p(lean_code, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen"),
                            [&]() -> AlVal {
                              return al_and(
                                xal_str_contains_p(lean_code, "def sum_seq__xt15_z28listz20i64z29"),
                                [&]() -> AlVal {
                                  return xal_str_contains_p(lean_code, "theorem demo4_spec");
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
      const auto no_sorry_src = (!(al_truthy(xal_str_contains_p(full, "sorry"))));
      const auto nr = [&]() -> AlVal {
        (void)(al_write_file(p, full));
        return xal_st_t15_write_negs(
          xal_st_t15_neg_thms(rec, ref, opn),
          lean_code,
          al_narrow<std::string>(tmp_dir),
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      const auto mp = xal_st_t15_prep_mods(al_narrow<std::string>(tmp_dir), use_pre);
      if (!al_is_null(al_at_c<0>(mp))) {
        return std::vector<AlVal>{al_sym("done"), nullptr, al_at_c<0>(mp)};
      } else {
        return std::vector<AlVal>{
          al_sym("run"),
          al_cons(al_list("t15_types", p), xal_append_fast(al_head(nr), al_at_c<1>(mp))),
          std::vector<AlVal>{
            p,
            dcnt,
            xal_proper_list_len(negs),
            no_sorry_src,
            has_model,
            al_tail(nr),
            mp,
          },
        };
      }
    }
  }
}

/// True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
/// `False` goal, never a crash, an unknown name or a missing result.
// local
// effects: !exec
[[nodiscard]] AlVal xal_st_t15_negs_refuted_p(auto lean_bin, auto tmp_dir, auto res_map, auto keys, auto use_pre) {
  if (al_is_null(keys)) {
    return true;
  } else {
    const auto ex = xal_st_get_lean_res(
      lean_bin,
      tmp_dir,
      res_map,
      al_head(al_head(keys)),
      al_tail(al_head(keys)),
      use_pre
    );
    const auto both = al_cat(al_nth(int64_t{1}, ex), "\n", al_nth(int64_t{2}, ex));
    return al_and(
      (!(al_nth(int64_t{0}, ex) == int64_t{0})),
      [&]() -> AlVal {
        return al_and(
          xal_str_contains_p(both, "unsolved goals"),
          [&]() -> AlVal {
            return al_and(
              xal_str_contains_p(both, "⊢ False"),
              [&]() -> AlVal {
                return xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_tail(keys), use_pre);
              }
            );
          }
        );
      }
    );
  }
}

/// Checks the live Lean results for the Wave-T15 suite.
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t15(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t15-traits-records-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t15-traits-records-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_types", al_at_c<0>(st), use_pre);
    const auto out = al_nth(int64_t{1}, ex);
    const auto err = al_nth(int64_t{2}, ex);
    const auto no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
    const auto no_warn = xal_st_no_warn_p(out, err);
    const auto kern_ok = xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<5>(st), use_pre);
    const auto mp = al_at_c<6>(st);
    const auto mex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_mods", al_at_c<2>(mp), use_pre);
    const auto mods_ok = al_and(
      (al_nth(int64_t{0}, mex) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          al_at_c<3>(mp),
          [&]() -> AlVal {
            return al_and(
              xal_st_no_sorry_ax_p(al_nth(int64_t{1}, mex), al_nth(int64_t{2}, mex)),
              [&]() -> AlVal {
                return al_and(
                  xal_st_no_warn_p(al_nth(int64_t{1}, mex), al_nth(int64_t{2}, mex)),
                  [&]() -> AlVal {
                    return xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<4>(mp), use_pre);
                  }
                );
              }
            );
          }
        );
      }
    );
    const auto pass = al_and(
      (al_nth(int64_t{0}, ex) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          al_at_c<3>(st),
          [&]() -> AlVal {
            return al_and(
              no_sorry_ax,
              [&]() -> AlVal {
                return al_and(
                  no_warn,
                  [&]() -> AlVal {
                    return al_and(
                      al_at_c<4>(st),
                      [&]() -> AlVal {
                        return al_and(kern_ok, [&]() -> AlVal { return mods_ok; });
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
    return xal_st_report(
      "t15-traits-records-lean4",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 defuns=", al_str(al_at_c<1>(st)), " rejected=", al_str(al_at_c<2>(st)), " kernel_refuted=", al_str(xal_proper_list_len(al_at_c<5>(st))), " positive_theorems=10", " module_rejected=", al_str(xal_proper_list_len(xal_st_t15_mod_extract_negs())), " module_kernel_refuted=", al_str(xal_proper_list_len(al_at_c<4>(mp)))); }, [&]() { return al_cat("rc=", al_str(al_nth(int64_t{0}, ex)), " warn_ok=", (al_truthy(no_warn) ? "t" : "nil"), " has_model=", (al_truthy(al_at_c<4>(st)) ? "t" : "nil"), " kernel_refuted=", (al_truthy(kern_ok) ? "t" : "nil"), " mods_ok=", (al_truthy(mods_ok) ? "t" : "nil"), " mods_rc=", al_str(al_nth(int64_t{0}, mex)), " mods_err=", al_nth(int64_t{2}, mex), " err=", err, " out=", out); })
    );
  }
}

