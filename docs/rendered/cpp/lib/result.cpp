// [Alien pure view (cpp) | 17 fns, 2 structs | 6 effectful]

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

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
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
template <typename C> inline auto al_head(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.first;
  else if constexpr (requires { xs.head; }) return xs.head;
  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());
  else { (void)xs; return AlVal{}; }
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
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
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
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }

namespace result {

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

/// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
template <typename A = AlVal>
struct None {};

template <typename A = AlVal>
struct Some {
  A val;
};

template <typename A = AlVal>
using Option = std::variant<None<A>, Some<A>>;

/// Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`).
template <typename OkT = AlVal, typename ErrT = AlVal>
struct Ok {
  OkT val;
};

template <typename OkT = AlVal, typename ErrT = AlVal>
struct Err {
  ErrT err;
};

template <typename OkT = AlVal, typename ErrT = AlVal>
using Result = std::variant<Ok<OkT, ErrT>, Err<OkT, ErrT>>;

/// Extracts the payload from Some or yields the fallback on None without raising.
template <typename A = AlVal>
[[nodiscard]] A option_unwrap_or(Option<A> o, A default_) {
  const auto xar_m = o;
  if (const auto* xar_v = std::get_if<None<A>>(&xar_m)) {
    (void)xar_v;
    return default_;
  }
  if (const auto* xar_v = std::get_if<Some<A>>(&xar_m)) {
    const auto v = xar_v->val;
    return v;
  }
  return {};
}

/// Transforms a Some payload with a unary function (propagating its effects) while preserving None.
// effects: !e
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] Option<B> option_map(Option<A> o, std::type_identity_t<std::function<B(A)>> f) {
  const auto xar_m = o;
  if (const auto* xar_v = std::get_if<None<A>>(&xar_m)) {
    (void)xar_v;
    return None<B>{};
  }
  if (const auto* xar_v = std::get_if<Some<A>>(&xar_m)) {
    const auto v = xar_v->val;
    return Some<B>{f(v)};
  }
  return {};
}

/// Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None.
// effects: !e
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] Option<B> option_and_then(Option<A> o, std::type_identity_t<std::function<Option<B>(A)>> f) {
  const auto xar_m = o;
  if (const auto* xar_v = std::get_if<None<A>>(&xar_m)) {
    (void)xar_v;
    return None<B>{};
  }
  if (const auto* xar_v = std::get_if<Some<A>>(&xar_m)) {
    const auto v = xar_v->val;
    return f(v);
  }
  return {};
}

/// Returns the primary Option when present, falling back to an alternative Option on None.
template <typename A = AlVal>
[[nodiscard]] Option<A> option_or(Option<A> o, Option<A> alt) {
  const auto xar_m = o;
  if (const auto* xar_v = std::get_if<None<A>>(&xar_m)) {
    (void)xar_v;
    return alt;
  }
  if (const auto* xar_v = std::get_if<Some<A>>(&xar_m)) {
    (void)xar_v;
    return o;
  }
  return {};
}

/// Extracts the payload from Ok or yields the fallback on Err without raising.
template <typename OkT = AlVal, typename ErrT = AlVal>
[[nodiscard]] OkT result_unwrap_or(Result<OkT, ErrT> r, OkT default_) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return v;
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    (void)xar_v;
    return default_;
  }
  return {};
}

/// Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged.
// effects: !e
template <typename OkT = AlVal, typename Ok2 = AlVal, typename ErrT = AlVal>
[[nodiscard]] Result<Ok2, ErrT> result_map(Result<OkT, ErrT> r, std::type_identity_t<std::function<Ok2(OkT)>> f) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return Ok<Ok2, ErrT>{f(v)};
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    const auto e = xar_v->err;
    return Err<Ok2, ErrT>{e};
  }
  return {};
}

/// Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged.
// effects: !e
template <typename OkT = AlVal, typename ErrT = AlVal, typename Err2 = AlVal>
[[nodiscard]] Result<OkT, Err2> result_map_err(Result<OkT, ErrT> r, std::type_identity_t<std::function<Err2(ErrT)>> f) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return Ok<OkT, Err2>{v};
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    const auto e = xar_v->err;
    return Err<OkT, Err2>{f(e)};
  }
  return {};
}

/// Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err.
// effects: !e
template <typename OkT = AlVal, typename Ok2 = AlVal, typename ErrT = AlVal>
[[nodiscard]] Result<Ok2, ErrT> result_and_then(Result<OkT, ErrT> r, std::type_identity_t<std::function<Result<Ok2, ErrT>(OkT)>> f) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return f(v);
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    const auto e = xar_v->err;
    return Err<Ok2, ErrT>{e};
  }
  return {};
}

/// Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged.
// effects: !e
template <typename OkT = AlVal, typename ErrT = AlVal, typename Err2 = AlVal>
[[nodiscard]] Result<OkT, Err2> result_or_else(Result<OkT, ErrT> r, std::type_identity_t<std::function<Result<OkT, Err2>(ErrT)>> f) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return Ok<OkT, Err2>{v};
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    const auto e = xar_v->err;
    return f(e);
  }
  return {};
}

/// Converts Ok to Some and discards any Err payload as None.
template <typename OkT = AlVal, typename ErrT = AlVal>
[[nodiscard]] Option<OkT> result_to_option(Result<OkT, ErrT> r) {
  const auto xar_m = r;
  if (const auto* xar_v = std::get_if<Ok<OkT, ErrT>>(&xar_m)) {
    const auto v = xar_v->val;
    return Some<OkT>{v};
  }
  if (const auto* xar_v = std::get_if<Err<OkT, ErrT>>(&xar_m)) {
    [[maybe_unused]] const auto _e = xar_v->err;
    return None<OkT>{};
  }
  return {};
}

/// Promotes an Option into a Result, supplying the given error value when absent.
template <typename A = AlVal, typename ErrT = AlVal>
[[nodiscard]] Result<A, ErrT> option_to_result(Option<A> o, ErrT e) {
  const auto xar_m = o;
  if (const auto* xar_v = std::get_if<None<A>>(&xar_m)) {
    (void)xar_v;
    return Err<A, ErrT>{e};
  }
  if (const auto* xar_v = std::get_if<Some<A>>(&xar_m)) {
    const auto v = xar_v->val;
    return Ok<A, ErrT>{v};
  }
  return {};
}

/// Safe map lookup returning Some even when the stored value is nil, or None if absent;
/// uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
template <typename K = AlVal, typename V = AlVal>
[[nodiscard]] Option<V> map_get_opt(std::unordered_map<K, V> m, K key) {
  const auto val = al_get(m, key);
  if ((!al_is_null(val)) || al_has(m, key)) {
    return Some<V>{val};
  } else {
    return None<V>{};
  }
}

/// Checks a generic index without narrowing exact BigInts to fixnums at the function boundary.
template <typename A = AlVal, typename Index = AlVal>
[[nodiscard]] Option<A> vec_get_opt(std::vector<A> v, Index i) {
  if (al_is_null(al_is_int(i))) {
    throw std::runtime_error(al_str("vec-get-opt: expected integer index"));
  } else {
    const auto n = al_len(v);
    const auto pos = al_int(i);
    const auto idx = al_if((pos < int64_t{0}), [&]() { return (pos + n); }, [&]() { return pos; });
    if ((idx < int64_t{0}) || (idx >= n)) {
      return None<A>{};
    } else {
      return Some<A>{al_vec_ref(v, idx)};
    }
  }
}

/// Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
/// Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
template <typename A = AlVal, typename Index = AlVal>
[[nodiscard]] Option<A> pvec_get_opt(std::vector<A> pv, Index i) {
  if (al_is_null(al_is_int(i))) {
    throw std::runtime_error(al_str("pvec-get-opt: expected integer index"));
  } else {
    const auto n = al_len(pv);
    const auto pos = al_int(i);
    const auto idx = al_if((pos < int64_t{0}), [&]() { return (pos + n); }, [&]() { return pos; });
    if ((idx < int64_t{0}) || (idx >= n)) {
      return None<A>{};
    } else {
      return Some<A>{al_vec_ref(pv, idx)};
    }
  }
}

/// Safe list head extraction returning Some on pairs (including nil car) and None on nil.
template <typename A = AlVal>
[[nodiscard]] Option<A> list_head_opt(std::vector<A> xs) {
  if (al_is_pair(xs)) {
    return Some<A>{al_head(xs)};
  } else {
    return None<A>{};
  }
}

/// Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
/// The input stays an unconstrained type parameter so any runtime value still reaches the Err path
/// instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
template <typename A = AlVal, typename B = AlVal>
[[nodiscard]] Result<B, std::string> from_try(A r) {
  if (al_is_vec(r) && (al_len(r) == int64_t{2})) {
    const auto tag = al_at_c<0>(r);
    if (al_eq(tag, al_sym("ok"))) {
      const auto k = int64_t{1};
      return Ok<B, std::string>{al_vec_ref(std::vector<AlVal>{int64_t{0}, al_at_c<1>(r)}, k)};
    } else if (al_eq(tag, al_sym("err"))) {
      const auto payload = al_at_c<1>(r);
      return Err<B, std::string>{(al_is_str(payload) ? al_str(payload) : al_str(al_format_sexp(payload)))};
    } else {
      return Err<B, std::string>{"from-try: invalid try result"};
    }
  } else {
    return Err<B, std::string>{"from-try: invalid try result"};
  }
}

/// Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
/// private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
template <typename A = AlVal>
[[nodiscard]] Result<A, std::string> parse_lisp_result(std::string src) {
  return from_try(al_try_parse_lisp(src));
}

}  // namespace result

