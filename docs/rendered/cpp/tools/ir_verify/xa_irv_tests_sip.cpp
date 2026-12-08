// [Alien pure view (cpp) | 18 fns, 0 structs | 4 effectful]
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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }

[[nodiscard]] std::vector<AlVal> xav_sip_test_dead_dump();
[[nodiscard]] std::vector<AlVal> xav_a64_r159_recv(std::vector<AlVal> pre, std::vector<AlVal> lanes);

/// Two verified user functions with distinct tables, including a two-slot table with distinct local targets.
// local
[[nodiscard]] std::vector<AlVal> xav_sip_test_dump() {
  return sexp(
    al_sym("xa-air-mir-dump"),
    "binding-test",
    nullptr,
    nullptr,
    sexp(
      sexp(
        "xfn_sip_entry",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_entry"),
          sexp(int64_t{18}, int64_t{5}),
          sexp(int64_t{1}, int64_t{5}, int64_t{4}),
          sexp(int64_t{20}, int64_t{0}),
          sexp(int64_t{9}, "xfn_sip_leaf"),
          sexp(int64_t{4}, int64_t{1}, int64_t{0}),
          sexp(int64_t{15}, int64_t{10}, "xjtbl_sip"),
          sexp(int64_t{44}, int64_t{11}, int64_t{10}, int64_t{1}),
          sexp(int64_t{60}, int64_t{11}),
          sexp(int64_t{0}, "xjta_sip"),
          sexp(int64_t{4}, int64_t{0}, int64_t{7}),
          sexp(int64_t{7}, int64_t{50}),
          sexp(int64_t{0}, "xjtd_sip"),
          sexp(int64_t{4}, int64_t{0}, int64_t{15}),
          sexp(int64_t{0}, int64_t{50}),
          sexp(int64_t{1}, int64_t{4}, int64_t{5}),
          sexp(int64_t{19}, int64_t{5}),
          sexp(int64_t{21})
        ),
        sexp(sexp("xjtbl_sip", "xjta_sip", "xjtd_sip"))
      ),
      sexp(
        "xfn_sip_leaf",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_leaf"),
          sexp(int64_t{4}, int64_t{1}, int64_t{0}),
          sexp(int64_t{15}, int64_t{10}, "xjtbl_sip_leaf"),
          sexp(int64_t{44}, int64_t{11}, int64_t{10}, int64_t{1}),
          sexp(int64_t{60}, int64_t{11}),
          sexp(int64_t{0}, "xjta_sip_leaf"),
          sexp(int64_t{4}, int64_t{0}, int64_t{7}),
          sexp(int64_t{21})
        ),
        sexp(sexp("xjtbl_sip_leaf", "xjta_sip_leaf"))
      )
    )
  );
}

/// Change one byte without changing layout, to distinguish content failures from parse failures.
// local
[[nodiscard]] std::string xav_sip_test_flip(std::string s, int64_t i) {
  return al_cat(al_sub(s, int64_t{0}, i), al_bytes_byte((al_at(s, i) ^ int64_t{1})), al_sub(s, al_fx_add(i, int64_t{1}), al_len(s)));
}

/// Exercise exact binding even when all files still have valid PT_LOAD headers.
// local
// effects: (!fs !exec)
[[nodiscard]] std::string xav_sip_test_binding(std::string elf, auto dump, std::string comp, std::string td) {
  const auto text = xav_elf_bind_form(xav_sip_test_flip(elf, int64_t{192}), dump, comp, td);
  const auto data = xav_elf_bind_form(
    xav_sip_test_flip(elf, al_fx_sub(al_len(elf), int64_t{8})),
    dump,
    comp,
    td
  );
  const auto dead = xav_elf_bind_form(elf, xav_sip_test_dead_dump(), comp, td);
  const auto first_table = xav_elf_bind_form(
    xav_sip_test_flip(elf, al_fx_sub(al_len(elf), int64_t{24})),
    dump,
    comp,
    td
  );
  if (!(al_equal(text, "ELF text differs from re-encoded MIR"))) {
    return al_cat("text mutation: ", text);
  } else if (!(al_equal(data, "ELF jump-table data differs from the MIR manifest"))) {
    return al_cat("second table mutation: ", data);
  } else if (!(al_equal(first_table, "ELF jump-table data differs from the MIR manifest"))) {
    return al_cat("first table mutation: ", first_table);
  } else if (al_string_find(dead, "unreachable instruction", int64_t{0}) < int64_t{0}) {
    return al_cat("unreachable gadget block: ", dead);
  } else if (al_equal(xav_elf_bind_bytes(xav_sip_test_flip(elf, int64_t{128}), elf), "")) {
    return "accepted a modified PT_LOAD offset";
  } else if (al_equal(xav_elf_bind_bytes(al_cat(elf, "extra"), elf), "")) {
    return "accepted trailing file bytes";
  } else if (al_equal(xav_elf_bind_bytes(xav_sip_test_flip(elf, int64_t{176}), elf), "")) {
    return "accepted modified padding";
  } else {
    return xav_elf_bind_form(elf, dump, comp, td);
  }
}

