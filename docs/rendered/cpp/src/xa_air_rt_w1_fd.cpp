// [Alien pure view (cpp) | 27 fns, 0 structs | 0 effectful]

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
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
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
template <typename C> inline auto al_vec_from_list(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;
  else { (void)xs; return std::vector<AlVal>{}; }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

[[nodiscard]] AlVal xa_air_rt_w1f_crc_table_bytes();

/// Returns static data forms: the fd I/O error message and the 4 KiB CRC32C slicing table.
[[nodiscard]] AlVal xa_air_rt_w1f_data() {
  return al_list(
    sexp(al_sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"),
    al_list(al_sym("data"), "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes())
  );
}

/// Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
/// Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
[[nodiscard]] AlVal xa_air_rt_w1f_open_flags_routine() {
  return sexp(
    al_sym("routine"),
    "rt_w1f_flags",
    sexp(sexp(al_sym("af"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("mode"), al_sym("i64"), sexp(al_sym("and"), al_sym("af"), int64_t{3})),
        sexp(al_sym("kf"), al_sym("i64"), al_sym("mode"))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("af"), int64_t{4}), int64_t{0}),
        sexp(al_sym("set!"), al_sym("kf"), sexp(al_sym("or"), al_sym("kf"), int64_t{64}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("af"), int64_t{8}), int64_t{0}),
        sexp(al_sym("set!"), al_sym("kf"), sexp(al_sym("or"), al_sym("kf"), int64_t{128}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("af"), int64_t{16}), int64_t{0}),
        sexp(al_sym("set!"), al_sym("kf"), sexp(al_sym("or"), al_sym("kf"), int64_t{512}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("af"), int64_t{32}), int64_t{0}),
        sexp(al_sym("set!"), al_sym("kf"), sexp(al_sym("or"), al_sym("kf"), int64_t{1024}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("af"), int64_t{64}), int64_t{0}),
        sexp(
          al_sym("set!"),
          al_sym("kf"),
          sexp(
            al_sym("or"),
            al_sym("kf"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{0}),
              int64_t{131072},
              int64_t{32768}
            )
          )
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("or"),
          al_sym("kf"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{0}),
            int64_t{524288},
            int64_t{524288}
          )
        )
      )
    )
  );
}

/// Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_open_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_open",
    sexp(
      sexp(al_sym("path"), al_sym("val")),
      sexp(al_sym("flags"), al_sym("val")),
      sexp(al_sym("mode"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("flags")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("mode")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("af"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("flags")), int64_t{3})
        ),
        sexp(
          al_sym("am"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("mode")), int64_t{3})
        ),
        sexp(al_sym("kf"), al_sym("i64"), sexp(al_sym("call"), "rt_w1f_flags", al_sym("af"))),
        sexp(
          al_sym("cpath"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2}),
            int64_t{16}
          )
        ),
        sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
        sexp(
          al_sym("set!"),
          al_sym("rc"),
          sexp(
            al_sym("sys"),
            al_sym("openat"),
            int64_t{-100},
            al_sym("cpath"),
            al_sym("kf"),
            al_sym("am")
          )
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
      )
    )
  );
}

/// Returns fd-close routine: closes an open fd, returns 0 or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_close_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_close",
    sexp(sexp(al_sym("fd_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("rc"), al_sym("i64"), sexp(al_sym("sys"), al_sym("close"), al_sym("fd")))),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
        )
      )
    )
  );
}

/// Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_size_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_size",
    sexp(sexp(al_sym("fd_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("st"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{48})),
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_w1s_stat_fd", al_sym("fd"), al_sym("st"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("fsize"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("st"), int64_t{8})
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("fsize"), int64_t{3}))
          )
        )
      )
    )
  );
}

