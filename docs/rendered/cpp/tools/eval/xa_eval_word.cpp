// [Alien pure view (cpp) | 13 fns, 0 structs | 0 effectful]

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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}

[[maybe_unused]] static const int xar_init_0 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_u16_at, "bytes-u16-at", int64_t{2}, bytes_u16_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_1 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_u56_at, "bytes-u56-at", int64_t{7}, bytes_u56_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_2 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_u16be_at, "bytes-u16be-at", int64_t{2}, bytes_u16be_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_3 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_u32be_at, "bytes-u32be-at", int64_t{4}, bytes_u32be_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_4 = []() -> int {
  (void)(xae_def_b(xae_b_fxmulhi, "fxmulhi", fxmulhi, idx, idx));
  return 0;
}();

[[maybe_unused]] static const int xar_init_5 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_u16, "strbuf-push-u16!", strbuf_push_u16_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_6 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_u32, "strbuf-push-u32!", strbuf_push_u32_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_7 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_u56, "strbuf-push-u56!", strbuf_push_u56_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_8 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_u64, "strbuf-push-u64!", strbuf_push_u64_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_9 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_f64, "strbuf-push-f64!", strbuf_push_f64_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_10 = []() -> int {
  (void)(xae_def_b(xae_b_strbuf_push_f32, "strbuf-push-f32!", strbuf_push_f32_bang, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_11 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_f64_at, "bytes-f64-at", int64_t{8}, bytes_f64_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_12 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_f32_at, "bytes-f32-at", int64_t{4}, bytes_f32_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_13 = []() -> int {
  (void)(xae_def_b_bytes_at(xae_b_bytes_f64be_at, "bytes-f64be-at", int64_t{8}, bytes_f64be_at));
  return 0;
}();

[[maybe_unused]] static const int xar_init_14 = []() -> int {
  (void)(xae_def_b(xae_b_f64_vec_make, "f64-vec-make", f64_vec_make, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_15 = []() -> int {
  (void)(xae_def_b(xae_b_vec_make, "vec-make", vec_make, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_16 = []() -> int {
  (void)(xae_def_b(xae_b_bytes_ascii_upcase, "bytes-ascii-upcase", bytes_ascii_upcase, str));
  return 0;
}();

[[maybe_unused]] static const int xar_init_17 = []() -> int {
  (void)(xae_def_b(xae_b_bytes_ascii_downcase, "bytes-ascii-downcase", bytes_ascii_downcase, str));
  return 0;
}();

[[maybe_unused]] static const int xar_init_18 = []() -> int {
  (void)(xae_def_b(xae_b_f64_to_bits, "f64->bits", f64_to_bits, f64));
  return 0;
}();

[[maybe_unused]] static const int xar_init_19 = []() -> int {
  (void)(xae_def_b(xae_b_bits_to_f64, "bits->f64", bits_to_f64, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_20 = []() -> int {
  (void)(xae_def_b(xae_b_i64_popcnt, "i64-popcnt", i64_popcnt, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_21 = []() -> int {
  (void)(xae_def_b(xae_b_i64_ctz, "i64-ctz", i64_ctz, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_22 = []() -> int {
  (void)(xae_def_b(xae_b_i64_clz, "i64-clz", i64_clz, any));
  return 0;
}();

/// XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
/// builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
/// compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
[[nodiscard]] AlVal xae_b_bytes_xxh(auto args, auto name, auto mode) {
  (void)(xae_arity4(args, name));
  const auto s = al_head(args);
  const auto a = al_head(al_tail(args));
  const auto b = al_nth(int64_t{2}, args);
  const auto k = al_nth(int64_t{3}, args);
  if (al_eq(mode, al_sym("h32"))) {
    return bytes_xxh32(s, a, b, k);
  } else if (al_eq(mode, al_sym("h64"))) {
    return bytes_xxh64(s, a, b, k);
  } else {
    return bytes_xxh64_low(s, a, b, k);
  }
}

/// Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin.
[[nodiscard]] AlVal xae_b_crc32_ieee_str(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity4(args, "crc32-ieee-str"));
  return crc32_ieee_str(
    al_head(args),
    al_head(al_tail(args)),
    al_nth(int64_t{2}, args),
    al_nth(int64_t{3}, args)
  );
}

/// Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin.
[[nodiscard]] AlVal xae_b_crc32_ieee_u8_vec(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity4(args, "crc32-ieee-u8-vec"));
  return crc32_ieee_u8_vec(
    al_head(args),
    al_head(al_tail(args)),
    al_nth(int64_t{2}, args),
    al_nth(int64_t{3}, args)
  );
}

/// RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin.
[[nodiscard]] AlVal xae_b_adler32_update(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity4(args, "adler32-update"));
  return adler32_update(
    al_head(args),
    al_head(al_tail(args)),
    al_nth(int64_t{2}, args),
    al_nth(int64_t{3}, args)
  );
}

/// RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length.
[[nodiscard]] AlVal xae_b_adler32_combine(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity3(args, "adler32-combine"));
  return adler32_combine(al_head(args), al_head(al_tail(args)), al_nth(int64_t{2}, args));
}

/// Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order.
// local
[[nodiscard]] AlVal xae_u8_word_at(auto args, auto name, int64_t width, auto op) {
  (void)(xae_arity2(args, name));
  const auto v = xae_expect_u8vec(al_head(args), name);
  const auto off = xae_expect_cidx(al_head(al_tail(args)), name);
  const auto n = al_len(v);
  if ((off < int64_t{0}) || (off > n) || (width > (n - off))) {
    return xae_raise("Index out of bounds");
  } else {
    return op(v, off);
  }
}

/// Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native.
// local
[[nodiscard]] AlVal xae_u8_set_word(auto args, auto name, int64_t width, auto op) {
  (void)(xae_arity3(args, name));
  const auto v = xae_expect_u8vec(al_head(args), name);
  const auto off = xae_expect_cidx(al_head(al_tail(args)), name);
  const auto n = al_len(v);
  if ((off < int64_t{0}) || (off > n) || (width > (n - off))) {
    return xae_raise("Index out of bounds");
  } else {
    const auto val = xae_expect_idx(al_nth(int64_t{2}, args), name);
    return op(v, off, val);
  }
}

/// Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics.
[[nodiscard]] AlVal xae_b_u8_vec_copy(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity_exact(args, int64_t{5}, "u8-vec-copy"));
  const auto d = xae_expect_u8vec(al_head(args), "u8-vec-copy");
  const auto s = xae_expect_u8vec(al_nth(int64_t{2}, args), "u8-vec-copy");
  const auto doff = xae_expect_cidx(al_nth(int64_t{1}, args), "u8-vec-copy");
  const auto soff = xae_expect_cidx(al_nth(int64_t{3}, args), "u8-vec-copy");
  const auto cnt = xae_expect_cidx(al_nth(int64_t{4}, args), "u8-vec-copy");
  const auto dl = al_len(d);
  const auto sl = al_len(s);
  if ((doff < int64_t{0}) ||
    (soff < int64_t{0}) ||
    (cnt < int64_t{0}) ||
    (doff > dl) ||
    (soff > sl) ||
    (cnt > (dl - doff)) ||
    (cnt > (sl - soff))) {
    return xae_raise("Index out of bounds");
  } else {
    return u8_vec_copy(d, doff, s, soff, cnt);
  }
}

/// Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native.
[[nodiscard]] AlVal xae_b_u8_vec_fill(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity4(args, "u8-vec-fill"));
  const auto d = xae_expect_u8vec(al_head(args), "u8-vec-fill");
  const auto off = xae_expect_cidx(al_nth(int64_t{1}, args), "u8-vec-fill");
  const auto cnt = xae_expect_cidx(al_nth(int64_t{2}, args), "u8-vec-fill");
  const auto dl = al_len(d);
  if ((off < int64_t{0}) || (cnt < int64_t{0}) || (off > dl) || (cnt > (dl - off))) {
    return xae_raise("Index out of bounds");
  } else {
    const auto b = xae_expect_idx(al_nth(int64_t{3}, args), "u8-vec-fill");
    return u8_vec_fill(d, off, cnt, b);
  }
}

/// Recursive byte-range comparison helper for xae-b-u8-vec-eq-range.
[[nodiscard]] AlVal xae_u8_eq_range_loop(auto a, auto aoff, auto b, auto boff, auto i, auto cnt) {
  if (i >= cnt) {
    return true;
  } else if (!(al_vec_ref(a, (aoff + i)) == al_vec_ref(b, (boff + i)))) {
    return nullptr;
  } else {
    return xae_u8_eq_range_loop(a, aoff, b, boff, (i + int64_t{1}), cnt);
  }
}

/// Checked byte-range equality between two u8-vecs validating receivers and bounds.
[[nodiscard]] AlVal xae_b_u8_vec_eq_range(auto args, [[maybe_unused]] auto genv) {
  (void)(xae_arity_exact(args, int64_t{5}, "u8-vec-eq-range"));
  const auto a = xae_expect_u8vec(al_head(args), "u8-vec-eq-range");
  const auto b = xae_expect_u8vec(al_nth(int64_t{2}, args), "u8-vec-eq-range");
  const auto aoff = xae_expect_cidx(al_nth(int64_t{1}, args), "u8-vec-eq-range");
  const auto boff = xae_expect_cidx(al_nth(int64_t{3}, args), "u8-vec-eq-range");
  const auto cnt = xae_expect_cidx(al_nth(int64_t{4}, args), "u8-vec-eq-range");
  const auto al = al_len(a);
  const auto bl = al_len(b);
  if ((aoff < int64_t{0}) ||
    (boff < int64_t{0}) ||
    (cnt < int64_t{0}) ||
    (aoff > al) ||
    (boff > bl) ||
    (cnt > (al - aoff)) ||
    (cnt > (bl - boff))) {
    return xae_raise("Index out of bounds");
  } else {
    return xae_u8_eq_range_loop(a, aoff, b, boff, int64_t{0}, cnt);
  }
}

[[maybe_unused]] static const int xar_init_34 = []() -> int {
  (void)(xae_def_b(xae_b_u64, "u64", u64, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_35 = []() -> int {
  (void)(xae_def_b(xae_b_u64_to_i64, "u64->i64", u64_to_i64, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_36 = []() -> int {
  (void)(xae_def_b(xae_b_u64_not, "u64-not", u64_not, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_37 = []() -> int {
  (void)(xae_def_b(xae_b_u64_bswap, "u64-bswap", u64_bswap, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_38 = []() -> int {
  (void)(xae_def_b(xae_b_u64_add, "u64+", u64_plus_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_39 = []() -> int {
  (void)(xae_def_b(xae_b_u64_sub, "u64-", u64_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_40 = []() -> int {
  (void)(xae_def_b(xae_b_u64_mul, "u64*", u64_star_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_41 = []() -> int {
  (void)(xae_def_b(xae_b_u64_mulhi, "u64-mulhi", u64_mulhi, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_42 = []() -> int {
  (void)(xae_def_b(xae_b_u64_div, "u64-div", u64_div, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_43 = []() -> int {
  (void)(xae_def_b(xae_b_u64_rem, "u64-rem", u64_rem, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_44 = []() -> int {
  (void)(xae_def_b(xae_b_u64_add_carry, "u64-add-carry", u64_add_carry, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_45 = []() -> int {
  (void)(xae_def_b(xae_b_u64_sub_borrow, "u64-sub-borrow", u64_sub_borrow, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_46 = []() -> int {
  (void)(xae_def_b(xae_b_u64_and, "u64-and", u64_and, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_47 = []() -> int {
  (void)(xae_def_b(xae_b_u64_or, "u64-or", u64_or, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_48 = []() -> int {
  (void)(xae_def_b(xae_b_u64_xor, "u64-xor", u64_xor, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_49 = []() -> int {
  (void)(xae_def_b(xae_b_u64_shl, "u64-shl", u64_shl, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_50 = []() -> int {
  (void)(xae_def_b(xae_b_u64_shr, "u64-shr", u64_shr, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_51 = []() -> int {
  (void)(xae_def_b(xae_b_u64_sar, "u64-sar", u64_sar, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_52 = []() -> int {
  (void)(xae_def_b(xae_b_u64_rotl, "u64-rotl", u64_rotl, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_53 = []() -> int {
  (void)(xae_def_b(xae_b_u64_rotr, "u64-rotr", u64_rotr, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_54 = []() -> int {
  (void)(xae_def_b(xae_b_u64_eq, "u64=", u64_eq_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_55 = []() -> int {
  (void)(xae_def_b(xae_b_u64_lt, "u64<", u64_lt_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_56 = []() -> int {
  (void)(xae_def_b(xae_b_u64_le, "u64<=", u64_lt_x_eq_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_57 = []() -> int {
  (void)(xae_def_b(xae_b_u64_gt, "u64>", u64_gt_, any, any));
  return 0;
}();

[[maybe_unused]] static const int xar_init_58 = []() -> int {
  (void)(xae_def_b(xae_b_u64_ge, "u64>=", u64_gt_x_eq_, any, any));
  return 0;
}();

/// Registers the word builtins in the global binding map built by xae-make-env-ex.
[[nodiscard]] XaeSymMap xae_word_reg_builtins(XaeSymMap m) {
  return xae_reg_builtins(
    m,
    sexp(
      al_sym("bytes-u16-at"),
      al_sym("bytes-u56-at"),
      al_sym("bytes-u16be-at"),
      al_sym("bytes-u32be-at"),
      al_sym("fxmulhi"),
      al_sym("strbuf-push-u16!"),
      al_sym("strbuf-push-u32!"),
      al_sym("strbuf-push-u56!"),
      al_sym("strbuf-push-u64!"),
      al_sym("bytes-f64-at"),
      al_sym("bytes-f32-at"),
      al_sym("bytes-f64be-at"),
      al_sym("f64-vec-make"),
      al_sym("vec-make"),
      al_sym("bytes-ascii-upcase"),
      al_sym("bytes-ascii-downcase"),
      al_sym("bytes-xxh32"),
      al_sym("bytes-xxh64"),
      al_sym("bytes-xxh64-low"),
      al_sym("strbuf-push-f64!"),
      al_sym("strbuf-push-f32!"),
      al_sym("f64->bits"),
      al_sym("bits->f64"),
      al_sym("i64-popcnt"),
      al_sym("i64-ctz"),
      al_sym("i64-clz"),
      al_sym("crc32-ieee-str"),
      al_sym("crc32-ieee-u8-vec"),
      al_sym("adler32-update"),
      al_sym("adler32-combine"),
      al_sym("u8-vec-u16-at"),
      al_sym("u8-vec-u32-at"),
      al_sym("u8-vec-u56-at"),
      al_sym("u8-vec-set-u16"),
      al_sym("u8-vec-set-u32"),
      al_sym("u8-vec-set-u56"),
      al_sym("u8-vec-copy"),
      al_sym("u8-vec-fill"),
      al_sym("u8-vec-eq-range"),
      al_sym("u64"),
      al_sym("u64->i64"),
      al_sym("u64-not"),
      al_sym("u64-bswap"),
      al_sym("u64+"),
      al_sym("u64-"),
      al_sym("u64*"),
      al_sym("u64-mulhi"),
      al_sym("u64-div"),
      al_sym("u64-rem"),
      al_sym("u64-add-carry"),
      al_sym("u64-sub-borrow"),
      al_sym("u64-and"),
      al_sym("u64-or"),
      al_sym("u64-xor"),
      al_sym("u64-shl"),
      al_sym("u64-shr"),
      al_sym("u64-sar"),
      al_sym("u64-rotl"),
      al_sym("u64-rotr"),
      al_sym("u64="),
      al_sym("u64<"),
      al_sym("u64<="),
      al_sym("u64>"),
      al_sym("u64>=")
    )
  );
}

/// Last pure dispatch stage: the word builtins, else the unknown-builtin error.
[[nodiscard]] AlVal xae_dispatch_word(auto bname, auto arg_vals, auto genv) {
  const auto xar_case_k = bname;
  if (al_equal(xar_case_k, al_sym("bytes-u16-at"))) {
    return xae_b_bytes_u16_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-u56-at"))) {
    return xae_b_bytes_u56_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-u16be-at"))) {
    return xae_b_bytes_u16be_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-u32be-at"))) {
    return xae_b_bytes_u32be_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("fxmulhi"))) {
    return xae_b_fxmulhi(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u16!"))) {
    return xae_b_strbuf_push_u16(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u32!"))) {
    return xae_b_strbuf_push_u32(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u56!"))) {
    return xae_b_strbuf_push_u56(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-u64!"))) {
    return xae_b_strbuf_push_u64(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-f64-at"))) {
    return xae_b_bytes_f64_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-f32-at"))) {
    return xae_b_bytes_f32_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-f64be-at"))) {
    return xae_b_bytes_f64be_at(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("f64-vec-make"))) {
    return xae_b_f64_vec_make(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("vec-make"))) {
    return xae_b_vec_make(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-ascii-upcase"))) {
    return xae_b_bytes_ascii_upcase(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-ascii-downcase"))) {
    return xae_b_bytes_ascii_downcase(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bytes-xxh32"))) {
    return xae_b_bytes_xxh(arg_vals, "bytes-xxh32", al_sym("h32"));
  } else if (al_equal(xar_case_k, al_sym("bytes-xxh64"))) {
    return xae_b_bytes_xxh(arg_vals, "bytes-xxh64", al_sym("h64"));
  } else if (al_equal(xar_case_k, al_sym("bytes-xxh64-low"))) {
    return xae_b_bytes_xxh(arg_vals, "bytes-xxh64-low", al_sym("low"));
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-f64!"))) {
    return xae_b_strbuf_push_f64(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("strbuf-push-f32!"))) {
    return xae_b_strbuf_push_f32(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("f64->bits"))) {
    return xae_b_f64_to_bits(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("bits->f64"))) {
    return xae_b_bits_to_f64(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("i64-popcnt"))) {
    return xae_b_i64_popcnt(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("i64-ctz"))) {
    return xae_b_i64_ctz(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("i64-clz"))) {
    return xae_b_i64_clz(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("crc32-ieee-str"))) {
    return xae_b_crc32_ieee_str(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("crc32-ieee-u8-vec"))) {
    return xae_b_crc32_ieee_u8_vec(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("adler32-update"))) {
    return xae_b_adler32_update(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("adler32-combine"))) {
    return xae_b_adler32_combine(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u16-at"))) {
    return xae_u8_word_at(arg_vals, "u8-vec-u16-at", int64_t{2}, u8_vec_u16_at);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u32-at"))) {
    return xae_u8_word_at(arg_vals, "u8-vec-u32-at", int64_t{4}, u8_vec_u32_at);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-u56-at"))) {
    return xae_u8_word_at(arg_vals, "u8-vec-u56-at", int64_t{7}, u8_vec_u56_at);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u16"))) {
    return xae_u8_set_word(arg_vals, "u8-vec-set-u16", int64_t{2}, u8_vec_set_u16);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u32"))) {
    return xae_u8_set_word(arg_vals, "u8-vec-set-u32", int64_t{4}, u8_vec_set_u32);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-set-u56"))) {
    return xae_u8_set_word(arg_vals, "u8-vec-set-u56", int64_t{7}, u8_vec_set_u56);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-copy"))) {
    return xae_b_u8_vec_copy(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-fill"))) {
    return xae_b_u8_vec_fill(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u8-vec-eq-range"))) {
    return xae_b_u8_vec_eq_range(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64"))) {
    return xae_b_u64(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64->i64"))) {
    return xae_b_u64_to_i64(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-not"))) {
    return xae_b_u64_not(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-bswap"))) {
    return xae_b_u64_bswap(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64+"))) {
    return xae_b_u64_add(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-"))) {
    return xae_b_u64_sub(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64*"))) {
    return xae_b_u64_mul(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-mulhi"))) {
    return xae_b_u64_mulhi(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-div"))) {
    return xae_b_u64_div(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-rem"))) {
    return xae_b_u64_rem(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-add-carry"))) {
    return xae_b_u64_add_carry(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-sub-borrow"))) {
    return xae_b_u64_sub_borrow(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-and"))) {
    return xae_b_u64_and(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-or"))) {
    return xae_b_u64_or(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-xor"))) {
    return xae_b_u64_xor(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-shl"))) {
    return xae_b_u64_shl(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-shr"))) {
    return xae_b_u64_shr(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-sar"))) {
    return xae_b_u64_sar(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-rotl"))) {
    return xae_b_u64_rotl(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64-rotr"))) {
    return xae_b_u64_rotr(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64="))) {
    return xae_b_u64_eq(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64<"))) {
    return xae_b_u64_lt(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64<="))) {
    return xae_b_u64_le(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64>"))) {
    return xae_b_u64_gt(arg_vals, genv);
  } else if (al_equal(xar_case_k, al_sym("u64>="))) {
    return xae_b_u64_ge(arg_vals, genv);
  } else {
    return xae_raise(al_cat("Unknown builtin: ", al_str(bname)));
  }
}

