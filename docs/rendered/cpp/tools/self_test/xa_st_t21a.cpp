// [Alien pure view (cpp) | 26 fns, 0 structs | 20 effectful]
// effects: sys-exec=3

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
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }

[[nodiscard]] AlVal xat_t21a_write_files(std::string dir, std::vector<AlVal> files);
[[nodiscard]] std::string xat_t21a_manifest_text(std::vector<AlVal> files, std::string acc);
[[nodiscard]] AlVal xat_t21a_helper_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_std_xunit_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_helper_xunit_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_helper_parity_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_alias_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_extern_run(auto cfg, auto td);
[[nodiscard]] AlVal xat_t21a_extern_loop(std::string cli, std::string comp, std::string ev, std::string td, auto cases, std::vector<AlVal> acc);

/// The `(name newtype-source twin-source)` pairs of the AIR identity gate.
[[nodiscard]] std::vector<std::vector<std::string>> xat_t21a_air_pairs() {
  return std::vector<std::vector<std::string>>{
    al_list(
      "i64",
      "(newtype UserId i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def main () (userid-val (next (make-userid 41))))\n",
      "(def- next ((u i64)) -> i64 (fx+ u 1))\n(def main () (next 41))\n"
    ),
    al_list(
      "f64",
      "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters (make-meters (f64+ (meters-val m) d)))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
      "(def- step ((m f64) (d f64)) -> f64 (f64+ m d))\n(def main () (step 1.5 2.0))\n"
    ),
    al_list(
      "f64_let",
      "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters\n  (let ((x (make-meters (f64+ (meters-val m) d))))\n    (make-meters (f64+ (meters-val x) 1.0))))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
      "(def- step ((m f64) (d f64)) -> f64\n  (let ((x (f64+ m d)))\n    (f64+ x 1.0)))\n(def main () (step 1.5 2.0))\n"
    ),
    al_list(
      "str",
      "(newtype Name str)\n(def- greet ((n Name)) -> str (cat \"hi \" (name-val n)))\n(def main () (greet (make-name \"bo\")))\n",
      "(def- greet ((n str)) -> str (cat \"hi \" n))\n(def main () (greet \"bo\"))\n"
    ),
    al_list(
      "vec",
      "(newtype Scores (vec i64))\n(def- second ((s Scores)) -> i64 (vec-ref (scores-val s) 1))\n(def main () (second (make-scores (vec 10 20))))\n",
      "(def- second ((s (vec i64))) -> i64 (vec-ref s 1))\n(def main () (second (vec 10 20)))\n"
    ),
    al_list(
      "struct_raw",
      "(newtype Meters f64)\n(struct Pt (x Meters) (y Meters))\n(def- sum ((p Pt)) -> f64 (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))\n(def main () (sum (make-pt (make-meters 1.5) (make-meters 2.0))))\n",
      "(struct Pt (x f64) (y f64))\n(def- sum ((p Pt)) -> f64 (f64+ (pt-x p) (pt-y p)))\n(def main () (sum (make-pt 1.5 2.0)))\n"
    ),
    al_list(
      "generic",
      "(newtype (Tagged a) a)\n(def- tg ((s str)) -> (Tagged str) (make-tagged s))\n(def main () (tagged-val (tg \"hi\")))\n",
      "(def- tg ((s str)) -> any s)\n(def main () (tg \"hi\"))\n"
    ),
    al_list(
      "affine",
      "(newtype Buf (!vec i64))\n(def- fill ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def main () (peek (fill (make-buf (vec-make 3 0)) 5)))\n",
      "(def- fill ((b (!vec i64)) (x i64)) -> (!vec i64) (vec-set b 0 x))\n(def- peek ((b (&vec i64))) -> i64 (vec-ref b 0))\n(def main () (peek (fill (vec-make 3 0) 5)))\n"
    ),
  };
}

/// AIR-L text of one source file at the given optimization flags, or a `(err . msg)` pair when emission fails.
// local
// effects: !exec
[[nodiscard]] AlVal xat_t21a_emit(std::string cli, std::string comp, std::string path, bool o2) {
  const auto argv = al_if(o2, [&]() { return al_list(cli, "--compiler", comp, "--file", path, "-O2", "--emit-air-l"); }, [&]() { return al_list(cli, "--compiler", comp, "--file", path, "--emit-air-l"); });
  const auto res = al_sys_exec(argv, "");
  if (al_head(res) == int64_t{0}) {
    return al_head(al_tail(res));
  } else {
    return al_cons(al_sym("err"), al_cat(al_head(al_tail(res)), al_nth(int64_t{2}, res)));
  }
}

/// Compares one pair at one optimization level; returns nil on byte-identical AIR-L, else a failure message.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_chk_one(std::string cli, std::string comp, std::string td, std::vector<std::string> pr, bool o2) {
  const auto nm = al_head(pr);
  const auto pa = xat_put_file(td, al_cat("t21a_air_", al_cat(nm, ".aln")), al_nth(int64_t{1}, pr));
  const auto pb = xat_put_file(td, al_cat("t21a_air_", al_cat(nm, "_twin.aln")), al_nth(int64_t{2}, pr));
  const auto a = xat_t21a_emit(cli, comp, pa, o2);
  const auto b = xat_t21a_emit(cli, comp, pb, o2);
  const auto lbl = al_cat("Phase21 t21a_air_identity_", al_cat(nm, (o2 ? " -O2" : " -O1")));
  if (al_is_pair(a)) {
    return al_cat(lbl, al_cat(": newtype program failed: ", al_tail(a)));
  } else if (al_is_pair(b)) {
    return al_cat(lbl, al_cat(": twin failed: ", al_tail(b)));
  } else if (!(al_equal(a, b))) {
    return al_cat(lbl, ": AIR-L differs from the base-type twin");
  } else if (al_equal(nm, "f64") &&
    (!(al_truthy(xat_contains(a, "(func step ((m f64) (d f64)) -> (f64)"))))) {
    return al_cat(lbl, ": step lost the unboxed f64 calling convention");
  } else {
    return nullptr;
  }
}