/// Returns fd-pread routine: positional read of up to len bytes, returns string.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_pread_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_pread",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("rlen"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{3})
        ),
        sexp(
          al_sym("off"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("off"), int64_t{0}),
          sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647})
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("rlen"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("rlen"), int64_t{0}),
        sexp(al_sym("ret"), sexp(al_sym("data"), "rt_d_empty"))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("rlen"), int64_t{67108864}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", al_sym("rlen"))),
          sexp(
            al_sym("buf"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
              int64_t{16}
            )
          ),
          sexp(al_sym("done"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("done"), al_sym("rlen")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("pread64"),
                  al_sym("fd"),
                  sexp(al_sym("+"), al_sym("buf"), al_sym("done")),
                  sexp(al_sym("-"), al_sym("rlen"), al_sym("done")),
                  sexp(al_sym("+"), al_sym("off"), al_sym("done"))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1s_io_err"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
            sexp(al_sym("set!"), al_sym("done"), sexp(al_sym("+"), al_sym("done"), al_sym("rc")))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("oo"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("oo")),
            int64_t{8},
            al_sym("done")
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("oo"), int64_t{16})),
            al_sym("done"),
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    )
  );
}

/// Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_pwrite_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_pwrite",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("data_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("data_v")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("off"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
        ),
        sexp(
          al_sym("co"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_v")), int64_t{2})
        ),
        sexp(
          al_sym("slen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("co")), int64_t{8})
        ),
        sexp(al_sym("buf"), al_sym("i64"), sexp(al_sym("+"), al_sym("co"), int64_t{16})),
        sexp(al_sym("done"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("done"), al_sym("slen")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("rc"),
              al_sym("i64"),
              sexp(
                al_sym("sys"),
                al_sym("pwrite64"),
                al_sym("fd"),
                sexp(al_sym("+"), al_sym("buf"), al_sym("done")),
                sexp(al_sym("-"), al_sym("slen"), al_sym("done")),
                sexp(al_sym("+"), al_sym("off"), al_sym("done"))
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
            sexp(al_sym("continue"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
          sexp(al_sym("set!"), al_sym("done"), sexp(al_sym("+"), al_sym("done"), al_sym("rc")))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("done"), int64_t{3}))
      )
    )
  );
}

/// Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_write_append_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_write_append",
    sexp(sexp(al_sym("fd_v"), al_sym("val")), sexp(al_sym("data_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("data_v")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("co"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_v")), int64_t{2})
        ),
        sexp(
          al_sym("slen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("co")), int64_t{8})
        ),
        sexp(al_sym("buf"), al_sym("i64"), sexp(al_sym("+"), al_sym("co"), int64_t{16})),
        sexp(al_sym("done"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("done"), al_sym("slen")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("rc"),
              al_sym("i64"),
              sexp(
                al_sym("sys"),
                al_sym("write"),
                al_sym("fd"),
                sexp(al_sym("+"), al_sym("buf"), al_sym("done")),
                sexp(al_sym("-"), al_sym("slen"), al_sym("done"))
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
            sexp(al_sym("continue"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
          sexp(al_sym("set!"), al_sym("done"), sexp(al_sym("+"), al_sym("done"), al_sym("rc")))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("done"), int64_t{3}))
      )
    )
  );
}

