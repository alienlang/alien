// [Alien pure view (cpp) | 10 fns, 0 structs | 4 effectful]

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

/// Shared Wave-T18D declarations used across positive and negative suites.
// local
[[nodiscard]] std::string xal_st_t18_prelude() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type PrivPort (Port q (<= q 1023)))\n", "(type NE (str s (> (string-length s) 0)))\n", "(type PortList (list Port))\n", "(type Config (record (:host NE) (:port Port) (:timeout :opt Port)))\n", "(type Opn (record (:host str) (:port i64) &open))\n", "(type OpnRef (record (:host NE) (:port Port) (:timeout :opt i64) &open))\n");
}

/// Positive Wave-T18D program: refined list/vec/pvec/map, refined records, and open records.
// local
[[nodiscard]] std::string xal_st_t18_pos_src() {
  return al_cat(xal_st_t18_prelude(), "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def head-port ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 65535))) (car xs))\n", "(def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs)))) (ensures (>= result 1)) (nth i xs))\n", "(def head-or-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 80))\n", "(def tail-ports ((xs (list Port))) -> (list Port) (cdr xs))\n", "(def add-port ((p Port) (xs (list Port))) -> (list Port) (cons p xs))\n", "(def mk-ports () -> (list Port) (list 80 443))\n", "(def empty-ports () -> (list Port) nil)\n", "(def rev-ports ((xs (list Port))) -> (list Port) (reverse xs))\n", "(def cat-ports ((xs (list Port)) (ys (list Port))) -> (list Port) (append xs ys))\n", "(def len-nonnull-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (if (> (len xs) 0) (car xs) 80))\n", "(def call-first-port () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))\n", "(def priv-head ((xs (list PrivPort))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 1023))) (car xs))\n", "(def ne-head-len ((xs (list NE))) -> i64 (requires (not (null xs))) (ensures (>= result 1)) (string-length (car xs)))\n", "(def alias-first-port ((xs PortList)) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def vec-get-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 1)) (vec-ref v i))\n", "(def vec-at-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len v)))) (ensures (>= result 1)) (at v i))\n", "(def vec-getor-port ((v (vec Port)) (i i64)) -> i64 (ensures (>= result 1)) (vec-get-or v i 80))\n", "(def vec-set-port ((v (vec Port)) (i i64) (p Port)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (vec-set v i p))\n", "(def vec-put-lit ((v (vec Port)) (i i64)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (put v i 443))\n", "(def mk-vec-ports () -> (vec Port) (vec 80 443))\n", "(def vec-if-head ((v (vec Port))) -> i64 (ensures (>= result 1)) (if (> (vec-len v) 0) (vec-ref v 0) 80))\n", "(def vec-set-from-list ((v (vec Port)) (xs (list Port))) -> (vec Port) (requires (and (> (vec-len v) 0) (not (null xs)))) (vec-set v 0 (car xs)))\n", "(def id-pvec ((pv (pvec Port))) -> (pvec Port) pv)\n", "(def call-pvec ((pv (pvec Port))) -> (pvec Port) (id-pvec pv))\n", "(def map-get-port ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def map-if-get ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (has m k) (get m k) 80))\n", "(def map-getor-port ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 80))\n", "(def map-put-port ((m (map str Port)) (k str) (p Port)) -> (map str Port) (put m k p))\n", "(def map-del-port ((m (map str Port)) (k str)) -> (map str Port) (del m k))\n", "(def mk-map-ports () -> (map str Port) (map \"http\" 80 \"https\" 443))\n", "(def empty-map-ports () -> (map str Port) (make-map))\n", "(def sym-map-get ((m (map sym Port)) (k sym)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def cfg-port ((c Config)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (get c ':port))\n", "(def cfg-host-len ((c Config)) -> i64 (ensures (>= result 1)) (string-length (get c ':host)))\n", "(def cfg-tmo-if ((c Config)) -> i64 (ensures (>= result 1)) (if (has c ':timeout) (get c ':timeout) 80))\n", "(def cfg-tmo-getor ((c Config)) -> i64 (ensures (>= result 1)) (get-or c ':timeout 80))\n", "(def cfg-mk () -> Config (map ':host \"localhost\" ':port 80))\n", "(def cfg-call-ok () -> i64 (ensures (>= result 1)) (cfg-port (map ':host \"h\" ':port 80)))\n", "(def cfg-put-ok ((c Config)) -> Config (put c ':port 443))\n", "(def cfg-put-var ((c Config) (p Port)) -> Config (put c ':port p))\n", "(def cfg-del-tmo ((c Config)) -> Config (del c ':timeout))\n", "(def cfg-roundtrip ((c Config)) -> i64 (ensures (= result 443)) (cfg-port (cfg-put-ok c)))\n", "(def opn-get-port ((o Opn)) -> i64 (get o ':port))\n", "(def opn-getor-port ((o Opn)) -> i64 (get-or o ':port 80))\n", "(def opn-has-host ((o Opn)) -> bool (ensures (eq result t)) (has o ':host))\n", "(def opn-put-port ((o Opn)) -> Opn (put o ':port 443))\n", "(def opn-put-keeps-host ((o Opn)) -> str (ensures (equal result (get o ':host))) (get (put o ':port 443) ':host))\n", "(def opn-extra-lit () -> Opn (map ':host \"h\" ':port 80 ':extra 99))\n", "(def opnref-port ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port))\n", "(def opnref-put-ok ((o OpnRef)) -> OpnRef (put o ':port 443))\n", "(def opnref-opt-getor ((o OpnRef)) -> i64 (get-or o ':timeout 5000))\n", "(def opnref-extra-lit () -> OpnRef (map ':host \"h\" ':port 80 ':extra 99))\n");
}