/// Runs the AIR identity gate over every pair at -O1 and -O2; returns nil or the first failure message.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_air_loop(std::string cli, std::string comp, std::string td, std::vector<std::vector<std::string>> prs, std::vector<AlVal> acc) {
  if (al_list_empty(prs)) {
    return xat_first_err(al_reverse(acc));
  } else {
    return xat_t21a_air_loop(
      cli,
      comp,
      td,
      al_tail(prs),
      al_cons(xat_t21a_chk_one(cli, comp, td, al_head(prs), true), al_cons(xat_t21a_chk_one(cli, comp, td, al_head(prs), false), acc))
    );
  }
}

/// Writes one multi-unit project (`(file . text)` pairs plus a manifest naming them in order) under `td/sub` with a
/// fresh 0700 cache directory; returns `(manifest cache out)`.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_project(std::string td, std::string sub, std::vector<AlVal> files) {
  const auto dir = xat_path_join(td, sub);
  const auto cache = xat_path_join(dir, "cache");
  [[maybe_unused]] const auto _mk = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "rm -rf \"$1\" && mkdir -p \"$2\" && chmod 700 \"$1\" \"$2\"",
    "_",
    dir,
    cache
  ), "");
  [[maybe_unused]] const auto _w = xat_t21a_write_files(dir, files);
  const auto man = xat_put_file(dir, "app.manifest", xat_t21a_manifest_text(files, ""));
  return al_list(man, cache, xat_path_join(dir, "out_elf"));
}

/// Writes each `(file . text)` pair under `dir`.
// local
// effects: !fs
[[nodiscard]] AlVal xat_t21a_write_files(std::string dir, std::vector<AlVal> files) {
  if (al_list_empty(files)) {
    return true;
  } else {
    [[maybe_unused]] const auto _p = xat_put_file(dir, al_head(al_head(files)), al_tail(al_head(files)));
    return xat_t21a_write_files(dir, al_tail(files));
  }
}

/// Manifest text naming every file of a project, one per line.
// local
[[nodiscard]] std::string xat_t21a_manifest_text(std::vector<AlVal> files, std::string acc) {
  if (al_list_empty(files)) {
    return acc;
  } else {
    return xat_t21a_manifest_text(
      al_tail(files),
      al_cat(acc, al_cat(al_head(al_head(files)), "\n"))
    );
  }
}

/// Shared two-unit fixture: a module declaring and exporting a newtype plus a function over it.
// local
[[nodiscard]] std::string xat_t21a_ids_unit() {
  return "(module ids (export UserId make-userid userid-val bump)\n  (newtype UserId i64)\n  (def bump ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1))))\n";
}

/// Three-unit affine fixture: unit A declares `Buf`, unit B exports a `!Buf` updater, a bare-affine updater and a
/// `&Buf` reader, unit C lends a `Buf` to the reader and then updates it in place.
// local
[[nodiscard]] std::vector<AlVal> xat_t21a_affine_units(std::string main_) {
  return std::vector<AlVal>{
    al_cons("bufs.aln", "(module bufs (export Buf make-buf buf-val)\n  (newtype Buf (!vec i64)))\n"),
    al_cons("ops.aln", al_cat("(module ops (export fill fill2 peek)\n  (import bufs)\n", al_cat("  (def fill ((b !Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n", al_cat("  (def fill2 ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 1 x)))\n", "  (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n")))),
    al_cons("main.aln", main_),
  };
}

/// Cross-unit newtype builds (Section 7.1): two-unit ok and nominal rejection, a declaration-only unit, and the
/// three-unit affine build with its double-use rejection.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_xif_run(auto cfg, auto td) {
  const auto linker = al_get(cfg, "linker");
  const auto comp = al_get(cfg, "compiler");
  const auto p1 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_two_unit_ok",
    std::vector<AlVal>{
      al_cons("ids.aln", xat_t21a_ids_unit()),
      al_cons("main.aln", "(import ids)\n(def main () (userid-val (bump (make-userid 41))))\n"),
    }
  );
  const auto p2 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_two_unit_rej",
    std::vector<AlVal>{
      al_cons("ids.aln", xat_t21a_ids_unit()),
      al_cons("main.aln", "(import ids)\n(def main () (userid-val (bump 41)))\n"),
    }
  );
  const auto p3 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_decl_only_unit_ok",
    std::vector<AlVal>{
      al_cons("uid.aln", "(module uid (export UserId make-userid userid-val)\n  (newtype UserId i64))\n"),
      al_cons("main.aln", "(import uid)\n(def- twice ((u UserId)) -> i64 (fx* 2 (userid-val u)))\n(def main () (twice (make-userid 21)))\n"),
    }
  );
  const auto p4 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_three_unit_affine_ok",
    xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (peek (fill2 (fill b 9) 3)))))\n(def main () (run (make-buf (vec-make 3 5))))\n")
  );
  const auto p5 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_three_unit_affine_rej",
    xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- bad ((b Buf)) -> i64 (+ (peek (fill b 1)) (peek (fill b 2))))\n(def main () (bad (make-buf (vec-make 3 5))))\n")
  );
  return xat_checks(
    _ok(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p1),
        "--out-elf",
        al_nth(int64_t{2}, p1),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p1),
        "--workers",
        "2"
      ),
      ("Built ")(),
      "Phase21 t21a_xif_two_unit_ok build"
    ),
    xat_call_ok(al_nth(int64_t{2}, p1), "main", "42", "Phase21 t21a_xif_two_unit_ok run"),
    _fail(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p2),
        "--out-elf",
        al_nth(int64_t{2}, p2),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p2),
        "--workers",
        "2"
      ),
      ("argument to ids/bump expected ids/userid, got i64")(),
      "Phase21 t21a_xif_two_unit nominal rejection"
    ),
    _ok(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p3),
        "--out-elf",
        al_nth(int64_t{2}, p3),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p3),
        "--workers",
        "2"
      ),
      ("Built ")(),
      "Phase21 t21a_xif_decl_only_unit_ok build"
    ),
    xat_call_ok(
      al_nth(int64_t{2}, p3),
      "main",
      "42",
      "Phase21 t21a_xif_decl_only_unit_ok run"
    ),
    _ok(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p4),
        "--out-elf",
        al_nth(int64_t{2}, p4),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p4),
        "--workers",
        "2"
      ),
      ("Built ")(),
      "Phase21 t21a_xif_three_unit_affine_ok build"
    ),
    xat_call_ok(
      al_nth(int64_t{2}, p4),
      "main",
      "14",
      "Phase21 t21a_xif_three_unit_affine_ok run"
    ),
    _fail(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p5),
        "--out-elf",
        al_nth(int64_t{2}, p5),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p5),
        "--workers",
        "2"
      ),
      ("Uniqueness error")(),
      "Phase21 t21a_xif_three_unit affine double use"
    )
  );
}