/// Returns fd-pread-u8 routine: positional read into a fresh u8-vec.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_pread_u8_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_pread_u8",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("rlen"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{3})
        ),
        sexp(
          al_sym("off"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("off"), int64_t{0}),
          sexp(al_sym("<"), al_sym("rlen"), int64_t{0}),
          sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647})
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("rlen"), int64_t{0}),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("call"),
            "rt_b_u8_vec_make",
            sexp(al_sym("fix-word"), int64_t{0}),
            sexp(al_sym("fix-word"), int64_t{0})
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("rlen"), int64_t{67108864}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("u8v"),
            al_sym("val"),
            sexp(
              al_sym("call"),
              "rt_b_u8_vec_make",
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rlen"), int64_t{3})),
              sexp(al_sym("fix-word"), int64_t{0})
            )
          ),
          sexp(
            al_sym("base"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("u8v")), int64_t{5}),
              int64_t{16}
            )
          ),
          sexp(al_sym("done"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("done"), al_sym("rlen")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("pread64"),
                  al_sym("fd"),
                  sexp(al_sym("+"), al_sym("base"), al_sym("done")),
                  sexp(al_sym("-"), al_sym("rlen"), al_sym("done")),
                  sexp(al_sym("+"), al_sym("off"), al_sym("done"))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1s_io_err"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
            sexp(al_sym("set!"), al_sym("done"), sexp(al_sym("+"), al_sym("done"), al_sym("rc")))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("u8v")), int64_t{5})
          ),
          int64_t{8},
          al_sym("done")
        ),
        sexp(al_sym("ret"), al_sym("u8v"))
      )
    )
  );
}

/// Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_pwrite_u8_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_pwrite_u8",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("buf_v"), al_sym("val")),
      sexp(al_sym("boff_v"), al_sym("val")),
      sexp(al_sym("blen_v"), al_sym("val")),
      sexp(al_sym("foff_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("bw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("buf_v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("bw"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w1f_bad_u8v")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("boff_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("blen_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("foff_v")), int64_t{7}),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_num"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("vp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("bw"), int64_t{5}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{0}),
              int64_t{248}
            ),
            int64_t{248}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w1f_bad_u8v")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("vlen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{8})
            ),
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
            ),
            sexp(
              al_sym("boff"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("boff_v")), int64_t{3})
            ),
            sexp(
              al_sym("blen"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("blen_v")), int64_t{3})
            ),
            sexp(
              al_sym("foff"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("foff_v")), int64_t{3})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("boff"), int64_t{0}),
              sexp(al_sym("<"), al_sym("blen"), int64_t{0}),
              sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("boff"), al_sym("blen")), al_sym("vlen"))
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_prim_oob"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("base"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), al_sym("bw"), int64_t{5}),
                  int64_t{16},
                  al_sym("boff")
                )
              ),
              sexp(al_sym("done"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("done"), al_sym("blen")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("rc"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("pwrite64"),
                      al_sym("fd"),
                      sexp(al_sym("+"), al_sym("base"), al_sym("done")),
                      sexp(al_sym("-"), al_sym("blen"), al_sym("done")),
                      sexp(al_sym("+"), al_sym("foff"), al_sym("done"))
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
                  sexp(al_sym("continue"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
                  sexp(
                    al_sym("ret"),
                    sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
                  )
                ),
                sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
                sexp(al_sym("set!"), al_sym("done"), sexp(al_sym("+"), al_sym("done"), al_sym("rc")))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("done"), int64_t{3}))
            )
          )
        )
      )
    )
  );
}

/// Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_fdatasync_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_fdatasync",
    sexp(sexp(al_sym("fd_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
        sexp(
          al_sym("set!"),
          al_sym("rc"),
          sexp(al_sym("sys"), al_sym("fdatasync"), al_sym("fd"))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
      )
    )
  );
}

/// Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_ftruncate_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_ftruncate",
    sexp(sexp(al_sym("fd_v"), al_sym("val")), sexp(al_sym("sz_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("sz_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("sz"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("sz_v")), int64_t{3})
        ),
        sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
        sexp(
          al_sym("set!"),
          al_sym("rc"),
          sexp(al_sym("sys"), al_sym("ftruncate"), al_sym("fd"), al_sym("sz"))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
      )
    )
  );
}

