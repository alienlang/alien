// [Alien pure view (cpp) | 16 fns, 0 structs | 1 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}

[[nodiscard]] AlVal xaf_t21_flat_len_node(std::string src, std::vector<AlVal> nd, int64_t col);
[[nodiscard]] std::vector<AlVal> xaf_t21_tag_len_node(std::vector<AlVal> nd);

/// Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable).
[[nodiscard]] bool xaf_t21_vec_builtin_p(std::string s) {
  return (al_equal(s, "vec-append") ||
    al_equal(s, "vec-push") ||
    al_equal(s, "vec-sub") ||
    al_equal(s, "vec-take") ||
    al_equal(s, "vec-drop") ||
    al_equal(s, "vec-tail"));
}

/// Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`).
[[nodiscard]] bool xaf_t21_poly_vec_head_p(std::string hn) {
  return (al_equal(hn, "vec") ||
    al_equal(hn, "!vec") ||
    al_equal(hn, "&vec") ||
    al_equal(hn, "pvec"));
}

/// Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms.
[[nodiscard]] bool xaf_t21_packed_vec_head_p(std::string hn) {
  return (al_equal(hn, "i64-vec") ||
    al_equal(hn, "!i64-vec") ||
    al_equal(hn, "&i64-vec") ||
    al_equal(hn, "f64-vec") ||
    al_equal(hn, "!f64-vec") ||
    al_equal(hn, "&f64-vec") ||
    al_equal(hn, "f32-vec") ||
    al_equal(hn, "!f32-vec") ||
    al_equal(hn, "&f32-vec") ||
    al_equal(hn, "i32-vec") ||
    al_equal(hn, "!i32-vec") ||
    al_equal(hn, "&i32-vec") ||
    al_equal(hn, "u8-vec") ||
    al_equal(hn, "!u8-vec") ||
    al_equal(hn, "&u8-vec"));
}

/// Recognize any length-indexed vector type constructor head.
[[nodiscard]] bool xaf_t21_vecn_head_p(std::string hn) {
  return (xaf_t21_poly_vec_head_p(hn) || xaf_t21_packed_vec_head_p(hn));
}

/// Recognize a linear length arithmetic operator head (`+`, `-`, `*`).
// local
[[nodiscard]] bool xaf_t21_len_op_p(std::string hn) {
  return (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*"));
}

/// Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree).
[[nodiscard]] bool xaf_t21_len_expr_node_p(std::vector<AlVal> nd) {
  return (al_eq(al_at_c<0>(nd), al_sym("list")) &&
    al_truthy([&]() -> AlVal {
      const auto items = al_at_c<1>(nd);
      return al_and(
        al_is_pair(items),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_tail(items)),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(al_tail(al_tail(items))),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto hn = xaf_sym_low(xaf_item_node(al_head(items)));
                    return al_and(
                      (!al_is_null(hn)),
                      [&]() -> AlVal {
                        return al_and(
                          xaf_t21_len_op_p(hn),
                          [&]() -> AlVal {
                            return xaf_all_p(
                              al_tail(items),
                              [=](auto it) -> AlVal {
                                const auto cnd = xaf_item_node(it);
                                return (al_eq(al_at_c<0>(cnd), al_sym("atom")) || xaf_t21_len_expr_node_p(cnd));
                              }
                            );
                          }
                        );
                      }
                    );
                  }();
                }
              );
            }
          );
        }
      );
    }()));
}

/// Check whether a compound length CST node is completely free of leading, inline, or trailing comments.
// local
[[nodiscard]] bool xaf_t21_len_cmt_free_p(std::vector<AlVal> nd) {
  if (al_eq(al_at_c<0>(nd), al_sym("atom"))) {
    return true;
  } else if (al_eq(al_at_c<0>(nd), al_sym("list"))) {
    return (al_is_null(xaf_strip_blank_triv(al_at_c<2>(nd), nullptr)) &&
      al_truthy(xaf_all_p(
        al_at_c<1>(nd),
        [=](auto it) -> AlVal {
          return ((!al_truthy(xaf_item_has_cmts_p(it))) && xaf_t21_len_cmt_free_p(xaf_item_node(it)));
        }
      )));
  } else {
    return false;
  }
}

/// Render a comment-free CST item inside a compound length expression onto a single line.
// local
[[nodiscard]] AlVal xaf_t21_flat_len_item(std::string src, std::vector<AlVal> it, int64_t col) {
  if (al_truthy(xaf_item_has_cmts_p(it))) {
    return nullptr;
  } else {
    return xaf_t21_flat_len_node(src, xaf_item_node(it), col);
  }
}

