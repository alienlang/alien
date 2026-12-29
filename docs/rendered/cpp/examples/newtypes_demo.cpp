// [Alien pure view (cpp) | 18 fns, 0 structs | 0 effectful]

#include <any>
#include <concepts>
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
static_assert(sizeof(std::size_t) >= 8, "Alien C++20 render prelude requires a 64-bit target");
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

template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>)
    return al_int(std::string_view(x, sizeof(x) - 1));
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return al_int(std::string_view(x ? x : ""));
  else if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    std::size_t i = 0;
    while (i < x.size() && (x[i] == ' ' || x[i] == '\t' || x[i] == '\n' || x[i] == '\r')) ++i;
    const bool neg = i < x.size() && x[i] == '-';
    if (i < x.size() && (x[i] == '+' || x[i] == '-')) ++i;
    const uint64_t lim = neg ? 9223372036854775808ULL : 9223372036854775807ULL;
    uint64_t acc = 0;
    for (; i < x.size() && x[i] >= '0' && x[i] <= '9'; ++i) {
      const uint64_t d = static_cast<uint64_t>(x[i] - '0');
      if (acc > (lim - d) / 10) throw std::overflow_error("al_int: integer exceeds the C++20 view's 64-bit range");
      acc = acc * 10 + d;
    }
    return static_cast<int64_t>(neg ? 0ULL - acc : acc);
  }
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? al_int(x.sv) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline double al_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);
  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;
  else { (void)x; return 0.0; }
}
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
}
template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {
  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {
    using E = typename C::value_type;
    const int64_t k = al_int(idx);
    if (k >= 0 && k < static_cast<int64_t>(c.size())) {
      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));
      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));
      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);
    }
  } else { (void)idx; (void)v; }
  return c;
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
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }

// Alien `int` is an exact integer; this C++20 view spells it as 64-bit AlInt: int arithmetic is checked and
// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.
using AlInt = int64_t;

struct UserId { int64_t val; bool operator==(const UserId&) const = default; };

struct Port { int64_t val; bool operator==(const Port&) const = default; };

struct Buf { std::vector<int64_t> val; bool operator==(const Buf&) const = default; };

/// Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
[[nodiscard]] int64_t weight_of(UserId x);
[[nodiscard]] int64_t weight_of(int64_t x);
[[nodiscard]] int64_t weight_of(Port x);

// Alien trait Weight: statically monomorphized, zero runtime dispatch.
template <typename A>
concept Weight = requires(A weight_of_x) {
  { weight_of(weight_of_x) } -> std::convertible_to<int64_t>;
};

struct WeightDyn {
  virtual ~WeightDyn() = default;
  virtual int64_t weight_of() const = 0;
};

template <typename T>
struct WeightDynModel final : WeightDyn {
  T recv;
  explicit WeightDynModel(T r) : recv(std::move(r)) {}
  int64_t weight_of() const override {
    return ::weight_of(recv);
  }
};

template <typename T>
[[nodiscard]] inline std::shared_ptr<WeightDyn> make_weight_dyn(T x) {
  return std::make_shared<WeightDynModel<std::decay_t<T>>>(std::move(x));
}

struct Meters { double val; bool operator==(const Meters&) const = default; };

// Alien impl (Weight userid)
[[nodiscard]] int64_t weight_of(UserId x) {
  const auto v = x.val;
  if ((v >= int64_t{0}) && (v < int64_t{1000000})) {
    return (v + int64_t{10});
  } else {
    return int64_t{10};
  }
}

// Alien impl (Weight i64)
[[nodiscard]] int64_t weight_of(int64_t x) {
  if ((x >= int64_t{0}) && (x < int64_t{1000000})) {
    return (x + int64_t{100});
  } else {
    return int64_t{100};
  }
}

// Alien impl (Weight port)
[[nodiscard]] int64_t weight_of(Port x) {
  return x.val;
}

/// Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
[[nodiscard]] int64_t port_number(Port p) {
  const int64_t result = p.val;
  al_assert(((result >= int64_t{1}) && (result <= int64_t{65535})), "ensures");
  return result;
}

/// Increments a port below 65535 while preserving the Port refinement contract.
[[nodiscard]] Port bump_port(Port p) {
  al_assert((p.val < int64_t{65535}), "requires");
  return Port{(p.val + int64_t{1})};
}

/// Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
[[nodiscard]] int64_t sum_dyn_weights(std::shared_ptr<WeightDyn> a, std::shared_ptr<WeightDyn> b) {
  const int64_t result = (a->weight_of() + b->weight_of());
  al_assert(((result >= int64_t{2}) && (result <= int64_t{2100000})), "ensures");
  return result;
}

/// Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
// local
[[nodiscard]] int64_t buf_len(const Buf& b) {
  return al_len(b.val);
}

/// Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
// local
[[nodiscard]] int64_t buf_head(const Buf& b) {
  return al_vec_get_or(b.val, int64_t{0}, int64_t{0});
}

/// Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
// local
[[nodiscard]] Buf buf_set_head(Buf b, int64_t v) {
  if (al_len(b.val) > int64_t{0}) {
    return Buf{al_vec_set(b.val, int64_t{0}, v)};
  } else {
    return b;
  }
}

/// Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
[[nodiscard]] int64_t buf_roundtrip(Buf b, int64_t v) {
  const auto n = buf_len(b);
  const auto before = buf_head(b);
  const auto b2 = buf_set_head(b, v);
  const auto after = buf_head(b2);
  if ((n >= int64_t{0}) &&
    (n <= int64_t{1000000}) &&
    (before >= int64_t{-1000000}) &&
    (before <= int64_t{1000000}) &&
    (after >= int64_t{-1000000}) &&
    (after <= int64_t{1000000})) {
    return (n + (before + after));
  } else {
    return int64_t{0};
  }
}

/// Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
[[nodiscard]] AlInt pack_and_sum_dyn(UserId u, Port p) {
  return sum_dyn_weights(make_weight_dyn(u), make_weight_dyn(p));
}

/// Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
[[nodiscard]] int64_t verify_port_demo() {
  const int64_t result = port_number(bump_port(Port{int64_t{8080}}));
  al_assert(((result >= int64_t{1}) && (result <= int64_t{65535})), "ensures");
  return result;
}

/// Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
[[nodiscard]] int64_t verify_buf_demo() {
  return buf_roundtrip(
    Buf{std::vector<AlVal>{int64_t{10}, int64_t{20}, int64_t{30}}},
    int64_t{50}
  );
}

/// Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
// local
[[nodiscard]] Meters add_meters(Meters a, Meters b) {
  return Meters{(a.val + b.val)};
}

/// Scales a distance by a constant factor while preserving the nominal Meters type.
// local
[[nodiscard]] Meters scale_meters(Meters m, double k) {
  return Meters{(m.val * k)};
}

/// Computes the scaled distance in meters as an integer, shared by eval-demo and main.
// local
[[nodiscard]] int64_t demo_meters() {
  return al_int((scale_meters(add_meters(Meters{1.5}, Meters{2.5}), 3.0)).val);
}

/// Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
[[nodiscard]] std::vector<int64_t> eval_demo() {
  const auto uid = UserId{int64_t{7}};
  const auto uid2 = UserId{int64_t{12}};
  return std::vector<int64_t>{uid2.val, demo_meters(), verify_port_demo(), verify_buf_demo()};
}

/// Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
[[nodiscard]] std::vector<AlInt> main_() {
  const auto uid = UserId{int64_t{7}};
  const auto uid2 = UserId{int64_t{12}};
  return std::vector<AlInt>{
    uid2.val,
    demo_meters(),
    verify_port_demo(),
    weight_of(uid),
    weight_of(int64_t{7}),
    pack_and_sum_dyn(uid, Port{int64_t{8081}}),
    verify_buf_demo(),
  };
}