/// Shared fd-fallocate body: Linux fallocate(fd, mode, off, len) with EINTR retry, returning 0 or -errno (-EBADF for
/// an fd outside 0..2^31-1, -EINVAL for off < 0 or len <= 0, -ENOSYS on the Apple/Windows PAL).
[[nodiscard]] AlVal xa_air_rt_w1f_fallocate_routine() {
  return sexp(
    al_sym("routine"),
    "rt_w1f_fallocate",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val")),
      sexp(al_sym("mode"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("off"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
        ),
        sexp(
          al_sym("n"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{3})
        ),
        sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("off"), int64_t{0}),
          sexp(al_sym("<="), al_sym("n"), int64_t{0})
        ),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-22}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
        sexp(
          al_sym("set!"),
          al_sym("rc"),
          sexp(
            al_sym("sys"),
            al_sym("fallocate"),
            al_sym("fd"),
            al_sym("mode"),
            al_sym("off"),
            al_sym("n")
          )
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
      )
    )
  );
}

/// Returns fd-fallocate routine: mode 0 reserves the range and zero-extends the file size past it.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_fallocate_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_fallocate",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("tailcall"),
      "rt_w1f_fallocate",
      al_sym("fd_v"),
      al_sym("off_v"),
      al_sym("len_v"),
      int64_t{0}
    )
  );
}

/// Returns fd-fallocate-keep-size routine: FALLOC_FL_KEEP_SIZE (1) reserves blocks without moving EOF.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_fallocate_keep_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_fallocate_keep_size",
    sexp(
      sexp(al_sym("fd_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("tailcall"),
      "rt_w1f_fallocate",
      al_sym("fd_v"),
      al_sym("off_v"),
      al_sym("len_v"),
      int64_t{1}
    )
  );
}

/// Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_fsync_dir_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_fsync_dir",
    sexp(sexp(al_sym("path"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("cpath"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2}),
            int64_t{16}
          )
        ),
        sexp(
          al_sym("oflags"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{0}),
            int64_t{589824},
            int64_t{540672}
          )
        ),
        sexp(al_sym("fd"), al_sym("i64"), int64_t{-4})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), al_sym("fd"), int64_t{-4}),
        sexp(
          al_sym("set!"),
          al_sym("fd"),
          sexp(
            al_sym("sys"),
            al_sym("openat"),
            int64_t{-100},
            al_sym("cpath"),
            al_sym("oflags"),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("fd"), int64_t{3}))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
          sexp(al_sym("set!"), al_sym("rc"), sexp(al_sym("sys"), al_sym("fsync"), al_sym("fd")))
        ),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
        )
      )
    )
  );
}

/// Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
/// Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
[[nodiscard]] AlVal xa_air_rt_w1f_fd_flock_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_fd_flock",
    sexp(sexp(al_sym("fd_v"), al_sym("val")), sexp(al_sym("op_v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
          int64_t{0}
        ),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("op_v")), int64_t{7}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
        ),
        sexp(
          al_sym("op"),
          al_sym("i64"),
          sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("op_v")), int64_t{3})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("op"), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("op"), int64_t{-16}), int64_t{0})
        ),
        sexp(
          al_sym("ret"),
          sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-22}, int64_t{3}))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(sexp(al_sym("kop"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("op"), int64_t{1}), int64_t{0}),
          sexp(al_sym("set!"), al_sym("kop"), sexp(al_sym("or"), al_sym("kop"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("op"), int64_t{2}), int64_t{0}),
          sexp(al_sym("set!"), al_sym("kop"), sexp(al_sym("or"), al_sym("kop"), int64_t{2}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("op"), int64_t{4}), int64_t{0}),
          sexp(al_sym("set!"), al_sym("kop"), sexp(al_sym("or"), al_sym("kop"), int64_t{4}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("op"), int64_t{8}), int64_t{0}),
          sexp(al_sym("set!"), al_sym("kop"), sexp(al_sym("or"), al_sym("kop"), int64_t{8}))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("rc"), al_sym("i64"), int64_t{-4})),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
            sexp(
              al_sym("set!"),
              al_sym("rc"),
              sexp(al_sym("sys"), al_sym("flock"), al_sym("fd"), al_sym("kop"))
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
          )
        )
      )
    )
  );
}

/// Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
[[nodiscard]] AlVal xa_air_rt_w1f_crc_steps(auto c, auto k) {
  if (k >= int64_t{8}) {
    return c;
  } else {
    return xa_air_rt_w1f_crc_steps(
      al_if(((c & int64_t{1}) == int64_t{1}), [&]() { return (al_shr(c, int64_t{1}) ^ int64_t{2197175160LL}); }, [&]() { return al_shr(c, int64_t{1}); }),
      al_fx_add(k, int64_t{1})
    );
  }
}

/// Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
[[nodiscard]] AlVal xa_air_rt_w1f_crc_t0(auto i, auto acc) {
  if (i >= int64_t{256}) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1f_crc_t0(
      al_fx_add(i, int64_t{1}),
      al_cons(xa_air_rt_w1f_crc_steps(i, int64_t{0}), acc)
    );
  }
}

/// Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
[[nodiscard]] AlVal xa_air_rt_w1f_crc_next(auto prev, auto t0v, auto acc) {
  if (al_is_null(prev)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(prev);
    return xa_air_rt_w1f_crc_next(
      al_tail(prev),
      t0v,
      al_cons((al_shr(x, int64_t{8}) ^ al_at(t0v, (x & int64_t{255}))), acc)
    );
  }
}

/// Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
[[nodiscard]] AlVal xa_air_rt_w1f_crc_le_bytes(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    const auto w = al_head(ws);
    return xa_air_rt_w1f_crc_le_bytes(
      al_tail(ws),
      al_cons((al_shr(w, int64_t{24}) & int64_t{255}), al_cons((al_shr(w, int64_t{16}) & int64_t{255}), al_cons((al_shr(w, int64_t{8}) & int64_t{255}), al_cons((w & int64_t{255}), acc))))
    );
  }
}

/// Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
[[nodiscard]] AlVal xa_air_rt_w1f_crc_table_bytes() {
  const auto t0 = xa_air_rt_w1f_crc_t0(int64_t{0}, nullptr);
  const auto t0v = al_vec_from_list(t0);
  const auto t1 = xa_air_rt_w1f_crc_next(t0, t0v, nullptr);
  const auto t2 = xa_air_rt_w1f_crc_next(t1, t0v, nullptr);
  const auto t3 = xa_air_rt_w1f_crc_next(t2, t0v, nullptr);
  return al_reverse(xa_air_rt_w1f_crc_le_bytes(
    t3,
    xa_air_rt_w1f_crc_le_bytes(
      t2,
      xa_air_rt_w1f_crc_le_bytes(t1, xa_air_rt_w1f_crc_le_bytes(t0, nullptr))
    )
  ));
}