/// The caller relies on the callee's checked return ABI. A local frame address must not reach its rax.
// local
[[nodiscard]] std::vector<AlVal> xav_sip_test_return_dump() {
  return sexp(
    al_sym("xa-air-mir-dump"),
    "return-test",
    nullptr,
    nullptr,
    sexp(
      sexp(
        "xfn_sip_caller",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_caller"),
          sexp(int64_t{18}, int64_t{5}),
          sexp(int64_t{1}, int64_t{5}, int64_t{4}),
          sexp(int64_t{20}, int64_t{0}),
          sexp(int64_t{9}, "xfn_sip_bad_result"),
          sexp(int64_t{1}, int64_t{4}, int64_t{5}),
          sexp(int64_t{19}, int64_t{5}),
          sexp(int64_t{21})
        ),
        nullptr
      ),
      sexp(
        "xfn_sip_bad_result",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_bad_result"),
          sexp(int64_t{18}, int64_t{5}),
          sexp(int64_t{1}, int64_t{5}, int64_t{4}),
          sexp(int64_t{20}, int64_t{0}),
          sexp(int64_t{14}, int64_t{0}, int64_t{5}, int64_t{-8}),
          sexp(int64_t{1}, int64_t{4}, int64_t{5}),
          sexp(int64_t{19}, int64_t{5}),
          sexp(int64_t{21})
        ),
        nullptr
      )
    )
  );
}

/// An unrestricted user argument cannot serve as the count of a staged runtime frame window.
// local
[[nodiscard]] std::vector<AlVal> xav_sip_test_count_dump(bool bounded) {
  const auto body = al_append(al_append(sexp(
    sexp(int64_t{0}, "xfn_sip_count"),
    sexp(int64_t{18}, int64_t{5}),
    sexp(int64_t{1}, int64_t{5}, int64_t{4}),
    sexp(int64_t{20}, int64_t{1}),
    sexp(int64_t{12}, int64_t{4}, int64_t{8}),
    sexp(int64_t{142}, int64_t{5}, int64_t{-16}, int64_t{7})
  ), al_if(bounded, [&]() { return sexp(sexp(int64_t{31}, int64_t{7}, int64_t{1})); }, [&]() { return nullptr; })), sexp(
    sexp(int64_t{14}, int64_t{6}, int64_t{5}, int64_t{-16}),
    sexp(int64_t{9}, "rt_b_vec"),
    sexp(int64_t{1}, int64_t{4}, int64_t{5}),
    sexp(int64_t{19}, int64_t{5}),
    sexp(int64_t{21})
  ));
  return std::vector<AlVal>{
    al_sym("xa-air-mir-dump"),
    "count-test",
    nullptr,
    nullptr,
    al_list(
      sexp(
        "xfn_sip_forward_count",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_forward_count"),
          sexp(int64_t{18}, int64_t{5}),
          sexp(int64_t{1}, int64_t{5}, int64_t{4}),
          sexp(int64_t{20}, int64_t{0}),
          sexp(int64_t{9}, "xfn_sip_count"),
          sexp(int64_t{1}, int64_t{4}, int64_t{5}),
          sexp(int64_t{19}, int64_t{5}),
          sexp(int64_t{21})
        ),
        nullptr
      ),
      al_list("xfn_sip_count", int64_t{1}, int64_t{0}, true, body, nullptr)
    ),
  };
}

/// A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound.
// local
[[nodiscard]] std::vector<AlVal> xav_sip_test_dead_dump() {
  return sexp(
    al_sym("xa-air-mir-dump"),
    "dead-test",
    nullptr,
    nullptr,
    sexp(
      sexp(
        "xfn_sip_dead",
        int64_t{0},
        int64_t{0},
        true,
        sexp(
          sexp(int64_t{0}, "xfn_sip_dead"),
          sexp(int64_t{4}, int64_t{0}, int64_t{7}),
          sexp(int64_t{21}),
          sexp(int64_t{0}, ".Lsip_dead"),
          sexp(int64_t{4}, int64_t{0}, int64_t{4198408}),
          sexp(int64_t{3}, int64_t{0}, int64_t{0}, int64_t{1}),
          sexp(int64_t{4}, int64_t{11}, int64_t{4194496}),
          sexp(int64_t{60}, int64_t{11}),
          sexp(int64_t{71}, int64_t{208}, int64_t{0}),
          sexp(int64_t{21})
        ),
        nullptr
      )
    )
  );
}

/// Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error.
// local
[[nodiscard]] std::string xav_sip_test_mir_err(auto dump, std::string diagnostic) {
  const auto [ok, msg, _af, _mf, _mi] = xav_verify_air_form_rt(dump, xav_make_rt_tables_opts(true));
  if ((!al_truthy(ok)) && (al_string_find(msg, diagnostic, int64_t{0}) >= int64_t{0})) {
    return "";
  } else {
    return al_cat("expected ", diagnostic, ": ", msg);
  }
}

/// A checked build must compile the stock code: `-O2 --verify-ir` takes the stock `-O2` inline plan, so a module whose
/// private helpers that plan inlines yields the stock ELF byte for byte.
// local
// effects: (!fs !exec)
[[nodiscard]] std::string xav_sip_verify_ir_parity(std::string comp, std::string td) {
  const auto src = xav_path_join(td, "vir-parity.aln");
  const auto stock = xav_path_join(td, "vir-parity-o2");
  const auto checked = xav_path_join(td, "vir-parity-checked");
  [[maybe_unused]] const auto _w = al_write_file(src, al_cat("(def- sq ((x i64)) -> i64 (* x x))\n", "(def- add3 ((a i64) (b i64) (c i64)) -> i64 (+ a (+ b c)))\n", "(def main () -> i64 (add3 (sq 3) (sq 4) 5))\n"));
  const auto r1 = al_sys_exec(al_list(
    comp,
    "--call",
    "xa-compile-air-m4b-elf-o2",
    "--aln-file-arg",
    src,
    "--out-elf",
    stock
  ), "");
  const auto r2 = al_sys_exec(al_list(
    comp,
    "--call",
    "xa-compile-air-elf-verified",
    "--aln-file-arg",
    src,
    "--args",
    "(\"all\" t nil t t nil nil nil nil)",
    "--out-elf",
    checked,
    "--",
    "--verify-ir"
  ), "");
  if (!(al_head(r1) == int64_t{0})) {
    return al_cat("stock -O2 build: ", al_nth(int64_t{2}, r1));
  } else if (!(al_head(r2) == int64_t{0})) {
    return al_cat("--verify-ir -O2 build: ", al_nth(int64_t{2}, r2));
  } else if (!(al_equal(al_read_file(stock), al_read_file(checked)))) {
    return "the --verify-ir -O2 ELF differs from the stock -O2 ELF";
  } else {
    return "";
  }
}