/// Appended positive theorems verifying open-record extra-key preservation and `aAllPvec` semantics.
// local
[[nodiscard]] std::string xal_st_t18_extra_pos_thms(std::string opn_pred) {
  return al_cat("theorem t18_open_put_preserves_extra (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapGet (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapGet o (AVal.sym \":extra\") := by\n", "  grind [", opn_pred, ", aMapGet_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra\n", "theorem t18_open_put_preserves_extra_has (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapHasB (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapHasB o (AVal.sym \":extra\") := by\n", "  grind [", opn_pred, ", aMapHasB_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra_has\n", "theorem t18_pvec_ok : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 80 :: List.replicate 31 AVal.nil)]) = true := by decide\n", "#print axioms t18_pvec_ok\n", "theorem t18_pvec_bad_false : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = false := by decide\n", "#print axioms t18_pvec_bad_false\n");
}

/// Direct Lean theorems appended to the extracted file that the Lean 4.36.0 kernel MUST refute.
// local
[[nodiscard]] std::vector<std::string> xal_st_t18_direct_negs(std::string opn_pred) {
  return std::vector<std::string>{
    al_cat("theorem t18_neg_open_extra_absent (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapHasB o (AVal.sym \":extra\") = false := by\n", "  grind [", opn_pred, "]\n"),
    al_cat("theorem t18_neg_pvec_zero : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = true := by decide\n"),
  };
}