/// Portable CRC32C over raw bytes, chaining a finished CRC like dbt/crc32c-update: slicing-by-4 over the
/// `rt_d_w1f_crc32c_tab` table, then a byte loop. The fallback on AArch64 and on x86-64 without SSE4.2.
[[nodiscard]] AlVal xa_air_rt_w1f_crc32c_sw_routine() {
  return sexp(
    al_sym("routine"),
    "rt_crc32c_sw",
    sexp(
      sexp(al_sym("seed"), al_sym("i64")),
      sexp(al_sym("base"), al_sym("i64")),
      sexp(al_sym("len"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("crc"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("and"), al_sym("seed"), int64_t{4294967295LL}),
            int64_t{4294967295LL}
          )
        ),
        sexp(
          al_sym("tab"),
          al_sym("i64"),
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w1f_crc32c_tab"))
        ),
        sexp(al_sym("pos"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<="), sexp(al_sym("+"), al_sym("pos"), int64_t{4}), al_sym("len")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("x"),
              al_sym("i64"),
              sexp(
                al_sym("xor"),
                al_sym("crc"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("base"), al_sym("pos"))),
                    int64_t{0}
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("crc"),
            sexp(
              al_sym("xor"),
              sexp(
                al_sym("xor"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tab"), int64_t{3072})),
                    sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("x"), int64_t{255}), int64_t{2})
                  )
                ),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tab"), int64_t{2048})),
                    sexp(
                      al_sym("shl"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("x"), int64_t{8}), int64_t{255}),
                      int64_t{2}
                    )
                  )
                )
              ),
              sexp(
                al_sym("xor"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tab"), int64_t{1024})),
                    sexp(
                      al_sym("shl"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("x"), int64_t{16}), int64_t{255}),
                      int64_t{2}
                    )
                  )
                ),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), al_sym("tab")),
                    sexp(
                      al_sym("shl"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("x"), int64_t{24}), int64_t{255}),
                      int64_t{2}
                    )
                  )
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{4}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("pos"), al_sym("len")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("b"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("base"), al_sym("pos"))),
                  int64_t{0}
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("crc"),
            sexp(
              al_sym("xor"),
              sexp(al_sym("shr"), al_sym("crc"), int64_t{8}),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  sexp(al_sym("i64->ptr"), al_sym("tab")),
                  sexp(
                    al_sym("shl"),
                    sexp(al_sym("and"), sexp(al_sym("xor"), al_sym("crc"), al_sym("b")), int64_t{255}),
                    int64_t{2}
                  )
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("xor"),
          sexp(al_sym("and"), al_sym("crc"), int64_t{4294967295LL}),
          int64_t{4294967295LL}
        )
      )
    )
  );
}

/// CRC32C dispatcher over raw bytes: the SSE4.2 `rt_crc32c_hw` leaf when `rt_has_sse42` is 1, else the portable
/// `rt_crc32c_sw` loop (bit-identical, neither allocates). A flag still 0 (no static-ELF startup probe) is settled
/// first by the leaf's probe mode; the AArch64 stub returns its first argument, 0, so it keeps the portable loop.
[[nodiscard]] AlVal xa_air_rt_w1f_crc32c_raw_routine() {
  return sexp(
    al_sym("routine"),
    "rt_crc32c_raw",
    sexp(
      sexp(al_sym("seed"), al_sym("i64")),
      sexp(al_sym("base"), al_sym("i64")),
      sexp(al_sym("len"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("f"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sse42")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("f"), int64_t{0}),
        sexp(
          al_sym("set!"),
          al_sym("f"),
          sexp(al_sym("call"), "rt_crc32c_hw", int64_t{0}, int64_t{0}, int64_t{-1})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("f"), int64_t{1}),
        sexp(
          al_sym("tailcall"),
          "rt_crc32c_hw",
          sexp(al_sym("and"), al_sym("seed"), int64_t{4294967295LL}),
          al_sym("base"),
          al_sym("len")
        )
      ),
      sexp(al_sym("tailcall"), "rt_crc32c_sw", al_sym("seed"), al_sym("base"), al_sym("len"))
    )
  );
}

/// Pure CRC32C builtin for u8-vec: (crc32c-u8-vec seed buf off len) -> i64.
[[nodiscard]] AlVal xa_air_rt_w1f_crc32c_u8_vec_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_crc32c_u8_vec",
    sexp(
      sexp(al_sym("seed_v"), al_sym("val")),
      sexp(al_sym("buf_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("bw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("buf_v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("bw"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w1f_bad_u8v")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("seed_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{7}),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_num"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("vp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("bw"), int64_t{5}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{0}),
              int64_t{248}
            ),
            int64_t{248}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w1f_bad_u8v")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("vlen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{8})
            ),
            sexp(
              al_sym("seed"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("seed_v")), int64_t{3})
            ),
            sexp(
              al_sym("off"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
            ),
            sexp(
              al_sym("blen"),
              al_sym("i64"),
              sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{3})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("off"), int64_t{0}),
              sexp(al_sym("<"), al_sym("blen"), int64_t{0}),
              sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("off"), al_sym("blen")), al_sym("vlen"))
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_prim_oob"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("base"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), al_sym("bw"), int64_t{5}),
                  int64_t{16},
                  al_sym("off")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("blen"), int64_t{0}),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("fix-word"),
                  sexp(
                    al_sym("shl"),
                    sexp(al_sym("and"), al_sym("seed"), int64_t{4294967295LL}),
                    int64_t{3}
                  )
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("crc"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_crc32c_raw", al_sym("seed"), al_sym("base"), al_sym("blen"))
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("crc"), int64_t{3}))
              )
            )
          )
        )
      )
    )
  );
}