/// Flag-dependent newtype checks the regress corpus cannot express: refined constructors under `--check-contracts`,
/// `--strict-types`, the carrier printed by `--macroexpand`, and first-class helpers of a declaration-only unit.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_flags_run(auto cfg, auto td) {
  const auto cli = al_get(cfg, "cli");
  const auto comp = al_get(cfg, "compiler");
  const auto linker = al_get(cfg, "linker");
  const auto port = xat_put_file(
    td,
    "t21a_refined_contracts.aln",
    "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n(def- mk ((n i64)) -> i64 (port-val (make-port n)))\n(def main () (list (mk 80) (mk 0)))\n"
  );
  const auto strict = xat_put_file(
    td,
    "t21a_strict_types.aln",
    "(newtype UserId i64)\n(newtype (Id a) i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def- idv ((x (Id str))) -> i64 (id-val x))\n(def main () -> i64 (fx+ (userid-val (next (make-userid 41))) (idv (make-id 0))))\n"
  );
  const auto mexp = xat_put_file(td, "t21a_macroexpand.aln", "(newtype Meters f64 len)\n(def main () 0)\n");
  const auto big = xat_put_file(
    td,
    "t21a_bigint_guard.aln",
    "(newtype UserId i64)\n(def main () (make-userid 999999999999999999999999999999))\n"
  );
  const auto dir = al_get(cfg, "dir");
  const auto libd = al_if(al_equal(dir, "src"), [&]() { return "lib"; }, [&]() { return xat_path_join(dir, "../lib"); });
  const auto cimp = xat_put_file(
    td,
    "t21a_compat_import_ok.aln",
    "(import macros)\n(newtype Score i64)\n(def main () (score-val (make-score (when t 42))))\n"
  );
  const auto cqual = xat_put_file(
    td,
    "t21a_compat_qualified_ok.aln",
    "(import macros :as m)\n(m/newtype Score i64)\n(macros/newtype Rank i64)\n(def main () (m/when t (+ (score-val (make-score 40)) (rank-val (make-rank 2)))))\n"
  );
  const auto p2 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_firstclass_module_helpers",
    std::vector<AlVal>{
      al_cons("a.aln", "(module ids (export UserId make-userid userid-val) (newtype UserId i64))\n"),
      al_cons("b.aln", "(import ids)\n(def apply1 ((f (fn (i64) UserId)) (x i64)) -> UserId (funcall f x))\n(def main () (userid-val (apply1 make-userid 42)))\n"),
    }
  );
  const auto p1 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xif_firstclass_helpers",
    std::vector<AlVal>{
      al_cons("uid.aln", "(newtype UserId i64)\n"),
      al_cons("main.aln", "(def main () (let ((f make-userid) (g userid-val)) (funcall g (funcall f 42))))\n"),
    }
  );
  return xat_checks(
    _fail(
      cli("--compiler", comp, "--check-contracts", "--file", port, "--run", "main"),
      ("Contract violation")(),
      "Phase21 t21a_refined_contracts_trap (--check-contracts)"
    ),
    _ok(
      cli("--compiler", comp, "--file", port, "--run", "main"),
      ("(80 0)")(),
      "Phase21 t21a refined constructor without contracts"
    ),
    _ok(
      cli("--compiler", comp, "--strict-types", "--file", strict, "--run", "main"),
      "42"(),
      "Phase21 t21a --strict-types"
    ),
    _ok(
      cli("--compiler", comp, "--lib-dir", libd, "--file", cimp, "--run", "main"),
      "42"(),
      "Phase21 t21a_compat_import_ok"
    ),
    _ok(
      cli("--compiler", comp, "--lib-dir", libd, "-O2", "--file", cqual, "--run", "main"),
      "42"(),
      "Phase21 t21a_compat_qualified_ok"
    ),
    _ok(
      cli("--compiler", comp, "--file", mexp, "--macroexpand"),
      ("(struct meters (len (__xa_ntbase f64)))")(),
      "Phase21 t21a --macroexpand prints the carrier"
    ),
    _ok(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p1),
        "--out-elf",
        al_nth(int64_t{2}, p1),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p1),
        "--workers",
        "2"
      ),
      ("Built ")(),
      "Phase21 t21a first-class helpers of a declaration-only unit build"
    ),
    xat_call_ok(
      al_nth(int64_t{2}, p1),
      "main",
      "42",
      "Phase21 t21a first-class helpers of a declaration-only unit run"
    ),
    _ok(
      linker(
        "--manifest",
        al_nth(int64_t{0}, p2),
        "--out-elf",
        al_nth(int64_t{2}, p2),
        "--compiler",
        comp,
        "--cache-dir",
        al_nth(int64_t{1}, p2),
        "--workers",
        "2"
      ),
      ("Built ")(),
      "Phase21 t21a first-class exported module helpers build"
    ),
    xat_call_ok(
      al_nth(int64_t{2}, p2),
      "main",
      "42",
      "Phase21 t21a first-class exported module helpers run"
    ),
    _fail(
      cli("--compiler", comp, "--no-typecheck", "--file", big, "--run", "main"),
      ("Runtime type error")(),
      "Phase21 t21a BigInt literal keeps the i64 guard (--no-typecheck)"
    ),
    _exact(
      comp(
        "--call",
        "xa-nte-valid-meta-p",
        "--args",
        "((__xa_newtype_meta \"evil\" 0 () (__xa_ntwrap evil 1) \"val\" nil))"
      ),
      "nil",
      "Phase21 t21a compiler rejects an XIF newtype record with an internal base"
    ),
    _exact(
      comp(
        "--call",
        "xa-nte-valid-meta-p",
        "--args",
        "((__xa_newtype_meta \"Upper\" 0 () i64 \"val\" nil))"
      ),
      "nil",
      "Phase21 t21a compiler rejects an XIF newtype record with an uppercase name"
    ),
    _fail(
      comp(
        "--call",
        "xa-xao-unpack-extforms",
        "--args",
        "((nil ((xif-unit 0 t) (xif-meta (__xa_xif_feat \"t21\")) (xif-meta (__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)) (xif-unit 1 nil) (xif-meta (__xa_struct_meta \"holder\" 1 (1) 0 (userid) nil)))))"
      ),
      ("without the t21 marker")(),
      "Phase21 t21a unmarked struct record over a newtype"
    )
  );
}