/// Wave-T18D programs that MUST fail closed at extraction (unmodelled shapes & forgery paths).
// local
[[nodiscard]] std::vector<std::string> xal_st_t18_extract_negs() {
  const auto pre = xal_st_t18_prelude();
  return std::vector<std::string>{
    al_cat(pre, "(def f ((xs (list (list Port)))) -> i64 0)"),
    al_cat(pre, "(def f ((xs (vec (list Port)))) -> i64 0)"),
    al_cat(pre, "(def f ((xs (list (vec Port)))) -> i64 0)"),
    al_cat(pre, "(def f ((m (map str (list Port)))) -> i64 0)"),
    al_cat(pre, "(def f ((pv (pvec (vec Port)))) -> i64 0)"),
    al_cat(pre, "(def f ((m (map Port i64))) -> i64 0)"),
    al_cat(pre, "(def f ((xs (list (i64 p (> p 0))))) -> i64 0)"),
    al_cat(pre, "(struct S (xs (list Port))) (def f ((s S)) -> i64 0)"),
    al_cat(pre, "(data D (Mk (v (vec Port)))) (def f ((d D)) -> i64 0)"),
    al_cat(pre, "(def f ((c (record (:a (list Port))))) -> i64 0)"),
    al_cat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
    al_cat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (nth 0 xs))"),
    al_cat(pre, "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
    al_cat(pre, "(def f ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
    al_cat(pre, "(def f ((o Opn)) -> any (map-keys o))"),
    al_cat(pre, "(def f ((o Opn) (k sym)) -> any (get o k))"),
    al_cat(pre, "(def f ((o Opn)) -> any (get o ':undeclared))"),
    al_cat(pre, "(def f ((o Opn)) -> any (get-or o ':undeclared 0))"),
    al_cat(pre, "(def f ((o Opn)) -> bool (has o ':undeclared))"),
    al_cat(pre, "(def f ((o Opn)) -> Opn (put o ':undeclared 1))"),
    al_cat(pre, "(def f ((o Opn)) -> i64 (len o))"),
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (use-cfg (map ':host \"h\" ':port 0))"),
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 !io (use-cfg (map ':host \"h\" ':port 0)))"),
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def- unt (x) (use-cfg x))"),
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (law bad-l (x) (use-cfg x) 1)"),
    al_cat(pre, "(def bad ((x any)) -> i64 (let (((c Config) x)) (get c ':port)))"),
    al_cat(pre, "(def bad ((c Config)) -> any (get c ':port))"),
    al_cat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (first-p (list 0))"),
    al_cat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 !io (first-p (list 0)))"),
    al_cat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def- unt (xs) (first-p xs))"),
    al_cat(pre, "(def v-id ((v (vec Port))) -> (vec Port) v) (def- tamper (v) (vec-set v 0 0))"),
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (list AnyInt) (list (Box-v b)))",
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (vec AnyInt) (vec (Box-v b)))",
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (map str AnyInt) (map \"k\" (Box-v b)))",
    "(type AnyStr (str s (>= (string-length s) 0))) (struct (Box a) (v a)) (def mk ((b (Box str))) -> (list AnyStr) (list (Box-v b)))",
    "(def f ((a i64-vec) (b i64-vec) (i i64)) -> i64 (if (and (>= i 0) (= (length a) (length b)) (< i (i64-vec-len a))) (i64-vec-ref b i) 0))",
    al_cat(pre, "(def mk () -> (? Config) (map ':host \"h\" ':port 0))"),
    al_cat(pre, "(def mk ((xs (list Config))) -> i64 0)"),
    al_cat(pre, "(def mk ((xs (vec Config))) -> i64 0)"),
    al_cat(pre, "(def mk ((m (map str Config))) -> i64 0)"),
    al_cat(pre, "(def mk () -> (or i64 Config) 0)"),
    al_cat(pre, "(struct WrapC (c Config)) (def f ((w WrapC)) -> i64 0)"),
    al_cat(pre, "(def bad-oob ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v 99 80))) 80))"),
    al_cat(pre, "(def bad-oob-neg ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v (- 0 99) 80))) 80))"),
    al_cat(pre, "(def bad-put-oob ((v (vec Port)) (i i64)) -> (vec Port) (put v i 80))"),
    "(type BigFx (int x (fx> x 0))) (def f ((xs (list BigFx))) -> int (requires (not (null xs))) (ensures (> result 0)) (car xs))",
    "(type BigSum (i64 x (fx> (+ x x) 0))) (def f ((xs (list BigSum))) -> i64 (requires (not (null xs))) (ensures (> result 0)) (car xs))",
    "(type BigFx (int x (fx> x 0))) (type RecFx (record (:x BigFx))) (def f ((r RecFx)) -> int (get r ':x))",
    "(def f ((x __xal_t18_ctr)) -> i64 0)",
  };
}