/// Pure CRC32C builtin for str: (crc32c-str seed s off len) -> i64.
[[nodiscard]] AlVal xa_air_rt_w1f_crc32c_str_routine() {
  return sexp(
    al_sym("routine"),
    "rt_b_crc32c_str",
    sexp(
      sexp(al_sym("seed_v"), al_sym("val")),
      sexp(al_sym("s_v"), al_sym("val")),
      sexp(al_sym("off_v"), al_sym("val")),
      sexp(al_sym("len_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("sw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s_v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("sw"), int64_t{7}), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("seed_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{7}),
            int64_t{0}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{7}),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_num"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("sp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("sw"), int64_t{2}))
          ),
          sexp(
            al_sym("slen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{8})
          ),
          sexp(
            al_sym("seed"),
            al_sym("i64"),
            sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("seed_v")), int64_t{3})
          ),
          sexp(
            al_sym("off"),
            al_sym("i64"),
            sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("off_v")), int64_t{3})
          ),
          sexp(
            al_sym("blen"),
            al_sym("i64"),
            sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("len_v")), int64_t{3})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("off"), int64_t{0}),
            sexp(al_sym("<"), al_sym("blen"), int64_t{0}),
            sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("off"), al_sym("blen")), al_sym("slen"))
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_prim_oob"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("base"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), al_sym("sw"), int64_t{2}),
                int64_t{16},
                al_sym("off")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("blen"), int64_t{0}),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("fix-word"),
                sexp(
                  al_sym("shl"),
                  sexp(al_sym("and"), al_sym("seed"), int64_t{4294967295LL}),
                  int64_t{3}
                )
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("crc"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_crc32c_raw", al_sym("seed"), al_sym("base"), al_sym("blen"))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("crc"), int64_t{3}))
            )
          )
        )
      )
    )
  );
}

/// Assembles all fd I/O and CRC32C routines into one flat list for the runtime linker.
[[nodiscard]] AlVal xa_air_rt_w1f_routines() {
  return al_list(
    xa_air_rt_w1f_open_flags_routine(),
    xa_air_rt_w1f_fd_open_routine(),
    xa_air_rt_w1f_fd_close_routine(),
    xa_air_rt_w1f_fd_size_routine(),
    xa_air_rt_w1f_fd_pread_routine(),
    xa_air_rt_w1f_fd_pwrite_routine(),
    xa_air_rt_w1f_fd_write_append_routine(),
    xa_air_rt_w1f_fd_pread_u8_routine(),
    xa_air_rt_w1f_fd_pwrite_u8_routine(),
    xa_air_rt_w1f_fd_fdatasync_routine(),
    xa_air_rt_w1f_fd_ftruncate_routine(),
    xa_air_rt_w1f_fd_fsync_dir_routine(),
    xa_air_rt_w1f_fd_flock_routine(),
    xa_air_rt_w1f_fallocate_routine(),
    xa_air_rt_w1f_fd_fallocate_routine(),
    xa_air_rt_w1f_fd_fallocate_keep_routine(),
    xa_air_rt_w1f_crc32c_sw_routine(),
    xa_air_rt_w1f_crc32c_raw_routine(),
    xa_air_rt_w1f_crc32c_u8_vec_routine(),
    xa_air_rt_w1f_crc32c_str_routine()
  );
}