/// Phase 21 entry of Wave-T21 Pillar A: the zero-cost AIR identity gate, the cross-unit newtype builds and the
/// flag-dependent checks.
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_run(auto cfg, auto td) {
  return al_or(
    xat_t21a_air_loop(
      al_narrow<std::string>(al_get(cfg, "cli")),
      al_narrow<std::string>(al_get(cfg, "compiler")),
      al_narrow<std::string>(td),
      xat_t21a_air_pairs(),
      {}
    ),
    [&]() -> AlVal {
      return al_or(
        xat_t21a_xif_run(cfg, td),
        [&]() -> AlVal {
          return al_or(
            xat_t21a_flags_run(cfg, td),
            [&]() -> AlVal {
              return al_or(
                xat_t21a_helper_run(cfg, td),
                [&]() -> AlVal {
                  return al_or(
                    xat_t21a_helper_xunit_run(cfg, td),
                    [&]() -> AlVal {
                      return al_or(
                        xat_t21a_std_xunit_run(cfg, td),
                        [&]() -> AlVal {
                          return al_or(
                            xat_t21a_helper_parity_run(cfg, td),
                            [&]() -> AlVal {
                              return al_or(xat_t21a_alias_run(cfg, td), [&]() -> AlVal { return xat_t21a_extern_run(cfg, td); });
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

/// Message of the generated-helper collision diagnostic for helper `h` of newtype `n`.
// local
[[nodiscard]] std::string xat_t21a_clash_msg(std::string h, std::string n) {
  return al_cat("newtype: helper ", h, " of newtype ", n, " collides with another definition of ", h, " in this unit");
}

/// Generated helper names are the newtype's own: the compiler and the evaluator both reject a unit that defines one
/// again (a user `def` in either order, a struct accessor, an ADT constructor, another newtype's helper, a module
/// `def`), since erasure rewrites every call of the name to the helper; an affine newtype generates no `<n>-p`.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_helper_run(auto cfg, auto td) {
  const auto cli = al_get(cfg, "cli");
  const auto comp = al_get(cfg, "compiler");
  const auto ev = al_get(cfg, "eval");
  const auto h1 = xat_put_file(
    td,
    "t21a_helper_redef_rej.aln",
    "(newtype UserId i64)\n(def userid-val ((x UserId)) -> str \"hello\")\n(def main () (len (userid-val (make-userid 5))))\n"
  );
  const auto h2 = xat_put_file(
    td,
    "t21a_helper_redef_first_rej.aln",
    "(def make-userid ((x i64)) -> str \"hello\")\n(newtype UserId i64)\n(def main () (len (make-userid 5)))\n"
  );
  const auto h3 = xat_put_file(
    td,
    "t21a_helper_struct_clash_rej.aln",
    "(newtype UserId i64)\n(struct Make (userid str))\n(def main () (make-userid (make-make \"s\")))\n"
  );
  const auto h4 = xat_put_file(
    td,
    "t21a_helper_adt_clash_rej.aln",
    "(data Shape (Userid-with-val (r i64)))\n(newtype UserId i64)\n(def main () (userid-with-val 5))\n"
  );
  const auto h5 = xat_put_file(
    td,
    "t21a_helper_nt_clash_rej.aln",
    "(newtype A-B str c)\n(newtype A i64 b-c)\n(def main () (a-b-c (make-a 5)))\n"
  );
  const auto h6 = xat_put_file(
    td,
    "t21a_helper_module_redef_rej.aln",
    "(module acct (export UserId make-userid userid-p)\n  (newtype UserId i64)\n  (def userid-p ((u UserId)) -> str \"user\"))\n(import acct)\n(def main () (userid-p (make-userid 1)))\n"
  );
  const auto h7 = xat_put_file(
    td,
    "t21a_helper_affine_pred_ok.aln",
    "(newtype Buf !i64-vec)\n(def buf-p ((x any)) -> str \"user\")\n(def main () (list (buf-p 1) (i64-vec-len (buf-val (make-buf (i64-vec-make 3 7))))))\n"
  );
  return xat_checks(
    _fail(
      cli("--compiler", comp, "--file", h1, "--run", "main"),
      (xat_t21a_clash_msg("userid-val", "userid"))(),
      "Phase21 t21a helper redefinition (compiler)"
    ),
    _fail(
      cli("--compiler", comp, "--no-typecheck", "-O2", "--file", h1, "--run", "main"),
      (xat_t21a_clash_msg("userid-val", "userid"))(),
      "Phase21 t21a helper redefinition (compiler --no-typecheck -O2)"
    ),
    _fail(
      ev("--eval-file", h1, "--call", "main"),
      (xat_t21a_clash_msg("userid-val", "userid"))(),
      "Phase21 t21a helper redefinition (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", h2, "--run", "main"),
      (xat_t21a_clash_msg("make-userid", "userid"))(),
      "Phase21 t21a helper defined before its newtype (compiler)"
    ),
    _fail(
      ev("--eval-file", h2, "--call", "main"),
      (xat_t21a_clash_msg("make-userid", "userid"))(),
      "Phase21 t21a helper defined before its newtype (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", h3, "--run", "main"),
      (xat_t21a_clash_msg("make-userid", "userid"))(),
      "Phase21 t21a struct accessor named like a helper (compiler)"
    ),
    _fail(
      ev("--eval-file", h3, "--call", "main"),
      (xat_t21a_clash_msg("make-userid", "userid"))(),
      "Phase21 t21a struct accessor named like a helper (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", h4, "--run", "main"),
      (xat_t21a_clash_msg("userid-with-val", "userid"))(),
      "Phase21 t21a ADT constructor named like a helper (compiler)"
    ),
    _fail(
      ev("--eval-file", h4, "--call", "main"),
      (xat_t21a_clash_msg("userid-with-val", "userid"))(),
      "Phase21 t21a ADT constructor named like a helper (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", h5, "--run", "main"),
      (xat_t21a_clash_msg("a-b-c", "a"))(),
      "Phase21 t21a two newtypes generating one helper (compiler)"
    ),
    _fail(
      ev("--eval-file", h5, "--call", "main"),
      (xat_t21a_clash_msg("a-b-c", "a"))(),
      "Phase21 t21a two newtypes generating one helper (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", h6, "--run", "main"),
      (xat_t21a_clash_msg("acct/userid-p", "acct/userid"))(),
      "Phase21 t21a module def named like a helper (compiler)"
    ),
    _fail(
      ev("--eval-file", h6, "--call", "main"),
      (xat_t21a_clash_msg("acct/userid-p", "acct/userid"))(),
      "Phase21 t21a module def named like a helper (evaluator)"
    ),
    _ok(
      cli("--compiler", comp, "-O2", "--file", h7, "--run", "main"),
      ("(\"user\" 3)")(),
      "Phase21 t21a affine newtype leaves <n>-p free (compiler)"
    ),
    _ok(
      ev("--eval-file", h7, "--call", "main"),
      ("(\"user\" 3)")(),
      "Phase21 t21a affine newtype leaves <n>-p free (evaluator)"
    )
  );
}

/// One two-unit project: unit `uid.aln` declares `UserId` (no module, so every unit sees its helpers) and `main.aln`
/// is `main`; returns `(manifest cache out)`.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_uid_project(std::string td, std::string sub, std::string main_) {
  return xat_t21a_project(
    td,
    sub,
    std::vector<AlVal>{
      al_cons("uid.aln", "(newtype UserId i64)\n(def mk ((n i64)) -> UserId (make-userid n))\n"),
      al_cons("main.aln", main_),
    }
  );
}

/// Builds one project with `alien-link`.
// local
// effects: !exec
[[nodiscard]] AlVal xat_t21a_link(auto cfg, std::vector<AlVal> p) {
  return al_sys_exec(al_list(
    al_get(cfg, "linker"),
    "--manifest",
    al_nth(int64_t{0}, p),
    "--out-elf",
    al_nth(int64_t{2}, p),
    "--compiler",
    al_get(cfg, "compiler"),
    "--cache-dir",
    al_nth(int64_t{1}, p),
    "--workers",
    "2"
  ), "");
}

/// Nil when building project `p` fails with the helper collision diagnostic for helper `h` of `userid`, else a failure.
// local
// effects: !exec
[[nodiscard]] AlVal xat_t21a_link_clash(auto cfg, std::vector<AlVal> p, std::string h, std::string lbl) {
  const auto res = xat_t21a_link(cfg, p);
  const auto out = al_cat(al_head(al_tail(res)), al_nth(int64_t{2}, res));
  if (al_head(res) == int64_t{0}) {
    return al_cat(lbl, ": expected a build failure, got rc 0");
  } else if (!(al_truthy(xat_contains(out, xat_t21a_clash_msg(h, "userid"))))) {
    return al_cat(lbl, ": missing the collision diagnostic in: ", xat_trunc(out, int64_t{200}));
  } else {
    return nullptr;
  }
}

/// Nil when building project `p` fails with a diagnostic containing `msg`, else a failure message.
// local
// effects: !exec
[[nodiscard]] AlVal xat_t21a_link_msg(auto cfg, std::vector<AlVal> p, std::string msg, std::string lbl) {
  const auto res = xat_t21a_link(cfg, p);
  const auto out = al_cat(al_head(al_tail(res)), al_nth(int64_t{2}, res));
  if (al_head(res) == int64_t{0}) {
    return al_cat(lbl, ": expected a build failure, got rc 0");
  } else if (!(al_truthy(xat_contains(out, msg)))) {
    return al_cat(lbl, ": missing ", msg, " in: ", xat_trunc(out, int64_t{200}));
  } else {
    return nullptr;
  }
}

/// Nil when project `p` builds and its `main` prints `want`, else a failure message.
// local
// effects: !exec
[[nodiscard]] AlVal xat_t21a_link_run(auto cfg, std::vector<AlVal> p, std::string want, std::string lbl) {
  const auto res = xat_t21a_link(cfg, p);
  if (al_head(res) == int64_t{0}) {
    return xat_call_ok(al_nth(int64_t{2}, p), "main", want, al_cat(lbl, " run"));
  } else {
    return al_cat(lbl, " build: ", xat_trunc(al_cat(al_head(al_tail(res)), al_nth(int64_t{2}, res)), int64_t{200}));
  }
}

/// A generated struct, ADT or newtype helper that shadows a stdlib function overrides it in every unit linked with it,
/// as a top-level `def` does: a sibling's call at the stdlib arity is the single-unit arity error instead of a runtime
/// type error in the linked program, and the helper's own arity links (a struct accessor `get-or` was rejected).
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_std_xunit_run(auto cfg, auto td) {
  const auto nt = "(newtype Get i64 or)\n(def mk ((n i64)) -> Get (make-get n))\n";
  const auto st = "(struct Get (or i64))\n(def mk ((n i64)) -> Get (make-Get n))\n";
  const auto am = "Arity mismatch: get-or expects 1 argument, got 3";
  const auto p1 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_nt_rej",
    std::vector<AlVal>{
      al_cons("g.aln", nt),
      al_cons("main.aln", "(def main () (get-or (put (map) 1 2) 1 9))\n"),
    }
  );
  const auto p2 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_third_rej",
    std::vector<AlVal>{
      al_cons("g.aln", nt),
      al_cons("u.aln", "(def use-std () (get-or (map) 1 9))\n"),
      al_cons("main.aln", "(def main () (use-std))\n"),
    }
  );
  const auto p3 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_struct_rej",
    std::vector<AlVal>{
      al_cons("g.aln", st),
      al_cons("main.aln", "(def main () (get-or (map) 1 9))\n"),
    }
  );
  const auto p4 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_adt_rej",
    std::vector<AlVal>{
      al_cons("g.aln", "(data Res (Get (or i64)) (Nope))\n"),
      al_cons("main.aln", "(def main () (get-or (map) 1 9))\n"),
    }
  );
  const auto p5 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_struct_ok",
    std::vector<AlVal>{
      al_cons("g.aln", st),
      al_cons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-Get 6))))\n"),
    }
  );
  const auto p6 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_shadow_nt_ok",
    std::vector<AlVal>{
      al_cons("g.aln", nt),
      al_cons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-get 6))))\n"),
    }
  );
  const auto p7 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_std_private_ok",
    std::vector<AlVal>{
      al_cons("g.aln", "(def- get-or ((x i64)) -> i64 x)\n(def mk () (get-or 1))\n"),
      al_cons("main.aln", "(def main () (list (mk) (get-or (put (map) 1 2) 1 9)))\n"),
    }
  );
  return xat_checks(
    xat_t21a_link_msg(
      cfg,
      p1,
      am,
      "Phase21 t21a cross-unit newtype helper over a stdlib name, stdlib arity"
    ),
    xat_t21a_link_msg(
      cfg,
      p2,
      am,
      "Phase21 t21a third-unit call at the stdlib arity of a shadowed name"
    ),
    xat_t21a_link_msg(
      cfg,
      p3,
      am,
      "Phase21 t21a cross-unit struct accessor over a stdlib name, stdlib arity"
    ),
    xat_t21a_link_msg(
      cfg,
      p4,
      am,
      "Phase21 t21a cross-unit ADT accessor over a stdlib name, stdlib arity"
    ),
    xat_t21a_link_run(
      cfg,
      p5,
      "(5 6)",
      "Phase21 t21a cross-unit struct accessor over a stdlib name"
    ),
    xat_t21a_link_run(
      cfg,
      p6,
      "(5 6)",
      "Phase21 t21a cross-unit newtype accessor over a stdlib name"
    ),
    xat_t21a_link_run(
      cfg,
      p7,
      "(1 2)",
      "Phase21 t21a a def- over a stdlib name stays unit-private"
    )
  );
}

