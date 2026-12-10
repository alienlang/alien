// [Alien pure view (cpp) | 9 fns, 0 structs | 2 effectful]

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

/// Positive Pillar C program exercising linear lengths and all six builtins across modelled families.
// local
[[nodiscard]] std::string xal_st_t21c_pos_src() {
  return al_cat("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def join-lit () -> (i64-vec 9)\n", "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n", "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n", "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n", "  (vec-append a b))\n", "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n", "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n", "  (vec-append a b))\n", "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v x))\n", "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v 9223372036854775807))\n", "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n", "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n", "  (vec-push v x))\n", "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n", "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n", "  (vec-push v x))\n", "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n", "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n", "  (vec-push v x))\n", "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n", "  (requires (< (f32-vec-len v) 134217724))\n", "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n", "  (vec-push v x))\n", "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n", "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n", "  (ensures (= result (- hi lo)))\n", "  (i64-vec-len (vec-sub v lo hi)))\n", "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result k))\n", "  (i64-vec-len (vec-take v k)))\n", "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result (- (i64-vec-len v) k)))\n", "  (i64-vec-len (vec-drop v k)))\n", "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n", "  (vec-tail v))\n", "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-tail (vec-push v x)))\n", "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n", "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n", "  (vec-append (vec-take v k) (vec-drop v k)))\n", "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n", "  (vec-tail a))\n", "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n", "  (requires (< (i64-vec-len a) 33554432))\n", "  (vec-push a 0))\n", "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n", "  (ensures (= result (* 2 (i64-vec-len a))))\n", "  (i64-vec-len b))\n", "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n", "  (ensures (= result 5))\n", "  (i64-vec-len a))\n", "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n", "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n", "  (let ((j (vec-push (vec-append a b) x)))\n", "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n");
}

/// Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches).
// local
[[nodiscard]] std::vector<std::pair<std::string, std::string>> xal_st_t21c_extract_negs() {
  return std::vector<std::pair<std::string, std::string>>{
    al_cons("(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
    al_cons("(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "float-lane anchor"),
    al_cons("(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
    al_cons("(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
    al_cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
    al_cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
    al_cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
    al_cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
    al_cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
    al_cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
    al_cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
    al_cons("(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))", "malformed or duplicate let bindings"),
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "family mismatch"),
    al_cons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch"),
  };
}

/// Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring).
// local
[[nodiscard]] std::vector<std::pair<std::string, std::string>> xal_st_t21c_kernel_negs() {
  return std::vector<std::pair<std::string, std::string>>{
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "aVecAppendChecked 33554432"),
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "aVecAppendChecked 33554432"),
    al_cons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "aVecPushChecked 33554432"),
    al_cons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
    al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
    al_cons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "aVecPushIntChecked 134217724 (-2147483648) 2147483647"),
    al_cons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "aVecPushIntChecked 268435456 0 255"),
    al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))", "aVecSubChecked"),
    al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "aVecTakeChecked"),
    al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "aVecDropChecked"),
    al_cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
    al_cons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "theorem bad_spec"),
  };
}

/// Verify every extraction-time negative fails with its intended diagnostic substring.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_st_t21c_chk_negs(std::vector<std::pair<std::string, std::string>> cases, int64_t n) {
  if (al_list_empty(cases)) {
    return std::pair<bool, AlVal>{true, n};
  } else {
    const auto c = al_head(cases);
    const auto pr = xal_parse_lisp(al_head(c));
    if (al_is_null(al_head(pr))) {
      return std::pair<bool, AlVal>{nullptr, al_cat("parse failed unexpectedly: ", al_head(c))};
    } else {
      const auto [ok, msg, _dc, _lc] = xal_translate_program_opts(al_tail(pr), "T21cNeg", nullptr);
      if (al_truthy(ok)) {
        return std::pair<bool, AlVal>{nullptr, al_cat("unexpectedly extracted: ", al_head(c))};
      } else if (!(al_truthy(xal_str_contains_p(msg, al_tail(c))))) {
        return std::pair<bool, AlVal>{nullptr, al_cat("wrong diagnostic '", msg, "' (expected '", al_tail(c), "') in: ", al_head(c))};
      } else {
        return xal_st_t21c_chk_negs(al_tail(cases), al_fx_add(n, int64_t{1}));
      }
    }
  }
}

/// Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation.
// local
[[nodiscard]] std::pair<bool, AlVal> xal_st_t21c_chk_knegs(std::vector<std::pair<std::string, std::string>> cases, bool use_pre, int64_t n) {
  if (al_list_empty(cases)) {
    return std::pair<bool, AlVal>{true, n};
  } else {
    const auto c = al_head(cases);
    const auto pr = xal_parse_lisp(al_head(c));
    if (al_is_null(al_head(pr))) {
      return std::pair<bool, AlVal>{nullptr, al_cat("kneg parse failed: ", al_head(c))};
    } else {
      const auto [ok, code, _dc, _lc] = xal_translate_program_opts(al_tail(pr), "T21cKNeg", use_pre);
      if (al_is_null(ok)) {
        return std::pair<bool, AlVal>{nullptr, al_cat("kneg failed to extract: ", code, " in: ", al_head(c))};
      } else if (al_truthy(xal_str_contains_p(code, "sorry"))) {
        return std::pair<bool, AlVal>{nullptr, al_cat("kneg emitted sorry in: ", al_head(c))};
      } else if (!(al_truthy(xal_str_contains_p(code, al_tail(c))))) {
        return std::pair<bool, AlVal>{nullptr, al_cat("kneg missing intended obligation '", al_tail(c), "' in: ", al_head(c))};
      } else {
        return xal_st_t21c_chk_knegs(al_tail(cases), use_pre, al_fx_add(n, int64_t{1}));
      }
    }
  }
}

/// Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry.
// local
[[nodiscard]] bool xal_st_t21c_pos_model_ok_p(std::string code) {
  return ((!(al_truthy(xal_str_contains_p(code, "sorry")))) &&
    al_truthy(xal_str_contains_p(code, "theorem join_i64_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem join_i32_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem join_u8_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem join_vec_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_i64_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_i64_max_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_i64_int_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_i32_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_u8_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_f32_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem slice_v_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem take_v_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem drop_v_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem my_tail_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem push_tail_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem split_join_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem drop1_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem grow1_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem dbl_spec")) &&
    al_truthy(xal_str_contains_p(code, "theorem c5_spec")) &&
    al_truthy(xal_str_contains_p(code, "aVecAppendChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecPushChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecPushIntChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecSubChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecTakeChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecDropChecked")) &&
    al_truthy(xal_str_contains_p(code, "aVecTailChecked")));
}

/// Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching.
// local
[[nodiscard]] std::vector<std::string> xal_st_t21c_kneg_srcs(std::vector<std::pair<std::string, std::string>> cases, std::vector<std::string> acc) {
  if (al_list_empty(cases)) {
    return al_reverse(acc);
  } else {
    return xal_st_t21c_kneg_srcs(al_tail(cases), al_cons(al_head(al_head(cases)), acc));
  }
}

/// Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t21c(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto nr = xal_st_t21c_chk_negs(xal_st_t21c_extract_negs(), int64_t{0});
  const auto kn = xal_st_t21c_kernel_negs();
  const auto kr = al_if(al_truthy(al_head(nr)), [&]() { return xal_st_t21c_chk_knegs(kn, al_truthy(use_pre), int64_t{0}); }, [&]() { return al_cons(true, int64_t{0}); });
  const auto pr = al_if((al_truthy(al_head(nr)) && al_truthy(al_head(kr))), [&]() { return xal_parse_lisp(xal_st_t21c_pos_src()); }, [&]() { return al_cons(nullptr, ""); });
  if (al_is_null(al_head(nr))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T21C negative extraction failed: ", al_tail(nr)),
    };
  } else if (al_is_null(al_head(kr))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T21C kernel-neg extraction failed: ", al_tail(kr)),
    };
  } else if (al_is_null(al_head(pr))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T21C positive parse failed: ", al_tail(pr)),
    };
  } else {
    const auto [ok, code, dc, _lc] = xal_translate_program_opts(al_tail(pr), "T21cTest", use_pre);
    if (al_is_null(ok)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        al_cat("T21C positive extraction failed: ", code),
      };
    } else if (!xal_st_t21c_pos_model_ok_p(code)) {
      return std::vector<AlVal>{
        al_sym("done"),
        nullptr,
        "T21C positive extraction missing expected theorem or checked op (or emitted sorry)",
      };
    } else if (al_is_null(lean_bin)) {
      return std::vector<AlVal>{al_sym("skip")};
    } else {
      const auto p = al_cat(tmp_dir, "/t21c_pos.lean");
      const auto thms = xal_st_count_occ(code, "\ntheorem ", int64_t{0}, int64_t{0});
      const auto nb = [&]() -> AlVal {
        (void)(al_write_file(p, code));
        return xal_st_prep_neg_batches(
          xal_st_t21c_kneg_srcs(kn, {}),
          tmp_dir,
          "T21cNeg",
          int64_t{0},
          nullptr,
          nullptr
        );
      }();
      return std::vector<AlVal>{
        al_sym("run"),
        al_cons(al_list("t21c_pos", p), al_head(nb)),
        std::vector<AlVal>{p, dc, thms, al_tail(nr), al_tail(kr), al_tail(nb)},
      };
    }
  }
}

/// Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted).
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t21c(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t21c-linear-vecn-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t21c-linear-vecn-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21c_pos", al_at_c<0>(st), use_pre);
    const auto ok_pos = al_and(
      (al_nth(int64_t{0}, ex) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, ex), al_nth(int64_t{2}, ex)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, ex), al_nth(int64_t{2}, ex));
          }
        );
      }
    );
    const auto ok_neg = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at_c<5>(st), use_pre);
    const auto ok = al_and(ok_pos, [&]() -> AlVal { return ok_neg; });
    return xal_st_report(
      "t21c-linear-vecn-lean4",
      ok,
      al_if(al_truthy(ok), [&]() { return al_cat("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=", al_str(al_at_c<1>(st)), " theorems=", al_str(al_at_c<2>(st)), " extract_rejected=", al_str(al_at_c<3>(st)), "/", al_str(al_at_c<3>(st)), " kernel_refuted=", al_str(al_at_c<4>(st)), "/", al_str(al_at_c<4>(st))); }, [&]() { return al_cat("exit=", al_str(al_nth(int64_t{0}, ex)), " ok_pos=", al_str(ok_pos), " ok_neg=", al_str(ok_neg), " out=", al_nth(int64_t{1}, ex), " err=", al_nth(int64_t{2}, ex)); })
    );
  }
}