/// Wave-T18D programs that MUST extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
[[nodiscard]] std::vector<std::string> xal_st_t18_kernel_negs() {
  const auto pre = xal_st_t18_prelude();
  return std::vector<std::string>{
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
    al_cat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"\" ':port 80)))"),
    al_cat(pre, "(def bad-ret ((c Config)) -> Config (put c ':port 0))"),
    al_cat(pre, "(def bad-hi ((c Config)) -> Config (put c ':port 70000))"),
    al_cat(pre, "(def bad-tmo ((c Config)) -> Config (put c ':timeout 0))"),
    al_cat(pre, "(def bad-over ((c Config)) -> i64 (ensures (>= result 2)) (get c ':port))"),
    al_cat(pre, "(def bad-drop ((c Config)) -> i64 (ensures (>= result 1)) (let ((c2 (put c ':port 0))) (get c2 ':port)))"),
    al_cat(pre, "(def use-opn ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port)) (def bad () -> i64 (use-opn (map ':host \"h\" ':port 0 ':extra 1)))"),
    al_cat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 (first-p (list 80 0)))"),
    al_cat(pre, "(def bad () -> (list Port) (list 0))"),
    al_cat(pre, "(def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"),
    al_cat(pre, "(def bad ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (>= result 2)) (car xs))"),
    al_cat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
    al_cat(pre, "(def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (let ((v2 (vec-set v 0 0))) 1))"),
    al_cat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (put v 0 0))"),
    al_cat(pre, "(def bad () -> (vec Port) (vec 80 0))"),
    al_cat(pre, "(def bad ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 2)) (vec-ref v i))"),
    al_cat(pre, "(def bad ((m (map str Port))) -> (map str Port) (put m \"a\" 0))"),
    al_cat(pre, "(def bad ((m (map str Port))) -> i64 (let ((m2 (put m \"a\" 0))) 1))"),
    al_cat(pre, "(def bad () -> (map str Port) (map \"a\" 0))"),
    al_cat(pre, "(def bad ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 2)) (get m k))"),
  };
}

/// Writes direct Lean negative theorems appended to `code`, returning `(cons jobs keys)`.
// local
// effects: !fs
[[nodiscard]] AlVal xal_st_t18_write_direct_negs(auto negs, std::string code, std::string tmp_dir, int64_t i, auto jobs, auto keys) {
  if (al_is_null(negs)) {
    return al_cons(al_reverse(jobs), al_reverse(keys));
  } else {
    const auto key = al_cat("t18_dneg_", al_str(i));
    const auto p = al_cat(tmp_dir, "/", key, ".lean");
    (void)(al_write_file(p, xal_st_t15_insert(code, "T18Test", al_head(negs))));
    return xal_st_t18_write_direct_negs(
      al_tail(negs),
      code,
      tmp_dir,
      al_fx_add(i, int64_t{1}),
      al_cons(al_list(key, p), jobs),
      al_cons(al_cons(key, p), keys)
    );
  }
}

/// Checks that every direct Lean negative file fails with a genuine proof refutation.
// local
// effects: !exec
[[nodiscard]] AlVal xal_st_t18_dnegs_refuted_p(auto lean_bin, auto tmp_dir, auto res_map, auto keys, auto use_pre) {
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
    const auto out = al_cat(al_nth(int64_t{1}, ex), "\n", al_nth(int64_t{2}, ex));
    return al_and(
      (!(al_nth(int64_t{0}, ex) == int64_t{0})),
      [&]() -> AlVal {
        return al_and(
          al_or(
            xal_st_err_kinds_ok(out),
            [&]() -> AlVal {
              return xal_str_contains_p(out, "`grind` failed");
            }
          ),
          [&]() -> AlVal {
            return xal_st_t18_dnegs_refuted_p(lean_bin, tmp_dir, res_map, al_tail(keys), use_pre);
          }
        );
      }
    );
  }
}