/// Separately compiled units see every sibling newtype's helpers and erase their calls, so a `def-` (unit-private, no
/// link-time duplicate) or `def` of an imported helper name is the same collision as in one unit, with or without a
/// local newtype; a local newtype keeps the imported names, so an imported accessor still borrows.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_helper_xunit_run(auto cfg, auto td) {
  const auto p1 = xat_t21a_uid_project(
    al_narrow<std::string>(td),
    "t21a_xunit_priv_acc_rej",
    "(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
  );
  const auto p2 = xat_t21a_uid_project(
    al_narrow<std::string>(td),
    "t21a_xunit_priv_ctor_rej",
    "(def- make-userid ((x i64)) -> str \"hijack\")\n(def main () (len (make-userid 5)))\n"
  );
  const auto p3 = xat_t21a_uid_project(
    al_narrow<std::string>(td),
    "t21a_xunit_priv_pred_rej",
    "(def- userid-p ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-p (mk 5))))\n"
  );
  const auto p4 = xat_t21a_uid_project(
    al_narrow<std::string>(td),
    "t21a_xunit_pub_acc_rej",
    "(def userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
  );
  const auto p5 = xat_t21a_uid_project(
    al_narrow<std::string>(td),
    "t21a_xunit_local_nt_rej",
    "(newtype Other i64)\n(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
  );
  const auto p6 = xat_t21a_project(
    al_narrow<std::string>(td),
    "t21a_xunit_local_nt_borrow_ok",
    std::vector<AlVal>{
      al_cons("buf.aln", "(newtype Buf (!vec i64))\n"),
      al_cons("main.aln", "(newtype Other i64)\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (vec-ref (buf-val b) 1))))\n(def main () (run (make-buf (vec-make 3 5))))\n"),
    }
  );
  const auto r6 = xat_t21a_link(cfg, p6);
  return xat_checks(
    xat_t21a_link_clash(
      cfg,
      p1,
      "userid-val",
      "Phase21 t21a cross-unit def- of an imported accessor"
    ),
    xat_t21a_link_clash(
      cfg,
      p2,
      "make-userid",
      "Phase21 t21a cross-unit def- of an imported constructor"
    ),
    xat_t21a_link_clash(
      cfg,
      p3,
      "userid-p",
      "Phase21 t21a cross-unit def- of an imported predicate"
    ),
    xat_t21a_link_clash(
      cfg,
      p4,
      "userid-val",
      "Phase21 t21a cross-unit def of an imported accessor"
    ),
    xat_t21a_link_clash(
      cfg,
      p5,
      "userid-val",
      "Phase21 t21a cross-unit def- of an imported accessor next to a local newtype"
    ),
    al_if((al_head(r6) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_cat("Phase21 t21a cross-unit borrow next to a local newtype build: ", xat_trunc(al_cat(al_head(al_tail(r6)), al_nth(int64_t{2}, r6)), int64_t{200})); }),
    xat_call_ok(
      al_nth(int64_t{2}, p6),
      "main",
      "10",
      "Phase21 t21a cross-unit borrow next to a local newtype run"
    )
  );
}