/// Each final x86-64 IR case is `(args-tail expected-output-prefix)`: a guarded function passes, while a lost entry
/// stack guard, a dangling local label and a compile result without frame facts are rejected.
// local
[[nodiscard]] std::vector<AlVal> xav_sip_final_ir_cases() {
  const auto g = "(70 11 504) (22 4 11) (5 \"be\" \"rt_sb_stack_err\")";
  const auto facts = " (0 0 0 full (nil 0 nil 0))";
  const auto fail = "\"Post-peephole IR check failed in f: ";
  return std::vector<AlVal>{
    al_list(al_cat("((0 \"xfn_f\") ", g, " (4 0 7) (21))", facts), "nil"),
    al_list(
      al_cat("((0 \"xfn_f\") (4 0 7) (21))", facts),
      al_cat(fail, "missing entry stack guard")
    ),
    al_list(
      al_cat("((0 \"xfn_f\") ", g, " (7 77) (21))", facts),
      al_cat(fail, "undefined local numeric label: 77")
    ),
    al_list(
      al_cat("((0 \"xfn_f\") ", g, " (4 0 7) (21)) (0 0 0 full)"),
      al_cat(fail, "no post-emission frame facts")
    ),
  };
}

/// Run the final (post-peephole) x86-64 IR check that checked builds apply to every user function; "" when each case
/// prints its expected result.
// local
// effects: !exec
[[nodiscard]] std::string xav_sip_final_ir_loop(std::string comp, std::vector<AlVal> cases) {
  if (al_list_empty(cases)) {
    return "";
  } else {
    const auto c = al_head(cases);
    const auto r = al_sys_exec(al_list(
      comp,
      "--call",
      "xa-be-x64-final-ir-err",
      "--args",
      al_cat("(\"f\" ", al_head(c), ")")
    ), "");
    const auto out = al_nth(int64_t{1}, r);
    if ((al_head(r) == int64_t{0}) && al_string_eq_at(out, int64_t{0}, al_nth(int64_t{1}, c))) {
      return xav_sip_final_ir_loop(comp, al_tail(cases));
    } else {
      return al_cat("final x86-64 IR check, expected ", al_nth(int64_t{1}, c), ": ", out, al_nth(int64_t{2}, r));
    }
  }
}

/// Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding.
// effects: (!fs !exec)
[[nodiscard]] std::string xav_sip_selftest(std::string comp, std::string td) {
  const auto dump = xav_sip_test_dump();
  const auto fns = al_nth(int64_t{4}, dump);
  const auto code = al_cons(sexp(int64_t{0}, "_start"), al_append(al_nth(int64_t{4}, al_head(fns)), al_nth(int64_t{4}, al_head(al_tail(fns)))));
  const auto data = sexp(
    sexp(int64_t{0}, "xjtbl_sip"),
    sexp(int64_t{47}, "xjta_sip"),
    sexp(int64_t{47}, "xjtd_sip"),
    sexp(int64_t{0}, "xjtbl_sip_leaf"),
    sexp(int64_t{47}, "xjta_sip_leaf")
  );
  const auto out = xav_path_join(td, "elf-bind-fixture");
  const auto err_ret = xav_sip_test_mir_err(
    xav_sip_test_return_dump(),
    "frame pointer passed in rax to <return>"
  );
  const auto err_count = xav_sip_test_mir_err(xav_sip_test_count_dump(false), "staged-array count in rdi");
  const auto err_final = xav_sip_final_ir_loop(comp, xav_sip_final_ir_cases());
  const auto err_parity = xav_sip_verify_ir_parity(comp, td);
  if (!(al_equal(err_ret, ""))) {
    return err_ret;
  } else if (!(al_equal(err_count, ""))) {
    return err_count;
  } else if (!(al_equal(err_final, ""))) {
    return err_final;
  } else if (!(al_equal(err_parity, ""))) {
    return err_parity;
  } else {
    const auto [ok_count, msg_count, _af, _mf, _mi] = xav_verify_air_form_rt(xav_sip_test_count_dump(true), xav_make_rt_tables_opts(true));
    if (!al_truthy(ok_count)) {
      return al_cat("bounded dynamic staged count: ", msg_count);
    } else {
      const auto [ok, msg] = xav_elf_encode(comp, td, code, data, out);
      if (al_truthy(ok)) {
        return xav_sip_test_binding(al_read_file(out), dump, comp, td);
      } else {
        return msg;
      }
    }
  }
}