/// Prepares the Wave-T18D suite: positive theorems, extraction-time rejections, and kernel negatives.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t18(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto negs = xal_st_t18_extract_negs();
  const auto all_rej = xal_st_all_rejected_p(negs);
  const auto pres = xal_parse_lisp(xal_st_t18_pos_src());
  if (al_is_null(all_rej)) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      "T18 negative extraction case was not rejected",
    };
  } else if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{al_sym("done"), nullptr, al_tail(pres)};
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto [ok, lean_code, dcnt, _lcnt] = xal_translate_program_opts(al_tail(pres), "T18Test", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        al_cat("T18 positive suite failed to extract: ", lean_code),
      };
    } else {
      const auto forms = al_tail(pres);
      const auto opn_pred = xal_st_t15_pred_name("opn", nullptr, forms);
      const auto p = al_cat(tmp_dir, "/t18_refine.lean");
      const auto full = xal_st_t15_insert(lean_code, "T18Test", xal_st_t18_extra_pos_thms(opn_pred));
      const auto thms = xal_st_count_occ(full, "\ntheorem ", int64_t{0}, int64_t{0});
      const auto has_model = al_and(
        xal_str_contains_p(lean_code, "theorem first_port_spec"),
        [&]() -> AlVal {
          return al_and(
            xal_str_contains_p(lean_code, "theorem cfg_port_spec"),
            [&]() -> AlVal {
              return al_and(
                xal_str_contains_p(lean_code, "theorem opn_put_keeps_host_spec"),
                [&]() -> AlVal {
                  return al_and(
                    xal_str_contains_p(lean_code, "aAllList"),
                    [&]() -> AlVal {
                      return al_and(
                        xal_str_contains_p(lean_code, "aAllVec"),
                        [&]() -> AlVal {
                          return al_and(
                            xal_str_contains_p(lean_code, "aAllPvec"),
                            [&]() -> AlVal {
                              return al_and(
                                xal_str_contains_p(lean_code, "aAllMapVals"),
                                [&]() -> AlVal {
                                  return al_and(
                                    xal_str_contains_p(lean_code, "aVecSetChecked"),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xal_str_contains_p(lean_code, "aMapPutChecked"),
                                        [&]() -> AlVal {
                                          return (!(al_truthy(xal_str_contains_p(full, "sorry"))));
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
      const auto kn = [&]() -> AlVal {
        (void)(al_write_file(p, full));
        return xal_st_prep_neg_batches(
          xal_st_t18_kernel_negs(),
          tmp_dir,
          "T18Neg",
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      const auto dn = xal_st_t18_write_direct_negs(
        xal_st_t18_direct_negs(opn_pred),
        lean_code,
        al_narrow<std::string>(tmp_dir),
        int64_t{0},
        nullptr,
        nullptr
      );
      return std::vector<AlVal>{
        al_sym("run"),
        al_cons(al_list("t18_refine", p), xal_append_fast(al_head(kn), al_head(dn))),
        std::vector<AlVal>{
          p,
          dcnt,
          xal_proper_list_len(negs),
          has_model,
          thms,
          al_tail(kn),
          al_tail(dn),
        },
      };
    }
  }
}

/// Checks the live Lean 4.36.0 results for the Wave-T18D suite.
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t18(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  const auto name = "t18-refcontainers-records-lean4";
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip(name);
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report(name, al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18_refine", al_at_c<0>(st), use_pre);
    const auto rc = al_nth(int64_t{0}, ex);
    const auto out = al_nth(int64_t{1}, ex);
    const auto err = al_nth(int64_t{2}, ex);
    const auto no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
    const auto no_warn = xal_st_no_warn_p(out, err);
    const auto kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<5>(st), use_pre);
    const auto dir_ok = xal_st_t18_dnegs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<6>(st), use_pre);
    const auto pass = al_and(
      (rc == int64_t{0}),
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
                    return al_and(kern_ok, [&]() -> AlVal { return dir_ok; });
                  }
                );
              }
            );
          }
        );
      }
    );
    return xal_st_report(
      name,
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 theorems=", al_str(al_at_c<4>(st)), " defuns=", al_str(al_at_c<1>(st)), " rejected=", al_str(al_at_c<2>(st)), " kernel_refuted=", al_str(al_fx_add(xal_proper_list_len(xal_st_t18_kernel_negs()), xal_proper_list_len(al_at_c<6>(st))))); }, [&]() { return al_cat("rc=", al_str(rc), " warn_ok=", (al_truthy(no_warn) ? "t" : "nil"), " has_model=", (al_truthy(al_at_c<3>(st)) ? "t" : "nil"), " kern_ok=", (al_truthy(kern_ok) ? "t" : "nil"), " dir_ok=", (al_truthy(dir_ok) ? "t" : "nil"), " err=", err, " out=", out); })
    );
  }
}