/// Compiler and evaluator agree on the remaining helper cases: a newtype whose constructor and accessor share a name,
/// helpers shadowing stdlib functions, an affine base reached through a type alias (an alias naming a newtype stands for
/// that newtype, so `Buf` over it is affine and leaves `buf-p` free) and an extern-c binding named like a helper (the
/// `--out-obj` error).
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_helper_parity_run(auto cfg, auto td) {
  const auto cli = al_get(cfg, "cli");
  const auto comp = al_get(cfg, "compiler");
  const auto ev = al_get(cfg, "eval");
  const auto s1 = xat_put_file(
    td,
    "t21a_helper_self_clash_rej.aln",
    "(newtype Make i64 make)\n(def main () (make-make (make-make 5)))\n"
  );
  const auto s2 = xat_put_file(
    td,
    "t21a_helper_self_clash_refined_rej.aln",
    "(newtype Make (i64 p (> p 0)) make)\n(def main () (make-make 5))\n"
  );
  const auto g1 = xat_put_file(
    td,
    "t21a_helper_std_shadow_ok.aln",
    "(newtype Get i64 or)\n(newtype Try i64 parse-lisp)\n(def main () (list (get-or (make-get 42)) (try-parse-lisp (make-try 7))))\n"
  );
  const auto a1 = xat_put_file(
    td,
    "t21a_helper_alias_affine_ok.aln",
    "(type MyVec !i64-vec)\n(newtype Buf MyVec)\n(newtype Buf2 Buf)\n(def buf-p ((x any)) -> str \"ok\")\n(def buf2-p ((x any)) -> str \"ok2\")\n(def- fill ((b !Buf)) -> Buf (make-buf (i64-vec-set (buf-val b) 0 9)))\n(def main () (list (buf-p 1) (buf2-p 2) (i64-vec-ref (buf-val (fill (make-buf (i64-vec-make 3 7)))) 0)))\n"
  );
  const auto a2 = xat_put_file(
    td,
    "t21a_helper_alias_newtype_ok.aln",
    "(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def buf-p ((x any)) -> str \"ok\")\n(def main () (buf-p 1))\n"
  );
  const auto x1 = xat_put_file(
    td,
    "t21a_helper_extern_c_rej.aln",
    "(newtype UserId i64)\n(extern-c userid-val \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
  );
  const auto xm = "FFI error: extern-c binding userid-val collides with a defined function";
  return xat_checks(
    _fail(
      cli("--compiler", comp, "--file", s1, "--run", "main"),
      (xat_t21a_clash_msg("make-make", "make"))(),
      "Phase21 t21a helper self-collision (compiler)"
    ),
    _fail(
      ev("--eval-file", s1, "--call", "main"),
      (xat_t21a_clash_msg("make-make", "make"))(),
      "Phase21 t21a helper self-collision (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", s2, "--run", "main"),
      (xat_t21a_clash_msg("make-make", "make"))(),
      "Phase21 t21a refined helper self-collision (compiler)"
    ),
    _fail(
      ev("--eval-file", s2, "--call", "main"),
      (xat_t21a_clash_msg("make-make", "make"))(),
      "Phase21 t21a refined helper self-collision (evaluator)"
    ),
    _ok(
      cli("--compiler", comp, "--file", g1, "--run", "main"),
      ("(42 7)")(),
      "Phase21 t21a helpers shadowing stdlib names (compiler)"
    ),
    _ok(
      cli("--compiler", comp, "-O2", "--file", g1, "--run", "main"),
      ("(42 7)")(),
      "Phase21 t21a helpers shadowing stdlib names (compiler -O2)"
    ),
    _ok(
      ev("--eval-file", g1, "--call", "main"),
      ("(42 7)")(),
      "Phase21 t21a helpers shadowing stdlib names (evaluator)"
    ),
    _ok(
      cli("--compiler", comp, "--file", a1, "--run", "main"),
      ("(\"ok\" \"ok2\" 9)")(),
      "Phase21 t21a affine newtype through an alias (compiler)"
    ),
    _ok(
      ev("--eval-file", a1, "--call", "main"),
      ("(\"ok\" \"ok2\" 9)")(),
      "Phase21 t21a affine newtype through an alias (evaluator)"
    ),
    _ok(
      cli("--compiler", comp, "--file", a2, "--run", "main"),
      "\"ok\""(),
      "Phase21 t21a alias naming an affine newtype (compiler)"
    ),
    _ok(
      ev("--eval-file", a2, "--call", "main"),
      "\"ok\""(),
      "Phase21 t21a alias naming an affine newtype (evaluator)"
    ),
    _fail(
      cli(
        "--compiler",
        comp,
        "--file",
        x1,
        "--out-obj",
        xat_path_join(td, "t21a_helper_extern_c_rej.o")
      ),
      xm(),
      "Phase21 t21a extern-c named like a helper (compiler --out-obj)"
    ),
    _fail(
      ev("--eval-file", x1, "--call", "main"),
      xm(),
      "Phase21 t21a extern-c named like a helper (evaluator)"
    )
  );
}