/// Join rendered child items of a comment-free compound length list with single spaces.
// local
[[nodiscard]] AlVal xaf_t21_flat_len_list(std::string src, std::vector<std::vector<AlVal>> items, int64_t col, std::vector<std::string> acc) {
  if (al_list_empty(items)) {
    return al_string_join(al_reverse(acc), " ");
  } else {
    const auto part = xaf_t21_flat_len_item(src, al_head(items), col);
    if (al_is_null(part)) {
      return nullptr;
    } else {
      return xaf_t21_flat_len_list(
        src,
        al_tail(items),
        al_fx_add(col, al_fx_add(al_len(part), int64_t{1})),
        al_cons(part, acc)
      );
    }
  }
}

/// Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it.
[[nodiscard]] AlVal xaf_t21_flat_len_node(std::string src, std::vector<AlVal> nd, int64_t col) {
  if (al_eq(al_at_c<0>(nd), al_sym("list"))) {
    if (!(al_is_null(xaf_strip_blank_triv(al_at_c<2>(nd), nullptr)))) {
      return nullptr;
    } else {
      const auto inside = xaf_t21_flat_len_list(src, al_at_c<1>(nd), al_fx_add(col, int64_t{1}), {});
      if (al_is_null(inside)) {
        return nullptr;
      } else {
        return al_cat("(", inside, ")");
      }
    }
  } else {
    const auto out = xaf_emit_node(src, nd, col);
    if (al_truthy(xaf_has_nl(out))) {
      return nullptr;
    } else {
      return out;
    }
  }
}

/// Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line.
// local
[[nodiscard]] AlVal xaf_t21_tag_len_items(std::vector<std::vector<AlVal>> items, auto acc) {
  if (al_list_empty(items)) {
    return al_reverse(acc);
  } else {
    const auto it = al_head(items);
    const auto cnd = xaf_item_node(it);
    const auto nnd = al_if(al_eq(al_at_c<0>(cnd), al_sym("list")), [&]() { return xaf_t21_tag_len_node(cnd); }, [&]() { return cnd; });
    return xaf_t21_tag_len_items(al_tail(items), al_cons(xaf_mk_item(nullptr, nnd, ""), acc));
  }
}

/// Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression.
// local
[[nodiscard]] std::vector<AlVal> xaf_t21_tag_len_node(std::vector<AlVal> nd) {
  return std::vector<AlVal>{
    al_sym("list"),
    xaf_t21_tag_len_items(al_at_c<1>(nd), nullptr),
    nullptr,
    int64_t{-1},
    int64_t{-1},
    int64_t{-1},
    al_sym("t21-len"),
  };
}

/// Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments.
[[nodiscard]] std::tuple<AlVal, AlVal> xaf_t21_xform_len_node(std::vector<AlVal> nd, auto src) {
  if ((!xaf_t21_len_expr_node_p(nd)) || (!xaf_t21_len_cmt_free_p(nd))) {
    return std::make_tuple(nullptr, nd);
  } else {
    const auto st = xaf_node_start(nd);
    if ((st < int64_t{0}) || al_is_null(src)) {
      return std::make_tuple(nullptr, nd);
    } else {
      const auto flat = xaf_t21_flat_len_node(al_narrow<std::string>(src), nd, xaf_node_col(nd));
      const auto orig = al_sub(src, st, xaf_node_end(nd));
      if ((!al_is_null(flat)) && (!(al_equal(flat, orig)))) {
        return std::make_tuple(true, xaf_t21_tag_len_node(nd));
      } else {
        return std::make_tuple(nullptr, nd);
      }
    }
  }
}

/// Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line.
// local
[[nodiscard]] std::tuple<AlVal, AlVal> xaf_t21_ret_vecn_if(bool chg, std::vector<std::vector<AlVal>> items, auto trail, std::vector<AlVal> orig) {
  if (!chg) {
    return std::make_tuple(nullptr, orig);
  } else if (al_is_null(xaf_strip_blank_triv(trail, nullptr)) &&
    al_truthy(xaf_all_p(
      items,
      [=](auto it) -> AlVal {
        return (!al_truthy(xaf_item_has_cmts_p(it)));
      }
    ))) {
    return std::make_tuple(true, std::vector<AlVal>{
      al_sym("list"),
      items,
      nullptr,
      int64_t{-1},
      int64_t{-1},
      int64_t{-1},
      al_sym("t21-len"),
    });
  } else {
    return std::make_tuple(true, xaf_mk_list_node(items, trail));
  }
}

/// Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line.
[[nodiscard]] std::tuple<AlVal, AlVal> xaf_t21_xform_vecn_type(std::vector<AlVal> nd, std::vector<std::vector<AlVal>> items, auto bound, auto flags, auto src) {
  const auto hd_it = al_head(items);
  const auto hn = xaf_sym_low(xaf_item_node(hd_it));
  const auto args = al_tail(items);
  const auto argc = xaf_list_len(args);
  if (xaf_t21_poly_vec_head_p(hn) && (argc == int64_t{2})) {
    const auto e_it = al_head(args);
    const auto l_it = al_head(al_tail(args));
    const auto [echg, e2] = xaf_xform_type_node(xaf_item_node(e_it), bound, flags);
    const auto [lchg, l2] = xaf_t21_xform_len_node(xaf_item_node(l_it), src);
    return xaf_t21_ret_vecn_if(
      (al_truthy(echg) || al_truthy(lchg)),
      std::vector<std::vector<AlVal>>{
        hd_it,
        xaf_item_with_node(e_it, e2),
        xaf_item_with_node(l_it, l2),
      },
      al_at_c<2>(nd),
      nd
    );
  } else if (xaf_t21_packed_vec_head_p(hn) && (argc == int64_t{1})) {
    const auto l_it = al_head(args);
    const auto [lchg, l2] = xaf_t21_xform_len_node(xaf_item_node(l_it), src);
    return xaf_t21_ret_vecn_if(
      al_truthy(lchg),
      std::vector<std::vector<AlVal>>{hd_it, xaf_item_with_node(l_it, l2)},
      al_at_c<2>(nd),
      nd
    );
  } else if (xaf_t21_poly_vec_head_p(hn) && (argc == int64_t{1})) {
    const auto e_it = al_head(args);
    const auto [echg, e2] = xaf_xform_type_node(xaf_item_node(e_it), bound, flags);
    return xaf_ret_list_if(echg, al_list(hd_it, xaf_item_with_node(e_it, e2)), al_at_c<2>(nd), nd);
  } else {
    return std::make_tuple(nullptr, nd);
  }
}

/// Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xaf_run_wave_t21_self_tests() {
  const auto all = std::vector<AlVal>{true, true, true, true, nullptr, nullptr};
  const auto fold = std::vector<AlVal>{true, true, true, true, true, nullptr};
  return xaf_all_pass(
    xaf_st_case(
      "t21c-compound-len-reflow-one-line",
      al_cat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n", "  -> (vec i64 (+\n", "               M\n", "               N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+\n", "                               (* 2 N)\n", "                               1)))) -> (f64-vec (-\n", "                                                   (* 2 N)\n", "                                                   0))\n", "  (vec-tail v))\n"),
      al_cat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n", "  (vec-tail v))\n"),
      all
    ),
    xaf_st_case(
      "t21c-long-compound-len-stays-one-line",
      al_cat("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n", "                                                                          h)))))\n", "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
      al_cat("(def (wide-concat a b c d e f g h) ((xs\n", "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
      all
    ),
    xaf_st_unchanged(
      "t21c-all-families-and-disambig-idempotent",
      al_cat("(def (six M N)\n", "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n", "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n", "  -> (? (vec i64 (+ M N)))\n", "  (vec-append a (vec-push (vec-take a M) 1)))\n", "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n", "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n", "  v)\n", "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n", "  (vec-tail v))\n"),
      all
    ),
    xaf_st_cmt_ok(
      "t21c-compound-len-comments-preserved",
      al_cat("(def (f M N)\n", "  ((v (vec i64 (+ M ; left\n", "                  N)))) ; right\n", "  -> (vec i64 (+ M N))\n", "  (let ((x (vec-take v M)))\n", "    (let ((y (vec-drop v M)))\n", "      (vec-append x y))))\n"),
      all
    ),
    xaf_st_case(
      "t21c-body-letstar-and-builtins-preserved",
      al_cat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let ((x (vec-sub a 0 M)))\n", "    (let ((y (vec-sub b 0 N)))\n", "      (vec-append x y))))\n"),
      al_cat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let* ((x (vec-sub a 0 M))\n", "         (y (vec-sub b 0 N)))\n", "    (vec-append x y)))\n"),
      all
    ),
    xaf_st_unchanged(
      "t21c-fold-macros-does-not-duplicate-vec-push",
      al_cat("(defmacro dup2 (x) `(list ,x ,x))\n", "(def f ((v (vec i64))) -> (list (vec i64))\n", "  (list (vec-push v 1) (vec-push v 1)))\n"),
      fold
    ),
    xaf_st_thread_typing(
      "t21c-compound-uniq-and-bor-no-thread",
      all,
      "(import ext)\n",
      ("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", true),
      ("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", true)
    )
  );
}

