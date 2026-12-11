// [Alien pure view (cpp) | 57 fns, 0 structs | 0 effectful]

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
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] XalRespair xal_t21a_check_decl(auto hdr, auto base, auto fld);
[[nodiscard]] AlVal xal_t21a_erase_nt_types(auto xs, auto ntmap, auto acc);
[[nodiscard]] XalRespair xal_t21a_desugar_scope(auto forms, auto aliases);

/// True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`).
// local
[[nodiscard]] bool xal_t21a_raw_head_p(auto f, auto aliases) {
  return (al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    al_is_sym(al_head(f)) &&
    (!al_is_null(al_head(f))) &&
    al_truthy([&]() -> AlVal {
      const auto h = al_string_downcase(al_str(al_head(f)));
      return (al_equal(h, "newtype") ||
        al_equal(h, "macros/newtype") ||
        ((!al_is_null(aliases)) && al_has(aliases, h)));
    }()));
}

/// True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker.
[[nodiscard]] bool xal_t21a_ntbase_p(auto ty) {
  return (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(ty) == int64_t{2}) &&
    al_is_sym(al_head(ty)) &&
    (!al_is_null(al_head(ty))) &&
    al_equal(al_string_downcase(al_str(al_head(ty))), "__xa_ntbase"));
}

/// Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
/// `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
// local
[[nodiscard]] AlVal xal_t21a_carrier_field(auto f) {
  if (al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    (xal_proper_list_len(f) == int64_t{3}) &&
    al_is_sym(al_head(f)) &&
    (al_eq(al_head(f), al_sym("struct")) || al_eq(al_head(f), al_sym("defstruct")))) {
    const auto f2 = al_nth(int64_t{2}, f);
    const auto fld = [&]() -> AlVal {
      if (al_is_pair(f2) &&
        al_truthy(xal_proper_list_p(f2)) &&
        (xal_proper_list_len(f2) == int64_t{1}) &&
        al_is_pair(al_head(f2))) {
        return al_head(f2);
      } else {
        return f2;
      }
    }();
    const auto fln = al_if((al_is_pair(fld) && al_truthy(xal_proper_list_p(fld))), [&]() { return xal_proper_list_len(fld); }, [&]() { return int64_t{0}; });
    if ((fln >= int64_t{2}) &&
      al_is_sym(al_head(fld)) &&
      (!al_is_null(al_head(fld))) &&
      xal_t21a_ntbase_p(al_head(al_tail(fld)))) {
      const auto inner = al_head(al_tail(al_head(al_tail(fld))));
      if (fln == int64_t{2}) {
        return al_cons(al_head(fld), inner);
      } else {
        return al_cons(al_head(fld), al_cons(inner, al_cons(al_sym("nt-b"), xal_t12_subst_list(al_tail(al_tail(fld)), al_head(fld), al_sym("nt-b"), nullptr))));
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans.
[[nodiscard]] AlVal xal_t21a_strip_ntbase(auto ty) {
  const auto t1 = al_if(xal_t21a_ntbase_p(ty), [&]() { return al_head(al_tail(ty)); }, [&]() { return ty; });
  if (al_truthy(xal_t12_refine_form_p(t1, nullptr))) {
    return al_head(t1);
  } else {
    return t1;
  }
}

/// Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans.
[[nodiscard]] AlVal xal_t21a_flat_field(auto fld) {
  if (al_is_pair(fld) &&
    al_truthy(xal_proper_list_p(fld)) &&
    (xal_proper_list_len(fld) >= int64_t{2}) &&
    xal_t21a_ntbase_p(al_head(al_tail(fld)))) {
    return al_list(al_head(fld), xal_t21a_strip_ntbase(al_head(al_tail(fld))));
  } else {
    return fld;
  }
}

/// True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`.
// local
[[nodiscard]] bool xal_t21a_carrier_p(auto f) {
  return (!al_is_null(xal_t21a_carrier_field(f)));
}

/// Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope.
// local
[[nodiscard]] AlVal xal_t21a_macro_aliases(auto forms, auto acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    return xal_t21a_macro_aliases(
      al_tail(forms),
      [&]() -> AlVal {
        if (al_is_pair(f) &&
          al_truthy(xal_proper_list_p(f)) &&
          (xal_proper_list_len(f) >= int64_t{4}) &&
          al_is_sym(al_head(f)) &&
          al_equal(al_string_downcase(al_str(al_head(f))), "import") &&
          al_is_sym(al_nth(int64_t{1}, f)) &&
          al_equal(al_string_downcase(al_str(al_nth(int64_t{1}, f))), "macros") &&
          al_is_sym(al_nth(int64_t{2}, f)) &&
          al_equal(al_string_downcase(al_str(al_nth(int64_t{2}, f))), ":as") &&
          al_is_sym(al_nth(int64_t{3}, f)) &&
          (!(al_is_null(al_nth(int64_t{3}, f))))) {
          return al_put(acc, al_cat(al_string_downcase(al_str(al_nth(int64_t{3}, f))), "/newtype"), true);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier.
[[nodiscard]] bool xal_t21a_present_p(auto forms, auto aliases) {
  if (!al_is_pair(forms)) {
    return false;
  } else if (xal_t21a_raw_head_p(al_head(forms), aliases) || xal_t21a_carrier_p(al_head(forms))) {
    return true;
  } else if (al_is_pair(al_head(forms)) &&
    al_truthy(xal_proper_list_p(al_head(forms))) &&
    al_eq(al_head(al_head(forms)), al_sym("module")) &&
    al_is_pair(al_tail(al_head(forms))) &&
    al_truthy([&]() -> AlVal {
      const auto mb = al_tail(al_tail(al_head(forms)));
      return xal_t21a_present_p(mb, xal_t21a_macro_aliases(mb, aliases));
    }())) {
    return true;
  } else {
    return xal_t21a_present_p(al_tail(forms), aliases);
  }
}

/// Reserved type names that a newtype declaration cannot shadow.
// local
[[nodiscard]] bool xal_t21a_reserved_type_p(std::string s) {
  return (al_truthy(xal_reserved_type_name_p(al_sym(s))) ||
    al_equal(s, "or") ||
    al_equal(s, "?") ||
    al_equal(s, "tuple") ||
    al_equal(s, "fn") ||
    al_equal(s, "function") ||
    al_equal(s, "record") ||
    al_equal(s, "!record") ||
    al_equal(s, "values") ||
    al_equal(s, "dyn") ||
    al_equal(s, "t") ||
    al_equal(s, "nil") ||
    al_equal(s, "_") ||
    al_equal(s, "newtype"));
}

/// True for a valid newtype name symbol.
// local
[[nodiscard]] bool xal_t21a_valid_type_name_p(auto s) {
  return (al_is_sym(s) &&
    (!al_is_null(s)) &&
    (!(al_eq(s, true))) &&
    al_truthy([&]() -> AlVal {
      const auto low = al_string_downcase(al_str(s));
      return ((al_len(low) > int64_t{0}) &&
        (!(al_at_c<0>(low) == int64_t{58})) &&
        (!(al_at_c<0>(low) == int64_t{33})) &&
        (!(al_at_c<0>(low) == int64_t{38})) &&
        (!xal_t21a_reserved_type_p(low)));
    }()));
}

/// True for a packed vector base name.
// local
[[nodiscard]] bool xal_t21a_packed_vec_p(std::string s) {
  return (al_equal(s, "i64-vec") ||
    al_equal(s, "f64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec"));
}

/// True for a `!`-prefixed FBIP container base name.
// local
[[nodiscard]] bool xal_t21a_bang_base_p(std::string rest) {
  return (al_equal(rest, "vec") ||
    al_equal(rest, "map") ||
    al_equal(rest, "strbuf") ||
    al_equal(rest, "record") ||
    xal_t21a_packed_vec_p(rest));
}

/// True for a valid newtype parameter: plain type variable `a` or effect variable `!e`.
// local
[[nodiscard]] bool xal_t21a_valid_tparam_p(auto p) {
  return (al_is_sym(p) &&
    (!al_is_null(p)) &&
    (!(al_eq(p, true))) &&
    al_truthy([&]() -> AlVal {
      const auto low = al_string_downcase(al_str(p));
      if (al_len(low) == int64_t{0}) {
        return nullptr;
      } else if (al_at_c<0>(low) == int64_t{33}) {
        const auto rest = al_sub(low, int64_t{1}, al_len(low));
        return ((al_len(rest) > int64_t{0}) &&
          (!(al_equal(rest, "pure"))) &&
          (!(al_equal(rest, "unique"))) &&
          (!xal_t21a_bang_base_p(rest)) &&
          (!(al_truthy(al_member(rest, sexp("io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"))))));
      } else {
        return ((!(al_at_c<0>(low) == int64_t{58})) &&
          (!(al_at_c<0>(low) == int64_t{38})) &&
          (!xal_t21a_reserved_type_p(low)));
      }
    }()));
}

/// Validates a non-empty list of newtype parameters with no duplicates.
// local
[[nodiscard]] XalRespair xal_t21a_chk_tparams(auto tps, auto seen) {
  if (al_is_null(tps)) {
    return al_cons(true, true);
  } else if (!al_is_pair(tps)) {
    return al_cons(nullptr, "newtype: invalid type header");
  } else if (!xal_t21a_valid_tparam_p(al_head(tps))) {
    return al_cons(nullptr, al_cat("newtype: invalid type parameter ", al_str(al_head(tps))));
  } else if (al_has(seen, al_string_downcase(al_str(al_head(tps))))) {
    return al_cons(nullptr, al_cat("newtype: duplicate type parameter ", al_str(al_head(tps))));
  } else {
    return xal_t21a_chk_tparams(
      al_tail(tps),
      al_put(seen, al_string_downcase(al_str(al_head(tps))), true)
    );
  }
}

/// Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`.
// local
[[nodiscard]] XalRespair xal_t21a_chk_hdr(auto hdr) {
  if (al_is_sym(hdr)) {
    if (xal_t21a_valid_type_name_p(hdr)) {
      return al_cons(true, al_cons(hdr, nullptr));
    } else {
      return al_cons(nullptr, al_cat("newtype: invalid type name ", al_str(hdr)));
    }
  } else if (al_is_pair(hdr) && al_truthy(xal_proper_list_p(hdr))) {
    if (!xal_t21a_valid_type_name_p(al_head(hdr))) {
      return al_cons(nullptr, al_cat("newtype: invalid type name ", al_str(al_head(hdr))));
    } else if (al_is_null(al_tail(hdr))) {
      return al_cons(nullptr, al_cat("newtype: generic type header expects at least 1 type parameter ", al_str(hdr)));
    } else {
      return xal_let_ok(
        (_ok(xal_t21a_chk_tparams(al_tail(hdr), AlMap{})))(),
        al_cons(true, al_cons(al_head(hdr), al_tail(hdr)))
      );
    }
  } else {
    return al_cons(nullptr, al_cat("newtype: invalid type header ", al_str(hdr)));
  }
}

/// Validates the surface base type expression of a newtype declaration.
// local
[[nodiscard]] XalRespair xal_t21a_chk_base(auto base) {
  if (al_is_sym(base) && (!al_is_null(base)) && (!(al_eq(base, true)))) {
    const auto low = al_string_downcase(al_str(base));
    if ((al_at_c<0>(low) == int64_t{33}) &&
      (!((al_len(low) > int64_t{1}) && xal_t21a_bang_base_p(al_sub(low, int64_t{1}, al_len(low)))))) {
      return al_cons(nullptr, al_cat("newtype: invalid base type ", al_str(base)));
    } else {
      return al_cons(true, base);
    }
  } else if (al_is_pair(base) && al_truthy(xal_proper_list_p(base)) && (!al_is_null(al_head(base)))) {
    return al_cons(true, base);
  } else {
    return al_cons(nullptr, al_cat("newtype: invalid base type ", al_str(base)));
  }
}

/// Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans).
// local
[[nodiscard]] XalRespair xal_t21a_chk_field(auto fld) {
  if (al_is_sym(fld) &&
    (!al_is_null(fld)) &&
    (!(al_eq(fld, true))) &&
    al_truthy([&]() -> AlVal {
      const auto low = al_string_downcase(al_str(fld));
      return ((al_len(low) > int64_t{0}) &&
        (!(al_equal(low, "p"))) &&
        (!(al_equal(low, "_"))) &&
        (!(al_at_c<0>(low) == int64_t{58})) &&
        (!(al_at_c<0>(low) == int64_t{33})) &&
        (!(al_at_c<0>(low) == int64_t{38})));
    }())) {
    return al_cons(true, fld);
  } else {
    return al_cons(nullptr, al_cat("newtype: invalid field name ", al_str(fld)));
  }
}

/// Rejects any newtype header type parameter used as a vector length index in `base` (message 17).
// local
[[nodiscard]] XalRespair xal_t21a_chk_no_len_param(auto stk, auto tp_set) {
  if (al_is_null(stk)) {
    return al_cons(true, true);
  } else if (al_is_pair(al_head(stk))) {
    const auto e = al_head(stk);
    if (al_truthy(xal_proper_list_p(e)) && al_is_sym(al_head(e)) && (!al_is_null(al_head(e)))) {
      const auto h = xal_unbang_type_str(al_head(e));
      const auto ln = xal_proper_list_len(e);
      if ((al_equal(h, "vec") || al_equal(h, "vector")) &&
        (ln == int64_t{3}) &&
        al_is_sym(al_nth(int64_t{2}, e)) &&
        al_has(tp_set, al_string_downcase(al_str(al_nth(int64_t{2}, e))))) {
        return al_cons(nullptr, al_cat("newtype: length parameter ", al_str(al_nth(int64_t{2}, e)), " is not supported in a newtype header"));
      } else if (xal_t21a_packed_vec_p(h) &&
        (ln == int64_t{2}) &&
        al_is_sym(al_nth(int64_t{1}, e)) &&
        al_has(tp_set, al_string_downcase(al_str(al_nth(int64_t{1}, e))))) {
        return al_cons(nullptr, al_cat("newtype: length parameter ", al_str(al_nth(int64_t{1}, e)), " is not supported in a newtype header"));
      } else {
        return xal_t21a_chk_no_len_param(xal_append_fast(al_tail(e), al_tail(stk)), tp_set);
      }
    } else {
      return xal_t21a_chk_no_len_param(
        al_cons(al_head(e), al_cons(al_tail(e), al_tail(stk))),
        tp_set
      );
    }
  } else {
    return xal_t21a_chk_no_len_param(al_tail(stk), tp_set);
  }
}

/// Builds a lowercase string set from a list of parameter symbols.
// local
[[nodiscard]] AlVal xal_t21a_sym_set(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return acc;
  } else {
    return xal_t21a_sym_set(
      al_tail(xs),
      al_put(acc, al_string_downcase(al_str(al_head(xs))), true)
    );
  }
}

/// Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value.
// local
[[nodiscard]] AlVal xal_t21a_strip_affine_base(auto base) {
  if (al_is_sym(base) && (!al_is_null(base))) {
    const auto s = al_string_downcase(al_str(base));
    if ((al_len(s) > int64_t{1}) &&
      (al_at_c<0>(s) == int64_t{33}) &&
      xal_t21a_bang_base_p(al_sub(s, int64_t{1}, al_len(s)))) {
      return al_sym(al_sub(al_str(base), int64_t{1}, al_len(al_str(base))));
    } else {
      return base;
    }
  } else if (al_is_pair(base) &&
    al_truthy(xal_proper_list_p(base)) &&
    al_is_sym(al_head(base)) &&
    (!al_is_null(al_head(base)))) {
    const auto s = al_string_downcase(al_str(al_head(base)));
    if ((al_len(s) > int64_t{1}) &&
      (al_at_c<0>(s) == int64_t{33}) &&
      xal_t21a_bang_base_p(al_sub(s, int64_t{1}, al_len(s)))) {
      return al_cons(al_sym(al_sub(al_str(al_head(base)), int64_t{1}, al_len(al_str(al_head(base))))), al_tail(base));
    } else {
      return base;
    }
  } else {
    return base;
  }
}

/// Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
/// into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
// local
[[nodiscard]] XalRespair xal_t21a_parse_decl(auto f) {
  const auto cf = xal_t21a_carrier_field(f);
  const auto is_car = (!al_is_null(cf));
  const auto ln = xal_proper_list_len(f);
  if ((!al_truthy(is_car)) && (!((ln == int64_t{3}) || (ln == int64_t{4})))) {
    return al_cons(nullptr, "newtype: expected (newtype Name BaseType [field-name])");
  } else {
    const auto hdr = al_nth(int64_t{1}, f);
    const auto base = al_if(al_truthy(is_car), [&]() { return al_tail(cf); }, [&]() { return al_nth(int64_t{2}, f); });
    const auto fld = [&]() -> AlVal {
      if (al_truthy(is_car)) {
        return al_head(cf);
      } else if (ln == int64_t{4}) {
        return al_nth(int64_t{3}, f);
      } else {
        return al_sym("val");
      }
    }();
    return xal_t21a_check_decl(hdr, base, fld);
  }
}

/// Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`.
// local
[[nodiscard]] XalRespair xal_t21a_check_decl(auto hdr, auto base, auto fld) {
  return xal_let_ok(
    hp(xal_t21a_chk_hdr(hdr))(_b(xal_t21a_chk_base(base)), _f(xal_t21a_chk_field(fld)), _l(xal_t21a_chk_no_len_param(al_list(base), xal_t21a_sym_set(al_tail(hp), AlMap{})))),
    al_cons(true, std::vector<AlVal>{al_head(hp), al_tail(hp), hdr, xal_t21a_strip_affine_base(base), fld})
  );
}

/// Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol.
// local
[[nodiscard]] AlVal xal_t21a_unrefine(auto base) {
  if (al_truthy(xal_t12_refine_form_p(base, nullptr))) {
    return al_head(base);
  } else {
    return base;
  }
}

/// Walks local newtype chains to detect cyclic declarations.
// local
[[nodiscard]] XalRespair xal_t21a_check_cycle_one(std::string nm, std::unordered_map<std::string, AlVal> ntmap, std::vector<std::string> vis) {
  if (al_truthy(al_member(nm, vis))) {
    return al_cons(nullptr, al_cat("newtype: cyclic newtype definition ", al_string_join(al_reverse(al_cons(nm, vis)), " -> ")));
  } else {
    const auto d = al_get(ntmap, nm);
    const auto base = xal_t21a_unrefine(al_at_c<3>(d));
    const auto bhead = [&]() -> AlVal {
      if (al_is_sym(base) && (!al_is_null(base))) {
        return al_string_downcase(al_str(base));
      } else if (al_is_pair(base) && al_is_sym(al_head(base)) && (!al_is_null(al_head(base)))) {
        return al_string_downcase(al_str(al_head(base)));
      } else {
        return "";
      }
    }();
    if ((al_len(bhead) > int64_t{0}) && al_has(ntmap, bhead)) {
      return xal_t21a_check_cycle_one(bhead, ntmap, al_cons(nm, vis));
    } else {
      return al_cons(true, base);
    }
  }
}

/// Checks every declared newtype in `names` for cycles.
// local
[[nodiscard]] XalRespair xal_t21a_check_cycles(auto names, auto ntmap) {
  if (al_is_null(names)) {
    return al_cons(true, true);
  } else {
    return xal_let_ok(
      (_ok(
        xal_t21a_check_cycle_one(
          al_head(names),
          al_narrow<std::unordered_map<std::string, AlVal>>(ntmap),
          {}
        )
      ))(),
      xal_t21a_check_cycles(al_tail(names), ntmap)
    );
  }
}

/// Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations).
// local
[[nodiscard]] AlVal xal_t21a_erase_nt_type(auto ty, auto ntmap) {
  if (al_is_sym(ty) && (!al_is_null(ty))) {
    const auto s = al_string_downcase(al_str(ty));
    if ((al_len(s) > int64_t{1}) &&
      ((al_at_c<0>(s) == int64_t{38}) || (al_at_c<0>(s) == int64_t{33})) &&
      al_has(ntmap, al_sub(s, int64_t{1}, al_len(s)))) {
      return al_sym(al_sub(al_str(ty), int64_t{1}, al_len(al_str(ty))));
    } else {
      return ty;
    }
  } else if (al_is_pair(ty) && al_truthy(xal_proper_list_p(ty))) {
    const auto hd = al_head(ty);
    if (al_is_sym(hd) && (!al_is_null(hd))) {
      const auto s = al_string_downcase(al_str(hd));
      if ((al_len(s) > int64_t{1}) &&
        ((al_at_c<0>(s) == int64_t{38}) || (al_at_c<0>(s) == int64_t{33})) &&
        al_has(ntmap, al_sub(s, int64_t{1}, al_len(s)))) {
        return al_cons(al_sym(al_sub(al_str(hd), int64_t{1}, al_len(al_str(hd)))), xal_t21a_erase_nt_types(al_tail(ty), ntmap, nullptr));
      } else {
        return al_cons(hd, xal_t21a_erase_nt_types(al_tail(ty), ntmap, nullptr));
      }
    } else {
      return ty;
    }
  } else {
    return ty;
  }
}

/// Maps `xal-t21a-erase-nt-type` over a list of type expressions.
// local
[[nodiscard]] AlVal xal_t21a_erase_nt_types(auto xs, auto ntmap, auto acc) {
  if (!al_is_pair(xs)) {
    return al_reverse(acc);
  } else {
    return xal_t21a_erase_nt_types(
      al_tail(xs),
      ntmap,
      al_cons(xal_t21a_erase_nt_type(al_head(xs), ntmap), acc)
    );
  }
}

/// Erases `&N`/`!N` in a `def`/`def-` parameter list.
// local
[[nodiscard]] AlVal xal_t21a_erase_params(auto ps, auto ntmap, auto acc) {
  if (!al_is_pair(ps)) {
    return xal_t18c_lean_rev_tail(acc, ps);
  } else {
    const auto p = al_head(ps);
    return xal_t21a_erase_params(
      al_tail(ps),
      ntmap,
      al_cons(al_if((al_is_pair(p) && al_is_pair(al_tail(p))), [&]() { return al_cons(al_head(p), al_cons(xal_t21a_erase_nt_type(al_head(al_tail(p)), ntmap), al_tail(al_tail(p)))); }, [&]() { return p; }), acc)
    );
  }
}

/// Erases `&N`/`!N` in a `def`/`def-` return type annotation.
// local
[[nodiscard]] AlVal xal_t21a_erase_ret(auto rest, auto ntmap) {
  if (al_is_pair(rest) &&
    al_is_sym(al_head(rest)) &&
    al_equal(al_string_downcase(al_str(al_head(rest))), "->") &&
    al_is_pair(al_tail(rest))) {
    return al_cons(al_head(rest), al_cons(xal_t21a_erase_nt_type(al_head(al_tail(rest)), ntmap), al_tail(al_tail(rest))));
  } else {
    return rest;
  }
}

/// Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope.
// local
[[nodiscard]] AlVal xal_t21a_erase_form(auto f, auto ntmap) {
  if (al_len(ntmap) == int64_t{0}) {
    return f;
  } else if (!(al_is_pair(f) &&
    al_truthy(xal_proper_list_p(f)) &&
    al_is_sym(al_head(f)) &&
    (!al_is_null(al_head(f))) &&
    al_is_pair(al_tail(f)))) {
    return f;
  } else {
    const auto h = al_string_downcase(al_str(al_head(f)));
    if ((al_equal(h, "def") ||
        al_equal(h, "def-") ||
        al_equal(h, "defun") ||
        al_equal(h, "defun-local")) &&
      al_is_pair(al_tail(al_tail(f)))) {
      return al_cons(al_head(f), al_cons(al_head(al_tail(f)), al_cons(xal_t21a_erase_params(al_nth(int64_t{2}, f), ntmap, nullptr), xal_t21a_erase_ret(al_tail(al_tail(al_tail(f))), ntmap))));
    } else {
      return f;
    }
  }
}

/// First pass over a scope collecting and validating every newtype / carrier declaration.
// local
[[nodiscard]] XalRespair xal_t21a_collect_scope(auto forms, auto aliases, auto ntmap, auto order) {
  if (!al_is_pair(forms)) {
    return al_cons(true, std::vector<AlVal>{ntmap, al_reverse(order)});
  } else {
    const auto f = al_head(forms);
    if (xal_t21a_raw_head_p(f, aliases) || xal_t21a_carrier_p(f)) {
      return xal_let_ok(
        d(xal_t21a_parse_decl(f))(),
        [&]() -> AlVal {
          const auto nlow = al_string_downcase(al_str(al_at_c<0>(d)));
          return xal_t21a_collect_scope(
            al_tail(forms),
            aliases,
            al_put(ntmap, nlow, d),
            al_cons(nlow, order)
          );
        }()
      );
    } else {
      return xal_t21a_collect_scope(al_tail(forms), aliases, ntmap, order);
    }
  }
}

/// Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`.
// local
[[nodiscard]] XalRespair xal_t21a_rewrite_scope(auto forms, auto aliases, auto ntmap, auto acc) {
  if (!al_is_pair(forms)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto f = al_head(forms);
    if (xal_t21a_raw_head_p(f, aliases) || xal_t21a_carrier_p(f)) {
      return xal_let_ok(
        d(xal_t21a_parse_decl(f))(),
        [&]() -> AlVal {
          const auto carrier = al_list(
            al_sym("struct"),
            al_at_c<2>(d),
            al_list(al_at_c<4>(d), al_list(al_sym("__xa_ntbase"), al_at_c<3>(d)))
          );
          return xal_t21a_rewrite_scope(al_tail(forms), aliases, ntmap, al_cons(carrier, acc));
        }()
      );
    } else if (al_is_pair(f) &&
      al_truthy(xal_proper_list_p(f)) &&
      al_eq(al_head(f), al_sym("module")) &&
      al_is_pair(al_tail(f))) {
      return xal_let_ok(
        (mb2(
          xal_t21a_desugar_scope(
            al_tail(al_tail(f)),
            xal_t21a_macro_aliases(al_tail(al_tail(f)), aliases)
          )
        ))(),
        xal_t21a_rewrite_scope(
          al_tail(forms),
          aliases,
          ntmap,
          al_cons(al_cons(al_sym("module"), al_cons(al_head(al_tail(f)), mb2)), acc)
        )
      );
    } else if (al_is_pair(f) &&
      al_truthy(xal_proper_list_p(f)) &&
      al_is_sym(al_head(f)) &&
      al_equal(al_string_downcase(al_str(al_head(f))), "__xa_newtype_meta")) {
      return xal_t21a_rewrite_scope(al_tail(forms), aliases, ntmap, acc);
    } else {
      return xal_t21a_rewrite_scope(
        al_tail(forms),
        aliases,
        ntmap,
        al_cons(xal_t21a_erase_form(f, ntmap), acc)
      );
    }
  }
}

/// Normalizes all newtype declarations and carriers within one scope (top-level or module body).
// local
[[nodiscard]] XalRespair xal_t21a_desugar_scope(auto forms, auto aliases) {
  return xal_let_ok(
    (col(xal_t21a_collect_scope(forms, aliases, AlMap{}, nullptr)))(_cyc(xal_t21a_check_cycles(al_at_c<1>(col), al_at_c<0>(col)))),
    xal_t21a_rewrite_scope(forms, aliases, al_at_c<0>(col), nullptr)
  );
}

/// Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present.
[[nodiscard]] XalRespair xal_t21a_desugar(auto forms) {
  const auto aliases = xal_t21a_macro_aliases(forms, AlMap{});
  if (!(xal_t21a_present_p(forms, aliases))) {
    return al_cons(true, forms);
  } else {
    return xal_t21a_desugar_scope(forms, aliases);
  }
}

/// Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`.
// local
[[nodiscard]] AlVal xal_t21a_collect_nt_refs_loop(auto forms, auto amap, auto tmap, auto acc) {
  if (!al_is_pair(forms)) {
    return acc;
  } else {
    const auto f = al_head(forms);
    const auto cf = xal_t21a_carrier_field(f);
    if (al_is_null(cf)) {
      return xal_t21a_collect_nt_refs_loop(al_tail(forms), amap, tmap, acc);
    } else {
      const auto hdr = xal_parse_type_header(al_head(al_tail(f)));
      if (al_is_null(hdr) || (!al_is_null(al_at_c<1>(hdr)))) {
        return xal_t21a_collect_nt_refs_loop(al_tail(forms), amap, tmap, acc);
      } else {
        const auto sn = al_at_c<0>(hdr);
        const auto fld = al_head(cf);
        const auto base = al_tail(cf);
        const auto r = xal_t12_rw_field_type(base, amap, tmap);
        if (al_is_null(al_at_c<0>(r)) || al_is_null(al_at_c<2>(r))) {
          return xal_t21a_collect_nt_refs_loop(al_tail(forms), amap, tmap, acc);
        } else {
          const auto acc_sym = xal_struct_op_sym_get(sn, fld);
          return xal_t21a_collect_nt_refs_loop(
            al_tail(forms),
            amap,
            tmap,
            al_put(acc, sn, std::vector<AlVal>{acc_sym, al_at_c<2>(r), al_at_c<3>(r)})
          );
        }
      }
    }
  }
}

/// Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`.
[[nodiscard]] AlVal xal_t21a_with_ntrefs(auto forms, auto amap, auto tmap) {
  const auto ntrefs = xal_t21a_collect_nt_refs_loop(forms, amap, tmap, AlMap{});
  if (al_len(ntrefs) == int64_t{0}) {
    return amap;
  } else {
    return al_put(amap, al_sym("__xal_t21a_ntrefs"), ntrefs);
  }
}

/// Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper.
[[nodiscard]] AlVal xal_t21a_rw_ntbase(auto ty, auto amap, auto tmap) {
  const auto r = xal_t12_rw_field_type(al_head(al_tail(ty)), amap, tmap);
  if (al_is_null(al_at_c<0>(r))) {
    return r;
  } else {
    return std::vector<AlVal>{
      al_sym("ok"),
      al_list(al_sym("__xa_ntbase"), al_at_c<1>(r)),
      al_at_c<2>(r),
      al_at_c<3>(r),
    };
  }
}

/// Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
/// Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
[[nodiscard]] AlVal xal_t21a_field_ntref(auto ty, auto amap, auto b) {
  const auto ntrefs = al_if(al_is_null(amap), [&]() { return nullptr; }, [&]() { return al_map_get_or(amap, al_sym("__xal_t21a_ntrefs"), nullptr); });
  if (al_is_null(ntrefs)) {
    return nullptr;
  } else if (al_is_sym(ty) && al_has(ntrefs, ty)) {
    const auto ent = al_get(ntrefs, ty);
    return std::vector<AlVal>{
      al_sym("ok"),
      ty,
      b,
      xal_t12_subst_list(
        al_at_c<2>(ent),
        al_at_c<1>(ent),
        al_list(al_at_c<0>(ent), b),
        nullptr
      ),
    };
  } else if (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    (xal_proper_list_len(ty) == int64_t{2}) &&
    al_is_sym(al_head(ty)) &&
    al_equal(al_string_downcase(al_str(al_head(ty))), "?") &&
    al_is_sym(al_head(al_tail(ty))) &&
    al_has(ntrefs, al_head(al_tail(ty)))) {
    const auto ent = al_get(ntrefs, al_head(al_tail(ty)));
    const auto ps = xal_t12_subst_list(
      al_at_c<2>(ent),
      al_at_c<1>(ent),
      al_list(al_at_c<0>(ent), b),
      nullptr
    );
    return std::vector<AlVal>{
      al_sym("ok"),
      ty,
      b,
      al_list(al_list(al_sym("if"), al_list(al_sym("null"), b), true, xal_t12_conj(ps))),
    };
  } else {
    return nullptr;
  }
}

/// Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
/// marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
[[nodiscard]] AlVal xal_t21a_parse_nt_struct(auto sn, auto raw, auto tparams, auto eparams, auto all_params) {
  if (al_is_pair(raw) &&
    al_is_null(al_tail(raw)) &&
    al_is_pair(al_head(raw)) &&
    al_truthy(xal_proper_list_p(al_head(raw))) &&
    (xal_proper_list_len(al_head(raw)) == int64_t{2}) &&
    al_is_sym(al_head(al_head(raw))) &&
    (!al_is_null(al_head(al_head(raw)))) &&
    xal_t21a_ntbase_p(al_head(al_tail(al_head(raw))))) {
    const auto fld = al_head(al_head(raw));
    const auto base = al_head(al_tail(al_head(al_tail(al_head(raw)))));
    return std::vector<AlVal>{
      sn,
      al_list(fld),
      al_list(base),
      true,
      tparams,
      eparams,
      all_params,
      al_cons(base, nullptr),
    };
  } else {
    return nullptr;
  }
}

/// True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype.
[[nodiscard]] bool xal_t21a_nt_srec_p(auto srec) {
  return (al_is_vec(srec) && (al_len(srec) >= int64_t{8}) && (!al_is_null(al_at_c<7>(srec))));
}

/// Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type.
// local
[[nodiscard]] AlVal xal_t21a_erased_base(auto ty, auto smap, int64_t depth) {
  if (depth <= int64_t{0}) {
    return ty;
  } else if (al_is_sym(ty) &&
    (!al_is_null(smap)) &&
    al_has(smap, ty) &&
    xal_t21a_nt_srec_p(al_get(smap, ty))) {
    return xal_t21a_erased_base(
      al_head(al_at_c<7>(al_get(smap, ty))),
      smap,
      al_fx_sub(depth, int64_t{1})
    );
  } else if (al_is_pair(ty) &&
    al_truthy(xal_proper_list_p(ty)) &&
    al_is_sym(al_head(ty)) &&
    (!al_is_null(smap)) &&
    al_has(smap, al_head(ty)) &&
    xal_t21a_nt_srec_p(al_get(smap, al_head(ty)))) {
    const auto sr = al_get(smap, al_head(ty));
    const auto bt = al_head(al_at_c<7>(sr));
    const auto tps = al_at_c<4>(sr);
    if (al_is_sym(bt) && (!(al_is_null(al_member(bt, tps))))) {
      return al_sym("any");
    } else {
      return xal_t21a_erased_base(bt, smap, al_fx_sub(depth, int64_t{1}));
    }
  } else {
    return ty;
  }
}

/// Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
/// Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
// local
[[nodiscard]] AlVal xal_t21a_resolve_srec(auto srec, auto smap, auto dmap) {
  if (!xal_t21a_nt_srec_p(srec)) {
    return srec;
  } else {
    const auto tparams = al_at_c<4>(srec);
    const auto raw_b = al_head(al_at_c<7>(srec));
    const auto eb = al_if((al_is_sym(raw_b) && (!(al_is_null(al_member(raw_b, tparams))))), [&]() { return al_sym("any"); }, [&]() { return xal_t21a_erased_base(raw_b, smap, int64_t{32}); });
    const auto tenv_s = std::vector<AlVal>{smap, dmap, nullptr, nullptr, tparams};
    const auto gp_str = xal_aval_union_member_pred(eb, tenv_s);
    return std::vector<AlVal>{
      al_at_c<0>(srec),
      al_at_c<1>(srec),
      al_at_c<2>(srec),
      al_at_c<3>(srec),
      al_at_c<4>(srec),
      al_at_c<5>(srec),
      al_at_c<6>(srec),
      al_cons(eb, gp_str),
    };
  }
}

/// Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`.
// local
[[nodiscard]] AlVal xal_t21a_resolve_smap_loop(auto ks, auto smap0, auto dmap, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto k = al_head(ks);
    return xal_t21a_resolve_smap_loop(
      al_tail(ks),
      smap0,
      dmap,
      al_put(acc, k, xal_t21a_resolve_srec(al_get(smap0, k), smap0, dmap))
    );
  }
}

/// Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`.
// local
[[nodiscard]] AlVal xal_t21a_resolve_tdecls_loop(auto tdecls, auto smap, auto acc) {
  if (al_is_null(tdecls)) {
    return al_reverse(acc);
  } else {
    const auto td = al_head(tdecls);
    return xal_t21a_resolve_tdecls_loop(
      al_tail(tdecls),
      smap,
      al_cons(al_if((al_eq(al_head(td), al_sym("struct")) && xal_t21a_nt_srec_p(al_tail(td))), [&]() { return al_cons(al_sym("struct"), al_get(smap, al_at_c<0>(al_tail(td)))); }, [&]() { return td; }), acc)
    );
  }
}

/// Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`.
[[nodiscard]] std::tuple<AlVal, AlVal> xal_t21a_resolve_tenv(auto tdecls, auto tenv0) {
  const auto smap0 = al_at_c<0>(tenv0);
  const auto dmap = al_at_c<1>(tenv0);
  const auto smap1 = xal_t21a_resolve_smap_loop(al_map_keys(smap0), smap0, dmap, AlMap{});
  const auto tdecls1 = xal_t21a_resolve_tdecls_loop(tdecls, smap1, nullptr);
  const auto tenv1 = std::vector<AlVal>{smap1, dmap, al_at_c<2>(tenv0), al_at_c<3>(tenv0)};
  return std::make_tuple(tdecls1, tenv1);
}

/// Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`).
[[nodiscard]] std::string xal_t21a_nt_guard_pred(auto srec) {
  const auto info = al_at_c<7>(srec);
  if (al_is_pair(info) && al_is_str(al_tail(info))) {
    return al_tail(info);
  } else {
    return "(aIsUnmodelledTag \"unknown\")";
  }
}

/// True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`.
[[nodiscard]] bool xal_t21a_nt_kind_p(auto k, auto smap) {
  return (al_is_pair(k) &&
    al_eq(al_head(k), al_sym("struct")) &&
    al_is_pair(al_tail(k)) &&
    (!al_is_null(smap)) &&
    al_has(smap, al_head(al_tail(k))) &&
    xal_t21a_nt_srec_p(al_get(smap, al_head(al_tail(k)))));
}

/// Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`.
[[nodiscard]] AlVal xal_t21a_ref_tenv(auto base, auto smap, auto dmap) {
  return std::vector<AlVal>{
    smap,
    dmap,
    nullptr,
    al_if(xal_t21a_nt_kind_p(base, smap), [&]() { return xal_reg_struct_ops(al_get(smap, al_head(al_tail(base))), AlMap{}); }, [&]() { return nullptr; }),
  };
}

/// Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
/// for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
[[nodiscard]] std::string xal_t21a_emit_nt_aval(auto srec, auto smap, auto dmap) {
  const auto sn = al_at_c<0>(srec);
  const auto fld = al_head(al_at_c<1>(srec));
  const auto tparams = al_at_c<4>(srec);
  const auto info = al_at_c<7>(srec);
  const auto eb = al_if(al_is_pair(info), [&]() { return al_head(info); }, [&]() { return al_head(al_at_c<2>(srec)); });
  const auto tenv_s = std::vector<AlVal>{smap, dmap, nullptr, nullptr, tparams};
  const auto mk_lname = xal_lean_ident(xal_struct_op_sym_make(sn));
  const auto p_lname = xal_lean_ident(xal_struct_op_sym_pred(sn));
  const auto a_lname = xal_lean_ident(xal_struct_op_sym_get(sn, fld));
  const auto u_lname = xal_lean_ident(xal_struct_op_sym_set(sn, fld));
  const auto fvar = xal_lean_var(fld);
  const auto mk_body = xal_aval_wrap_val_guard(eb, fvar, fvar, tenv_s, nullptr);
  const auto acc_body = xal_aval_wrap_val_guard(eb, "v", "v", tenv_s, nullptr);
  const auto u_inner = xal_aval_wrap_val_guard(eb, "nv", "nv", tenv_s, nullptr);
  const auto u_body = xal_aval_wrap_val_guard(eb, "v", u_inner, tenv_s, nullptr);
  const auto v_param = (al_equal(u_body, u_inner) ? "(_v : AVal)" : "(v : AVal)");
  const auto gpred = xal_aval_union_member_pred(eb, tenv_s);
  const auto mk_def = al_cat("@[simp] def ", mk_lname, " (", fvar, " : AVal) : AVal := ", mk_body, "\n");
  const auto p_def = al_if(al_equal(gpred, "(fun _ => true)"), [&]() { return al_cat("@[simp] def ", p_lname, " (_v : AVal) : AVal := aTrue\n"); }, [&]() { return al_cat("@[simp] def ", p_lname, " (v : AVal) : AVal := if ", gpred, " v then aTrue else AVal.nil\n"); });
  const auto a_def = al_cat("@[simp] def ", a_lname, " (v : AVal) : AVal := ", acc_body, "\n");
  const auto u_def = al_cat("@[simp] def ", u_lname, " ", v_param, " (nv : AVal) : AVal := ", u_body, "\n");
  return al_cat(mk_def, p_def, a_def, u_def, "\n");
}

/// True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`.
// local
[[nodiscard]] bool xal_t21a_nt_mono_kind_p(auto k, auto smap) {
  return (xal_t21a_nt_kind_p(k, smap) &&
    al_is_pair(al_tail(al_tail(k))) &&
    al_is_null(al_nth(int64_t{2}, k)));
}

/// Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
/// reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
// local
[[nodiscard]] AlVal xal_t21a_nt_peel(auto k, auto s, auto smap, auto dmap, int64_t depth) {
  if (depth <= int64_t{0}) {
    return nullptr;
  } else if (!(xal_t21a_nt_mono_kind_p(k, smap))) {
    return nullptr;
  } else {
    const auto sr = al_get(smap, al_head(al_tail(k)));
    const auto fk = al_if(al_is_pair(al_at_c<2>(sr)), [&]() { return xal_type_kind(al_head(al_at_c<2>(sr)), smap, dmap); }, [&]() { return nullptr; });
    const auto s1 = al_cat("(", s, ").", xal_lean_ident(al_head(al_at_c<1>(sr))));
    if (al_is_null(fk)) {
      return nullptr;
    } else if (xal_t21a_nt_mono_kind_p(fk, smap)) {
      return xal_t21a_nt_peel(fk, s1, smap, dmap, al_fx_sub(depth, int64_t{1}));
    } else {
      return al_cons(fk, s1);
    }
  }
}

/// Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil.
[[nodiscard]] AlVal xal_t21a_nt_base_kind(auto k, auto smap, auto dmap) {
  const auto r = xal_t21a_nt_peel(k, "x", smap, dmap, int64_t{16});
  if (al_is_null(r)) {
    return nullptr;
  } else {
    return al_head(r);
  }
}

/// True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
/// equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
/// is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
[[nodiscard]] bool xal_t21a_nt_cmp_kind_p(auto op, auto k, auto tenv) {
  const auto bk = xal_t21a_nt_base_kind(k, xal_tenv_smap(tenv), xal_tenv_dmap(tenv));
  if (al_is_null(bk)) {
    return false;
  } else if (al_eq(op, al_sym("="))) {
    return al_eq(bk, al_sym("int"));
  } else if (al_eq(op, al_sym("equal"))) {
    return (al_eq(bk, al_sym("int")) || al_eq(bk, al_sym("str")));
  } else {
    return false;
  }
}

/// True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
/// or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
[[nodiscard]] bool xal_t21a_nt_opt_inner_p(auto ik, auto smap) {
  return (xal_t21a_nt_kind_p(ik, smap) &&
    al_is_pair(al_tail(al_tail(ik))) &&
    al_is_null(al_nth(int64_t{2}, ik)) &&
    al_truthy([&]() -> AlVal {
      const auto info = al_at_c<7>(al_get(smap, al_head(al_tail(ik))));
      return al_and(
        al_is_pair(info),
        [&]() -> AlVal {
          return al_and(
            al_is_sym(al_head(info)),
            [&]() -> AlVal {
              return al_and(
                (!al_is_null(al_head(info))),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto sk = xal_scalar_kind(al_head(info));
                    return (al_eq(sk, al_sym("int")) || al_eq(sk, al_sym("str")) || al_eq(sk, al_sym("sym")));
                  }();
                }
              );
            }
          );
        }
      );
    }()));
}

/// Newtype name symbol whose `<n>-p` predicate is `hd`, or nil.
[[nodiscard]] AlVal xal_t21a_pred_nt(auto hd, auto smap) {
  const auto s = al_if((al_is_sym(hd) && (!al_is_null(hd))), [&]() { return al_str(hd); }, [&]() { return ""; });
  const auto n = al_len(s);
  if ((n < int64_t{3}) ||
    al_is_null(smap) ||
    (!(al_equal(al_sub(s, al_fx_sub(n, int64_t{2}), n), "-p")))) {
    return nullptr;
  } else {
    const auto nm = al_sym(al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{2})));
    if (al_has(smap, nm) &&
      xal_t21a_nt_srec_p(al_get(smap, nm)) &&
      al_equal(al_str(xal_struct_op_sym_pred(nm)), s)) {
      return nm;
    } else {
      return nullptr;
    }
  }
}

/// Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
/// test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
/// elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
[[nodiscard]] AlVal xal_t21a_typed_pred(auto nm, auto args, auto vt, auto tsigs, auto tenv) {
  if (!(al_is_pair(args) && al_is_null(al_tail(args)))) {
    return nullptr;
  } else {
    const auto r = xal_typed_expr(al_head(args), vt, tsigs, tenv, nullptr, nullptr);
    if ((!al_is_null(r)) &&
      xal_t21a_nt_kind_p(al_head(r), xal_tenv_smap(tenv)) &&
      al_is_pair(al_tail(al_tail(al_head(r)))) &&
      al_is_null(al_nth(int64_t{2}, al_head(r))) &&
      al_equal(al_str(al_head(al_tail(al_head(r)))), al_str(nm))) {
      return al_cons(al_sym("bool"), al_cat("((fun (_ : ", xal_kind_lean_type(al_head(r)), ") => true) ", al_tail(r), ")"));
    } else {
      return nullptr;
    }
  }
}

/// Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
/// (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
[[nodiscard]] std::string xal_t21a_nt_cmp_term(auto k, auto s, auto tenv) {
  const auto r = xal_t21a_nt_peel(k, s, xal_tenv_smap(tenv), xal_tenv_dmap(tenv), int64_t{16});
  if (al_is_null(r)) {
    return al_narrow<std::string>(s);
  } else {
    return al_tail(r);
  }
}