/// A `(type U UserId)` alias stands for the newtype itself in every type position: parameters, returns, struct and
/// ADT fields, nested aliases and module exports keep `U` nominal, and an alias of an affine newtype stays affine (a
/// double use is the uniqueness error of the newtype, `!Buf` over it updates in place); the compiler used to read it
/// as the newtype's carrier struct (`expected userid, got struct:userid`).
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_alias_run(auto cfg, auto td) {
  const auto cli = al_get(cfg, "cli");
  const auto comp = al_get(cfg, "compiler");
  const auto ev = al_get(cfg, "eval");
  const auto n1 = xat_put_file(
    td,
    "t21a_alias_nominal_ok.aln",
    al_cat("(newtype UserId i64)\n(type U UserId)\n(type (Pr a) (pair U a))\n(struct Box (u U))\n(data Sh (Ci (r U)) (No))\n", al_cat("(module acct (export Id2 Id2b make-id2 id2-val) (newtype Id2 i64) (type Id2b Id2))\n(import acct)\n", al_cat("(def f ((x U) (p (Pr str))) -> U (make-userid (+ (userid-val x) (userid-val (car p)))))\n(def g ((x Id2b)) -> i64 (id2-val x))\n", "(def main () (list (userid-val (f (make-userid 1) (cons (make-userid 2) \"s\"))) (userid-val (Box-u (make-Box (make-userid 4)))) (match (Ci (make-userid 5)) ((Ci r) (userid-val r)) ((No) 0)) (g (make-id2 6))))\n")))
  );
  const auto n2 = xat_put_file(
    td,
    "t21a_alias_nominal_rej.aln",
    "(newtype UserId i64)\n(type U UserId)\n(def f ((x U)) -> i64 (userid-val x))\n(def main () (f 5))\n"
  );
  const auto n3 = xat_put_file(
    td,
    "t21a_alias_affine_reuse_rej.aln",
    "(newtype Inner !i64-vec)\n(type Al Inner)\n(def f ((x Al)) -> (list i64) (let ((y x)) (list (i64-vec-ref (inner-val x) 0) (i64-vec-ref (inner-val y) 0))))\n(def main () (f (make-inner (i64-vec-make 3 7))))\n"
  );
  const auto n4 = xat_put_file(
    td,
    "t21a_alias_affine_chain_ok.aln",
    "(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def- fill ((b !Buf)) -> Buf (make-buf (make-inner (i64-vec-set (inner-val (buf-val b)) 0 9))))\n(def main () (i64-vec-ref (inner-val (buf-val (fill (make-buf (make-inner (i64-vec-make 3 7)))))) 0))\n"
  );
  return xat_checks(
    _ok(
      cli("--compiler", comp, "--file", n1, "--run", "main"),
      ("(3 4 5 6)")(),
      "Phase21 t21a alias of a newtype (compiler)"
    ),
    _ok(
      cli("--compiler", comp, "-O2", "--file", n1, "--run", "main"),
      ("(3 4 5 6)")(),
      "Phase21 t21a alias of a newtype (compiler -O2)"
    ),
    _ok(
      ev("--eval-file", n1, "--call", "main"),
      ("(3 4 5 6)")(),
      "Phase21 t21a alias of a newtype (evaluator)"
    ),
    _fail(
      cli("--compiler", comp, "--file", n2, "--run", "main"),
      ("argument to f expected userid, got i64")(),
      "Phase21 t21a alias of a newtype stays nominal"
    ),
    _fail(
      cli("--compiler", comp, "--file", n3, "--run", "main"),
      ("Uniqueness error: use after consume of x")(),
      "Phase21 t21a alias of an affine newtype keeps its uniqueness"
    ),
    _ok(
      cli("--compiler", comp, "-O2", "--file", n4, "--run", "main"),
      "9"(),
      "Phase21 t21a affine newtype over an alias (compiler)"
    ),
    _ok(
      ev("--eval-file", n4, "--call", "main"),
      "9"(),
      "Phase21 t21a affine newtype over an alias (evaluator)"
    )
  );
}

