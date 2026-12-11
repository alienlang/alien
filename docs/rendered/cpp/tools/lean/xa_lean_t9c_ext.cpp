// [Alien pure view (cpp) | 67 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] bool xal_t9c_dynamic_ann_p(AlVal ann);
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_raw_tag_pat_list(AlVal ps, std::vector<std::string> stags, std::unordered_map<std::string, AlVal> tvenv);
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_of(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx);
[[nodiscard]] bool xal_t9c_mixed_join_p(AlVal arg, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx);
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_expr(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx);
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_ret_tv(AlVal e, AlVal rkind, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> cenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx, std::string gname);

/// True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`.
// local
[[nodiscard]] bool xal_t9c_any_compat_list_p(AlVal xs) {
  if (!al_is_pair(xs)) {
    return false;
  } else if (xal_t9c_dynamic_ann_p(al_head(xs))) {
    return true;
  } else {
    return xal_t9c_any_compat_list_p(al_tail(xs));
  }
}

/// Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first.
// local
[[nodiscard]] bool xal_t9c_dynamic_ann_p(AlVal ann) {
  if (al_is_sym(ann) && (!al_is_null(ann)) && al_equal(al_string_downcase(al_str(ann)), "any")) {
    return true;
  } else if (!(al_is_pair(ann) &&
    al_truthy(xal_proper_list_p(ann)) &&
    al_is_sym(al_head(ann)) &&
    (!al_is_null(al_head(ann))))) {
    return false;
  } else {
    const auto h = al_string_downcase(al_str(al_head(ann)));
    const auto n = xal_proper_list_len(ann);
    if ((n == int64_t{2}) &&
      (al_equal(h, "list") || al_equal(h, "vec") || al_equal(h, "pvec") || al_equal(h, "?"))) {
      return xal_t9c_dynamic_ann_p(al_nth(int64_t{1}, ann));
    } else if ((n == int64_t{3}) && al_equal(h, "vec") && al_is_int(al_nth(int64_t{2}, ann))) {
      return xal_t9c_dynamic_ann_p(al_nth(int64_t{1}, ann));
    } else if ((n == int64_t{3}) && (al_equal(h, "pair") || al_equal(h, "map"))) {
      return (xal_t9c_dynamic_ann_p(al_nth(int64_t{1}, ann)) &&
        xal_t9c_dynamic_ann_p(al_nth(int64_t{2}, ann)));
    } else if ((n >= int64_t{3}) && (al_equal(h, "fn") || al_equal(h, "function"))) {
      return xal_t9c_dynamic_ann_p(al_nth(int64_t{2}, ann));
    } else if (al_equal(h, "or")) {
      return xal_t9c_any_compat_list_p(al_tail(ann));
    } else {
      return false;
    }
  }
}

/// True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible.
// local
[[nodiscard]] bool xal_t9c_map_val_any_p(AlVal ann) {
  if (al_is_null(ann)) {
    return true;
  } else if (xal_t9c_dynamic_ann_p(ann)) {
    return true;
  } else if (al_is_pair(ann) &&
    al_truthy(xal_proper_list_p(ann)) &&
    (xal_proper_list_len(ann) == int64_t{3}) &&
    al_is_sym(al_head(ann)) &&
    al_equal(al_string_downcase(al_str(al_head(ann))), "map")) {
    return xal_t9c_dynamic_ann_p(al_nth(int64_t{2}, ann));
  } else {
    return false;
  }
}

/// True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`.
// local
[[nodiscard]] bool xal_t9c_psig_all_known_p(std::vector<AlVal> ps, std::vector<AlVal> atys) {
  if ((!al_is_pair(ps)) || (!al_is_pair(atys))) {
    return true;
  } else if ((!al_is_null(al_tail(al_head(ps)))) &&
    (!xal_t9c_dynamic_ann_p(al_tail(al_head(ps)))) &&
    al_is_null(al_head(atys))) {
    return false;
  } else {
    return xal_t9c_psig_all_known_p(al_tail(ps), al_tail(atys));
  }
}

/// Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
/// after substituting the solved receiver type `rsub`.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_trait_nonrecv(AlVal tps, std::vector<AlVal> atys, std::string tvlow, std::unordered_map<std::string, AlVal> rsub, std::vector<AlVal> ctx, std::string hn) {
  if ((!al_is_pair(tps)) || al_list_empty(atys)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto pty = al_nth(int64_t{1}, al_head(tps));
    if (al_is_sym(pty) && (!al_is_null(pty)) && al_equal(al_string_downcase(al_str(pty)), tvlow)) {
      return xal_t9c_check_trait_nonrecv(al_tail(tps), al_tail(atys), tvlow, rsub, ctx, hn);
    } else {
      const auto spty = xal_t9c_subst(pty, rsub);
      const auto dty = xal_t9c_ty_of(spty, al_at_c<5>(ctx), al_at_c<7>(ctx));
      const auto aty = al_head(atys);
      if ((!al_is_null(pty)) &&
        (!al_truthy(xal_t9c_any_ann_p(pty))) &&
        al_truthy(xal_t9c_ty_mentions_caller_tv_p(aty, al_at_c<5>(ctx))) &&
        (!((!al_is_null(dty)) && al_truthy(xal_t9c_ty_compat_p(dty, aty))))) {
        return std::pair<bool, AlVal>{nullptr, al_cat("Trait error: an argument to trait method ", hn, " of a caller type variable does not have its declared type inside a constrained generic")};
      } else {
        return xal_t9c_check_trait_nonrecv(al_tail(tps), al_tail(atys), tvlow, rsub, ctx, hn);
      }
    }
  }
}

/// Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
/// caller type variable cannot be passed where the callee declares a concrete type like `i64`.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_gen_nonvar(AlVal ps, std::vector<AlVal> atys, std::unordered_map<std::string, AlVal> tvset, std::vector<AlVal> ctx, std::string hn) {
  if ((!al_is_pair(ps)) || al_list_empty(atys)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto p = al_head(ps);
    const auto pty = [&]() -> AlVal {
      if (al_is_pair(p) &&
        al_truthy(xal_proper_list_p(p)) &&
        al_truthy([&]() -> AlVal {
          const auto n = xal_proper_list_len(p);
          return ((n == int64_t{2}) || (n == int64_t{3}));
        }())) {
        return al_nth(int64_t{1}, p);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(pty) ||
      xal_t9c_dynamic_ann_p(xat9_expand_ann(pty, al_at_c<9>(ctx), AlMap{})) ||
      al_truthy(xal_t9c_ty_mentions_tv_p(pty, tvset))) {
      return xal_t9c_check_gen_nonvar(al_tail(ps), al_tail(atys), tvset, ctx, hn);
    } else {
      const auto dty = xal_t9c_ty_of(pty, AlMap{}, al_at_c<7>(ctx));
      const auto aty = al_head(atys);
      if (al_truthy(xal_t9c_ty_mentions_caller_tv_p(aty, al_at_c<5>(ctx))) &&
        (!((!al_is_null(dty)) && al_truthy(xal_t9c_ty_compat_p(dty, aty))))) {
        return std::pair<bool, AlVal>{nullptr, al_cat("Trait error: an argument to generic ", hn, " of a caller type variable does not have its declared type inside a constrained generic")};
      } else {
        return xal_t9c_check_gen_nonvar(al_tail(ps), al_tail(atys), tvset, ctx, hn);
      }
    }
  }
}

/// Union of two caller-TV string lists without duplicates.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_union(std::vector<std::string> a, std::vector<std::string> b) {
  if (al_list_empty(a)) {
    return b;
  } else if (al_truthy(xal_t9c_str_mem_p(al_head(a), b))) {
    return xal_t9c_tvs_union(al_tail(a), b);
  } else {
    return xal_t9c_tvs_union(al_tail(a), al_cons(al_head(a), b));
  }
}

/// True when every caller TV name in `xs` appears in `allowed`.
// local
[[nodiscard]] bool xal_t9c_str_subset_p(std::vector<std::string> xs, std::vector<std::string> allowed) {
  if (al_list_empty(xs)) {
    return true;
  } else if (!(al_truthy(xal_t9c_str_mem_p(al_head(xs), allowed)))) {
    return false;
  } else {
    return xal_t9c_str_subset_p(al_tail(xs), allowed);
  }
}

/// Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_ann_tvs(AlVal ann, std::unordered_map<std::string, AlVal> tvmap, std::vector<std::string> acc) {
  if (al_is_sym(ann) && (!al_is_null(ann))) {
    const auto low = al_string_downcase(al_str(ann));
    if (al_has(tvmap, low) && (!(al_truthy(xal_t9c_str_mem_p(low, acc))))) {
      return al_cons(low, acc);
    } else {
      return acc;
    }
  } else if (al_is_pair(ann)) {
    return xal_t9c_ann_tvs(al_tail(ann), tvmap, xal_t9c_ann_tvs(al_head(ann), tvmap, acc));
  } else {
    return acc;
  }
}

/// Extracts declared parameter annotation (or nil if untyped) from one parameter form.
// local
[[nodiscard]] AlVal xal_t9c_raw_param_ann(AlVal p) {
  if (al_is_pair(p) &&
    al_truthy(xal_proper_list_p(p)) &&
    al_truthy([&]() -> AlVal {
      const auto n = xal_proper_list_len(p);
      return ((n == int64_t{2}) || (n == int64_t{3}));
    }()) &&
    al_is_sym(al_head(p)) &&
    (!al_is_null(al_head(p)))) {
    return al_nth(int64_t{1}, p);
  } else {
    return nullptr;
  }
}

/// Extracts the binder symbol from a plain or typed parameter/binding form, or nil.
// local
[[nodiscard]] AlVal xal_t9c_raw_binder_sym(AlVal p) {
  if (al_is_pair(p) && al_is_sym(al_head(p)) && (!al_is_null(al_head(p)))) {
    return al_head(p);
  } else if (al_is_sym(p) && (!al_is_null(p))) {
    return p;
  } else {
    return nullptr;
  }
}

/// Seeds caller-TV environment from generic parameter list `ps`.
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_raw_param_tvenv(AlVal ps, std::unordered_map<std::string, AlVal> tvmap, std::unordered_map<std::string, AlVal> acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    const auto p = al_head(ps);
    const auto ann = xal_t9c_raw_param_ann(p);
    const auto tvs = al_if(al_is_null(ann), [&]() { return nullptr; }, [&]() { return xal_t9c_ann_tvs(ann, tvmap, {}); });
    return xal_t9c_raw_param_tvenv(
      al_tail(ps),
      tvmap,
      al_if(((!al_list_empty(tvs)) && al_is_pair(p) && al_is_sym(al_head(p))), [&]() { return al_put(acc, al_string_downcase(al_str(al_head(p))), tvs); }, [&]() { return acc; })
    );
  }
}

/// Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_param_cenv(AlVal ps, std::unordered_map<std::string, AlVal> tvmap, std::unordered_map<std::string, bool> acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    const auto p = al_head(ps);
    const auto nm = xal_t9c_raw_binder_sym(p);
    const auto ann = xal_t9c_raw_param_ann(p);
    const auto conc = ((!al_is_null(nm)) &&
      (!al_is_null(ann)) &&
      (!xal_t9c_dynamic_ann_p(ann)) &&
      al_list_empty(xal_t9c_ann_tvs(ann, tvmap, {})));
    return xal_t9c_raw_param_cenv(
      al_tail(ps),
      tvmap,
      al_if(al_truthy(conc), [&]() { return al_put(acc, al_string_downcase(al_str(nm)), true); }, [&]() { return acc; })
    );
  }
}

/// Seeds `any`-valued map parameter names from generic parameter list `ps`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_param_amaps(AlVal ps, std::unordered_map<std::string, bool> acc) {
  if (!al_is_pair(ps)) {
    return acc;
  } else {
    const auto p = al_head(ps);
    const auto nm = xal_t9c_raw_binder_sym(p);
    const auto ann = xal_t9c_raw_param_ann(p);
    return xal_t9c_raw_param_amaps(
      al_tail(ps),
      al_if(((!al_is_null(nm)) && xal_t9c_map_val_any_p(ann)), [&]() { return al_put(acc, al_string_downcase(al_str(nm)), true); }, [&]() { return acc; })
    );
  }
}

/// Records lowercase local binder names from parameter list `ps` into `locs`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_add_locs(AlVal ps, std::unordered_map<std::string, bool> locs) {
  if (!al_is_pair(ps)) {
    return locs;
  } else {
    const auto nm = xal_t9c_raw_binder_sym(al_head(ps));
    return xal_t9c_raw_add_locs(
      al_tail(ps),
      al_if(al_is_null(nm), [&]() { return locs; }, [&]() { return al_put(locs, al_string_downcase(al_str(nm)), true); })
    );
  }
}

/// Removes parameter names in `ps` from environment map `env`.
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_raw_drop_ps(AlVal ps, std::unordered_map<std::string, AlVal> env) {
  if (!al_is_pair(ps)) {
    return env;
  } else {
    const auto nm = xal_t9c_raw_binder_sym(al_head(ps));
    return xal_t9c_raw_drop_ps(
      al_tail(ps),
      al_if(al_is_null(nm), [&]() { return env; }, [&]() { return al_del(env, al_string_downcase(al_str(nm))); })
    );
  }
}

/// Removes parameter names in `ps` from bool map `env`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_drop_ps_b(AlVal ps, std::unordered_map<std::string, bool> env) {
  if (!al_is_pair(ps)) {
    return env;
  } else {
    const auto nm = xal_t9c_raw_binder_sym(al_head(ps));
    return xal_t9c_raw_drop_ps_b(
      al_tail(ps),
      al_if(al_is_null(nm), [&]() { return env; }, [&]() { return al_del(env, al_string_downcase(al_str(nm))); })
    );
  }
}

/// Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty).
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_raw_tag_pat(AlVal pat, std::vector<std::string> stags, std::unordered_map<std::string, AlVal> tvenv) {
  if (al_is_sym(pat) && (!al_is_null(pat)) && (!(al_eq(pat, true)))) {
    const auto low = al_string_downcase(al_str(pat));
    if (al_equal(low, "_") || al_equal(low, "nil")) {
      return tvenv;
    } else if (al_list_empty(stags)) {
      return al_del(tvenv, low);
    } else {
      return al_put(tvenv, low, stags);
    }
  } else if (al_is_pair(pat)) {
    const auto hd = al_head(pat);
    if (al_is_sym(hd) &&
      (!al_is_null(hd)) &&
      (al_eq(hd, al_sym("quote")) || al_eq(hd, al_sym("or")))) {
      if (al_eq(hd, al_sym("or"))) {
        return xal_t9c_raw_tag_pat_list(al_tail(pat), stags, tvenv);
      } else {
        return tvenv;
      }
    } else {
      return xal_t9c_raw_tag_pat_list(al_tail(pat), stags, tvenv);
    }
  } else {
    return tvenv;
  }
}

/// Tags every sub-pattern in `ps` with `stags`.
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_raw_tag_pat_list(AlVal ps, std::vector<std::string> stags, std::unordered_map<std::string, AlVal> tvenv) {
  if (!al_is_pair(ps)) {
    return tvenv;
  } else {
    return xal_t9c_raw_tag_pat_list(
      al_tail(ps),
      stags,
      xal_t9c_raw_tag_pat(al_head(ps), stags, tvenv)
    );
  }
}

/// Records lowercase symbol names from pattern tree `pat` into `locs`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_pat_locs(AlVal pat, std::unordered_map<std::string, bool> locs) {
  if (al_is_sym(pat) && (!al_is_null(pat)) && (!(al_eq(pat, true)))) {
    return al_put(locs, al_string_downcase(al_str(pat)), true);
  } else if (al_is_pair(pat)) {
    return xal_t9c_raw_pat_locs(al_tail(pat), xal_t9c_raw_pat_locs(al_head(pat), locs));
  } else {
    return locs;
  }
}

/// Clears pattern variable names in `pat` from bool map `env`.
// local
[[nodiscard]] std::unordered_map<std::string, bool> xal_t9c_raw_pat_drop_b(AlVal pat, std::unordered_map<std::string, bool> env) {
  if (al_is_sym(pat) && (!al_is_null(pat)) && (!(al_eq(pat, true)))) {
    return al_del(env, al_string_downcase(al_str(pat)));
  } else if (al_is_pair(pat)) {
    return xal_t9c_raw_pat_drop_b(al_tail(pat), xal_t9c_raw_pat_drop_b(al_head(pat), env));
  } else {
    return env;
  }
}

/// Last element of proper non-empty list `xs`, or nil.
// local
[[nodiscard]] AlVal xal_t9c_raw_last(AlVal xs) {
  if (!al_is_pair(xs)) {
    return nullptr;
  } else if (al_is_null(al_tail(xs))) {
    return al_head(xs);
  } else {
    return xal_t9c_raw_last(al_tail(xs));
  }
}

/// Total polymorphic builtins returning a fixed scalar type independent of operand type variables.
// local
[[nodiscard]] bool xal_t9c_poly_scalar_p(std::string hn) {
  return (al_truthy(xat9_length_p(hn)) || al_truthy(xat9_predicate_p(hn)) || al_equal(hn, "str"));
}

/// True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one).
// local
[[nodiscard]] bool xal_t9c_any_map_p(AlVal e, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps) {
  if (al_is_sym(e) && (!al_is_null(e))) {
    return al_truthy(al_map_get_or(amaps, al_string_downcase(al_str(e)), nullptr));
  } else if (!(al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    al_is_sym(al_head(e)) &&
    (!al_is_null(al_head(e))))) {
    return false;
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    if (al_has(locs, hn)) {
      return false;
    } else if (al_equal(hn, "map") || al_equal(hn, "make-map")) {
      return true;
    } else if ((al_equal(hn, "put") ||
        al_equal(hn, "map-put") ||
        al_equal(hn, "del") ||
        al_equal(hn, "map-del")) &&
      al_is_pair(al_tail(e))) {
      return xal_t9c_any_map_p(al_head(al_tail(e)), locs, amaps);
    } else {
      return false;
    }
  }
}

/// True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map).
// local
[[nodiscard]] bool xal_t9c_any_map_get_p(AlVal e, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps) {
  if (!(al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    al_is_sym(al_head(e)) &&
    (!al_is_null(al_head(e))) &&
    al_is_pair(al_tail(e)))) {
    return false;
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    return ((!(al_has(locs, hn))) &&
      (al_equal(hn, "get") ||
        al_equal(hn, "map-get") ||
        ((al_equal(hn, "get-or") || al_equal(hn, "map-get-or")) &&
          xal_t9c_any_map_p(al_head(al_tail(e)), locs, amaps))));
  }
}

/// Union of caller TVs across all expressions in list `es`.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_items(AlVal es, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, std::vector<std::string> acc) {
  if (!al_is_pair(es)) {
    return acc;
  } else {
    return xal_t9c_tvs_items(
      al_tail(es),
      tvenv,
      locs,
      amaps,
      ctx,
      xal_t9c_tvs_union(xal_t9c_tvs_of(al_head(es), tvenv, locs, amaps, ctx), acc)
    );
  }
}

/// Union of caller TVs across every `cond` clause's result expression.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_cond(AlVal cls, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, std::vector<std::string> acc) {
  if (!al_is_pair(cls)) {
    return acc;
  } else {
    const auto c = al_head(cls);
    const auto r = al_if((al_is_pair(c) && al_truthy(xal_proper_list_p(c))), [&]() { return xal_t9c_raw_last(c); }, [&]() { return nullptr; });
    return xal_t9c_tvs_cond(
      al_tail(cls),
      tvenv,
      locs,
      amaps,
      ctx,
      al_if(al_is_null(r), [&]() { return acc; }, [&]() { return xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc); })
    );
  }
}

/// Union of caller TVs across every `case` clause's body result.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_case(AlVal cls, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, std::vector<std::string> acc) {
  if (!al_is_pair(cls)) {
    return acc;
  } else {
    const auto c = al_head(cls);
    const auto r = al_if((al_is_pair(c) && al_truthy(xal_proper_list_p(c)) && al_is_pair(al_tail(c))), [&]() { return xal_t9c_raw_last(al_tail(c)); }, [&]() { return nullptr; });
    return xal_t9c_tvs_case(
      al_tail(cls),
      tvenv,
      locs,
      amaps,
      ctx,
      al_if(al_is_null(r), [&]() { return acc; }, [&]() { return xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc); })
    );
  }
}

/// Union of caller TVs across every `match` clause's body result under pattern-tagged binders.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_match(AlVal cls, std::vector<std::string> stags, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, std::vector<std::string> acc) {
  if (!al_is_pair(cls)) {
    return acc;
  } else {
    const auto sp = xal_split_match_clause(al_head(cls));
    if (al_is_null(al_at_c<0>(sp))) {
      return xal_t9c_tvs_match(al_tail(cls), stags, tvenv, locs, amaps, ctx, acc);
    } else {
      const auto ntv = xal_t9c_raw_tag_pat(al_at_c<1>(sp), stags, tvenv);
      const auto nloc = xal_t9c_raw_pat_locs(al_at_c<1>(sp), locs);
      const auto nam = xal_t9c_raw_pat_drop_b(al_at_c<1>(sp), amaps);
      const auto r = xal_t9c_raw_last(al_at_c<4>(sp));
      return xal_t9c_tvs_match(
        al_tail(cls),
        stags,
        tvenv,
        locs,
        amaps,
        ctx,
        al_if(al_is_null(r), [&]() { return acc; }, [&]() { return xal_t9c_tvs_union(xal_t9c_tvs_of(r, ntv, nloc, nam, ctx), acc); })
      );
    }
  }
}

/// Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_tvs_binds(AlVal bs, bool seq, std::unordered_map<std::string, AlVal> itv, std::unordered_map<std::string, AlVal> ctv, std::unordered_map<std::string, bool> iloc, std::unordered_map<std::string, bool> cloc, std::unordered_map<std::string, bool> iam, std::unordered_map<std::string, bool> cam, std::vector<AlVal> ctx) {
  if (!al_is_pair(bs)) {
    return std::vector<AlVal>{ctv, cloc, cam};
  } else {
    const auto b = al_head(bs);
    const auto ut = (seq ? ctv : itv);
    const auto ul = (seq ? cloc : iloc);
    const auto ua = (seq ? cam : iam);
    if (!(al_is_pair(b) && al_truthy(xal_proper_list_p(b)) && (xal_proper_list_len(b) == int64_t{2}))) {
      return xal_t9c_tvs_binds(al_tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ctx);
    } else {
      const auto bv = al_head(b);
      const auto nm = xal_t9c_raw_binder_sym(bv);
      const auto ann = xal_t9c_raw_param_ann(bv);
      const auto itvs = xal_t9c_tvs_of(al_nth(int64_t{1}, b), ut, ul, ua, ctx);
      const auto is_am = al_or(
        ((!al_is_null(ann)) && xal_t9c_map_val_any_p(ann)),
        [&]() -> AlVal {
          return (al_is_null(ann) && xal_t9c_any_map_p(al_nth(int64_t{1}, b), ul, ua));
        }
      );
      const auto ntv = [&]() -> AlVal {
        if (al_is_null(nm)) {
          return ctv;
        } else if (al_list_empty(itvs)) {
          return al_del(ctv, al_string_downcase(al_str(nm)));
        } else {
          return al_put(ctv, al_string_downcase(al_str(nm)), itvs);
        }
      }();
      const auto nloc = al_if(al_is_null(nm), [&]() { return cloc; }, [&]() { return al_put(cloc, al_string_downcase(al_str(nm)), true); });
      const auto nam = [&]() -> AlVal {
        if (al_is_null(nm)) {
          return cam;
        } else if (al_truthy(is_am)) {
          return al_put(cam, al_string_downcase(al_str(nm)), true);
        } else {
          return al_del(cam, al_string_downcase(al_str(nm)));
        }
      }();
      return xal_t9c_tvs_binds(al_tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ctx);
    }
  }
}

/// Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`.
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_tvs_bind_all(AlVal ps, std::vector<std::string> tvs, std::unordered_map<std::string, AlVal> tvenv) {
  if (!al_is_pair(ps)) {
    return tvenv;
  } else {
    const auto nm = xal_t9c_raw_binder_sym(al_head(ps));
    return xal_t9c_tvs_bind_all(
      al_tail(ps),
      tvs,
      [&]() -> AlVal {
        if (al_is_null(nm)) {
          return tvenv;
        } else if (al_list_empty(tvs)) {
          return al_del(tvenv, al_string_downcase(al_str(nm)));
        } else {
          return al_put(tvenv, al_string_downcase(al_str(nm)), tvs);
        }
      }()
    );
  }
}

/// Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element.
// local
[[nodiscard]] std::unordered_map<std::string, AlVal> xal_t9c_tvs_bind_vals(AlVal ps, AlVal vs, std::unordered_map<std::string, AlVal> itv, std::unordered_map<std::string, AlVal> ctv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  if ((!al_is_pair(ps)) || (!al_is_pair(vs))) {
    return ctv;
  } else {
    const auto nm = xal_t9c_raw_binder_sym(al_head(ps));
    const auto tvs = xal_t9c_tvs_of(al_head(vs), itv, locs, amaps, ctx);
    return xal_t9c_tvs_bind_vals(
      al_tail(ps),
      al_tail(vs),
      itv,
      [&]() -> AlVal {
        if (al_is_null(nm)) {
          return ctv;
        } else if (al_list_empty(tvs)) {
          return al_del(ctv, al_string_downcase(al_str(nm)));
        } else {
          return al_put(ctv, al_string_downcase(al_str(nm)), tvs);
        }
      }(),
      locs,
      amaps,
      ctx
    );
  }
}

/// Extracts caller TVs flowing into a constrained generic call's return type from matching arguments.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_gen_call(std::vector<AlVal> g, AlVal args, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  const auto sig = al_at_c<5>(g);
  const auto raw_rt = al_if((al_is_pair(sig) && al_eq(al_head(sig), al_sym("->")) && al_is_pair(al_tail(sig))), [&]() { return al_head(al_tail(sig)); }, [&]() { return nullptr; });
  const auto tvset = xal_t9c_tvset(al_at_c<2>(g), AlMap{});
  if (al_is_null(raw_rt)) {
    return xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, {});
  } else if (!(al_truthy(xal_t9c_ty_mentions_tv_p(raw_rt, tvset)))) {
    return {};
  } else {
    return xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, {});
  }
}

/// Computes all caller type variables an expression can evaluate to inside a constrained generic body,
/// unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
// local
[[nodiscard]] std::vector<std::string> xal_t9c_tvs_of(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  if (al_len(tvenv) == int64_t{0}) {
    return {};
  } else if (al_is_sym(e) && (!al_is_null(e))) {
    return al_narrow<std::vector<std::string>>(al_map_get_or(tvenv, al_string_downcase(al_str(e)), nullptr));
  } else if (!al_is_pair(e)) {
    return {};
  } else if (!(al_truthy(xal_proper_list_p(e)) && al_is_sym(al_head(e)))) {
    return xal_t9c_tvs_items(e, tvenv, locs, amaps, ctx, {});
  } else if (xal_t9c_any_map_get_p(e, locs, amaps)) {
    return {};
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    if (al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit")) {
      return {};
    } else if (al_equal(hn, "if") && (xal_proper_list_len(e) == int64_t{4})) {
      return xal_t9c_tvs_union(
        xal_t9c_tvs_of(al_nth(int64_t{2}, e), tvenv, locs, amaps, ctx),
        xal_t9c_tvs_of(al_nth(int64_t{3}, e), tvenv, locs, amaps, ctx)
      );
    } else if (al_equal(hn, "if") && (xal_proper_list_len(e) == int64_t{3})) {
      return xal_t9c_tvs_of(al_nth(int64_t{2}, e), tvenv, locs, amaps, ctx);
    } else if (al_equal(hn, "cond")) {
      return xal_t9c_tvs_cond(al_tail(e), tvenv, locs, amaps, ctx, {});
    } else if (al_equal(hn, "case") && (xal_proper_list_len(e) >= int64_t{2})) {
      return xal_t9c_tvs_case(al_tail(al_tail(e)), tvenv, locs, amaps, ctx, {});
    } else if (al_equal(hn, "match") && (xal_proper_list_len(e) >= int64_t{2})) {
      return xal_t9c_tvs_match(
        al_tail(al_tail(e)),
        xal_t9c_tvs_of(al_head(al_tail(e)), tvenv, locs, amaps, ctx),
        tvenv,
        locs,
        amaps,
        ctx,
        {}
      );
    } else if ((al_equal(hn, "progn") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "when") ||
        al_equal(hn, "unless") ||
        al_equal(hn, "and")) &&
      al_is_pair(al_tail(e))) {
      return xal_t9c_tvs_of(xal_t9c_raw_last(al_tail(e)), tvenv, locs, amaps, ctx);
    } else if (al_equal(hn, "or") || al_equal(hn, "values")) {
      return xal_t9c_tvs_items(al_tail(e), tvenv, locs, amaps, ctx, {});
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (xal_proper_list_len(e) >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto br = xal_t9c_tvs_binds(
        al_head(al_tail(e)),
        al_equal(hn, "let*"),
        tvenv,
        tvenv,
        locs,
        locs,
        amaps,
        amaps,
        ctx
      );
      return xal_t9c_tvs_of(
        xal_t9c_raw_last(al_tail(al_tail(e))),
        al_at_c<0>(br),
        al_at_c<1>(br),
        al_at_c<2>(br),
        ctx
      );
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (xal_proper_list_len(e) >= int64_t{4}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto ps = al_head(al_tail(e));
      const auto prod = al_nth(int64_t{2}, e);
      const auto vs = [&]() -> AlVal {
        if (al_is_pair(prod) &&
          al_truthy(xal_proper_list_p(prod)) &&
          al_eq(al_head(prod), al_sym("values"))) {
          return al_tail(prod);
        } else {
          return nullptr;
        }
      }();
      const auto base = xal_t9c_raw_drop_ps(ps, tvenv);
      const auto ntv = al_if(al_is_null(vs), [&]() { return xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base); }, [&]() { return xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx); });
      return xal_t9c_tvs_of(
        xal_t9c_raw_last(al_tail(al_tail(al_tail(e)))),
        ntv,
        xal_t9c_raw_add_locs(ps, locs),
        xal_t9c_raw_drop_ps_b(ps, amaps),
        ctx
      );
    } else if (al_equal(hn, "lambda") &&
      (xal_proper_list_len(e) >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto rest = al_tail(al_tail(e));
      const auto has_rt = (al_is_pair(rest) && al_eq(al_head(rest), al_sym("->")) && al_is_pair(al_tail(rest)));
      const auto ert = [&]() -> AlVal {
        if (al_truthy(has_rt)) {
          return xat9_expand_ann(
            al_head(al_tail(rest)),
            al_at_c<9>(ctx),
            xat9_vars(al_map_keys(al_at_c<5>(ctx)), AlMap{})
          );
        } else {
          return nullptr;
        }
      }();
      const auto b = al_if(al_truthy(has_rt), [&]() { return al_tail(al_tail(rest)); }, [&]() { return rest; });
      if (al_truthy(ert) && xal_t9c_dynamic_ann_p(ert)) {
        return {};
      } else {
        return xal_t9c_tvs_of(
          xal_t9c_raw_last(b),
          xal_t9c_raw_drop_ps(al_head(al_tail(e)), tvenv),
          xal_t9c_raw_add_locs(al_head(al_tail(e)), locs),
          xal_t9c_raw_drop_ps_b(al_head(al_tail(e)), amaps),
          ctx
        );
      }
    } else if (al_has(al_at_c<0>(ctx), hn) && (!(al_has(locs, hn)))) {
      const auto trec = al_get(al_at_c<1>(ctx), al_get(al_at_c<0>(ctx), hn));
      const auto tm = xal_t9c_find_method(al_at_c<2>(trec), hn);
      const auto tvs = al_put(AlMap{}, al_string_downcase(al_str(al_at_c<1>(trec))), true);
      if ((!al_is_null(tm)) && (!(al_truthy(xal_t9c_ty_mentions_tv_p(al_at_c<2>(tm), tvs))))) {
        return {};
      } else {
        return xal_t9c_tvs_items(al_tail(e), tvenv, locs, amaps, ctx, {});
      }
    } else if (al_has(al_at_c<3>(ctx), hn) && (!(al_has(locs, hn)))) {
      return xal_t9c_tvs_gen_call(
        al_narrow<std::vector<AlVal>>(al_get(al_at_c<3>(ctx), hn)),
        al_tail(e),
        tvenv,
        locs,
        amaps,
        ctx
      );
    } else if ((!(al_has(locs, hn))) &&
      al_truthy(xat9_fixed_ret_p(al_map_get_or(al_at_c<9>(ctx), al_head(e), nullptr)))) {
      return {};
    } else if (al_has(al_at_c<8>(ctx), hn) && (!(al_has(locs, hn)))) {
      return {};
    } else if (xal_t9c_poly_scalar_p(hn) && (!(al_has(locs, hn)))) {
      return {};
    } else {
      return xal_t9c_tvs_items(al_tail(e), tvenv, locs, amaps, ctx, {});
    }
  }
}

/// Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch.
// local
[[nodiscard]] bool xal_t9c_mixed_arms_p(AlVal es, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, bool has_tv, bool has_conc) {
  if (has_tv && has_conc) {
    return true;
  } else if (!al_is_pair(es)) {
    return false;
  } else {
    const auto arm = al_head(es);
    const auto mx = xal_t9c_mixed_join_p(arm, tvenv, locs, amaps, ctx);
    if (al_truthy(mx)) {
      return true;
    } else {
      const auto tvs = xal_t9c_tvs_of(arm, tvenv, locs, amaps, ctx);
      const auto nt = al_or(has_tv, [&]() -> AlVal { return (!al_list_empty(tvs)); });
      const auto nc = al_or(has_conc, [&]() -> AlVal { return (al_list_empty(tvs) && (!al_is_null(arm))); });
      return xal_t9c_mixed_arms_p(al_tail(es), tvenv, locs, amaps, ctx, al_truthy(nt), al_truthy(nc));
    }
  }
}

/// Extracts result expressions from `cond` clauses for gradual-join detection.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_cond_results(AlVal cls, std::vector<AlVal> acc) {
  if (!al_is_pair(cls)) {
    return al_reverse(acc);
  } else {
    const auto c = al_head(cls);
    const auto r = al_if((al_is_pair(c) && al_truthy(xal_proper_list_p(c))), [&]() { return xal_t9c_raw_last(c); }, [&]() { return nullptr; });
    return xal_t9c_cond_results(
      al_tail(cls),
      al_if(al_is_pair(c), [&]() { return al_cons(r, acc); }, [&]() { return acc; })
    );
  }
}

/// Extracts body result expressions from `case` clauses for gradual-join detection.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_case_results(AlVal cls, std::vector<AlVal> acc) {
  if (!al_is_pair(cls)) {
    return al_reverse(acc);
  } else {
    const auto c = al_head(cls);
    const auto r = al_if((al_is_pair(c) && al_truthy(xal_proper_list_p(c)) && al_is_pair(al_tail(c))), [&]() { return xal_t9c_raw_last(al_tail(c)); }, [&]() { return nullptr; });
    return xal_t9c_case_results(
      al_tail(cls),
      al_if((al_is_pair(c) && al_is_pair(al_tail(c))), [&]() { return al_cons(r, acc); }, [&]() { return acc; })
    );
  }
}

/// Detects a gradual match join using each arm's own lexical scope.
// local
[[nodiscard]] bool xal_t9c_mixed_match_p(AlVal cls, std::vector<std::string> stags, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx, bool has_tv, bool has_conc) {
  if (has_tv && has_conc) {
    return true;
  } else if (!al_is_pair(cls)) {
    return false;
  } else {
    const auto sp = xal_split_match_clause(al_head(cls));
    if (al_is_null(al_at_c<0>(sp))) {
      return xal_t9c_mixed_match_p(al_tail(cls), stags, tvenv, locs, amaps, ctx, has_tv, has_conc);
    } else {
      const auto ntv = xal_t9c_raw_tag_pat(al_at_c<1>(sp), stags, tvenv);
      const auto nloc = xal_t9c_raw_pat_locs(al_at_c<1>(sp), locs);
      const auto nam = xal_t9c_raw_pat_drop_b(al_at_c<1>(sp), amaps);
      const auto r = xal_t9c_raw_last(al_at_c<4>(sp));
      const auto tagged = (!(al_list_empty(xal_t9c_tvs_of(r, ntv, nloc, nam, ctx))));
      return (xal_t9c_mixed_join_p(r, ntv, nloc, nam, ctx) ||
        xal_t9c_mixed_match_p(
          al_tail(cls),
          stags,
          tvenv,
          locs,
          amaps,
          ctx,
          (has_tv || al_truthy(tagged)),
          (has_conc || (!al_truthy(tagged)))
        ));
    }
  }
}

/// True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm.
// local
[[nodiscard]] bool xal_t9c_cond_has_def_p(AlVal cls) {
  if (!al_is_pair(cls)) {
    return false;
  } else {
    const auto c = al_head(cls);
    if (al_is_pair(c) &&
      al_is_sym(al_head(c)) &&
      (al_eq(al_head(c), true) ||
        al_eq(al_head(c), al_sym("else")) ||
        al_eq(al_head(c), al_sym("otherwise")))) {
      return true;
    } else {
      return xal_t9c_cond_has_def_p(al_tail(cls));
    }
  }
}

/// True when a `case` clause list includes an `else` or `t` default arm with a body.
// local
[[nodiscard]] bool xal_t9c_case_has_def_p(AlVal cls) {
  if (!al_is_pair(cls)) {
    return false;
  } else {
    const auto c = al_head(cls);
    if (al_is_pair(c) &&
      al_is_pair(al_tail(c)) &&
      al_is_sym(al_head(c)) &&
      (al_eq(al_head(c), al_sym("else")) || al_eq(al_head(c), true))) {
      return true;
    } else {
      return xal_t9c_case_has_def_p(al_tail(cls));
    }
  }
}

/// True when expanded parameter annotation `epty` is a function type or nullable function type.
// local
[[nodiscard]] bool xal_t9c_fn_slot_p(AlVal epty) {
  return (al_truthy(xat9_fn_type_p(epty)) ||
    (al_is_pair(epty) &&
      al_eq(al_head(epty), al_sym("?")) &&
      al_is_pair(al_tail(epty)) &&
      al_truthy(xat9_fn_type_p(al_head(al_tail(epty))))));
}

/// True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot).
// local
[[nodiscard]] bool xal_t9c_arg_mixed_ok_p(AlVal epty, AlVal arg, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  return (xal_t9c_mixed_join_p(arg, tvenv, locs, amaps, ctx) &&
    (!(xal_t9c_fn_slot_p(epty) && al_truthy(xat9_tail_lambda_p(arg)))));
}

/// True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`.
// local
[[nodiscard]] bool xal_t9c_gradual_p(AlVal e, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx) {
  return al_truthy(xat9_gradual_free_p(e, xenv, al_at_c<1>(xctx), al_at_c<0>(xctx)));
}

/// True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
/// branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
// local
[[nodiscard]] bool xal_t9c_mixed_join_p(AlVal arg, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  if (!(al_is_pair(arg) &&
    al_truthy(xal_proper_list_p(arg)) &&
    al_is_sym(al_head(arg)) &&
    (!al_is_null(al_head(arg))))) {
    return false;
  } else {
    const auto hn = al_string_downcase(al_str(al_head(arg)));
    const auto n = xal_proper_list_len(arg);
    if (al_equal(hn, "if") && (n == int64_t{4})) {
      const auto a = al_nth(int64_t{2}, arg);
      const auto b = al_nth(int64_t{3}, arg);
      if (al_is_null(a) || al_is_null(b)) {
        return (!(al_list_empty(xal_t9c_tvs_of(al_or(a, [&]() -> AlVal { return b; }), tvenv, locs, amaps, ctx))));
      } else {
        return xal_t9c_mixed_arms_p(al_list(a, b), tvenv, locs, amaps, ctx, false, false);
      }
    } else if (al_equal(hn, "cond")) {
      return ((!xal_t9c_cond_has_def_p(al_tail(arg))) ||
        xal_t9c_mixed_arms_p(
          xal_t9c_cond_results(al_tail(arg), {}),
          tvenv,
          locs,
          amaps,
          ctx,
          false,
          false
        ));
    } else if (al_equal(hn, "case") && (n >= int64_t{2})) {
      return ((!xal_t9c_case_has_def_p(al_tail(al_tail(arg)))) ||
        xal_t9c_mixed_arms_p(
          xal_t9c_case_results(al_tail(al_tail(arg)), {}),
          tvenv,
          locs,
          amaps,
          ctx,
          false,
          false
        ));
    } else if (al_equal(hn, "match") && (n >= int64_t{2})) {
      return xal_t9c_mixed_match_p(
        al_tail(al_tail(arg)),
        xal_t9c_tvs_of(al_head(al_tail(arg)), tvenv, locs, amaps, ctx),
        tvenv,
        locs,
        amaps,
        ctx,
        false,
        false
      );
    } else if (al_equal(hn, "or")) {
      return xal_t9c_mixed_arms_p(al_tail(arg), tvenv, locs, amaps, ctx, false, false);
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && al_is_pair(al_tail(arg))) {
      return xal_t9c_mixed_join_p(xal_t9c_raw_last(al_tail(arg)), tvenv, locs, amaps, ctx);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (n >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(arg))))) {
      const auto br = xal_t9c_tvs_binds(
        al_head(al_tail(arg)),
        al_equal(hn, "let*"),
        tvenv,
        tvenv,
        locs,
        locs,
        amaps,
        amaps,
        ctx
      );
      return xal_t9c_mixed_join_p(
        xal_t9c_raw_last(al_tail(al_tail(arg))),
        al_at_c<0>(br),
        al_at_c<1>(br),
        al_at_c<2>(br),
        ctx
      );
    } else {
      return false;
    }
  }
}

/// Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_pargs(std::string hn, std::vector<AlVal> ps, AlVal args, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::vector<AlVal> ctx) {
  if ((!al_is_pair(ps)) || (!al_is_pair(args))) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto ann = xat9_expand_ann(al_tail(al_head(ps)), al_at_c<9>(ctx), AlMap{});
    if (al_eq(ann, al_sym("__xat9_budget_err"))) {
      return std::pair<bool, AlVal>{nullptr, "Type alias expansion size limit exceeded"};
    } else if ((!al_is_null(ann)) &&
      (!xal_t9c_dynamic_ann_p(ann)) &&
      (!(al_list_empty(xal_t9c_tvs_of(al_head(args), tvenv, locs, amaps, ctx)))) &&
      (!(al_truthy(xat9_slot_ok_p(ann, al_head(args), xenv, al_at_c<0>(xctx))) &&
        (!(xal_t9c_fn_slot_p(ann) && al_truthy(xat9_tail_lambda_p(al_head(args))))))) &&
      (!(xal_t9c_arg_mixed_ok_p(ann, al_head(args), tvenv, locs, amaps, ctx)))) {
      return std::pair<bool, AlVal>{nullptr, al_cat("Trait error: an argument to ", hn, " of a caller type variable does not have its declared type inside a constrained generic")};
    } else {
      return xal_t9c_raw_check_pargs(
        hn,
        al_tail(ps),
        al_tail(args),
        tvenv,
        locs,
        amaps,
        xenv,
        xctx,
        ctx
      );
    }
  }
}

/// Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_bind_ps(AlVal ps, AlVal vs, AlVal prod, std::vector<std::string> ptvs, std::unordered_map<std::string, AlVal> tvmap, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::vector<AlVal> ctx) {
  if (!al_is_pair(ps)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto p = al_head(ps);
    const auto ann = xat9_expand_ann(xal_t9c_raw_param_ann(p), al_at_c<9>(ctx), al_at_c<1>(xctx));
    const auto vexpr = al_if(al_is_pair(vs), [&]() { return al_head(vs); }, [&]() { return prod; });
    const auto itvs = [&]() -> AlVal {
      if (al_is_null(vs)) {
        return ptvs;
      } else if (al_is_pair(vs)) {
        return xal_t9c_tvs_of(al_head(vs), tvenv, locs, amaps, ctx);
      } else {
        return nullptr;
      }
    }();
    if (al_eq(ann, al_sym("__xat9_budget_err"))) {
      return std::pair<bool, AlVal>{nullptr, "Type alias expansion size limit exceeded"};
    } else if ((!al_is_null(ann)) &&
      (!xal_t9c_dynamic_ann_p(ann)) &&
      (!(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, {})))) &&
      (!(al_truthy(xat9_slot_ok_p(ann, vexpr, xenv, al_at_c<0>(xctx))) &&
        (!(xal_t9c_fn_slot_p(ann) && al_truthy(xat9_tail_lambda_p(vexpr))))))) {
      return std::pair<bool, AlVal>{nullptr, "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic"};
    } else {
      return xal_t9c_raw_check_bind_ps(
        al_tail(ps),
        al_if(al_is_pair(vs), [&]() { return al_tail(vs); }, [&]() { return nullptr; }),
        prod,
        ptvs,
        tvmap,
        tvenv,
        locs,
        amaps,
        xenv,
        xctx,
        ctx
      );
    }
  }
}

/// Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_lam_psig(AlVal ps, std::vector<AlVal> acc) {
  if (!al_is_pair(ps)) {
    return al_reverse(acc);
  } else {
    return xal_t9c_lam_psig(
      al_tail(ps),
      al_cons(al_cons(nullptr, xal_t9c_raw_param_ann(al_head(ps))), acc)
    );
  }
}

/// Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_binds(AlVal bs, bool seq, std::unordered_map<std::string, AlVal> itv, std::unordered_map<std::string, AlVal> ctv, std::unordered_map<std::string, bool> iloc, std::unordered_map<std::string, bool> cloc, std::unordered_map<std::string, bool> iam, std::unordered_map<std::string, bool> cam, std::unordered_map<AlSym, AlVal> ix, std::unordered_map<AlSym, AlVal> cx, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(bs)) {
    return std::pair<bool, AlVal>{true, std::vector<AlVal>{ctv, cloc, cam, cx}};
  } else {
    const auto b = al_head(bs);
    const auto ut = (seq ? ctv : itv);
    const auto ul = (seq ? cloc : iloc);
    const auto ua = (seq ? cam : iam);
    const auto ux = (seq ? cx : ix);
    if (!(al_is_pair(b) && al_truthy(xal_proper_list_p(b)) && (xal_proper_list_len(b) == int64_t{2}))) {
      return xal_t9c_raw_check_binds(
        al_tail(bs),
        seq,
        itv,
        ctv,
        iloc,
        cloc,
        iam,
        cam,
        ix,
        cx,
        xctx,
        tvmap,
        ctx
      );
    } else {
      const auto ir = xal_t9c_raw_check_expr(al_nth(int64_t{1}, b), ut, ul, ua, ux, xctx, tvmap, ctx);
      if (al_is_null(al_head(ir))) {
        return ir;
      } else {
        const auto bv = al_head(b);
        const auto ann = xat9_expand_ann(xal_t9c_raw_param_ann(bv), al_at_c<9>(ctx), al_at_c<1>(xctx));
        const auto nm = xal_t9c_raw_binder_sym(bv);
        const auto itvs = xal_t9c_tvs_of(al_nth(int64_t{1}, b), ut, ul, ua, ctx);
        const auto is_am = al_or(
          ((!al_is_null(ann)) && xal_t9c_map_val_any_p(ann)),
          [&]() -> AlVal {
            return (al_is_null(ann) && xal_t9c_any_map_p(al_nth(int64_t{1}, b), ul, ua));
          }
        );
        if (al_eq(ann, al_sym("__xat9_budget_err"))) {
          return std::pair<bool, AlVal>{nullptr, "Type alias expansion size limit exceeded"};
        } else if ((!al_is_null(ann)) &&
          (!xal_t9c_dynamic_ann_p(ann)) &&
          (!(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, {})))) &&
          (!(al_truthy(xat9_slot_ok_p(ann, al_nth(int64_t{1}, b), ux, al_at_c<0>(xctx))) &&
            (!(xal_t9c_fn_slot_p(ann) && al_truthy(xat9_tail_lambda_p(al_nth(int64_t{1}, b)))))))) {
          return std::pair<bool, AlVal>{nullptr, "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic"};
        } else {
          const auto rty = xat9_type(al_nth(int64_t{1}, b), ux, al_at_c<0>(xctx));
          if (al_truthy(xat9_budget_err_msg(rty))) {
            return std::pair<bool, AlVal>{nullptr, xat9_budget_err_msg(rty)};
          } else {
            const auto ntv = [&]() -> AlVal {
              if (al_is_null(nm)) {
                return ctv;
              } else if (al_list_empty(itvs)) {
                return al_del(ctv, al_string_downcase(al_str(nm)));
              } else {
                return al_put(ctv, al_string_downcase(al_str(nm)), itvs);
              }
            }();
            const auto nloc = al_if(al_is_null(nm), [&]() { return cloc; }, [&]() { return al_put(cloc, al_string_downcase(al_str(nm)), true); });
            const auto nam = [&]() -> AlVal {
              if (al_is_null(nm)) {
                return cam;
              } else if (al_truthy(is_am)) {
                return al_put(cam, al_string_downcase(al_str(nm)), true);
              } else {
                return al_del(cam, al_string_downcase(al_str(nm)));
              }
            }();
            const auto nx = xat9_let_bind_one(bv, rty, cx, al_at_c<0>(xctx), al_at_c<1>(xctx));
            return xal_t9c_raw_check_binds(
              al_tail(bs),
              seq,
              itv,
              ntv,
              iloc,
              nloc,
              iam,
              nam,
              ix,
              nx,
              xctx,
              tvmap,
              ctx
            );
          }
        }
      }
    }
  }
}

/// Walks a list of raw expressions inside a constrained generic body.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_items(AlVal es, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(es)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto r = xal_t9c_raw_check_expr(al_head(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      return xal_t9c_raw_check_items(al_tail(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    }
  }
}

/// Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_op_args(std::string hn, AlVal args, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::vector<AlVal> ctx) {
  if (!al_is_pair(args)) {
    return std::pair<bool, AlVal>{true, true};
  } else if ((!(al_list_empty(xal_t9c_tvs_of(al_head(args), tvenv, locs, amaps, ctx)))) &&
    (!(xal_t9c_gradual_p(al_head(args), xenv, xctx)))) {
    return std::pair<bool, AlVal>{nullptr, al_cat("Trait error: ", hn, " takes a value of a caller type variable inside a constrained generic")};
  } else {
    return xal_t9c_raw_check_op_args(hn, al_tail(args), tvenv, locs, amaps, xenv, xctx, ctx);
  }
}

/// Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_match(AlVal cls, std::vector<std::string> stags, AlVal sty, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(cls)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto sp = xal_split_match_clause(al_head(cls));
    if (al_is_null(al_at_c<0>(sp))) {
      return xal_t9c_raw_check_match(
        al_tail(cls),
        stags,
        sty,
        tvenv,
        locs,
        amaps,
        xenv,
        xctx,
        tvmap,
        ctx
      );
    } else {
      const auto ntv = xal_t9c_raw_tag_pat(al_at_c<1>(sp), stags, tvenv);
      const auto nloc = xal_t9c_raw_pat_locs(al_at_c<1>(sp), locs);
      const auto nam = xal_t9c_raw_pat_drop_b(al_at_c<1>(sp), amaps);
      const auto nx = xat9_pattern_types(al_at_c<1>(sp), sty, xenv, al_at_c<0>(xctx));
      const auto gr = al_if(al_truthy(al_at_c<2>(sp)), [&]() { return xal_t9c_raw_check_expr(al_at_c<3>(sp), ntv, nloc, nam, nx, xctx, tvmap, ctx); }, [&]() { return al_cons(true, true); });
      if (al_is_null(al_head(gr))) {
        return gr;
      } else {
        const auto br = xal_t9c_raw_check_items(al_at_c<4>(sp), ntv, nloc, nam, nx, xctx, tvmap, ctx);
        if (al_is_null(al_head(br))) {
          return br;
        } else {
          return xal_t9c_raw_check_match(
            al_tail(cls),
            stags,
            sty,
            tvenv,
            locs,
            amaps,
            xenv,
            xctx,
            tvmap,
            ctx
          );
        }
      }
    }
  }
}

/// Walks raw `case` clauses skipping datum key lists.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_case(AlVal cls, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(cls)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto c = al_head(cls);
    if (!(al_is_pair(c) && al_truthy(xal_proper_list_p(c)) && al_is_pair(al_tail(c)))) {
      return xal_t9c_raw_check_case(al_tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const auto r = xal_t9c_raw_check_items(al_tail(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t9c_raw_check_case(al_tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    }
  }
}

/// Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_cond(AlVal cls, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(cls)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto c = al_head(cls);
    if (!(al_is_pair(c) && al_truthy(xal_proper_list_p(c)))) {
      return xal_t9c_raw_check_cond(al_tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const auto tr = xal_t9c_raw_check_expr(al_head(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(tr))) {
        return tr;
      } else {
        const auto br = xal_t9c_raw_check_items(
          al_tail(c),
          tvenv,
          locs,
          amaps,
          xat9_narrow(al_head(c), true, xenv, al_at_c<0>(xctx)),
          xctx,
          tvmap,
          ctx
        );
        if (al_is_null(al_head(br))) {
          return br;
        } else {
          return xal_t9c_raw_check_cond(
            al_tail(cls),
            tvenv,
            locs,
            amaps,
            xat9_narrow(al_head(c), nullptr, xenv, al_at_c<0>(xctx)),
            xctx,
            tvmap,
            ctx
          );
        }
      }
    }
  }
}

/// Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_gen_conc_psig(AlVal ps, std::unordered_map<std::string, AlVal> tvset, std::vector<AlVal> acc) {
  if (!al_is_pair(ps)) {
    return al_reverse(acc);
  } else {
    const auto ann = xal_t9c_raw_param_ann(al_head(ps));
    const auto keep = al_if(((!al_is_null(ann)) && (!(al_truthy(xal_t9c_ty_mentions_tv_p(ann, tvset))))), [&]() { return ann; }, [&]() { return nullptr; });
    return xal_t9c_gen_conc_psig(al_tail(ps), tvset, al_cons(al_cons(nullptr, keep), acc));
  }
}

/// Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_non_sym(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  const auto hd = al_head(e);
  const auto is_lam = al_and(
    al_is_pair(hd),
    [&]() -> AlVal {
      return al_and(
        xal_proper_list_p(hd),
        [&]() -> AlVal {
          return al_and(
            (xal_proper_list_len(hd) >= int64_t{3}),
            [&]() -> AlVal {
              return al_and(
                al_eq(al_head(hd), al_sym("lambda")),
                [&]() -> AlVal {
                  return xal_proper_list_p(al_head(al_tail(hd)));
                }
              );
            }
          );
        }
      );
    }
  );
  const auto lr = [&]() -> AlVal {
    if (al_truthy(is_lam)) {
      return xal_t9c_raw_check_pargs(
        "lambda",
        xal_t9c_lam_psig(al_head(al_tail(hd)), {}),
        al_tail(e),
        tvenv,
        locs,
        amaps,
        xenv,
        xctx,
        ctx
      );
    } else {
      return al_cons(true, true);
    }
  }();
  if (al_is_null(al_head(lr))) {
    return lr;
  } else {
    return xal_t9c_raw_check_items(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
  }
}

/// Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_raw_check_expr(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<AlSym, AlVal> xenv, std::vector<AlVal> xctx, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(e)) {
    return std::pair<bool, AlVal>{true, true};
  } else if (!al_truthy(xal_proper_list_p(e))) {
    return std::pair<bool, AlVal>{true, true};
  } else if (!al_is_sym(al_head(e))) {
    return xal_t9c_raw_check_non_sym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    if (al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit")) {
      return std::pair<bool, AlVal>{true, true};
    } else if (al_equal(hn, "if") && (xal_proper_list_len(e) >= int64_t{3})) {
      const auto cr = xal_t9c_raw_check_expr(al_head(al_tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(cr))) {
        return cr;
      } else {
        const auto tr = xal_t9c_raw_check_expr(
          al_nth(int64_t{2}, e),
          tvenv,
          locs,
          amaps,
          xat9_narrow(al_head(al_tail(e)), true, xenv, al_at_c<0>(xctx)),
          xctx,
          tvmap,
          ctx
        );
        if (al_is_null(al_head(tr)) || (xal_proper_list_len(e) < int64_t{4})) {
          return tr;
        } else {
          return xal_t9c_raw_check_expr(
            al_nth(int64_t{3}, e),
            tvenv,
            locs,
            amaps,
            xat9_narrow(al_head(al_tail(e)), nullptr, xenv, al_at_c<0>(xctx)),
            xctx,
            tvmap,
            ctx
          );
        }
      }
    } else if ((al_equal(hn, "when") || al_equal(hn, "unless")) && (xal_proper_list_len(e) >= int64_t{2})) {
      const auto cr = xal_t9c_raw_check_expr(al_head(al_tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(cr))) {
        return cr;
      } else {
        return xal_t9c_raw_check_items(
          al_tail(al_tail(e)),
          tvenv,
          locs,
          amaps,
          xat9_narrow(al_head(al_tail(e)), al_equal(hn, "when"), xenv, al_at_c<0>(xctx)),
          xctx,
          tvmap,
          ctx
        );
      }
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (xal_proper_list_len(e) >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto br = xal_t9c_raw_check_binds(
        al_head(al_tail(e)),
        al_equal(hn, "let*"),
        tvenv,
        tvenv,
        locs,
        locs,
        amaps,
        amaps,
        xenv,
        xenv,
        xctx,
        tvmap,
        ctx
      );
      if (al_is_null(al_head(br))) {
        return br;
      } else {
        return xal_t9c_raw_check_items(
          al_tail(al_tail(e)),
          al_at_c<0>(al_tail(br)),
          al_at_c<1>(al_tail(br)),
          al_at_c<2>(al_tail(br)),
          al_at_c<3>(al_tail(br)),
          xctx,
          tvmap,
          ctx
        );
      }
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (xal_proper_list_len(e) >= int64_t{4}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto ps = al_head(al_tail(e));
      const auto prod = al_nth(int64_t{2}, e);
      const auto vs = [&]() -> AlVal {
        if (al_is_pair(prod) &&
          al_truthy(xal_proper_list_p(prod)) &&
          al_eq(al_head(prod), al_sym("values"))) {
          return al_tail(prod);
        } else {
          return nullptr;
        }
      }();
      const auto ptvs = xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx);
      const auto base = xal_t9c_raw_drop_ps(ps, tvenv);
      const auto ntv = al_if(al_is_null(vs), [&]() { return xal_t9c_tvs_bind_all(ps, ptvs, base); }, [&]() { return xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx); });
      const auto nloc = xal_t9c_raw_add_locs(ps, locs);
      const auto nam = xal_t9c_raw_drop_ps_b(ps, amaps);
      const auto vts = xat9_values_types(prod, xenv, al_at_c<0>(xctx));
      const auto pr = al_if(al_truthy(xat9_budget_err_msg(vts)), [&]() { return al_cons(nullptr, xat9_budget_err_msg(vts)); }, [&]() { return xal_t9c_raw_check_expr(prod, tvenv, locs, amaps, xenv, xctx, tvmap, ctx); });
      if (al_is_null(al_head(pr))) {
        return pr;
      } else {
        const auto cr = xal_t9c_raw_check_bind_ps(
          ps,
          vs,
          prod,
          ptvs,
          tvmap,
          tvenv,
          locs,
          amaps,
          xenv,
          xctx,
          ctx
        );
        if (al_is_null(al_head(cr))) {
          return cr;
        } else {
          return xal_t9c_raw_check_items(
            al_tail(al_tail(al_tail(e))),
            ntv,
            nloc,
            nam,
            xat9_bind_types(ps, vts, xenv, al_at_c<0>(xctx), al_at_c<1>(xctx)),
            xctx,
            tvmap,
            ctx
          );
        }
      }
    } else if (al_equal(hn, "lambda") &&
      (xal_proper_list_len(e) >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto rest = al_tail(al_tail(e));
      const auto b = al_if((al_is_pair(rest) && al_eq(al_head(rest), al_sym("->")) && al_is_pair(al_tail(rest))), [&]() { return al_tail(al_tail(rest)); }, [&]() { return rest; });
      return xal_t9c_raw_check_items(
        b,
        xal_t9c_raw_drop_ps(al_head(al_tail(e)), tvenv),
        xal_t9c_raw_add_locs(al_head(al_tail(e)), locs),
        xal_t9c_raw_drop_ps_b(al_head(al_tail(e)), amaps),
        xat9_bind_types(al_head(al_tail(e)), nullptr, xenv, al_at_c<0>(xctx), al_at_c<1>(xctx)),
        xctx,
        tvmap,
        ctx
      );
    } else if (al_equal(hn, "match") && (xal_proper_list_len(e) >= int64_t{2})) {
      const auto sr = xal_t9c_raw_check_expr(al_head(al_tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(sr))) {
        return sr;
      } else {
        const auto sty = xat9_type(al_head(al_tail(e)), xenv, al_at_c<0>(xctx));
        if (al_truthy(xat9_budget_err_msg(sty))) {
          return std::pair<bool, AlVal>{nullptr, xat9_budget_err_msg(sty)};
        } else {
          return xal_t9c_raw_check_match(
            al_tail(al_tail(e)),
            xal_t9c_tvs_of(al_head(al_tail(e)), tvenv, locs, amaps, ctx),
            sty,
            tvenv,
            locs,
            amaps,
            xenv,
            xctx,
            tvmap,
            ctx
          );
        }
      }
    } else if (al_equal(hn, "case") && (xal_proper_list_len(e) >= int64_t{2})) {
      const auto sr = xal_t9c_raw_check_expr(al_head(al_tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      if (al_is_null(al_head(sr))) {
        return sr;
      } else {
        return xal_t9c_raw_check_case(al_tail(al_tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    } else if (al_equal(hn, "cond")) {
      return xal_t9c_raw_check_cond(al_tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
    } else {
      const auto pr = [&]() -> AlVal {
        if (al_has(locs, hn)) {
          return al_cons(true, true);
        } else if (al_has(al_at_c<8>(ctx), hn)) {
          return xal_t9c_raw_check_pargs(
            hn,
            al_narrow<std::vector<AlVal>>(al_get(al_at_c<8>(ctx), hn)),
            al_tail(e),
            tvenv,
            locs,
            amaps,
            xenv,
            xctx,
            ctx
          );
        } else if (al_has(al_at_c<3>(ctx), hn)) {
          const auto g = al_get(al_at_c<3>(ctx), hn);
          return xal_t9c_raw_check_pargs(
            hn,
            xal_t9c_gen_conc_psig(al_at_c<4>(g), xal_t9c_tvset(al_at_c<2>(g), AlMap{}), {}),
            al_tail(e),
            tvenv,
            locs,
            amaps,
            xenv,
            xctx,
            ctx
          );
        } else if (al_truthy(xal_t9c_operand_op_p(hn))) {
          return xal_t9c_raw_check_op_args(hn, al_tail(e), tvenv, locs, amaps, xenv, xctx, ctx);
        } else {
          return al_cons(true, true);
        }
      }();
      if (al_is_null(al_head(pr))) {
        return pr;
      } else {
        return xal_t9c_raw_check_items(al_tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx);
      }
    }
  }
}

/// Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted.
// local
[[nodiscard]] AlVal xal_t9c_ret_tv_kind(AlVal raw_ret, std::unordered_map<std::string, AlVal> tvmap) {
  if (al_is_sym(raw_ret) &&
    (!al_is_null(raw_ret)) &&
    al_has(tvmap, al_string_downcase(al_str(raw_ret)))) {
    return al_sym("bare");
  } else if (!(al_is_pair(raw_ret) &&
    al_truthy(xal_proper_list_p(raw_ret)) &&
    al_is_sym(al_head(raw_ret)) &&
    (!al_is_null(al_head(raw_ret))))) {
    return nullptr;
  } else {
    const auto h = al_string_downcase(al_str(al_head(raw_ret)));
    const auto n = xal_proper_list_len(raw_ret);
    if ((n == int64_t{2}) && al_equal(h, "?")) {
      if (!(al_is_null(xal_t9c_ret_tv_kind(al_nth(int64_t{1}, raw_ret), tvmap)))) {
        return al_sym("opt");
      } else {
        return nullptr;
      }
    } else if ((n == int64_t{2}) && al_equal(h, "list")) {
      if (!(al_is_null(xal_t9c_ret_tv_kind(al_nth(int64_t{1}, raw_ret), tvmap)))) {
        return al_sym("list");
      } else {
        return nullptr;
      }
    } else if (((n == int64_t{2}) || (n == int64_t{3})) && (al_equal(h, "vec") || al_equal(h, "pvec"))) {
      if (!(al_is_null(xal_t9c_ret_tv_kind(al_nth(int64_t{1}, raw_ret), tvmap)))) {
        return al_sym("vec");
      } else {
        return nullptr;
      }
    } else if ((n == int64_t{3}) && al_equal(h, "pair")) {
      if ((!(al_is_null(xal_t9c_ret_tv_kind(al_nth(int64_t{1}, raw_ret), tvmap)))) ||
        (!(al_is_null(xal_t9c_ret_tv_kind(al_nth(int64_t{2}, raw_ret), tvmap))))) {
        return al_sym("bare");
      } else {
        return nullptr;
      }
    } else if ((n == int64_t{2}) && al_is_pair(al_nth(int64_t{1}, raw_ret))) {
      return xal_t9c_ret_tv_kind(al_head(raw_ret), tvmap);
    } else {
      return nullptr;
    }
  }
}

/// True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV.
// local
[[nodiscard]] bool xal_t9c_conc_builtin_p(std::string hn) {
  return (xal_t9c_poly_scalar_p(hn) ||
    al_truthy(xal_t9c_operand_op_p(hn)) ||
    al_equal(hn, "/") ||
    al_equal(hn, "mod") ||
    al_equal(hn, "=") ||
    al_equal(hn, "char-code"));
}

/// True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type.
// local
[[nodiscard]] bool xal_t9c_expr_concrete_p(AlVal e, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> cenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::vector<AlVal> ctx) {
  if (al_is_null(e)) {
    return false;
  } else if (al_is_int(e) || al_is_str(e) || al_eq(e, true)) {
    return true;
  } else if (al_is_sym(e)) {
    return al_truthy(al_map_get_or(cenv, al_string_downcase(al_str(e)), nullptr));
  } else if (!(al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    al_is_sym(al_head(e)) &&
    (!al_is_null(al_head(e))))) {
    return false;
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    if (al_equal(hn, "quote") || al_equal(hn, "quasiquote") || al_equal(hn, "__xa_vec_lit")) {
      return true;
    } else if (al_equal(hn, "list") || al_equal(hn, "vec")) {
      return al_is_pair(al_tail(e));
    } else if (al_equal(hn, "cons") ||
      al_equal(hn, "tuple") ||
      al_equal(hn, "map") ||
      al_equal(hn, "make-map")) {
      return true;
    } else if ((al_equal(hn, "car") ||
        al_equal(hn, "cdr") ||
        al_equal(hn, "at") ||
        al_equal(hn, "vec-ref")) &&
      al_is_pair(al_tail(e))) {
      return xal_t9c_expr_concrete_p(al_head(al_tail(e)), tvenv, cenv, locs, amaps, ctx);
    } else if (al_equal(hn, "nth") && al_is_pair(al_tail(e)) && al_is_pair(al_tail(al_tail(e)))) {
      return xal_t9c_expr_concrete_p(al_nth(int64_t{2}, e), tvenv, cenv, locs, amaps, ctx);
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && al_is_pair(al_tail(e))) {
      return xal_t9c_expr_concrete_p(xal_t9c_raw_last(al_tail(e)), tvenv, cenv, locs, amaps, ctx);
    } else if (al_has(locs, hn)) {
      return false;
    } else if (xal_t9c_conc_builtin_p(hn)) {
      return true;
    } else if (al_has(al_at_c<0>(ctx), hn)) {
      const auto trec = al_get(al_at_c<1>(ctx), al_get(al_at_c<0>(ctx), hn));
      const auto tm = xal_t9c_find_method(al_at_c<2>(trec), hn);
      const auto tvs = al_put(AlMap{}, al_string_downcase(al_str(al_at_c<1>(trec))), true);
      return ((!al_is_null(tm)) &&
        (!xal_t9c_dynamic_ann_p(al_at_c<2>(tm))) &&
        (!(al_truthy(xal_t9c_ty_mentions_tv_p(al_at_c<2>(tm), tvs)))));
    } else if (al_has(al_at_c<3>(ctx), hn)) {
      const auto g = al_get(al_at_c<3>(ctx), hn);
      const auto sig = al_at_c<5>(g);
      const auto rt = al_if((al_is_pair(sig) && al_eq(al_head(sig), al_sym("->")) && al_is_pair(al_tail(sig))), [&]() { return al_head(al_tail(sig)); }, [&]() { return nullptr; });
      const auto tvset = xal_t9c_tvset(al_at_c<2>(g), AlMap{});
      return ((!al_is_null(rt)) &&
        (!xal_t9c_dynamic_ann_p(rt)) &&
        (!(al_truthy(xal_t9c_ty_mentions_tv_p(rt, tvset)))));
    } else if (al_has(al_at_c<4>(ctx), hn)) {
      return (!(al_is_null(al_get(al_at_c<4>(ctx), hn))));
    } else {
      return false;
    }
  }
}

/// Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks.
// local
[[nodiscard]] std::vector<AlVal> xal_t9c_ret_binds(AlVal bs, bool seq, std::unordered_map<std::string, AlVal> itv, std::unordered_map<std::string, AlVal> ctv, std::unordered_map<std::string, bool> ic, std::unordered_map<std::string, bool> cc, std::unordered_map<std::string, bool> iloc, std::unordered_map<std::string, bool> cloc, std::unordered_map<std::string, bool> iam, std::unordered_map<std::string, bool> cam, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx) {
  if (!al_is_pair(bs)) {
    return std::vector<AlVal>{ctv, cc, cloc, cam};
  } else {
    const auto b = al_head(bs);
    const auto ut = (seq ? ctv : itv);
    const auto uc = (seq ? cc : ic);
    const auto ul = (seq ? cloc : iloc);
    const auto ua = (seq ? cam : iam);
    if (!(al_is_pair(b) && al_truthy(xal_proper_list_p(b)) && (xal_proper_list_len(b) == int64_t{2}))) {
      return xal_t9c_ret_binds(al_tail(bs), seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx);
    } else {
      const auto bv = al_head(b);
      const auto nm = xal_t9c_raw_binder_sym(bv);
      const auto ann = xat9_expand_ann(
        xal_t9c_raw_param_ann(bv),
        al_at_c<9>(ctx),
        xat9_vars(al_map_keys(tvmap), AlMap{})
      );
      const auto itvs = xal_t9c_tvs_of(al_nth(int64_t{1}, b), ut, ul, ua, ctx);
      const auto iconc = al_if(((!al_is_null(ann)) && (!(al_eq(ann, al_sym("any"))))), [&]() { return ((!xal_t9c_dynamic_ann_p(ann)) && al_list_empty(xal_t9c_ann_tvs(ann, tvmap, {}))); }, [&]() { return (al_list_empty(itvs) && xal_t9c_expr_concrete_p(al_nth(int64_t{1}, b), ut, uc, ul, ua, ctx)); });
      const auto is_am = al_or(
        ((!al_is_null(ann)) && xal_t9c_map_val_any_p(ann)),
        [&]() -> AlVal {
          return (al_is_null(ann) && xal_t9c_any_map_p(al_nth(int64_t{1}, b), ul, ua));
        }
      );
      const auto ntv = [&]() -> AlVal {
        if (al_is_null(nm)) {
          return ctv;
        } else if (al_list_empty(itvs)) {
          return al_del(ctv, al_string_downcase(al_str(nm)));
        } else {
          return al_put(ctv, al_string_downcase(al_str(nm)), itvs);
        }
      }();
      const auto nc = [&]() -> AlVal {
        if (al_is_null(nm)) {
          return cc;
        } else if (al_truthy(iconc)) {
          return al_put(cc, al_string_downcase(al_str(nm)), true);
        } else {
          return al_del(cc, al_string_downcase(al_str(nm)));
        }
      }();
      const auto nloc = al_if(al_is_null(nm), [&]() { return cloc; }, [&]() { return al_put(cloc, al_string_downcase(al_str(nm)), true); });
      const auto nam = [&]() -> AlVal {
        if (al_is_null(nm)) {
          return cam;
        } else if (al_truthy(is_am)) {
          return al_put(cam, al_string_downcase(al_str(nm)), true);
        } else {
          return al_del(cam, al_string_downcase(al_str(nm)));
        }
      }();
      return xal_t9c_ret_binds(al_tail(bs), seq, itv, ntv, ic, nc, iloc, nloc, iam, nam, tvmap, ctx);
    }
  }
}

/// Checks every expression in `es` at a TV-typed return position.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_ret_list(AlVal es, AlVal rkind, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> cenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx, std::string gname) {
  if (!al_is_pair(es)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto r = xal_t9c_check_ret_tv(al_head(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      return xal_t9c_check_ret_list(al_tail(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
    }
  }
}

/// Checks every `match` clause body result at a TV-typed return position.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_ret_match(AlVal cls, std::vector<std::string> stags, AlVal rkind, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> cenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx, std::string gname) {
  if (!al_is_pair(cls)) {
    return std::pair<bool, AlVal>{true, true};
  } else {
    const auto sp = xal_split_match_clause(al_head(cls));
    if (al_is_null(al_at_c<0>(sp)) || al_eq(al_at_c<1>(sp), al_sym("__xt18a_end"))) {
      return xal_t9c_check_ret_match(
        al_tail(cls),
        stags,
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else {
      const auto ntv = xal_t9c_raw_tag_pat(al_at_c<1>(sp), stags, tvenv);
      const auto nc = xal_t9c_raw_pat_drop_b(al_at_c<1>(sp), cenv);
      const auto nloc = xal_t9c_raw_pat_locs(al_at_c<1>(sp), locs);
      const auto nam = xal_t9c_raw_pat_drop_b(al_at_c<1>(sp), amaps);
      const auto r = xal_t9c_check_ret_tv(
        xal_t9c_raw_last(al_at_c<4>(sp)),
        rkind,
        ntv,
        nc,
        nloc,
        nam,
        tvmap,
        ctx,
        gname
      );
      if (al_is_null(al_head(r))) {
        return r;
      } else {
        return xal_t9c_check_ret_match(
          al_tail(cls),
          stags,
          rkind,
          tvenv,
          cenv,
          locs,
          amaps,
          tvmap,
          ctx,
          gname
        );
      }
    }
  }
}

/// Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
/// rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_ret_tv(AlVal e, AlVal rkind, std::unordered_map<std::string, AlVal> tvenv, std::unordered_map<std::string, bool> cenv, std::unordered_map<std::string, bool> locs, std::unordered_map<std::string, bool> amaps, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> ctx, std::string gname) {
  const auto err = al_cons(nullptr, al_cat("Trait error: concrete return value of generic ", gname, " does not match its declared type variable return type"));
  if (al_is_null(e)) {
    if (al_eq(rkind, al_sym("opt")) || al_eq(rkind, al_sym("list"))) {
      return std::pair<bool, AlVal>{true, true};
    } else {
      return err;
    }
  } else if (!(al_is_pair(e) &&
    al_truthy(xal_proper_list_p(e)) &&
    al_is_sym(al_head(e)) &&
    (!al_is_null(al_head(e))))) {
    const auto etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
    if (al_list_empty(etvs) && xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx)) {
      return err;
    } else {
      return std::pair<bool, AlVal>{true, true};
    }
  } else {
    const auto hn = al_string_downcase(al_str(al_head(e)));
    const auto n = xal_proper_list_len(e);
    if (al_equal(hn, "list") && (n == int64_t{1})) {
      if (al_eq(rkind, al_sym("list"))) {
        return std::pair<bool, AlVal>{true, true};
      } else {
        return err;
      }
    } else if (al_equal(hn, "vec") && (n == int64_t{1})) {
      if (al_eq(rkind, al_sym("vec"))) {
        return std::pair<bool, AlVal>{true, true};
      } else {
        return err;
      }
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena")) && al_is_pair(al_tail(e))) {
      return xal_t9c_check_ret_tv(
        xal_t9c_raw_last(al_tail(e)),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "if") && (n == int64_t{4})) {
      return xal_t9c_check_ret_list(
        al_list(al_nth(int64_t{2}, e), al_nth(int64_t{3}, e)),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "if") && (n == int64_t{3})) {
      return xal_t9c_check_ret_list(
        al_list(al_nth(int64_t{2}, e), nullptr),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if ((al_equal(hn, "when") || al_equal(hn, "unless")) && al_is_pair(al_tail(e))) {
      return xal_t9c_check_ret_list(
        al_list(xal_t9c_raw_last(al_tail(e)), nullptr),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "cond")) {
      return xal_t9c_check_ret_list(
        xal_t9c_cond_results(al_tail(e), {}),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "case") && (n >= int64_t{2})) {
      return xal_t9c_check_ret_list(
        xal_t9c_case_results(al_tail(al_tail(e)), {}),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "match") && (n >= int64_t{2})) {
      return xal_t9c_check_ret_match(
        al_tail(al_tail(e)),
        xal_t9c_tvs_of(al_head(al_tail(e)), tvenv, locs, amaps, ctx),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if (al_equal(hn, "or")) {
      if (al_is_null(al_tail(e))) {
        return xal_t9c_check_ret_tv(nullptr, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname);
      } else if (al_is_null(al_tail(al_tail(e)))) {
        return xal_t9c_check_ret_tv(
          al_head(al_tail(e)),
          rkind,
          tvenv,
          cenv,
          locs,
          amaps,
          tvmap,
          ctx,
          gname
        );
      } else {
        const auto etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
        if (al_list_empty(etvs) &&
          xal_t9c_expr_concrete_p(xal_t9c_raw_last(al_tail(e)), tvenv, cenv, locs, amaps, ctx)) {
          return err;
        } else {
          return std::pair<bool, AlVal>{true, true};
        }
      }
    } else if (al_equal(hn, "and") && al_is_pair(al_tail(e))) {
      return xal_t9c_check_ret_list(
        al_if((n > int64_t{2}), [&]() { return al_list(xal_t9c_raw_last(al_tail(e)), nullptr); }, [&]() { return al_tail(e); }),
        rkind,
        tvenv,
        cenv,
        locs,
        amaps,
        tvmap,
        ctx,
        gname
      );
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      (n >= int64_t{3}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto br = xal_t9c_ret_binds(
        al_head(al_tail(e)),
        al_equal(hn, "let*"),
        tvenv,
        tvenv,
        cenv,
        cenv,
        locs,
        locs,
        amaps,
        amaps,
        tvmap,
        ctx
      );
      return xal_t9c_check_ret_tv(
        xal_t9c_raw_last(al_tail(al_tail(e))),
        rkind,
        al_at_c<0>(br),
        al_at_c<1>(br),
        al_at_c<2>(br),
        al_at_c<3>(br),
        tvmap,
        ctx,
        gname
      );
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let")) &&
      (n >= int64_t{4}) &&
      al_truthy(xal_proper_list_p(al_head(al_tail(e))))) {
      const auto ps = al_head(al_tail(e));
      const auto prod = al_nth(int64_t{2}, e);
      const auto vs = [&]() -> AlVal {
        if (al_is_pair(prod) &&
          al_truthy(xal_proper_list_p(prod)) &&
          al_eq(al_head(prod), al_sym("values"))) {
          return al_tail(prod);
        } else {
          return nullptr;
        }
      }();
      const auto base = xal_t9c_raw_drop_ps(ps, tvenv);
      const auto ntv = al_if(al_is_null(vs), [&]() { return xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base); }, [&]() { return xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx); });
      return xal_t9c_check_ret_tv(
        xal_t9c_raw_last(al_tail(al_tail(al_tail(e)))),
        rkind,
        ntv,
        xal_t9c_raw_drop_ps_b(ps, cenv),
        xal_t9c_raw_add_locs(ps, locs),
        xal_t9c_raw_drop_ps_b(ps, amaps),
        tvmap,
        ctx,
        gname
      );
    } else {
      const auto etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx);
      if (al_list_empty(etvs) && xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx)) {
        return err;
      } else {
        return std::pair<bool, AlVal>{true, true};
      }
    }
  }
}

/// Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms.
// local
[[nodiscard]] AlVal xal_t9c_raw_body_exprs(AlVal es) {
  if (!al_is_pair(es)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto h = xal_t9c_head(al_head(es));
    return (al_equal(h, "requires") || al_equal(h, "ensures") || al_equal(h, "decreases"));
  }())) {
    return xal_t9c_raw_body_exprs(al_tail(es));
  } else {
    return es;
  }
}

/// Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
/// through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_t9c_check_generic_raw(std::vector<AlVal> g, std::unordered_map<std::string, AlVal> tvmap, std::vector<AlVal> cctx) {
  const auto tvenv = xal_t9c_raw_param_tvenv(al_at_c<4>(g), tvmap, {});
  const auto cenv = xal_t9c_raw_param_cenv(al_at_c<4>(g), tvmap, {});
  const auto locs = xal_t9c_raw_add_locs(al_at_c<4>(g), {});
  const auto amaps = xal_t9c_raw_param_amaps(al_at_c<4>(g), {});
  const auto sig = al_at_c<5>(g);
  const auto has_ret = (al_is_pair(sig) && al_eq(al_head(sig), al_sym("->")) && al_is_pair(al_tail(sig)));
  const auto raw_ret = al_if(al_truthy(has_ret), [&]() { return al_head(al_tail(sig)); }, [&]() { return nullptr; });
  const auto bexprs = xal_t9c_raw_body_exprs(al_at_c<6>(g));
  const auto blast = xal_t9c_raw_last(bexprs);
  const auto gname = al_string_downcase(al_str(al_at_c<1>(g)));
  const auto vars = xat9_vars(al_at_c<2>(g), AlMap{});
  const auto esigs = al_put(al_at_c<9>(cctx), al_sym("__xat9_vars"), vars);
  const auto xctx = std::vector<AlVal>{esigs, vars};
  const auto xenv = xat9_bind_types(al_at_c<4>(g), nullptr, AlMap{}, esigs, vars);
  const auto shape_error = xat9_audit(gname, vars, al_at_c<4>(g), bexprs, raw_ret, al_at_c<9>(cctx));
  const auto br = al_if(al_truthy(shape_error), [&]() { return al_cons(nullptr, shape_error); }, [&]() { return xal_t9c_raw_check_items(bexprs, tvenv, locs, amaps, xenv, xctx, tvmap, cctx); });
  if (al_is_null(al_head(br))) {
    return br;
  } else {
    const auto exp_ret = al_if(al_truthy(has_ret), [&]() { return xat9_expand_ann(raw_ret, al_at_c<9>(cctx), vars); }, [&]() { return nullptr; });
    const auto ret_tvs = al_if(al_truthy(has_ret), [&]() { return xal_t9c_ann_tvs(exp_ret, tvmap, {}); }, [&]() { return nullptr; });
    const auto btvs = al_if(al_is_null(blast), [&]() { return nullptr; }, [&]() { return xal_t9c_tvs_of(blast, tvenv, locs, amaps, cctx); });
    const auto rkind = al_if((al_truthy(has_ret) && (!al_list_empty(ret_tvs)) && (!xal_t9c_dynamic_ann_p(exp_ret))), [&]() { return xal_t9c_ret_tv_kind(exp_ret, tvmap); }, [&]() { return nullptr; });
    if (al_eq(exp_ret, al_sym("__xat9_budget_err"))) {
      return std::pair<bool, AlVal>{nullptr, "Type alias expansion size limit exceeded"};
    } else if (al_truthy(has_ret) &&
      (!xal_t9c_dynamic_ann_p(exp_ret)) &&
      (!al_is_null(blast)) &&
      (!(xal_t9c_str_subset_p(btvs, ret_tvs))) &&
      (!(al_truthy(xat9_slot_ok_p(exp_ret, blast, xenv, al_at_c<0>(xctx))) &&
        (!(xal_t9c_fn_slot_p(exp_ret) && al_truthy(xat9_tail_lambda_p(blast))))))) {
      return std::pair<bool, AlVal>{nullptr, al_cat("Trait error: return value of generic ", gname, " of a caller type variable does not match its declared return type")};
    } else if ((!al_is_null(rkind)) && al_is_pair(bexprs)) {
      return xal_t9c_check_ret_tv(blast, rkind, tvenv, cenv, locs, amaps, tvmap, cctx, gname);
    } else {
      return std::pair<bool, AlVal>{true, true};
    }
  }
}

/// Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap).
// local
[[nodiscard]] std::vector<std::string> xal_st_t9c_r55_negs() {
  const auto s = xal_st_t9c_r16_sink();
  return std::vector<std::string>{
    al_cat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
    al_cat(s, "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
    al_cat(s, "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
    al_cat(s, "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
    al_cat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
    al_cat(s, "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
    al_cat(s, "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
    al_cat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
    al_cat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
    al_cat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    al_cat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    al_cat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
    al_cat(s, "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    al_cat(s, "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    al_cat(s, "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    al_cat(s, "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
    al_cat(s, "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))"),
  };
}

/// Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements.
// local
[[nodiscard]] std::vector<std::string> xal_st_t9c_r55_poss() {
  const auto s = xal_st_t9c_r16_sink();
  return std::vector<std::string>{
    al_cat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
    al_cat(s, "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
    al_cat(s, "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
    al_cat(s, "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
    al_cat(s, "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
    al_cat(s, "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
    al_cat(s, "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
    al_cat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
    al_cat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
    al_cat(s, "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
    al_cat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
    al_cat(s, "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
    al_cat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
    al_cat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
  };
}