/// Additional positive vector-scratch cases: compiled Wave 311 `rax` buffer reload shape and `ubnd <= 2` half proof.
[[nodiscard]] std::vector<AlVal> xav_pol_pos_vscr_ext_cases() {
  return std::vector<AlVal>{
    al_list(
      "vscr-pos-fma-ret-reload",
      true,
      xav_pol_dump(
        "xfn_vscrep1",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscrep1"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{1}, int64_t{6}, int64_t{0}),
          al_list(int64_t{97}, int64_t{0}, int64_t{6}, int64_t{0}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      )
    ),
    al_list(
      "vscr-pos-f16w-ubnd2",
      true,
      xav_pol_dump(
        "xfn_vscrep2",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscrep2"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{32}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-32}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{10}, int64_t{6}, int64_t{2}),
          al_list(int64_t{5}, "ae", int64_t{1}),
          al_list(int64_t{9}, "rt_f16_widen_v"),
          al_list(int64_t{0}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      )
    ),
  };
}

/// Additional negative vector-scratch cases: returned `rax` frame provenance (retaddr/saved-rbp/escape), full 48/32B
/// input-lane raw & R2-03 `'adr` checks, `'clob` spill overlap, `ubnd <= 3` half bound, and TC `rsi` under `ubnd <= 2`.
[[nodiscard]] std::vector<AlVal> xav_pol_neg_vscr_ext_cases() {
  return std::vector<AlVal>{
    al_list(
      "vscr-neg-fma-ret-rax-retaddr",
      true,
      xav_pol_dump(
        "xfn_vscren1",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren1"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{4}, int64_t{1}, int64_t{4702111234474983745LL}),
          al_list(int64_t{3}, int64_t{0}, int64_t{72}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "overlaps protected frame header/retaddr"
    ),
    al_list(
      "vscr-neg-fma-ret-rax-savedrbp",
      true,
      xav_pol_dump(
        "xfn_vscren2",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren2"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{4}, int64_t{1}, int64_t{4702111234474983745LL}),
          al_list(int64_t{3}, int64_t{0}, int64_t{64}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "overlaps protected frame header/retaddr"
    ),
    al_list(
      "vscr-neg-fma-ret-rax-escape",
      true,
      xav_pol_dump(
        "xfn_vscren3",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren3"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{3}, int64_t{5}, int64_t{-24}, int64_t{0}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "frame-derived address"
    ),
    al_list(
      "vscr-neg-f16w-ret-rax-retaddr",
      true,
      xav_pol_dump(
        "xfn_vscren4",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren4"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-32}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{163}, int64_t{6}, int64_t{6}),
          al_list(int64_t{9}, "rt_f16_widen_v"),
          al_list(int64_t{4}, int64_t{1}, int64_t{4702111234474983745LL}),
          al_list(int64_t{3}, int64_t{0}, int64_t{40}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "overlaps protected frame header/retaddr"
    ),
    al_list(
      "vscr-neg-fma-uninit-input",
      true,
      xav_pol_dump(
        "xfn_vscren5",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren5"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "vector scratch footprint [rbp-64..-16) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
    ),
    al_list(
      "vscr-neg-narrow-uninit-input",
      true,
      xav_pol_dump(
        "xfn_vscren6",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren6"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{48}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-48}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{9}, "rt_f16_narrow_v"),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "vector scratch footprint [rbp-48..-16) is not pre-initialized raw scratch for rt_f16_narrow_v"
    ),
    al_list(
      "vscr-neg-fma-heap-ptr-input",
      true,
      xav_pol_dump(
        "xfn_vscren7h",
        int64_t{1},
        al_list(
          al_list(int64_t{0}, "xfn_vscren7h"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{1}),
          al_list(int64_t{20}, int64_t{7}),
          al_list(int64_t{12}, int64_t{4}, int64_t{96}),
          al_list(int64_t{4}, int64_t{7}, int64_t{7}),
          al_list(int64_t{4}, int64_t{6}, int64_t{7}),
          al_list(int64_t{9}, "rt_b_cons"),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-80}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{3}, int64_t{5}, int64_t{-48}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "vector scratch footprint [rbp-80..-32) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
    ),
    al_list(
      "vscr-neg-fma-adr-input",
      true,
      xav_pol_dump(
        "xfn_vscren7",
        int64_t{1},
        al_list(
          al_list(int64_t{0}, "xfn_vscren7"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{1}),
          al_list(int64_t{20}, int64_t{7}),
          al_list(int64_t{12}, int64_t{4}, int64_t{96}),
          al_list(int64_t{4}, int64_t{7}, int64_t{7}),
          al_list(int64_t{4}, int64_t{6}, int64_t{7}),
          al_list(int64_t{9}, "rt_b_cons"),
          al_list(int64_t{31}, int64_t{0}, int64_t{-8}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-80}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
          al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
          al_list(int64_t{3}, int64_t{5}, int64_t{-48}, int64_t{0}),
          al_list(int64_t{9}, "rt_fma_soft_v2f64"),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "reads an address spill into unmarked raw output for rt_fma_soft_v2f64"
    ),
    al_list(
      "vscr-neg-f16w-adr-input",
      true,
      xav_pol_dump(
        "xfn_vscren8",
        int64_t{1},
        al_list(
          al_list(int64_t{0}, "xfn_vscren8"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{1}),
          al_list(int64_t{20}, int64_t{7}),
          al_list(int64_t{12}, int64_t{4}, int64_t{64}),
          al_list(int64_t{4}, int64_t{7}, int64_t{7}),
          al_list(int64_t{4}, int64_t{6}, int64_t{7}),
          al_list(int64_t{9}, "rt_b_cons"),
          al_list(int64_t{31}, int64_t{0}, int64_t{-8}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-48}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{3}, int64_t{5}, int64_t{-40}, int64_t{0}),
          al_list(int64_t{4}, int64_t{6}, int64_t{1}),
          al_list(int64_t{9}, "rt_f16_widen_v"),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "reads an address spill into unmarked raw output for rt_f16_widen_v"
    ),
    al_list(
      "vscr-neg-fma-clob-overlap",
      true,
      xav_pol_fns_dump(
        al_list(
          al_list(
            "xfn_vscren9a",
            int64_t{0},
            int64_t{80},
            true,
            al_list(
              al_list(int64_t{0}, "xfn_vscren9a"),
              al_list(int64_t{18}, int64_t{5}),
              al_list(int64_t{1}, int64_t{5}, int64_t{4}),
              al_list(int64_t{20}, int64_t{0}),
              al_list(int64_t{12}, int64_t{4}, int64_t{64}),
              al_list(int64_t{9}, "xfn_vscren9b"),
              al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-64}),
              al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
              al_list(int64_t{98}, int64_t{7}, int64_t{16}, int64_t{0}),
              al_list(int64_t{98}, int64_t{7}, int64_t{32}, int64_t{0}),
              al_list(int64_t{3}, int64_t{5}, int64_t{-24}, int64_t{6}),
              al_list(int64_t{9}, "rt_fma_soft_v2f64"),
              al_list(int64_t{4}, int64_t{0}, int64_t{7}),
              al_list(int64_t{1}, int64_t{4}, int64_t{5}),
              al_list(int64_t{19}, int64_t{5}),
              al_list(int64_t{21})
            )
          ),
          al_list(
            "xfn_vscren9b",
            int64_t{0},
            int64_t{80},
            true,
            al_list(
              al_list(int64_t{0}, "xfn_vscren9b"),
              al_list(int64_t{70}, int64_t{6}, int64_t{0}),
              al_list(int64_t{4}, int64_t{0}, int64_t{7}),
              al_list(int64_t{21})
            )
          )
        )
      ),
      "overlaps call-clobbered spill slot for rt_fma_soft_v2f64"
    ),
    al_list(
      "vscr-neg-f16w-half-ubnd3",
      true,
      xav_pol_dump(
        "xfn_vscren10",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren10"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{32}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-32}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{10}, int64_t{6}, int64_t{3}),
          al_list(int64_t{5}, "ae", int64_t{1}),
          al_list(int64_t{9}, "rt_f16_widen_v"),
          al_list(int64_t{0}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "rt_f16_widen_v half selector in rsi is not proven in {0, 1}"
    ),
    al_list(
      "vscr-neg-f16w-half-tc-ubnd2",
      true,
      xav_pol_dump(
        "xfn_vscren11",
        int64_t{0},
        al_list(
          al_list(int64_t{0}, "xfn_vscren11"),
          al_list(int64_t{18}, int64_t{5}),
          al_list(int64_t{1}, int64_t{5}, int64_t{4}),
          al_list(int64_t{20}, int64_t{0}),
          al_list(int64_t{12}, int64_t{4}, int64_t{32}),
          al_list(int64_t{14}, int64_t{7}, int64_t{5}, int64_t{-32}),
          al_list(int64_t{98}, int64_t{7}, int64_t{0}, int64_t{0}),
          al_list(int64_t{70}, int64_t{6}, int64_t{0}),
          al_list(int64_t{10}, int64_t{6}, int64_t{2}),
          al_list(int64_t{5}, "ae", int64_t{1}),
          al_list(int64_t{9}, "rt_f16_widen_v"),
          al_list(int64_t{0}, int64_t{1}),
          al_list(int64_t{4}, int64_t{0}, int64_t{7}),
          al_list(int64_t{1}, int64_t{4}, int64_t{5}),
          al_list(int64_t{19}, int64_t{5}),
          al_list(int64_t{21})
        )
      ),
      "thread-context pointer passed in rsi to rt_f16_widen_v"
    ),
  };
}

/// Direct unit checks for vector-scratch CFI memory taint (`cfm`), helper arity/use-mask, and unframed end overlap.
[[nodiscard]] std::tuple<AlVal, AlVal> xav_run_vscr_unit_tests() {
  const auto st_cfi = xav_amir_st_cfi(
    xav_amir_mk_st(
      int64_t{-72},
      int64_t{0},
      int64_t{3},
      int64_t{4096},
      int64_t{0},
      int64_t{1515543125},
      int64_t{0},
      nullptr,
      int64_t{0},
      int64_t{0},
      al_put(AlMap{}, int64_t{7}, int64_t{-72}),
      AlMap{},
      int64_t{0},
      int64_t{0}
    ),
    int64_t{0},
    int64_t{0},
    nullptr
  );
  const auto st_unf = xav_amir_mk_st(
    int64_t{-64},
    int64_t{0},
    int64_t{0},
    int64_t{4096},
    int64_t{0},
    int64_t{1515543125},
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{0},
    al_put(AlMap{}, int64_t{7}, int64_t{-16}),
    AlMap{},
    int64_t{0},
    int64_t{0}
  );
  const auto unf_err = xav_amir_vec_scratch_err(st_unf, int64_t{48}, "rt_fma_soft_v2f64", "u_vscr", int64_t{0});
  const auto [_a, _b, m1, _e] = xav_amir_cfi_words(
    al_list(int64_t{9}, "rt_fma_soft_v2f64"),
    nullptr,
    st_cfi,
    int64_t{0},
    int64_t{0},
    int64_t{1515543125},
    AlMap{},
    AlMap{}
  );
  if (((xav_cfm_get(m1, int64_t{-72}) & int64_t{1}) == int64_t{0}) ||
    ((xav_cfm_get(m1, int64_t{-64}) & int64_t{1}) == int64_t{0})) {
    return std::make_tuple(nullptr, "vscr unit failed: xav-amir-cfi-words did not taint [buf, buf+16) in cfm");
  } else if (!((xav_amir_rt_arity("rt_fma_soft_v2f64") == int64_t{1}) &&
    (xav_amir_rt_arity("rt_fma_soft_v4f32") == int64_t{1}) &&
    (xav_amir_rt_arity("rt_f16_narrow_v") == int64_t{1}) &&
    (xav_amir_rt_arity("rt_f16_widen_v") == int64_t{2}) &&
    (xav_amir_rt_use_mask("rt_fma_soft_v2f64") == int64_t{128}) &&
    (xav_amir_rt_use_mask("rt_f16_widen_v") == int64_t{192}))) {
    return std::make_tuple(nullptr, "vscr unit failed: vector scratch helper arity/use-mask mismatch");
  } else if (!(al_truthy(xav_str_contains_p(
    unf_err,
    "unframed vector scratch buffer overlaps saved rbp/caller frame"
  )))) {
    return std::make_tuple(nullptr, al_cat("vscr unit failed: unframed end overlap check missed: ", unf_err));
  } else {
    return std::make_tuple(true, nullptr);
  }
}

/// Negatives (R159) on catch-handler lanes: x1..x7 are dead at a handler (whatever this function, the thrower or the
/// unwinder left there) and x10 holds the live outer record after rt_unwind_return; only the verified multi-value
/// receive (entry marker == x29 and entry count > lane, the marker and count unchanged since entry, the lane untouched
/// and the other csel source plain) revives a lane.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r159_cases() {
  const auto un = "store through unknown-offset frame/TC pointer x";
  const auto es = "forbidden store escaping TC/frame/stack pointer to memory";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-r159-lane-x1-link",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15901",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{1}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{1}, int64_t{8})
        )
      ),
      al_cat("xfn_r15901@38: ", un, "1")
    ),
    al_list(
      "a64-neg-r159-lane-x3-trap",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15902",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{3}, int64_t{29}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4096}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{8})
        )
      ),
      al_cat("xfn_r15902@38: ", un, "3")
    ),
    al_list(
      "a64-neg-r159-lane-x7-tc",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15903",
        sexp(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{28}), sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{7}, int64_t{496})
        )
      ),
      al_cat("xfn_r15903@38: ", un, "7")
    ),
    al_list(
      "a64-neg-r159-lane-x1-outer-record",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15904",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{1}, int64_t{24})
        )
      ),
      al_cat("xfn_r15904@37: ", un, "1")
    ),
    al_list(
      "a64-neg-r159-lane-x2-popped-record",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15905",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{2}, int64_t{24})
        )
      ),
      al_cat("xfn_r15905@37: ", un, "2")
    ),
    al_list(
      "a64-neg-r159-x10-prev-link",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15906",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{24})
        )
      ),
      al_cat("xfn_r15906@37: ", un, "10")
    ),
    al_list(
      "a64-neg-r159-lane-clean-pre-throw",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15907",
        sexp(
          sexp(al_sym("movz"), int64_t{3}, int64_t{5}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{3}, int64_t{0})
        )
      ),
      al_cat("xfn_r15907@38: ", un, "3")
    ),
    al_list(
      "a64-neg-r159-lane-stored",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15908",
        sexp(
          sexp(al_sym("movz"), int64_t{5}, int64_t{7}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(sexp(al_sym("str-x"), int64_t{5}, int64_t{0}, int64_t{0}))
      ),
      al_cat("xfn_r15908@37: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-marker-stored",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15909",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          sexp(
            sexp(al_sym("str-x"), int64_t{29}, int64_t{28}, int64_t{224}),
            sexp(al_sym("movz"), int64_t{17}, int64_t{8}, int64_t{0}),
            sexp(al_sym("str-x"), int64_t{17}, int64_t{28}, int64_t{216})
          ),
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15909@45: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-nzcv0",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15910",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{0}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15910@42: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-lane-above-count",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15911",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{2}, int64_t{2}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{2}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15911@42: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-flags-clobbered",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15912",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15912@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-flags-subs",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15932",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("subs-i"), int64_t{12}, int64_t{12}, int64_t{0}),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15932@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-count-forged",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15913",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("movz"), int64_t{17}, int64_t{8}, int64_t{0}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_r15913@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-marker-forged",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15914",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{216}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_r15914@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-count-unchecked-marker",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15915",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{216}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_r15915@41: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-marker-mismatch-edge",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15916",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("bcond"), "eq", ".Lk"),
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{216}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lk"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224})
        )
      ),
      al_cat("xfn_r15916@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-mkok-other-flags",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15933",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
          sexp(al_sym("bcond"), "ne", ".Lk"),
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{216}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Lk"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224})
        )
      ),
      al_cat("xfn_r15933@42: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-lane-overwritten",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15917",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          sexp(sexp(al_sym("add-i"), int64_t{1}, int64_t{29}, int64_t{0})),
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15917@43: ", es)
    ),
    al_list(
      "a64-neg-r159-recv-else-pointer",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15918",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{29}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
          )
        )
      ),
      al_cat("xfn_r15918@42: ", es)
    ),
  };
}

