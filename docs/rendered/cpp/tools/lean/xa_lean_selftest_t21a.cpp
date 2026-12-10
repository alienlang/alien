// [Alien pure view (cpp) | 16 fns, 0 structs | 5 effectful]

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
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

/// Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
/// nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
// local
[[nodiscard]] std::string xal_st_t21a_pos_src() {
  return al_cat("(newtype UserId i64)\n", "(newtype OrderId i64)\n", "(newtype Meters f64)\n", "(newtype Price f64 amount)\n", "(newtype Name str)\n", "(newtype (Tagged a) a)\n", "(struct User (u i64))\n", "(newtype (Id a) i64)\n", "(newtype A i64)\n", "(newtype B A)\n", "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(struct Server (port Port))\n", "(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(newtype Flag bool)\n", "(data Ep (Tcp (p Port)) (Udp (n i64)))\n", "(struct carid (val (__xa_ntbase i64)))\n", "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n", "(trait (Tag a) (tag-num ((x a)) -> i64))\n", "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n", "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n", "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n", "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n", "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n", "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n", "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n", "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n", "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n", "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n", "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n", "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n", "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n", "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n", "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n", "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n", "(def mk-ep ((p Port)) -> Ep (Tcp p))\n", "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n", "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n", "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n", "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n", "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n", "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n", "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n", "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n", "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n", "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n", "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n", "  (if (< x 0) nil (make-userid x)))\n", "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n", "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n", "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n", "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n");
}

/// Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
/// operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
/// nullable return or inside an equality.
// local
[[nodiscard]] AlVal xal_st_t24_knegs() {
  const auto nts = "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
  return al_list(
    al_list(
      "t24_kneg_eq",
      "T24KNegEq",
      al_cat(nts, "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n")
    ),
    al_list(
      "t24_kneg_eq_mk",
      "T24KNegEqMk",
      al_cat(nts, "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n")
    ),
    al_list(
      "t24_kneg_pred",
      "T24KNegPred",
      al_cat(nts, "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n")
    ),
    al_list(
      "t24_kneg_opt",
      "T24KNegOpt",
      al_cat(nts, "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n")
    ),
    al_list(
      "t24_kneg_opt_port",
      "T24KNegOptPort",
      al_cat(nts, "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n")
    ),
    al_list(
      "t24_kneg_eq_port",
      "T24KNegEqPort",
      al_cat(nts, "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n")
    ),
    al_list(
      "t24_kneg_pred_req",
      "T24KNegPredReq",
      al_cat(nts, "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n")
    ),
    al_list(
      "t24_kneg_opt_port_inv",
      "T24KNegOptPortInv",
      al_cat(nts, "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n")
    ),
    al_list(
      "t24_kneg_chain_eq",
      "T24KNegChainEq",
      al_cat(nts, "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n")
    )
  );
}

/// Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows).
// local
[[nodiscard]] std::string xal_st_t21a_mod_src() {
  return al_cat("(module acct (export UserId make-userid userid-val Port make-port port-val)\n", "  (newtype UserId i64)\n", "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n", "(import acct)\n", "(newtype Buf !i64-vec)\n", "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n", "(newtype Ids i64-vec)\n", "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n", "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n");
}

/// Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation.
// local
[[nodiscard]] std::string xal_st_t21a_kneg_zero() {
  return al_cat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def bad () -> Port (make-port 0))\n");
}

/// Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range.
// local
[[nodiscard]] std::string xal_st_t21a_kneg_unref() {
  return al_cat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n");
}

/// Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
/// always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
// local
[[nodiscard]] std::string xal_st_t21a_kneg_forge_any() {
  return al_cat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(law forge-any (x) (>= (port-val x) 1) t)\n");
}

/// Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`.
// local
[[nodiscard]] std::string xal_st_t21a_kneg_wrap_p() {
  return al_cat("(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(law bad-wrap (x) (wrap-p x) t)\n");
}

/// Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`.
// local
[[nodiscard]] std::string xal_st_t21a_kneg_flag_p() {
  return al_cat("(newtype Flag bool)\n", "(law bad-flag (x) (flag-p x) t)\n");
}

/// Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics.
// local
[[nodiscard]] AlVal xal_st_t21a_extract_negs() {
  const auto port = "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
  return al_list(
    std::vector<AlVal>{
      al_cat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
      "cannot extract contract for forge",
    },
    std::vector<AlVal>{
      al_cat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (use-port x))\n"),
      "untyped function 'forge' calls or references 'use-port'",
    },
    std::vector<AlVal>{
      al_cat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge (x) (use-port x))\n"),
      "untyped function 'forge' calls or references 'use-port'",
    },
    std::vector<AlVal>{"(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"},
    std::vector<AlVal>{"(newtype or i64)\n", "newtype: invalid type name"},
    std::vector<AlVal>{
      "(newtype (Box tuple) (list tuple))\n",
      "newtype: invalid type parameter",
    },
    std::vector<AlVal>{"(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"},
    std::vector<AlVal>{"(newtype Bad !nil)\n", "newtype: invalid base type"},
    std::vector<AlVal>{"(newtype Bad i64 p)\n", "newtype: invalid field name"},
    std::vector<AlVal>{"(newtype Bad i64 _)\n", "newtype: invalid field name"},
    std::vector<AlVal>{
      "(newtype A B) (newtype B A)\n",
      "newtype: cyclic newtype definition",
    },
    std::vector<AlVal>{"(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"},
    std::vector<AlVal>{
      al_cat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
      "cannot extract contract for f",
    },
    std::vector<AlVal>{
      al_cat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
      "cannot extract contract for f",
    },
    std::vector<AlVal>{
      al_cat("(newtype Flag bool)\n", "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
      "cannot extract contract for f",
    }
  );
}

/// Checks every extraction-time negative case, returning `(cons ok count-or-detail)`.
// local
[[nodiscard]] AlVal xal_st_t21a_chk_negs(auto cases, int64_t n) {
  if (al_is_null(cases)) {
    return al_cons(true, n);
  } else {
    const auto c = al_head(cases);
    const auto src = al_at_c<0>(c);
    const auto want = al_at_c<1>(c);
    const auto pr = xal_parse_lisp(src);
    if (al_is_null(al_head(pr))) {
      return al_cons(nullptr, al_cat("parse failed on negative: ", al_tail(pr)));
    } else {
      const auto [ok, msg, _dc, _lc] = xal_translate_program_opts(al_tail(pr), "T21aNeg", nullptr);
      if (al_truthy(ok)) {
        return al_cons(nullptr, al_cat("accepted negative case: ", src));
      } else if (!(al_truthy(xal_str_contains_p(msg, want)))) {
        return al_cons(nullptr, al_cat("wrong diagnostic (", msg, ") expected (", want, ")"));
      } else {
        return xal_st_t21a_chk_negs(al_tail(cases), al_fx_add(n, int64_t{1}));
      }
    }
  }
}

/// Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
/// erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
// local
[[nodiscard]] bool xal_st_t21a_model_ok_p(std::string c1, std::string c2) {
  return ((!(al_truthy(xal_str_contains_p(c1, "sorry")))) &&
    (!(al_truthy(xal_str_contains_p(c2, "sorry")))) &&
    al_truthy(xal_str_contains_p(c1, "structure Userid where\n  val : Int")) &&
    al_truthy(xal_str_contains_p(c1, "structure Port where\n  val : Int")) &&
    al_truthy(xal_str_contains_p(c1, "structure Meters where\n  val : Float")) &&
    al_truthy(xal_str_contains_p(c1, "structure Name where\n  val : List UInt8")) &&
    al_truthy(xal_str_contains_p(c1, "structure Id (a : Type) where\n  val : Int")) &&
    (!(al_truthy(xal_str_contains_p(c1, "__struct_userid")))) &&
    (!(al_truthy(xal_str_contains_p(c1, "__struct_port")))) &&
    (!(al_truthy(xal_str_contains_p(c1, "__struct_meters")))) &&
    (!(al_truthy(xal_str_contains_p(c1, "AVal.rawStruct 0 \"__struct_userid\"")))) &&
    al_truthy(xal_str_contains_p(
      c1,
      "def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil"
    )) &&
    al_truthy(xal_str_contains_p(
      c1,
      "def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil"
    )) &&
    al_truthy(xal_str_contains_p(c1, "theorem rt_uid_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem use_port_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem srv_port_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem ep_ok_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem tag_u_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem eq_uid_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem eq_name_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem uid_p_ok_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem opt_uid_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem mk_opt_uid_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem eq_b_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem opt_port_spec")) &&
    al_truthy(xal_str_contains_p(c1, "theorem uid_p_req_spec")) &&
    al_truthy(xal_str_contains_p(c2, "theorem ok_mod_spec")) &&
    al_truthy(xal_str_contains_p(c2, "theorem ok_mport_spec")) &&
    al_truthy(xal_str_contains_p(c2, "theorem peek_buf_spec")) &&
    al_truthy(xal_str_contains_p(c2, "theorem peek_ids_spec")));
}

/// Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t21a_prep_kneg(std::string key, std::string mod_name, std::string src, std::string tmp_dir, auto use_pre) {
  const auto pr = xal_parse_lisp(src);
  if (al_is_null(al_head(pr))) {
    return al_cons(nullptr, al_cat("T21A ", key, " failed to parse"));
  } else {
    const auto [ok, code, _dc, _lc] = xal_translate_program_opts(al_tail(pr), mod_name, use_pre);
    if (al_is_null(ok)) {
      return al_cons(nullptr, al_cat("T21A ", key, " failed to extract: ", code));
    } else {
      const auto fp = al_cat(tmp_dir, "/", key, ".lean");
      (void)(al_write_file(fp, code));
      return al_cons(true, al_list(key, fp));
    }
  }
}

/// Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t21a_prep_knegs(auto specs, std::string tmp_dir, auto use_pre, auto acc) {
  if (al_is_null(specs)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto sp = al_head(specs);
    const auto r = xal_st_t21a_prep_kneg(
      al_nth(int64_t{0}, sp),
      al_nth(int64_t{1}, sp),
      al_nth(int64_t{2}, sp),
      tmp_dir,
      use_pre
    );
    if (al_is_null(al_head(r))) {
      return r;
    } else {
      return xal_st_t21a_prep_knegs(al_tail(specs), tmp_dir, use_pre, al_cons(al_tail(r), acc));
    }
  }
}

/// Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
/// returning `(cons ok count-or-detail)`.
// local
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_t21a_chk_knegs(auto jobs, auto lean_bin, auto tmp_dir, auto res_map, auto use_pre, int64_t n) {
  if (al_is_null(jobs)) {
    return al_cons(true, n);
  } else {
    const auto j = al_head(jobs);
    const auto e = xal_st_get_lean_res(
      lean_bin,
      tmp_dir,
      res_map,
      al_nth(int64_t{0}, j),
      al_nth(int64_t{1}, j),
      use_pre
    );
    const auto out = al_cat(al_nth(int64_t{1}, e), "\n", al_nth(int64_t{2}, e));
    if ((!(al_nth(int64_t{0}, e) == int64_t{0})) &&
      (al_truthy(xal_str_contains_p(out, "unsolved goals")) ||
        al_truthy(xal_str_contains_p(out, "could not synthesize default value")))) {
      return xal_st_t21a_chk_knegs(
        al_tail(jobs),
        lean_bin,
        tmp_dir,
        res_map,
        use_pre,
        al_fx_add(n, int64_t{1})
      );
    } else {
      return al_cons(nullptr, al_cat(al_nth(int64_t{0}, j), " rc=", al_str(al_nth(int64_t{0}, e)), " out=", out));
    }
  }
}

/// Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t21a(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto nr = xal_st_t21a_chk_negs(xal_st_t21a_extract_negs(), int64_t{0});
  if (al_is_null(al_head(nr))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T21A negative extraction failed: ", al_tail(nr)),
    };
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto p1 = xal_parse_lisp(xal_st_t21a_pos_src());
    const auto p2 = xal_parse_lisp(xal_st_t21a_mod_src());
    if (al_is_null(al_head(p1)) || al_is_null(al_head(p2))) {
      return std::vector<AlVal>{al_sym("done"), nullptr, "T21A positive source failed to parse"};
    } else {
      const auto [ok1, c1, dc1, _lc1] = xal_translate_program_opts(al_tail(p1), "T21aPos", use_pre);
      const auto [ok2, c2, _dc2, _lc2] = xal_translate_program_opts(al_tail(p2), "T21aMod", use_pre);
      if (al_is_null(ok1)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T21A positive failed to extract: ", c1),
        };
      } else if (al_is_null(ok2)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T21A module positive failed to extract: ", c2),
        };
      } else {
        const auto kr = xal_st_t21a_prep_knegs(
          al_cons(al_list("t21a_kneg_zero", "T21aKNegZero", xal_st_t21a_kneg_zero()), al_cons(al_list("t21a_kneg_unref", "T21aKNegUnref", xal_st_t21a_kneg_unref()), al_cons(al_list("t21a_kneg_forge_any", "T21aKNegForgeAny", xal_st_t21a_kneg_forge_any()), al_cons(al_list("t21a_kneg_wrap_p", "T21aKNegWrapP", xal_st_t21a_kneg_wrap_p()), al_cons(al_list("t21a_kneg_flag_p", "T21aKNegFlagP", xal_st_t21a_kneg_flag_p()), xal_st_t24_knegs()))))),
          al_narrow<std::string>(tmp_dir),
          use_pre,
          nullptr
        );
        if (al_is_null(al_head(kr))) {
          return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(kr)};
        } else {
          const auto f1 = al_cat(tmp_dir, "/t21a_pos.lean");
          const auto f2 = al_cat(tmp_dir, "/t21a_mod.lean");
          const auto mok = xal_st_t21a_model_ok_p(c1, c2);
          (void)(al_write_file(f1, c1));
          (void)(al_write_file(f2, c2));
          return std::vector<AlVal>{
            al_sym("run"),
            al_cons(al_list("t21a_pos", f1), al_cons(al_list("t21a_mod", f2), al_tail(kr))),
            std::vector<AlVal>{f1, f2, al_tail(kr), dc1, al_tail(nr), mok},
          };
        }
      }
    }
  }
}

/// Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted).
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t21a(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t21a-newtypes-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t21a-newtypes-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_pos", al_at_c<0>(st), use_pre);
    const auto e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_mod", al_at_c<1>(st), use_pre);
    const auto ok1 = al_and(
      (al_nth(int64_t{0}, e1) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e1), al_nth(int64_t{2}, e1)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, e1), al_nth(int64_t{2}, e1));
          }
        );
      }
    );
    const auto ok2 = al_and(
      (al_nth(int64_t{0}, e2) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e2), al_nth(int64_t{2}, e2)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, e2), al_nth(int64_t{2}, e2));
          }
        );
      }
    );
    const auto kr = xal_st_t21a_chk_knegs(al_at_c<2>(st), lean_bin, tmp_dir, res_map, use_pre, int64_t{0});
    const auto pass = al_and(
      al_at_c<5>(st),
      [&]() -> AlVal {
        return al_and(ok1, [&]() -> AlVal { return al_and(ok2, [&]() -> AlVal { return al_head(kr); }); });
      }
    );
    return xal_st_report(
      "t21a-newtypes-lean4",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 defuns=", al_str(al_at_c<3>(st)), " extract_rej=", al_str(al_at_c<4>(st)), " kernel_refuted=", al_str(al_tail(kr)), "/", al_str(al_tail(kr))); }, [&]() { return al_cat("mok=", (al_truthy(al_at_c<5>(st)) ? "t" : "nil"), " ok1=", (al_truthy(ok1) ? "t" : "nil"), " rc1=", al_str(al_nth(int64_t{0}, e1)), " err1=", al_nth(int64_t{2}, e1), " ok2=", (al_truthy(ok2) ? "t" : "nil"), " rc2=", al_str(al_nth(int64_t{0}, e2)), " err2=", al_nth(int64_t{2}, e2), " kneg=", al_if(al_truthy(al_head(kr)), [&]() { return "ok"; }, [&]() { return al_str(al_tail(kr)); })); })
    );
  }
}