/// FFI validation rejects an extern-c binding named like any function the unit defines, in either order: a `def`, a
/// struct, ADT or newtype helper, or a public stdlib function; `alien-eval` raises the compiler's `--out-obj` error for
/// each (it used to accept every case but the newtype helper).
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_extern_run(auto cfg, auto td) {
  const auto cli = al_get(cfg, "cli");
  const auto comp = al_get(cfg, "compiler");
  const auto ev = al_get(cfg, "eval");
  const auto cases = al_list(
    al_list(
      "def",
      "foo",
      "(def foo ((x i64)) -> i64 x)\n(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
    ),
    al_list(
      "def_after",
      "foo",
      "(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def foo ((x i64)) -> i64 x)\n(def main () 42)\n"
    ),
    al_list(
      "struct",
      "p-x",
      "(struct P (x i64))\n(extern-c p-x \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
    ),
    al_list(
      "adt",
      "circle",
      "(data Sh (Circle (r i64)) (Sq (s i64)))\n(extern-c circle \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
    ),
    al_list(
      "std",
      "vec-get-or",
      "(extern-c vec-get-or \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
    )
  );
  return xat_t21a_extern_loop(cli, comp, ev, al_narrow<std::string>(td), cases, {});
}

/// One compiler `--out-obj` and one evaluator check per `(tag name source)` case of `xat-t21a-extern-run`.
// local
// effects: (!fs !exec)
[[nodiscard]] AlVal xat_t21a_extern_loop(std::string cli, std::string comp, std::string ev, std::string td, auto cases, std::vector<AlVal> acc) {
  if (al_is_null(cases)) {
    return xat_first_err(al_reverse(acc));
  } else {
    const auto c = al_head(cases);
    const auto f = xat_put_file(
      td,
      al_cat("t21a_extern_c_", al_cat(al_head(c), "_rej.aln")),
      al_nth(int64_t{2}, c)
    );
    const auto msg = al_cat("FFI error: extern-c binding ", al_cat(al_nth(int64_t{1}, c), " collides with a defined function"));
    const auto lbl = al_cat("Phase21 t21a extern-c named like a ", al_head(c));
    return xat_t21a_extern_loop(
      cli,
      comp,
      ev,
      td,
      al_tail(cases),
      al_cons(xat_checks(
        _fail(
          cli("--compiler", comp, "--file", f, "--out-obj", al_cat(f, ".o")),
          msg(),
          al_cat(lbl, " (compiler --out-obj)")
        ),
        _fail(ev("--eval-file", f, "--call", "main"), msg(), al_cat(lbl, " (evaluator)"))
      ), acc)
    );
  }
}

/// Phase 0 Wave-T21 source guard: compiler modules stay Stage-0 compliant, so no top-level form of the assembled
/// compiler may be a `newtype` declaration (Stage-0 rejects a reached one); returns nil or a diagnostic.
[[nodiscard]] AlVal xat_phase0_t21a_guard(auto forms) {
  if (al_is_null(forms)) {
    return nullptr;
  } else if (al_is_pair(al_head(forms)) &&
    al_is_sym(al_head(al_head(forms))) &&
    (!al_is_null(al_head(al_head(forms)))) &&
    al_equal(al_string_downcase(al_str(al_head(al_head(forms)))), "newtype")) {
    return "compiler modules may not use Wave-T21 forms: a (newtype ...) declaration was found";
  } else {
    return xat_phase0_t21a_guard(al_tail(forms));
  }
}