/// Negatives (R159) on deliveries and trap edges: x0 handed to rt_unwind_return (branch, call or conditional branch) and
/// x0..x7 at an inline catch unwind tail may not be frame, stack, TC or catch pointers, a trap edge carries this
/// function's own x0 (an address, the handler label the catch-enter sequence leaves there, or a forged closure word),
/// static addresses in x8..x27 and the FP/SIMD registers stay tainted across the unwind, and a dead lane is no closure.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_neg_r159_cases_b() {
  const auto un = "store through unknown-offset frame/TC pointer x";
  const auto sa = "forbidden store through static code/data label address x";
  const auto dv = "catch-return value x0 is a frame/stack/TC pointer";
  const auto cc = "closure dispatcher rt_call_clo called with an unverified closure value in x0";
  return std::vector<AlVal>{
    al_list(
      "a64-neg-r159-deliver-b",
      true,
      xav_a64_dump(
        "xfn_r15919",
        sexp(
          sexp(al_sym("lbl"), "xfn_r15919"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{31}, int64_t{0}),
          sexp(al_sym("b"), "rt_unwind_return")
        )
      ),
      al_cat("xfn_r15919@4: ", dv)
    ),
    al_list(
      "a64-neg-r159-deliver-bl",
      true,
      xav_a64_dump(
        "xfn_r15920",
        sexp(
          sexp(al_sym("lbl"), "xfn_r15920"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{28}),
          sexp(al_sym("bl"), "rt_unwind_return"),
          sexp(al_sym("brk"), int64_t{0})
        )
      ),
      al_cat("xfn_r15920@4: ", dv)
    ),
    al_list(
      "a64-neg-r159-deliver-cbz",
      true,
      xav_a64_dump(
        "xfn_r15921",
        sexp(
          sexp(al_sym("lbl"), "xfn_r15921"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{4}, "rt_unwind_return"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
          sexp(al_sym("ret"))
        )
      ),
      al_cat("xfn_r15921@4: ", dv)
    ),
    al_list(
      "a64-neg-r159-deliver-tail-lane",
      true,
      xav_a64_dump(
        "xfn_r15922",
        sexp(
          sexp(al_sym("lbl"), "xfn_r15922"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{3}, int64_t{29}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{8}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      ),
      "xfn_r15922@13: catch unwind tail delivers a frame/stack/TC pointer in x3"
    ),
    al_list(
      "a64-neg-r159-trap-call-x0-label",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15934",
        sexp(sexp(al_sym("adr-lbl"), int64_t{0}, ".Lj"), sexp(al_sym("bl"), "rt_unwind_return")),
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_r15934@38: ", sa, "0")
    ),
    al_list(
      "a64-neg-r159-trap-x0-frame",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15923",
        sexp(
          sexp(al_sym("add-i"), int64_t{0}, int64_t{29}, int64_t{0}),
          sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0})
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{8})
        )
      ),
      al_cat("xfn_r15923@39: ", un, "0")
    ),
    al_list(
      "a64-neg-r159-trap-x0-handler-label",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15924",
        sexp(sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob")),
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{1}, int64_t{0}, int64_t{0})
        )
      ),
      al_cat("xfn_r15924@37: ", sa, "0")
    ),
    al_list(
      "a64-neg-r159-sa-x11-call",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15925",
        sexp(sexp(al_sym("adr-lbl"), int64_t{11}, ".Lj"), sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{0})
        )
      ),
      al_cat("xfn_r15925@38: ", sa, "11")
    ),
    al_list(
      "a64-neg-r159-sa-x17-trap",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15926",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{17}, ".Lj"),
          sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob")
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{17}, int64_t{0})
        )
      ),
      al_cat("xfn_r15926@38: ", sa, "17")
    ),
    al_list(
      "a64-neg-r159-sa-x10-trap",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15927",
        sexp(sexp(al_sym("adr-lbl"), int64_t{10}, ".Lj"), sexp(al_sym("b"), "rt_prim_oob")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{10}, int64_t{0})
        )
      ),
      al_cat("xfn_r15927@38: ", sa, "10")
    ),
    al_list(
      "a64-neg-r159-sa-x8-call",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15928",
        sexp(sexp(al_sym("adr-lbl"), int64_t{8}, ".Lj"), sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{0})
        )
      ),
      al_cat("xfn_r15928@38: ", sa, "8")
    ),
    al_list(
      "a64-neg-r159-sa-d0-call",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15929",
        sexp(
          sexp(al_sym("adr-lbl"), int64_t{11}, ".Lj"),
          sexp(al_sym("fmov-dx"), int64_t{0}, int64_t{11}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("fmov-xd"), int64_t{12}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{12}, int64_t{0})
        )
      ),
      al_cat("xfn_r15929@40: ", sa, "12")
    ),
    al_list(
      "a64-neg-r159-lane-forged-closure",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15930",
        sexp(
          sexp(al_sym("movz"), int64_t{3}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{3}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("bl"), "rt_call_clo")
        )
      ),
      al_cat("xfn_r15930@40: ", cc)
    ),
    al_list(
      "a64-neg-r159-trap-x0-forged-closure",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r15931",
        sexp(
          sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}),
          sexp(al_sym("movk"), int64_t{0}, int64_t{4096}, int64_t{1}),
          sexp(al_sym("cbz"), int64_t{4}, "rt_prim_oob"),
          sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0})
        ),
        sexp(
          sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
          sexp(al_sym("bl"), "rt_call_clo")
        )
      ),
      al_cat("xfn_r15931@40: ", cc)
    ),
  };
}

/// The compiled multi-value receive head (load the count and the marker, compare the marker with x29, load the tagged nil)
/// after `pre`, followed by the lane selects `lanes`.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r159_recv(std::vector<AlVal> pre, std::vector<AlVal> lanes) {
  return al_append(pre, al_append(sexp(
    sexp(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27}),
    sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0})
  ), lanes));
}

/// Positives (R159): compiled multi-value receives revive the lanes they check (the cascade with skipped lanes and a
/// csel into another register, the branching form for nine or more values) as plain values a handler may also dispatch
/// as closures, pre-throw pointers in lanes and x10 stay harmless when the receive replaces them, and checked deliveries
/// (nil to rt_unwind_return, clean mv tail lanes) pass.
// local
[[nodiscard]] std::vector<AlVal> xav_a64_r159_pos_cases() {
  return std::vector<AlVal>{
    al_list(
      "a64-pos-r159-recv-skipped-lanes",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r159p1",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{3}, int64_t{4}, "gt"),
          sexp(al_sym("csel"), int64_t{3}, int64_t{3}, int64_t{16}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{4}, int64_t{4}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{5}, int64_t{4}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{6}, int64_t{4}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{7}, int64_t{4}, "gt"),
          sexp(al_sym("csel"), int64_t{20}, int64_t{7}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("stp-off"), int64_t{3}, int64_t{20}, int64_t{0}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-r159-recv-branching",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r159p2",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("bcond"), "ne", ".Lsng"),
          sexp(al_sym("ldr-x"), int64_t{17}, int64_t{28}, int64_t{216}),
          sexp(al_sym("stur-x"), int64_t{17}, int64_t{29}, int64_t{-64}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{1}),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("cmp-i"), int64_t{17}, int64_t{2}),
          sexp(al_sym("csel"), int64_t{2}, int64_t{2}, int64_t{16}, "gt"),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{2}, int64_t{0}, int64_t{0}),
          sexp(al_sym("b"), ".Ldn"),
          sexp(al_sym("lbl"), ".Lsng"),
          sexp(al_sym("movz"), int64_t{3}, int64_t{7}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{3}, int64_t{3}, int64_t{0}, int64_t{0}),
          sexp(al_sym("lbl"), ".Ldn"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224})
        )
      )
    ),
    al_list(
      "a64-pos-r159-recv-replaces-ptrs",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r159p3",
        sexp(
          sexp(al_sym("ldr-x"), int64_t{3}, int64_t{29}, int64_t{0}),
          sexp(al_sym("add-i"), int64_t{10}, int64_t{29}, int64_t{0}),
          sexp(al_sym("bl"), "rt_b_car")
        ),
        sexp(
          sexp(al_sym("ldp-off"), int64_t{17}, int64_t{16}, int64_t{28}, int64_t{27}),
          sexp(al_sym("cmp-r"), int64_t{16}, int64_t{29}),
          sexp(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
          sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
          sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{2}, int64_t{4}, "gt"),
          sexp(al_sym("csel"), int64_t{2}, int64_t{2}, int64_t{16}, "gt"),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("mov-rr"), int64_t{3}, int64_t{0}),
          sexp(al_sym("stp-off"), int64_t{1}, int64_t{2}, int64_t{3}, int64_t{0})
        )
      )
    ),
    al_list(
      "a64-pos-r159-deliver-nil",
      true,
      xav_a64_dump(
        "xfn_r159p4",
        sexp(
          sexp(al_sym("lbl"), "xfn_r159p4"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
          sexp(al_sym("b"), "rt_unwind_return")
        )
      )
    ),
    al_list(
      "a64-pos-r159-deliver-tail",
      true,
      xav_a64_dump(
        "xfn_r159p5",
        sexp(
          sexp(al_sym("lbl"), "xfn_r159p5"),
          sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
          sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
          sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
          sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
          sexp(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
          sexp(al_sym("cbz"), int64_t{9}, "rt_unwind_return"),
          sexp(al_sym("movz"), int64_t{16}, int64_t{2}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{216}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{8}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
          sexp(al_sym("ldp-off"), int64_t{29}, int64_t{16}, int64_t{9}, int64_t{1}),
          sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          sexp(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
          sexp(al_sym("br"), int64_t{16})
        )
      )
    ),
    al_list(
      "a64-pos-r159-recv-closure",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r159p7",
        sexp(sexp(al_sym("bl"), "rt_b_car")),
        xav_a64_r159_recv(
          {},
          sexp(
            sexp(al_sym("ccmp-i"), int64_t{17}, int64_t{1}, int64_t{4}, "eq"),
            sexp(al_sym("csel"), int64_t{1}, int64_t{1}, int64_t{16}, "gt"),
            sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
            sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
            sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
            sexp(al_sym("bl"), "rt_call_clo")
          )
        )
      )
    ),
    al_list(
      "a64-pos-r159-sa-overwritten",
      true,
      xav_a64_w6_catch_fn(
        "xfn_r159p6",
        sexp(sexp(al_sym("adr-lbl"), int64_t{11}, ".Lj"), sexp(al_sym("bl"), "rt_b_car")),
        sexp(
          sexp(al_sym("movz"), int64_t{11}, int64_t{0}, int64_t{0}),
          sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{0})
        )
      )
    ),
  };
}

