// [Alien pure view (cpp) | 51 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Build tag-mismatch predicates for a list of word symbols against tag (0=fixnum, 2=str).
// local
[[nodiscard]] AlVal xa_acr_rn_tag_conds(auto vars, auto tag, auto acc) {
  if (al_is_null(vars)) {
    return al_reverse(acc);
  } else {
    return xa_acr_rn_tag_conds(
      al_tail(vars),
      tag,
      al_cons(xa_air_rt_tmpl_s2(
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("$__0"), int64_t{7}), al_sym("$__1")),
        sexp(al_sym("$__0"), al_sym("$__1")),
        al_head(vars),
        tag
      ), acc)
    );
  }
}

/// Emit a type-tag check that raises err-fn and executes ret-form on mismatch.
// local
[[nodiscard]] AlVal xa_acr_rn_chk_tag(auto vars, auto tag, auto err_fn, auto ret_form) {
  const auto cs = xa_acr_rn_tag_conds(vars, tag, nullptr);
  return xa_air_rt_tmpl_s3(
    sexp(
      al_sym("if"),
      al_sym("$__0"),
      sexp(al_sym("progn"), sexp(al_sym("call-void"), al_sym("$__1")), al_sym("$__2"))
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
    al_if(al_is_null(al_tail(cs)), [&]() { return al_head(cs); }, [&]() { return al_cons(al_sym("or"), cs); }),
    err_fn,
    ret_form
  );
}

/// Emit newfstatat mode/ino/dev decode into out_i (shared by android and portable fallback).
// local
[[nodiscard]] AlVal xa_acr_rn_lstat_store() {
  return sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("st_dev"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("buf"), int64_t{0})
      ),
      sexp(
        al_sym("maj"),
        al_sym("i64"),
        sexp(
          al_sym("or"),
          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st_dev"), int64_t{8}), int64_t{4095}),
          sexp(
            al_sym("and"),
            sexp(al_sym("shr"), al_sym("st_dev"), int64_t{32}),
            int64_t{4294963200LL}
          )
        )
      ),
      sexp(
        al_sym("min"),
        al_sym("i64"),
        sexp(
          al_sym("or"),
          sexp(al_sym("and"), al_sym("st_dev"), int64_t{255}),
          sexp(
            al_sym("and"),
            sexp(al_sym("shr"), al_sym("st_dev"), int64_t{12}),
            int64_t{4294967040LL}
          )
        )
      ),
      sexp(
        al_sym("mode"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{0}),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), al_sym("buf"), int64_t{24})
            ),
            int64_t{4294967295LL}
          ),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), al_sym("buf"), int64_t{16})
            ),
            int64_t{4294967295LL}
          )
        )
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("out_i")),
      int64_t{0},
      al_sym("mode")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("out_i")),
      int64_t{24},
      sexp(al_sym("load"), al_sym("i64"), al_sym("buf"), int64_t{8})
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("out_i")),
      int64_t{32},
      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("maj"), int64_t{32}), al_sym("min"))
    ),
    sexp(al_sym("ret"), int64_t{0})
  );
}

/// Emit unlink-if-same-socket check used on error/publish-failure paths in unix_listen.
// local
[[nodiscard]] AlVal xa_acr_rn_ux_unlink_same() {
  return sexp(
    al_sym("if"),
    sexp(
      al_sym("=="),
      sexp(al_sym("call"), "rt_acr_ux_lstat", al_sym("path_cstr"), al_sym("st_i")),
      int64_t{0}
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("cur_mode"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("st_i")),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("cur_ino"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("st_i")),
            int64_t{24}
          )
        ),
        sexp(
          al_sym("cur_dev"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("st_i")),
            int64_t{32}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("=="),
            sexp(al_sym("and"), al_sym("cur_mode"), int64_t{61440}),
            int64_t{49152}
          ),
          sexp(al_sym("=="), al_sym("cur_ino"), al_sym("ino")),
          sexp(al_sym("=="), al_sym("cur_dev"), al_sym("dev"))
        ),
        sexp(
          al_sym("sys-void"),
          al_sym("unlinkat"),
          int64_t{-100},
          al_sym("path_cstr"),
          int64_t{0}
        )
      )
    )
  );
}

/// Emit apple/portable SO_ERROR getsockopt verification.
// local
[[nodiscard]] AlVal xa_acr_rn_so_err_chk(auto fd_sym, auto err_i64, auto opt_i64, auto err_load, auto fail_form) {
  return xa_air_rt_tmpl_subst(
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("apple"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("<"),
              sexp(
                al_sym("call"),
                "rt_pal_getsockopt",
                al_sym("$__0"),
                int64_t{1},
                int64_t{4},
                al_sym("$__1"),
                al_sym("$__2")
              ),
              int64_t{0}
            ),
            sexp(al_sym("!="), sexp(al_sym("zext"), al_sym("i64"), al_sym("$__3")), int64_t{0})
          ),
          al_sym("$__4")
        )
      ),
      sexp(
        al_sym("portable"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("<"),
              sexp(
                al_sym("sys"),
                al_sym("getsockopt"),
                al_sym("$__0"),
                int64_t{1},
                int64_t{4},
                al_sym("$__1"),
                al_sym("$__2")
              ),
              int64_t{0}
            ),
            sexp(al_sym("!="), sexp(al_sym("zext"), al_sym("i64"), al_sym("$__3")), int64_t{0})
          ),
          al_sym("$__4")
        )
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3"), al_sym("$__4")),
    al_list(fd_sym, err_i64, opt_i64, err_load, fail_form)
  );
}

/// Emit Unix-domain optional millisecond deadline setup with custom on-err cleanup.
// local
[[nodiscard]] AlVal xa_acr_rn_ux_deadline(auto on_err) {
  return xa_air_rt_tmpl_s1(
    sexp(
      al_sym("if"),
      sexp(al_sym(">="), al_sym("tmo_ms"), int64_t{0}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_now_ns"))),
        sexp(al_sym("if"), sexp(al_sym("<"), al_sym("now"), int64_t{0}), al_sym("$__0")),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("dl"), al_sym("i64")), sexp(al_sym("ovf"), al_sym("b1"))),
          sexp(
            al_sym("add-ovf"),
            al_sym("now"),
            sexp(al_sym("*"), al_sym("tmo_ms"), int64_t{1000000})
          ),
          sexp(al_sym("if"), al_sym("ovf"), al_sym("$__0")),
          sexp(al_sym("set!"), al_sym("deadline"), al_sym("dl"))
        )
      )
    ),
    al_sym("$__0"),
    on_err
  );
}

/// Emit Unix-domain EAGAIN reactor wait with optional deadline.
// local
[[nodiscard]] AlVal xa_acr_rn_ux_eagain_wait(auto ev_mask, auto fail_var, auto fail_val) {
  return xa_air_rt_tmpl_s3(
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wms"), al_sym("i64"), int64_t{-1})),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("deadline"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("left"),
              al_sym("i64"),
              sexp(al_sym("-"), al_sym("deadline"), sexp(al_sym("call"), "rt_acr_now_ns"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("left"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("set!"), al_sym("$__0"), al_sym("$__1")),
              sexp(al_sym("break"))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("wms"),
            sexp(
              al_sym("sdiv"),
              sexp(al_sym("+"), al_sym("left"), int64_t{999999}),
              int64_t{1000000}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("wms"), int64_t{1}),
            sexp(al_sym("set!"), al_sym("wms"), int64_t{1})
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("ev"),
            al_sym("i64"),
            sexp(
              al_sym("call"),
              "rt_acr_reactor_wait_fd_key",
              al_sym("fd"),
              al_sym("$__2"),
              al_sym("wms"),
              sexp(
                al_sym("or"),
                sexp(al_sym("shl"), int64_t{1}, int64_t{62}),
                sexp(al_sym("+"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3}), int64_t{1})
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("ev"), int64_t{0}),
          sexp(al_sym("continue"))
        ),
        sexp(al_sym("set!"), al_sym("$__0"), al_sym("$__1")),
        sexp(al_sym("break"))
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
    fail_var,
    fail_val,
    ev_mask
  );
}

/// Emit TC+88/TC+312 cleanup and munmap for Unix-domain line reader buffer.
// local
[[nodiscard]] AlVal xa_acr_rn_ux_unmap_buf() {
  return sexp(
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{88})),
      int64_t{0},
      int64_t{0}
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{312})),
      int64_t{0},
      int64_t{0}
    ),
    sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("buf"), al_sym("cap"))
  );
}

/// Emit handle range rejection predicate for owned TCP/UDP table handles.
// local
[[nodiscard]] AlVal xa_acr_rn_h_bad_p(auto h_sym) {
  return xa_air_rt_tmpl_s1(
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("$__0"), int64_t{1048576}),
      sexp(al_sym("u>="), al_sym("$__0"), int64_t{1152921504606846976LL})
    ),
    al_sym("$__0"),
    h_sym
  );
}

/// Emit big-endian TCP/UDP port byte stores at offsets 2 and 3 of sockaddr sa-sym.
// local
[[nodiscard]] AlVal xa_acr_rn_sa_port(auto sa_sym) {
  return xa_air_rt_tmpl_s1(
    sexp(
      sexp(
        al_sym("store"),
        al_sym("i8"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{2},
        sexp(
          al_sym("trunc"),
          al_sym("i8"),
          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("port"), int64_t{8}), int64_t{255})
        )
      ),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{3},
        sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("and"), al_sym("port"), int64_t{255}))
      )
    ),
    al_sym("$__0"),
    sa_sym
  );
}

/// Emit the deadline+reactor wait statements inside a (let ((wdl i64 -1)) ...) block.
// local
[[nodiscard]] AlVal xa_acr_rn_net_wait_dl_body(auto ev, auto on_fail) {
  return xa_air_rt_tmpl_s2(
    sexp(
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("d2"), al_sym("i64")), sexp(al_sym("w2"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_acr_net_wait_dl", al_sym("deadline"), al_sym("tmo_ms")),
          sexp(al_sym("set!"), al_sym("deadline"), al_sym("d2")),
          sexp(al_sym("set!"), al_sym("wdl"), al_sym("w2"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
          sexp(al_sym("<"), al_sym("wdl"), int64_t{0})
        ),
        al_sym("$__0")
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("<="),
          sexp(
            al_sym("call"),
            "rt_acr_reactor_wait_fd_dl",
            al_sym("fd"),
            al_sym("$__1"),
            al_sym("wdl"),
            sexp(al_sym("+"), al_sym("th"), int64_t{1})
          ),
          int64_t{0}
        ),
        al_sym("$__0")
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1")),
    on_fail,
    ev
  );
}

/// Emit a full (let ((wdl i64 -1)) ...) deadline+reactor EAGAIN wait block.
// local
[[nodiscard]] AlVal xa_acr_rn_net_wait_dl(auto ev, auto on_fail) {
  return xa_air_rt_tmpl_s1(
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wdl"), al_sym("i64"), int64_t{-1})),
      sexp(al_sym("$@"), al_sym("$__0"))
    ),
    al_sym("$__0"),
    xa_acr_rn_net_wait_dl_body(ev, on_fail)
  );
}

/// Emit IPv4 or IPv6 TCP listen routine (with optional SO_REUSEPORT).
// local
[[nodiscard]] AlVal xa_acr_rn_tcp_listen_routine(auto name, auto v6, auto reuseport) {
  const auto af = (al_truthy(v6) ? int64_t{10} : int64_t{2});
  const auto sa_alloc = (al_truthy(v6) ? int64_t{32} : int64_t{16});
  const auto salen = (al_truthy(v6) ? int64_t{28} : int64_t{16});
  const auto bind_var = [&]() -> AlVal {
    if (al_truthy(v6)) {
      return sexp(
        al_sym("loopback"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("raw_p"), int64_t{0}),
          int64_t{0},
          int64_t{1}
        )
      );
    } else {
      return sexp(
        al_sym("bind_ip"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("raw_p"), int64_t{0}),
          int64_t{0},
          int64_t{16777343}
        )
      );
    }
  }();
  const auto rp_chk = [&]() -> AlVal {
    if (al_truthy(reuseport)) {
      return sexp(
        sexp(
          al_sym("if"),
          sexp(
            al_sym("<"),
            sexp(
              al_sym("sys"),
              al_sym("setsockopt"),
              al_sym("lfd"),
              int64_t{1},
              int64_t{15},
              al_sym("one_i"),
              int64_t{4}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("sys-void"), al_sym("close"), al_sym("lfd")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        )
      );
    } else {
      return nullptr;
    }
  }();
  const auto addr_set = [&]() -> AlVal {
    if (al_truthy(v6)) {
      return sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("loopback"), int64_t{0}),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          sexp(al_sym("i64->ptr"), al_sym("sa_i")),
          int64_t{23},
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{1})
        )
      );
    } else {
      return sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("sa_i")),
        int64_t{4},
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("bind_ip"))
      );
    }
  }();
  return xa_air_rt_tmpl_subst(
    sexp(
      al_sym("routine"),
      al_sym("$__0"),
      sexp(sexp(al_sym("port_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val")))),
        al_sym("$__1"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("raw_p"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3})),
            al_sym("$__2"),
            sexp(
              al_sym("port"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("raw_p"), int64_t{0}),
                sexp(al_sym("-"), int64_t{0}, al_sym("raw_p")),
                al_sym("raw_p")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("port"), int64_t{0}),
              sexp(al_sym(">"), al_sym("port"), int64_t{65535})
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("lfd"),
                al_sym("i64"),
                sexp(al_sym("sys"), al_sym("socket"), al_sym("$__3"), int64_t{526337}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("lfd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("one_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
                ),
                sexp(
                  al_sym("sa_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), al_sym("$__4")))
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("one_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("setsockopt"),
                al_sym("lfd"),
                int64_t{1},
                int64_t{2},
                al_sym("one_i"),
                int64_t{4}
              ),
              sexp(al_sym("$@"), al_sym("$__5")),
              sexp(
                al_sym("memset"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                al_sym("$__6")
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i16"), al_sym("$__3"))
              ),
              sexp(al_sym("$@"), al_sym("$__7")),
              al_sym("$__8"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("<"),
                  sexp(al_sym("sys"), al_sym("bind"), al_sym("lfd"), al_sym("sa_i"), al_sym("$__6")),
                  int64_t{0}
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("lfd")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("<"),
                  sexp(al_sym("sys"), al_sym("listen"), al_sym("lfd"), int64_t{4096}),
                  int64_t{0}
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("lfd")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(al_sym("tailcall"), "rt_acr_tcp_listen_publish", al_sym("lfd"), al_sym("$__6"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("$__0"),
      al_sym("$__1"),
      al_sym("$__2"),
      al_sym("$__3"),
      al_sym("$__4"),
      al_sym("$__5"),
      al_sym("$__6"),
      al_sym("$__7"),
      al_sym("$__8")
    ),
    al_list(
      name,
      xa_acr_rn_chk_tag(
        sexp(al_sym("pw")),
        int64_t{0},
        "rt_err_not_num",
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      bind_var,
      af,
      sa_alloc,
      rp_chk,
      salen,
      xa_acr_rn_sa_port(al_sym("sa_i")),
      addr_set
    )
  );
}

/// Emit shared non-blocking TCP connect deadline + connect/wait/publish tail.
// local
[[nodiscard]] AlVal xa_acr_rn_tcp_connect_tail(auto salen) {
  return xa_air_rt_tmpl_s1(
    sexp(
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_now_ns"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("now"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("tc"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{86400000}),
                  int64_t{86400000},
                  al_sym("tmo_ms")
                )
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("deadline"),
              sexp(al_sym("+"), al_sym("now"), sexp(al_sym("*"), al_sym("tc"), int64_t{1000000}))
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(al_sym("sys"), al_sym("connect"), al_sym("fd"), al_sym("sa_i"), al_sym("$__0"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
          sexp(al_sym("tailcall"), "rt_acr_tcp_fd_publish_stream", al_sym("fd"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-115}),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-114}),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-4})
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("call"),
                  "rt_acr_connect_wait",
                  al_sym("fd"),
                  al_sym("tmo_ms"),
                  al_sym("deadline")
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(al_sym("tailcall"), "rt_acr_tcp_fd_publish_stream", al_sym("fd"))
          )
        ),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    al_sym("$__0"),
    salen
  );
}

/// Emit IPv4 or IPv6 non-blocking TCP connect routine.
// local
[[nodiscard]] AlVal xa_acr_rn_tcp_connect_routine(auto name, auto v6) {
  const auto inner = [&]() -> AlVal {
    if (al_truthy(v6)) {
      return xa_air_rt_tmpl_s2(
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("sa_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
            )
          ),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("sa_i")),
            int64_t{0},
            int64_t{28}
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("call"),
                "rt_acr_parse_ipv6",
                sexp(al_sym("+"), al_sym("ho"), int64_t{16}),
                al_sym("hlen"),
                sexp(al_sym("+"), al_sym("sa_i"), int64_t{8})
              ),
              int64_t{0}
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("fd"),
                al_sym("i64"),
                sexp(al_sym("sys"), al_sym("socket"), int64_t{10}, int64_t{526337}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("one_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
                ),
                sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("one_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("setsockopt"),
                al_sym("fd"),
                int64_t{6},
                int64_t{1},
                al_sym("one_i"),
                int64_t{4}
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{10})
              ),
              sexp(al_sym("$@"), al_sym("$__0")),
              sexp(al_sym("$@"), al_sym("$__1"))
            )
          )
        ),
        sexp(al_sym("$__0"), al_sym("$__1")),
        xa_acr_rn_sa_port(al_sym("sa_i")),
        xa_acr_rn_tcp_connect_tail(int64_t{28})
      );
    } else {
      return xa_air_rt_tmpl_s2(
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("ip"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w2p_parse_ipv4",
                sexp(al_sym("+"), al_sym("ho"), int64_t{16}),
                al_sym("hlen")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("ip"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("fd"),
                al_sym("i64"),
                sexp(al_sym("sys"), al_sym("socket"), int64_t{2}, int64_t{526337}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("one_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
                ),
                sexp(
                  al_sym("sa_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
                ),
                sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("one_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("setsockopt"),
                al_sym("fd"),
                int64_t{6},
                int64_t{1},
                al_sym("one_i"),
                int64_t{4}
              ),
              sexp(
                al_sym("memset"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                int64_t{16}
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{2})
              ),
              sexp(al_sym("$@"), al_sym("$__0")),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{4},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("ip"))
              ),
              sexp(al_sym("$@"), al_sym("$__1"))
            )
          )
        ),
        sexp(al_sym("$__0"), al_sym("$__1")),
        xa_acr_rn_sa_port(al_sym("sa_i")),
        xa_acr_rn_tcp_connect_tail(int64_t{16})
      );
    }
  }();
  return xa_air_rt_tmpl_s4(
    sexp(
      al_sym("routine"),
      al_sym("$__0"),
      sexp(
        sexp(al_sym("host_str"), al_sym("val")),
        sexp(al_sym("port_val"), al_sym("val")),
        sexp(al_sym("timeout_ms_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("host_str"))),
          sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val"))),
          sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
        ),
        al_sym("$__1"),
        al_sym("$__2"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("ho"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw"), int64_t{2})),
            sexp(
              al_sym("hlen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8})
            ),
            sexp(al_sym("port"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3})),
            sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("port"), int64_t{1}),
              sexp(al_sym(">"), al_sym("port"), int64_t{65535})
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          al_sym("$__3")
        )
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3")),
    name,
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw")),
      int64_t{2},
      "rt_err_not_str",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("pw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    inner
  );
}

/// Emit EAGAIN reactor wait shared by sendfile prefix and file transfer loops.
// local
[[nodiscard]] AlVal xa_acr_rn_xfer_eagain_wait() {
  return sexp(
    al_sym("progn"),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
        sexp(al_sym("break"))
      )
    ),
    sexp(
      al_sym("let-mv"),
      sexp(sexp(al_sym("wr"), al_sym("i64")), sexp(al_sym("d2"), al_sym("i64"))),
      sexp(
        al_sym("call"),
        "rt_acr_reactor_wait_op",
        al_sym("fd"),
        int64_t{4},
        al_sym("deadline"),
        al_sym("tmo_ms"),
        sexp(al_sym("+"), al_sym("th"), int64_t{1}),
        int64_t{0}
      ),
      sexp(al_sym("set!"), al_sym("deadline"), al_sym("d2")),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("wr"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
          sexp(al_sym("break"))
        )
      )
    ),
    sexp(al_sym("continue"))
  );
}

/// Emit IPv4 sockaddr_in fill for UDP helpers (optionally setting af).
// local
[[nodiscard]] AlVal xa_acr_rn_udp_sa_v4(auto ip_expr, auto with_af) {
  const auto af_set = al_if(al_truthy(with_af), [&]() { return sexp(sexp(al_sym("set!"), al_sym("af"), int64_t{2})); }, [&]() { return nullptr; });
  return xa_air_rt_tmpl_s3(
    sexp(
      al_sym("progn"),
      sexp(al_sym("$@"), al_sym("$__0")),
      sexp(al_sym("set!"), al_sym("salen"), int64_t{16}),
      sexp(
        al_sym("store"),
        al_sym("i16"),
        sexp(al_sym("i64->ptr"), al_sym("sa_i")),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i16"), int64_t{2})
      ),
      sexp(al_sym("$@"), al_sym("$__1")),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("sa_i")),
        int64_t{4},
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("$__2"))
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
    af_set,
    xa_acr_rn_sa_port(al_sym("sa_i")),
    ip_expr
  );
}

/// Emit IPv6 sockaddr_in6 fill for UDP helpers (optionally setting af).
// local
[[nodiscard]] AlVal xa_acr_rn_udp_sa_v6(auto with_af) {
  const auto af_set = al_if(al_truthy(with_af), [&]() { return sexp(sexp(al_sym("set!"), al_sym("af"), int64_t{10})); }, [&]() { return nullptr; });
  return xa_air_rt_tmpl_s2(
    sexp(
      al_sym("progn"),
      sexp(al_sym("$@"), al_sym("$__0")),
      sexp(al_sym("set!"), al_sym("salen"), int64_t{28}),
      sexp(
        al_sym("store"),
        al_sym("i16"),
        sexp(al_sym("i64->ptr"), al_sym("sa_i")),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i16"), int64_t{10})
      ),
      sexp(al_sym("$@"), al_sym("$__1"))
    ),
    sexp(al_sym("$__0"), al_sym("$__1")),
    af_set,
    xa_acr_rn_sa_port(al_sym("sa_i"))
  );
}

/// Emit IPv4-then-IPv6 literal parse into sa_i with salen (and optional af) set.
// local
[[nodiscard]] AlVal xa_acr_rn_parse_udp_sa(auto err_ret, auto with_af) {
  return xa_air_rt_tmpl_s3(
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("ip4"),
          al_sym("i64"),
          sexp(
            al_sym("call"),
            "rt_w2p_parse_ipv4",
            sexp(al_sym("+"), al_sym("ho"), int64_t{16}),
            al_sym("hlen")
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("ip4"), int64_t{0}),
        al_sym("$__0"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("call"),
              "rt_acr_parse_ipv6",
              sexp(al_sym("+"), al_sym("ho"), int64_t{16}),
              al_sym("hlen"),
              sexp(al_sym("+"), al_sym("sa_i"), int64_t{8})
            ),
            int64_t{0}
          ),
          al_sym("$__1"),
          al_sym("$__2")
        )
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
    xa_acr_rn_udp_sa_v4(al_sym("ip4"), with_af),
    xa_acr_rn_udp_sa_v6(with_af),
    err_ret
  );
}

/// Emit msghdr msg_name/msg_namelen/msg_iov/msg_iovlen stores.
// local
[[nodiscard]] AlVal xa_acr_rn_mhdr_stores(auto mh, auto sa, auto salen, auto iov) {
  return xa_air_rt_tmpl_s4(
    sexp(
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{0},
        al_sym("$__1")
      ),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{8},
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("$__2"))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{16},
        al_sym("$__3")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("$__0")),
        int64_t{24},
        int64_t{1}
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3")),
    mh,
    sa,
    salen,
    iov
  );
}

/// Emit peer IP formatting expression from sockaddr family fam and base sa-sym.
// local
[[nodiscard]] AlVal xa_acr_rn_peer_ip(auto sa_sym) {
  return xa_air_rt_tmpl_s1(
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("fam"), int64_t{2}),
      sexp(al_sym("call"), "rt_acr_fmt_ipv4", sexp(al_sym("+"), al_sym("$__0"), int64_t{4})),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("fam"), int64_t{10}),
        sexp(al_sym("call"), "rt_acr_fmt_ipv6", sexp(al_sym("+"), al_sym("$__0"), int64_t{8})),
        sexp(al_sym("data"), "acr_d_reactor_empty")
      )
    ),
    al_sym("$__0"),
    sa_sym
  );
}

/// Emit 4-slot UDP batch slab cache pop loop.
// local
[[nodiscard]] AlVal xa_acr_rn_udp_slab_pop_loop() {
  return sexp(
    al_sym("while"),
    sexp(
      al_sym("and"),
      sexp(al_sym("<"), al_sym("s"), int64_t{4}),
      sexp(al_sym("=="), al_sym("slab"), int64_t{0})
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("p"),
          al_sym("i64"),
          sexp(
            al_sym("xchg"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("cbase"), sexp(al_sym("shl"), al_sym("s"), int64_t{3}))
            ),
            int64_t{0},
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("p"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("slab"), al_sym("p"))
      )
    ),
    sexp(al_sym("set!"), al_sym("s"), sexp(al_sym("+"), al_sym("s"), int64_t{1}))
  );
}

/// Emit 4-slot UDP batch slab cache return or munmap.
// local
[[nodiscard]] AlVal xa_acr_rn_udp_slab_release(auto cap_expr, auto idx_sym, auto outer_cbase_p) {
  const auto loop = xa_air_rt_tmpl_s1(
    sexp(
      al_sym("while"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<"), al_sym("$__0"), int64_t{4}),
        sexp(al_sym("=="), al_sym("kept"), int64_t{0})
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("_o"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
        sexp(
          al_sym("cas"),
          al_sym("i64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), al_sym("cbase"), sexp(al_sym("shl"), al_sym("$__0"), int64_t{3}))
          ),
          int64_t{0},
          int64_t{0},
          al_sym("slab")
        ),
        sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("set!"), al_sym("kept"), int64_t{1}))
      ),
      sexp(al_sym("set!"), al_sym("$__0"), sexp(al_sym("+"), al_sym("$__0"), int64_t{1}))
    ),
    al_sym("$__0"),
    idx_sym
  );
  if (al_truthy(outer_cbase_p)) {
    return xa_air_rt_tmpl_s3(
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("kept"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("$__0"), al_sym("i64"), int64_t{0})
        ),
        al_sym("$__1"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("kept"), int64_t{0}),
          sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("slab"), al_sym("$__2"))
        )
      ),
      sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
      idx_sym,
      loop,
      cap_expr
    );
  } else {
    return xa_air_rt_tmpl_s3(
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("kept"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("$__0"), int64_t{69632}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("cbase"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_udp_batch_cache")),
              sexp(al_sym("$__1"), al_sym("i64"), int64_t{0})
            ),
            al_sym("$__2")
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("kept"), int64_t{0}),
          sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("slab"), al_sym("$__0"))
        )
      ),
      sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")),
      cap_expr,
      idx_sym,
      loop
    );
  }
}

/// Emit the nofollow lstat helper and Unix-domain listen.
// local
[[nodiscard]] AlVal xa_acr_reactor_unix_listen_routines() {
  return xa_air_rt_tmpl_subst(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_ux_lstat",
      sexp(sexp(al_sym("cpath"), al_sym("i64")), sexp(al_sym("out_i"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("android"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{256}))),
            sexp(al_sym("memset"), al_sym("buf"), int64_t{0}, int64_t{256}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("rc"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sys"),
                    al_sym("newfstatat"),
                    int64_t{-100},
                    al_sym("cpath"),
                    sexp(al_sym("ptr->i64"), al_sym("buf")),
                    int64_t{256}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("rc"), int64_t{0}),
                sexp(al_sym("ret"), al_sym("rc"))
              ),
              al_sym("$__0")
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{256}))),
            sexp(al_sym("memset"), al_sym("buf"), int64_t{0}, int64_t{256}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("rc"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sys"),
                    al_sym("statx"),
                    int64_t{-100},
                    al_sym("cpath"),
                    int64_t{2304},
                    int64_t{2047},
                    sexp(al_sym("ptr->i64"), al_sym("buf"))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("out_i")),
                    int64_t{0},
                    sexp(
                      al_sym("and"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i16"), al_sym("buf"), int64_t{28})
                      ),
                      int64_t{65535}
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("out_i")),
                    int64_t{24},
                    sexp(al_sym("load"), al_sym("i64"), al_sym("buf"), int64_t{32})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("out_i")),
                    int64_t{32},
                    sexp(
                      al_sym("or"),
                      sexp(
                        al_sym("shl"),
                        sexp(
                          al_sym("zext"),
                          al_sym("i64"),
                          sexp(al_sym("load"), al_sym("i32"), al_sym("buf"), int64_t{136})
                        ),
                        int64_t{32}
                      ),
                      sexp(
                        al_sym("and"),
                        sexp(
                          al_sym("zext"),
                          al_sym("i64"),
                          sexp(al_sym("load"), al_sym("i32"), al_sym("buf"), int64_t{140})
                        ),
                        int64_t{4294967295LL}
                      )
                    )
                  ),
                  sexp(al_sym("ret"), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), al_sym("rc"), int64_t{-38}),
                  sexp(al_sym("=="), al_sym("rc"), int64_t{-1})
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("memset"), al_sym("buf"), int64_t{0}, int64_t{256}),
                  sexp(
                    al_sym("set!"),
                    al_sym("rc"),
                    sexp(
                      al_sym("sys"),
                      al_sym("newfstatat"),
                      int64_t{-100},
                      al_sym("cpath"),
                      sexp(al_sym("ptr->i64"), al_sym("buf")),
                      int64_t{256}
                    )
                  ),
                  sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), al_sym("$__1"))
                )
              ),
              sexp(al_sym("ret"), al_sym("rc"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_listen",
      sexp(sexp(al_sym("path"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("path")))),
        al_sym("$__2"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("slen"), int64_t{1}),
              sexp(al_sym(">"), al_sym("slen"), int64_t{107})
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("sfd"),
                al_sym("i64"),
                sexp(al_sym("sys"), al_sym("socket"), int64_t{1}, int64_t{526337}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("sfd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>="), al_sym("sfd"), int64_t{4096}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("sa"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{112}))
                ),
                sexp(
                  al_sym("st_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{48}))
                )
              ),
              sexp(al_sym("call-void"), "rt_w1s_fill_sockaddr", al_sym("sa"), al_sym("path")),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("path_cstr"), al_sym("i64"), sexp(al_sym("+"), al_sym("sa"), int64_t{2}))),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("<"),
                    sexp(al_sym("sys"), al_sym("bind"), al_sym("sfd"), al_sym("sa"), int64_t{110}),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("<"),
                    sexp(al_sym("call"), "rt_acr_ux_lstat", al_sym("path_cstr"), al_sym("st_i")),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("mode"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("st_i")),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("ino"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("st_i")),
                        int64_t{24}
                      )
                    ),
                    sexp(
                      al_sym("dev"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("st_i")),
                        int64_t{32}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("mode"), int64_t{61440}), int64_t{49152}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("or"),
                      sexp(
                        al_sym("<"),
                        sexp(
                          al_sym("sys"),
                          al_sym("fchmodat"),
                          int64_t{-100},
                          al_sym("path_cstr"),
                          int64_t{384},
                          int64_t{0}
                        ),
                        int64_t{0}
                      ),
                      sexp(
                        al_sym("<"),
                        sexp(al_sym("sys"), al_sym("listen"), al_sym("sfd"), int64_t{128}),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("progn"),
                      al_sym("$__3"),
                      sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("pub"),
                        al_sym("val"),
                        sexp(al_sym("call"), "rt_w1s_ux_fd_publish", al_sym("sfd"))
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("pub")), int64_t{7}),
                      al_sym("$__4")
                    ),
                    sexp(al_sym("ret"), al_sym("pub"))
                  )
                )
              )
            )
          )
        )
      )
    )
  ), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3"), al_sym("$__4")), al_list(
    xa_acr_rn_lstat_store(),
    xa_acr_rn_lstat_store(),
    xa_acr_rn_chk_tag(
      sexp(al_sym("w")),
      int64_t{2},
      "rt_err_not_str",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_ux_unlink_same(),
    xa_acr_rn_ux_unlink_same()
  ));
}

/// Emit Unix-domain connect and accept.
// local
[[nodiscard]] AlVal xa_acr_reactor_unix_connect_routines() {
  return xa_air_rt_tmpl_s3(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_unix_connect",
      sexp(sexp(al_sym("path"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("path")))),
        al_sym("$__0"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("slen"), int64_t{1}),
              sexp(al_sym(">"), al_sym("slen"), int64_t{107})
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("sfd"),
                al_sym("i64"),
                sexp(al_sym("sys"), al_sym("socket"), int64_t{1}, int64_t{526337}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("sfd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>="), al_sym("sfd"), int64_t{4096}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("sa"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{112}))
                ),
                sexp(al_sym("retries"), al_sym("i64"), int64_t{0})
              ),
              sexp(al_sym("call-void"), "rt_w1s_fill_sockaddr", al_sym("sa"), al_sym("path")),
              sexp(
                al_sym("while"),
                sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("rc"),
                      al_sym("i64"),
                      sexp(al_sym("sys"), al_sym("connect"), al_sym("sfd"), al_sym("sa"), int64_t{110})
                    )
                  ),
                  sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
                    sexp(al_sym("continue"))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), int64_t{-115}),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("ev"),
                          al_sym("i64"),
                          sexp(al_sym("call"), "rt_acr_reactor_wait_fd", al_sym("sfd"), int64_t{4}, int64_t{-1})
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("<="), al_sym("ev"), int64_t{0}),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                          sexp(al_sym("ret"), sexp(nullptr))
                        )
                      ),
                      sexp(
                        al_sym("let"),
                        sexp(
                          sexp(al_sym("so_err"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8})),
                          sexp(al_sym("optlen"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8}))
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i32"),
                          al_sym("so_err"),
                          int64_t{0},
                          sexp(al_sym("trunc"), al_sym("i32"), int64_t{0})
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i32"),
                          al_sym("optlen"),
                          int64_t{0},
                          sexp(al_sym("trunc"), al_sym("i32"), int64_t{4})
                        ),
                        al_sym("$__1"),
                        sexp(al_sym("break"))
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), int64_t{-11}),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("set!"),
                        al_sym("retries"),
                        sexp(al_sym("+"), al_sym("retries"), int64_t{1})
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym(">"), al_sym("retries"), int64_t{500}),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                          sexp(al_sym("ret"), sexp(nullptr))
                        )
                      ),
                      sexp(al_sym("call"), "rt_acr_reactor_wait_fd", al_sym("sfd"), int64_t{4}, int64_t{10}),
                      sexp(al_sym("continue"))
                    )
                  ),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(al_sym("tailcall"), "rt_w1s_ux_fd_publish", al_sym("sfd"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_accept",
      sexp(sexp(al_sym("h"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h")))),
        al_sym("$__2"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("lfd"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1s_ux_fd_get",
                sexp(al_sym("sar"), al_sym("hw"), int64_t{3}),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("lfd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("cfd"), al_sym("i64"), int64_t{-1})),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), int64_t{1}, int64_t{1}),
              sexp(
                al_sym("set!"),
                al_sym("cfd"),
                sexp(
                  al_sym("sys"),
                  al_sym("accept4"),
                  al_sym("lfd"),
                  int64_t{0},
                  int64_t{0},
                  int64_t{526336}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("cfd"), int64_t{-4}),
                sexp(al_sym("continue"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("cfd"), int64_t{-11}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("ev"),
                      al_sym("i64"),
                      sexp(
                        al_sym("call"),
                        "rt_acr_reactor_wait_fd_key",
                        al_sym("lfd"),
                        int64_t{1},
                        int64_t{-1},
                        sexp(
                          al_sym("or"),
                          sexp(al_sym("shl"), int64_t{1}, int64_t{62}),
                          sexp(al_sym("+"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3}), int64_t{1})
                        )
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("ev"), int64_t{0}),
                    sexp(al_sym("continue"))
                  ),
                  sexp(al_sym("set!"), al_sym("cfd"), int64_t{-1}),
                  sexp(al_sym("break"))
                )
              ),
              sexp(al_sym("break"))
            ),
            sexp(al_sym("call-void"), "rt_acr_reactor_del_fd", al_sym("lfd"), int64_t{1}),
            sexp(al_sym("sys-void"), al_sym("close"), al_sym("lfd")),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("cfd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(al_sym("tailcall"), "rt_w1s_ux_fd_publish", al_sym("cfd"))
          )
        )
      )
    )
  ), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")), xa_acr_rn_chk_tag(
    sexp(al_sym("w")),
    int64_t{2},
    "rt_err_not_str",
    sexp(al_sym("ret"), sexp(nullptr))
  ), xa_acr_rn_so_err_chk(
    al_sym("sfd"),
    sexp(al_sym("ptr->i64"), al_sym("so_err")),
    sexp(al_sym("ptr->i64"), al_sym("optlen")),
    sexp(al_sym("load"), al_sym("i32"), al_sym("so_err"), int64_t{0}),
    sexp(
      al_sym("progn"),
      sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), xa_acr_rn_chk_tag(
    sexp(al_sym("hw")),
    int64_t{0},
    "rt_err_not_num",
    sexp(al_sym("ret"), sexp(nullptr))
  ));
}

/// Emit the shared non-blocking Unix-domain line reader.
// local
[[nodiscard]] AlVal xa_acr_reactor_unix_read_routines() {
  return xa_air_rt_tmpl_subst(sexp(sexp(al_sym("routine"), "rt_acr_ux_read_line_impl", sexp(
    sexp(al_sym("h"), al_sym("val")),
    sexp(al_sym("max_b"), al_sym("i64")),
    sexp(al_sym("tmo_ms"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"), sexp(al_sym("let"), sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h")))), al_sym("$__0"), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("fd"),
      al_sym("i64"),
      sexp(
        al_sym("call"),
        "rt_w1s_ux_fd_get",
        sexp(al_sym("sar"), al_sym("hw"), int64_t{3}),
        int64_t{0}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base"))),
    sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1})
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{65520})),
    int64_t{0},
    sexp(al_sym("+"), al_sym("fd"), int64_t{1})
  ), al_sym("$__1"), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("cap"),
      al_sym("i64"),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("tmo_ms"), int64_t{0}),
        sexp(al_sym("+"), al_sym("max_b"), int64_t{1}),
        al_sym("max_b")
      )
    ),
    sexp(
      al_sym("buf"),
      al_sym("i64"),
      sexp(al_sym("call"), "rt_w1s_mmap_anon", al_sym("cap"), int64_t{1})
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<="), al_sym("buf"), int64_t{0}),
    sexp(
      al_sym("progn"),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{65520})),
        int64_t{0},
        int64_t{0}
      ),
      sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{88})),
    int64_t{0},
    al_sym("buf")
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{312})),
    int64_t{0},
    al_sym("cap")
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("n"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("got"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("failed"), al_sym("i64"), int64_t{0}),
      sexp(
        al_sym("peek_buf"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
      )
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("deadline"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("left"),
              al_sym("i64"),
              sexp(al_sym("-"), al_sym("deadline"), sexp(al_sym("call"), "rt_acr_now_ns"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("left"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
              sexp(al_sym("break"))
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("n"), al_sym("cap")),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
          sexp(al_sym("break"))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("rem_cap"), al_sym("i64"), sexp(al_sym("-"), al_sym("cap"), al_sym("n"))),
          sexp(
            al_sym("want"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("rem_cap"), int64_t{4096}),
              int64_t{4096},
              al_sym("rem_cap")
            )
          ),
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(
              al_sym("sys"),
              al_sym("recvfrom"),
              al_sym("fd"),
              al_sym("peek_buf"),
              al_sym("want"),
              int64_t{66},
              int64_t{0},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
          sexp(al_sym("continue"))
        ),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{-11}), al_sym("$__2")),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
            sexp(al_sym("break"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("deadline"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("failed"), int64_t{1})
            ),
            sexp(al_sym("break"))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("j"), al_sym("i64"), int64_t{0}),
            sexp(al_sym("found_nl"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("j"), al_sym("rc")),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("peek_buf")),
                    al_sym("j")
                  )
                ),
                int64_t{10}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("found_nl"), int64_t{1}),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("consume"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("found_nl"), int64_t{0}),
                  sexp(al_sym("+"), al_sym("j"), int64_t{1}),
                  al_sym("rc")
                )
              ),
              sexp(al_sym("off"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("c_err"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("off"), al_sym("consume")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("crc"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("recvfrom"),
                      al_sym("fd"),
                      sexp(al_sym("+"), sexp(al_sym("+"), al_sym("buf"), al_sym("n")), al_sym("off")),
                      sexp(al_sym("-"), al_sym("consume"), al_sym("off")),
                      int64_t{64},
                      int64_t{0},
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("crc"), int64_t{-4}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("and"), sexp(al_sym(">="), al_sym("deadline"), int64_t{0}), sexp(al_sym("<="), sexp(al_sym("-"), al_sym("deadline"), sexp(al_sym("call"), "rt_acr_now_ns")), int64_t{0})),
                      sexp(al_sym("progn"), sexp(al_sym("set!"), al_sym("c_err"), int64_t{1}), sexp(al_sym("break")))
                    ),
                    sexp(al_sym("continue"))
                  )
                ),
                sexp(al_sym("if"), sexp(al_sym("=="), al_sym("crc"), int64_t{-11}), al_sym("$__3")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<="), al_sym("crc"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("set!"), al_sym("c_err"), int64_t{1}),
                    sexp(al_sym("break"))
                  )
                ),
                sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("crc")))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("c_err"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("got"), int64_t{1}),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("found_nl"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), al_sym("j"))),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), al_sym("consume")))
          )
        )
      )
    ),
    sexp(al_sym("call-void"), "rt_acr_reactor_del_fd", al_sym("fd"), int64_t{1}),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{65520})),
      int64_t{0},
      int64_t{0}
    ),
    sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("!="), al_sym("failed"), int64_t{0}),
        sexp(al_sym("=="), al_sym("got"), int64_t{0})
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("$@"), al_sym("$__4")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym(">"), al_sym("n"), int64_t{0}),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i8"),
              sexp(al_sym("i64->ptr"), al_sym("buf")),
              sexp(al_sym("-"), al_sym("n"), int64_t{1})
            )
          ),
          int64_t{13}
        )
      ),
      sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("-"), al_sym("n"), int64_t{1}))
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("s"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("buf"), al_sym("n"))
        )
      ),
      sexp(al_sym("$@"), al_sym("$__5")),
      sexp(al_sym("ret"), al_sym("s"))
    )
  ))))))), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5")
  ), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_ux_deadline(
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{65520})),
          int64_t{0},
          int64_t{0}
        ),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    xa_acr_rn_ux_eagain_wait(int64_t{1}, al_sym("failed"), int64_t{1}),
    xa_acr_rn_ux_eagain_wait(int64_t{1}, al_sym("c_err"), int64_t{1}),
    xa_acr_rn_ux_unmap_buf(),
    xa_acr_rn_ux_unmap_buf()
  ));
}

/// Emit the line-read entry points, the shared writer, write entry points and close.
// local
[[nodiscard]] AlVal xa_acr_reactor_unix_write_routines() {
  return xa_air_rt_tmpl_subst(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_unix_read_line",
      sexp(sexp(al_sym("h"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_acr_ux_read_line_impl",
        al_sym("h"),
        int64_t{16777216},
        int64_t{-1}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_read_line_bounded",
      sexp(
        sexp(al_sym("h"), al_sym("val")),
        sexp(al_sym("max_bytes"), al_sym("val")),
        sexp(al_sym("timeout_ms"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("mw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_bytes"))),
          sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms")))
        ),
        al_sym("$__0"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("mb"), al_sym("i64"), sexp(al_sym("sar"), al_sym("mw"), int64_t{3})),
            sexp(al_sym("tm"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("mb"), int64_t{1}),
              sexp(al_sym(">"), al_sym("mb"), int64_t{16777216}),
              sexp(al_sym("<"), al_sym("tm"), int64_t{1}),
              sexp(al_sym(">"), al_sym("tm"), int64_t{60000})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_prim_oob"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_acr_ux_read_line_impl",
            al_sym("h"),
            al_sym("mb"),
            al_sym("tm")
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_ux_write_impl",
      sexp(
        sexp(al_sym("h"), al_sym("val")),
        sexp(al_sym("s"), al_sym("val")),
        sexp(al_sym("tmo_ms"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h"))),
          sexp(al_sym("sw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s")))
        ),
        al_sym("$__1"),
        al_sym("$__2"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1s_ux_fd_get",
                sexp(al_sym("sar"), al_sym("hw"), int64_t{3}),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1})),
            al_sym("$__3"),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("slen"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2})
                    ),
                    int64_t{8}
                  )
                ),
                sexp(al_sym("off"), al_sym("i64"), int64_t{0}),
                sexp(al_sym("ok"), al_sym("i64"), int64_t{1})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("off"), al_sym("slen")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("deadline"), int64_t{0}),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("<="),
                      sexp(al_sym("-"), al_sym("deadline"), sexp(al_sym("call"), "rt_acr_now_ns")),
                      int64_t{0}
                    ),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                      sexp(al_sym("break"))
                    )
                  )
                ),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("p"),
                      al_sym("i64"),
                      sexp(
                        al_sym("+"),
                        sexp(
                          al_sym("+"),
                          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{2}),
                          int64_t{16}
                        ),
                        al_sym("off")
                      )
                    ),
                    sexp(
                      al_sym("rc"),
                      al_sym("i64"),
                      sexp(
                        al_sym("sys"),
                        al_sym("sendto"),
                        al_sym("fd"),
                        al_sym("p"),
                        sexp(al_sym("-"), al_sym("slen"), al_sym("off")),
                        int64_t{16448},
                        int64_t{0},
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
                    sexp(al_sym("continue"))
                  ),
                  sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{-11}), al_sym("$__4")),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                      sexp(al_sym("break"))
                    )
                  ),
                  sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("rc")))
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_reactor_del_fd", al_sym("fd"), int64_t{1}),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("ok"), int64_t{0}),
                  sexp(al_sym("true")),
                  sexp(nullptr)
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_write",
      sexp(sexp(al_sym("h"), al_sym("val")), sexp(al_sym("s"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(al_sym("tailcall"), "rt_acr_ux_write_impl", al_sym("h"), al_sym("s"), int64_t{-1})
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_write_bounded",
      sexp(
        sexp(al_sym("h"), al_sym("val")),
        sexp(al_sym("s"), al_sym("val")),
        sexp(al_sym("timeout_ms"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms")))),
        al_sym("$__5"),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("tm"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("tm"), int64_t{1}),
              sexp(al_sym(">"), al_sym("tm"), int64_t{60000})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_prim_oob"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(al_sym("tailcall"), "rt_acr_ux_write_impl", al_sym("h"), al_sym("s"), al_sym("tm"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unix_close",
      sexp(sexp(al_sym("h"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_ux_sb_chk"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h")))),
        al_sym("$__6"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("uh"), al_sym("i64"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3})),
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_w1s_ux_fd_get", al_sym("uh"), int64_t{1})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(al_sym("sys-void"), al_sym("shutdown"), al_sym("fd"), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_acr_reactor_cancel_key",
            sexp(
              al_sym("or"),
              sexp(al_sym("shl"), int64_t{1}, int64_t{62}),
              sexp(al_sym("+"), al_sym("uh"), int64_t{1})
            )
          ),
          sexp(al_sym("call-void"), "rt_acr_reactor_del_fd", al_sym("fd"), int64_t{1}),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        )
      )
    )
  ), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5"),
    al_sym("$__6")
  ), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("mw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("sw")),
      int64_t{2},
      "rt_err_not_str",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_ux_deadline(
      sexp(
        al_sym("progn"),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    xa_acr_rn_ux_eagain_wait(int64_t{4}, al_sym("ok"), int64_t{0}),
    xa_acr_rn_chk_tag(
      sexp(al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ));
}

/// Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins.
[[nodiscard]] AlVal xa_acr_reactor_unix_routines() {
  return xa_acr_reactor_concat(
    al_list(
      xa_acr_reactor_unix_listen_routines(),
      xa_acr_reactor_unix_connect_routines(),
      xa_acr_reactor_unix_read_routines(),
      xa_acr_reactor_unix_write_routines()
    )
  );
}

/// Emit the owned handle table lock, publication, slot lookup and liveness checks.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_table_routines() {
  return xa_air_rt_tmpl_s2(sexp(sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_lock_ptr",
    sexp(sexp(al_sym("h"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("+"),
        sexp(al_sym("sym-addr"), "acr_tcp_fd_locks"),
        sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{63}), int64_t{6})
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_publish",
    sexp(sexp(al_sym("fd"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(al_sym("tailcall"), "rt_acr_tcp_fd_publish_kind", al_sym("fd"), int64_t{0})
  ), sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_publish_stream",
    sexp(sexp(al_sym("fd"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(al_sym("tailcall"), "rt_acr_tcp_fd_publish_kind", al_sym("fd"), int64_t{1})
  ), sexp(al_sym("routine"), "rt_acr_tcp_fd_publish_kind", sexp(sexp(al_sym("fd"), al_sym("i64")), sexp(al_sym("kind"), al_sym("i64"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
      sexp(al_sym("u>="), al_sym("fd"), int64_t{1048576})
    ),
    sexp(
      al_sym("progn"),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("fd"), int64_t{0}),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd"))
      ),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("init_lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_tcp_fd_lock")),
    sexp(al_sym("tp"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl"))
  ), sexp(al_sym("call-void"), "rt_spin_lock", al_sym("init_lk")), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("tbl"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("tp")), int64_t{0})
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("tbl"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("tbl"),
          sexp(
            al_sym("sys"),
            al_sym("mmap"),
            int64_t{0},
            int64_t{67108864},
            int64_t{3},
            int64_t{16418},
            int64_t{-1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<="), al_sym("tbl"), int64_t{0}),
            sexp(al_sym("u>"), al_sym("tbl"), int64_t{-4096})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("init_lk")),
            sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("impl"),
          sexp(
            al_sym("linux-kernel"),
            sexp(al_sym("call"), "rt_acr_madvise", al_sym("tbl"), int64_t{67108864}, int64_t{15})
          ),
          sexp(al_sym("portable"), sexp(al_sym("progn")))
        ),
        sexp(
          al_sym("impl"),
          sexp(al_sym("apple"), sexp(al_sym("progn"))),
          sexp(al_sym("android"), sexp(al_sym("progn"))),
          sexp(al_sym("windows"), sexp(al_sym("progn"))),
          sexp(
            al_sym("portable"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_opt_sbworker")),
                    int64_t{0}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("call"), "rt_acr_sys_membarrier", int64_t{16}, int64_t{0}),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("pins"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("mmap"),
                      int64_t{0},
                      int64_t{16384},
                      int64_t{3},
                      int64_t{34},
                      int64_t{-1},
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">"), al_sym("pins"), int64_t{0}),
                    sexp(al_sym("u<="), al_sym("pins"), int64_t{-4096})
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins_raw")),
                      int64_t{0},
                      al_sym("pins")
                    ),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins")),
                      int64_t{0},
                      al_sym("pins")
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(
          al_sym("store-rel"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("tp")),
          int64_t{0},
          al_sym("tbl")
        )
      )
    ),
    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("init_lk")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("start"),
          al_sym("i64"),
          sexp(al_sym("and"), al_sym("fd"), int64_t{1048575})
        ),
        sexp(al_sym("step"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("h"), al_sym("i64"), int64_t{-1})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("step"), int64_t{1048576}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("i"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(al_sym("+"), al_sym("start"), al_sym("step")),
                int64_t{1048575}
              )
            ),
            sexp(
              al_sym("ep"),
              al_sym("i64"),
              sexp(al_sym("+"), al_sym("tbl"), sexp(al_sym("shl"), al_sym("i"), int64_t{6}))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("ep")),
                int64_t{8}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("lk"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_tcp_fd_lock_ptr", al_sym("i"))
                )
              ),
              sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{8}),
                  int64_t{0}
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("gen"),
                      al_sym("i64"),
                      sexp(
                        al_sym("and"),
                        sexp(
                          al_sym("+"),
                          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{0}),
                          int64_t{1}
                        ),
                        int64_t{1099511627775LL}
                      )
                    ),
                    sexp(
                      al_sym("hip"),
                      al_sym("ptr"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_hi"))
                    ),
                    sexp(al_sym("want_hi"), al_sym("i64"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("gen"), int64_t{0}),
                    sexp(al_sym("set!"), al_sym("gen"), int64_t{1})
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(
                      al_sym("<"),
                      sexp(al_sym("load-acq"), al_sym("i64"), al_sym("hip"), int64_t{0}),
                      al_sym("want_hi")
                    ),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("cur_hi"),
                          al_sym("i64"),
                          sexp(al_sym("load-acq"), al_sym("i64"), al_sym("hip"), int64_t{0})
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym(">="), al_sym("cur_hi"), al_sym("want_hi")),
                        sexp(al_sym("break"))
                      ),
                      sexp(
                        al_sym("let-mv"),
                        sexp(sexp(al_sym("_oh"), al_sym("i64")), sexp(al_sym("ok_h"), al_sym("b1"))),
                        sexp(
                          al_sym("cas"),
                          al_sym("i64"),
                          al_sym("hip"),
                          int64_t{0},
                          al_sym("cur_hi"),
                          al_sym("want_hi")
                        ),
                        sexp(al_sym("if"), al_sym("ok_h"), sexp(al_sym("break")))
                      )
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{0},
                    al_sym("gen")
                  ),
                  sexp(al_sym("call-void"), "rt_acr_upb_spill_drop", al_sym("ep")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{16},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{24},
                    al_sym("kind")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{48},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{56},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("store-rel"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{8},
                    sexp(al_sym("+"), al_sym("fd"), int64_t{1})
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("h"),
                    sexp(al_sym("or"), al_sym("i"), sexp(al_sym("shl"), al_sym("gen"), int64_t{20}))
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk"))
            )
          )
        ),
        sexp(al_sym("if"), sexp(al_sym(">="), al_sym("h"), int64_t{0}), sexp(al_sym("break"))),
        sexp(al_sym("set!"), al_sym("step"), sexp(al_sym("+"), al_sym("step"), int64_t{1}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("h"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("h"), int64_t{3}))
      )
    )
  ))), sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_slot_locked",
    sexp(sexp(al_sym("h"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(al_sym("if"), al_sym("$__0"), sexp(al_sym("ret"), int64_t{0})),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("tbl"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("tbl"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("ep"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              al_sym("tbl"),
              sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{1048575}), int64_t{6})
            )
          ),
          sexp(
            al_sym("st"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{8})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{2097152}), int64_t{0}),
            sexp(
              al_sym("!="),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{0}),
              sexp(al_sym("shr"), al_sym("h"), int64_t{20})
            )
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("ret"), al_sym("ep"))
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_live_p",
    sexp(sexp(al_sym("h"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(al_sym("if"), al_sym("$__1"), sexp(al_sym("ret"), int64_t{0})),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("tbl"),
          al_sym("i64"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("tbl"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("ep"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              al_sym("tbl"),
              sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{1048575}), int64_t{6})
            )
          ),
          sexp(
            al_sym("st"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{8}
            )
          ),
          sexp(
            al_sym("gen"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{0}),
              sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st"), int64_t{2097152}), int64_t{0}),
              sexp(al_sym("=="), al_sym("gen"), sexp(al_sym("shr"), al_sym("h"), int64_t{20}))
            ),
            int64_t{1},
            int64_t{0}
          )
        )
      )
    )
  )), sexp(al_sym("$__0"), al_sym("$__1")), xa_acr_rn_h_bad_p(al_sym("h")), xa_acr_rn_h_bad_p(al_sym("h")));
}

/// Emit asymmetric-barrier per-worker hazard unpin helper.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_pin_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_fd_unpin_cur",
      nullptr,
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("pins"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins_raw")),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("pins"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("cw"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
                  ),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("cw"), int64_t{0}),
              sexp(
                al_sym("store-rel"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("+"),
                    al_sym("pins"),
                    sexp(
                      al_sym("shl"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cw")), int64_t{72}),
                      int64_t{6}
                    )
                  )
                ),
                int64_t{0},
                int64_t{0}
              )
            )
          )
        )
      )
    )
  );
}

/// Emit handle reference get and take routines.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_ref_routines() {
  return xa_air_rt_tmpl_s1(sexp(sexp(al_sym("routine"), "rt_acr_tcp_fd_get", sexp(sexp(al_sym("h"), al_sym("i64"))), al_sym("->"), sexp(al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("if"), al_sym("$__0"), sexp(al_sym("ret"), int64_t{-1})), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("tbl"),
      al_sym("i64"),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
        int64_t{0}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("tbl"), int64_t{0}),
    sexp(al_sym("ret"), int64_t{-1})
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("ep"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          al_sym("tbl"),
          sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{1048575}), int64_t{6})
        )
      ),
      sexp(al_sym("want_gen"), al_sym("i64"), sexp(al_sym("shr"), al_sym("h"), int64_t{20})),
      sexp(al_sym("fd_res"), al_sym("i64"), int64_t{-1}),
      sexp(al_sym("done"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), al_sym("done"), int64_t{0}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("st"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{8}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{2097152}), int64_t{0}),
            sexp(
              al_sym(">="),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st"), int64_t{23}), int64_t{268435455}),
              int64_t{268435454}
            )
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{0}
            ),
            al_sym("want_gen")
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("st"), int64_t{8388608}))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st"), int64_t{4194304}), int64_t{0}),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{24}),
                int64_t{1}
              ),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins")),
                  int64_t{0}
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("bc"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st"), int64_t{51}), int64_t{7})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("bc"), int64_t{4}),
                sexp(
                  al_sym("set!"),
                  al_sym("nxt"),
                  sexp(al_sym("+"), al_sym("nxt"), int64_t{2251799813685248LL})
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("cw_p"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(
                          al_sym("i64->ptr"),
                          sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
                        ),
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("cw_p"), int64_t{0}),
                    sexp(
                      al_sym("let*"),
                      sexp(
                        sexp(
                          al_sym("ow"),
                          al_sym("i64"),
                          sexp(
                            al_sym("+"),
                            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cw_p")), int64_t{72}),
                            int64_t{1}
                          )
                        ),
                        sexp(
                          al_sym("rfd"),
                          al_sym("i64"),
                          sexp(al_sym("-"), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{1})
                        ),
                        sexp(
                          al_sym("fdst_p"),
                          al_sym("i64"),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym("u<"), al_sym("rfd"), int64_t{1048576}),
                            sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_reactor_fdst")), int64_t{0}),
                            int64_t{0}
                          )
                        ),
                        sexp(
                          al_sym("cell"),
                          al_sym("i64"),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym("!="), al_sym("fdst_p"), int64_t{0}),
                            sexp(al_sym("and"), sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("+"), sexp(al_sym("+"), al_sym("fdst_p"), int64_t{16}), sexp(al_sym("shl"), al_sym("rfd"), int64_t{6}))), int64_t{0}), int64_t{65535}),
                            int64_t{0}
                          )
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym(">"), al_sym("ow"), int64_t{0}),
                          sexp(al_sym("<="), al_sym("ow"), int64_t{256})
                        ),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("or"),
                            sexp(al_sym("=="), al_sym("cell"), al_sym("ow")),
                            sexp(al_sym("and"), sexp(al_sym("=="), al_sym("cell"), int64_t{0}), sexp(al_sym(">="), al_sym("bc"), int64_t{5}))
                          ),
                          sexp(
                            al_sym("set!"),
                            al_sym("nxt"),
                            sexp(al_sym("or"), al_sym("nxt"), sexp(al_sym("or"), int64_t{4194304}, sexp(al_sym("shl"), al_sym("ow"), int64_t{54})))
                          ),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym("and"), sexp(al_sym("=="), al_sym("cell"), int64_t{0}), sexp(al_sym("<"), al_sym("bc"), int64_t{5})),
                            sexp(al_sym("set!"), al_sym("nxt"), sexp(al_sym("+"), al_sym("nxt"), int64_t{2251799813685248LL}))
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
            sexp(
              al_sym("cas"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{8},
              al_sym("st"),
              al_sym("nxt")
            ),
            sexp(
              al_sym("if"),
              al_sym("ok"),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("g2"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ep")),
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("g2"), al_sym("want_gen")),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("set!"),
                      al_sym("fd_res"),
                      sexp(al_sym("-"), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{1})
                    ),
                    sexp(al_sym("set!"), al_sym("done"), int64_t{1})
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("call-void"),
                      "rt_acr_tcp_fd_put",
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("and"), al_sym("h"), int64_t{1048575}),
                        sexp(al_sym("shl"), al_sym("g2"), int64_t{20})
                      )
                    ),
                    sexp(al_sym("ret"), int64_t{-1})
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(al_sym("ret"), al_sym("fd_res"))
  ))), sexp(
    al_sym("routine"),
    "rt_acr_tcp_fd_take",
    sexp(sexp(al_sym("h"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("lk"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_acr_tcp_fd_lock_ptr", al_sym("h"))
        )
      ),
      sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ep"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("fd_res"), al_sym("i64"), int64_t{-1}),
          sexp(al_sym("was_pinned"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("done"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), al_sym("done"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("ep"),
            sexp(al_sym("call"), "rt_acr_tcp_fd_slot_locked", al_sym("h"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("ep"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
              sexp(al_sym("ret"), int64_t{-1})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("st"),
                al_sym("i64"),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ep")),
                  int64_t{8}
                )
              )
            ),
            sexp(
              al_sym("let-mv"),
              sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
              sexp(
                al_sym("cas"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("ep")),
                int64_t{8},
                al_sym("st"),
                sexp(al_sym("+"), sexp(al_sym("or"), al_sym("st"), int64_t{2097152}), int64_t{8388608})
              ),
              sexp(
                al_sym("if"),
                al_sym("ok"),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("=="),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{24}),
                      int64_t{2}
                    ),
                    sexp(al_sym("call-void"), "rt_acr_upb_spill_drop", al_sym("ep"))
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("was_pinned"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{4194304}), int64_t{0}),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st"), int64_t{54}), int64_t{511}),
                      int64_t{0}
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("fd_res"),
                    sexp(al_sym("-"), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{1})
                  ),
                  sexp(al_sym("set!"), al_sym("done"), int64_t{1})
                )
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("was_pinned"), int64_t{0}),
            sexp(al_sym("<="), al_sym("was_pinned"), int64_t{256})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("cw_c"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
                  ),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("my_ow"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("cw_c"), int64_t{0}),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("cw_c")),
                      int64_t{72}
                    ),
                    int64_t{1}
                  ),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("was_pinned"), al_sym("my_ow")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("pins"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins_raw")),
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("pins"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("<"),
                        sexp(al_sym("call"), "rt_acr_sys_membarrier", int64_t{8}, int64_t{0}),
                        int64_t{0}
                      ),
                      sexp(
                        al_sym("let"),
                        sexp(
                          sexp(
                            al_sym("ts"),
                            al_sym("i64"),
                            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
                          )
                        ),
                        sexp(
                          al_sym("store-rel"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins")),
                          int64_t{0},
                          int64_t{0}
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("ts")),
                          int64_t{0},
                          int64_t{0}
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("ts")),
                          int64_t{8},
                          int64_t{1000000}
                        ),
                        sexp(al_sym("sys-void"), al_sym("nanosleep"), al_sym("ts"), int64_t{0})
                      )
                    ),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("ps"),
                          al_sym("i64"),
                          sexp(
                            al_sym("+"),
                            al_sym("pins"),
                            sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("was_pinned"), int64_t{1}), int64_t{6})
                          )
                        ),
                        sexp(al_sym("sp"), al_sym("i64"), int64_t{0})
                      ),
                      sexp(
                        al_sym("while"),
                        sexp(
                          al_sym("=="),
                          sexp(
                            al_sym("load-acq"),
                            al_sym("i64"),
                            sexp(al_sym("i64->ptr"), al_sym("ps")),
                            int64_t{0}
                          ),
                          al_sym("h")
                        ),
                        sexp(al_sym("set!"), al_sym("sp"), sexp(al_sym("+"), al_sym("sp"), int64_t{1})),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym(">="), al_sym("sp"), int64_t{1024}),
                          sexp(
                            al_sym("progn"),
                            sexp(al_sym("sys-void"), al_sym("sched_yield")),
                            sexp(al_sym("set!"), al_sym("sp"), int64_t{0})
                          ),
                          sexp(al_sym("spin-hint"))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("ret"), al_sym("fd_res"))
      )
    )
  )), al_sym("$__0"), xa_acr_rn_h_bad_p(al_sym("h")));
}

/// Emit handle reference release (split cold closing path from fast register-only CAS) and deadline helper.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_put_routines() {
  return xa_air_rt_tmpl_s1(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_fd_put_close",
      sexp(sexp(al_sym("h"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("tbl"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ep"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              al_sym("tbl"),
              sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{1048575}), int64_t{6})
            )
          ),
          sexp(al_sym("want_gen"), al_sym("i64"), sexp(al_sym("shr"), al_sym("h"), int64_t{20})),
          sexp(
            al_sym("lk"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_tcp_fd_lock_ptr", al_sym("h"))
          ),
          sexp(al_sym("done"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), al_sym("done"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("cfd"), al_sym("i64"), int64_t{-1}),
              sexp(
                al_sym("dgram"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{24}),
                    int64_t{2}
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("st2"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{8}
                  )
                ),
                sexp(
                  al_sym("refs2"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st2"), int64_t{23}), int64_t{268435455})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st2"), int64_t{2097151}), int64_t{0}),
                  sexp(al_sym("=="), al_sym("refs2"), int64_t{0}),
                  sexp(
                    al_sym("!="),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{0}),
                    al_sym("want_gen")
                  )
                ),
                sexp(al_sym("set!"), al_sym("done"), int64_t{1}),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st2"), int64_t{2097152}), int64_t{0}),
                    sexp(al_sym("=="), al_sym("refs2"), int64_t{1})
                  ),
                  sexp(
                    al_sym("let-mv"),
                    sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                    sexp(
                      al_sym("cas"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ep")),
                      int64_t{8},
                      al_sym("st2"),
                      int64_t{0}
                    ),
                    sexp(
                      al_sym("if"),
                      al_sym("ok"),
                      sexp(
                        al_sym("progn"),
                        sexp(al_sym("call-void"), "rt_acr_upb_spill_drop", al_sym("ep")),
                        sexp(
                          al_sym("set!"),
                          al_sym("cfd"),
                          sexp(al_sym("-"), sexp(al_sym("and"), al_sym("st2"), int64_t{2097151}), int64_t{1})
                        ),
                        sexp(al_sym("set!"), al_sym("done"), int64_t{1})
                      )
                    )
                  ),
                  sexp(
                    al_sym("let-mv"),
                    sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                    sexp(
                      al_sym("cas"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ep")),
                      int64_t{8},
                      al_sym("st2"),
                      sexp(al_sym("-"), al_sym("st2"), int64_t{8388608})
                    ),
                    sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("set!"), al_sym("done"), int64_t{1}))
                  )
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("cfd"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_reactor_del_fd", al_sym("cfd"), al_sym("dgram")),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd"))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_fd_put",
      sexp(sexp(al_sym("h"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("if"), al_sym("$__0"), sexp(al_sym("ret"))),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("tbl"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("tbl"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("ep"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                al_sym("tbl"),
                sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("h"), int64_t{1048575}), int64_t{6})
              )
            ),
            sexp(al_sym("want_gen"), al_sym("i64"), sexp(al_sym("shr"), al_sym("h"), int64_t{20}))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), int64_t{1}, int64_t{1}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("st"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{8}
                  )
                ),
                sexp(
                  al_sym("refs"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st"), int64_t{23}), int64_t{268435455})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{0}),
                  sexp(al_sym("=="), al_sym("refs"), int64_t{0}),
                  sexp(
                    al_sym("!="),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ep")),
                      int64_t{0}
                    ),
                    al_sym("want_gen")
                  )
                ),
                sexp(al_sym("ret"))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{2097152}), int64_t{0}),
                  sexp(al_sym("=="), al_sym("refs"), int64_t{1})
                ),
                sexp(al_sym("tailcall"), "rt_acr_tcp_fd_put_close", al_sym("h"))
              ),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                sexp(
                  al_sym("cas"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ep")),
                  int64_t{8},
                  al_sym("st"),
                  sexp(al_sym("-"), al_sym("st"), int64_t{8388608})
                ),
                sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("ret")))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_net_wait_dl",
      sexp(sexp(al_sym("deadline"), al_sym("i64")), sexp(al_sym("tmo_ms"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_now_ns"))),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("now"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{-1}, int64_t{-1})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("dl0"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("deadline"), int64_t{0}),
                sexp(
                  al_sym("+"),
                  al_sym("now"),
                  sexp(
                    al_sym("*"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{86400000}),
                      int64_t{86400000},
                      al_sym("tmo_ms")
                    ),
                    int64_t{1000000}
                  )
                ),
                al_sym("deadline")
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("left"), al_sym("i64"), sexp(al_sym("-"), al_sym("dl0"), al_sym("now")))),
            sexp(
              al_sym("if"),
              sexp(al_sym("<="), al_sym("left"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{-1}, int64_t{-1})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("wms"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sdiv"),
                    sexp(al_sym("+"), al_sym("left"), int64_t{999999}),
                    int64_t{1000000}
                  )
                )
              ),
              sexp(
                al_sym("ret"),
                al_sym("dl0"),
                sexp(
                  al_sym("+"),
                  al_sym("now"),
                  sexp(
                    al_sym("*"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("wms"), int64_t{1}),
                      int64_t{1},
                      al_sym("wms")
                    ),
                    int64_t{1000000}
                  )
                )
              )
            )
          )
        )
      )
    )
  ), al_sym("$__0"), xa_acr_rn_h_bad_p(al_sym("h")));
}

/// Emit the owner-epoch CAS that lib/acr_tls.aln uses to reject stale or handed-off TLS connection states.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_owner_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_owner_cas",
      sexp(
        sexp(al_sym("fd_val"), al_sym("val")),
        sexp(al_sym("lane_val"), al_sym("val")),
        sexp(al_sym("expect_val"), al_sym("val")),
        sexp(al_sym("new_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
          sexp(al_sym("lw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lane_val"))),
          sexp(al_sym("ew"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("expect_val"))),
          sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("new_val")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("or"), sexp(al_sym("or"), al_sym("fw"), al_sym("ew")), al_sym("nw")),
              int64_t{7}
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("lw"), int64_t{8}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym(">"), al_sym("ew"), int64_t{-16}),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("nw"), int64_t{-8}),
                sexp(
                  al_sym("or"),
                  sexp(al_sym(">"), al_sym("nw"), int64_t{-16}),
                  sexp(al_sym("!="), al_sym("nw"), sexp(al_sym("-"), al_sym("ew"), int64_t{8}))
                )
              )
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("lw"), int64_t{0}),
                sexp(al_sym("!="), al_sym("lw"), int64_t{16})
              ),
              sexp(al_sym("<"), al_sym("ew"), int64_t{0}),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("nw"), int64_t{-8}),
                sexp(
                  al_sym("not"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), al_sym("lw"), int64_t{0}),
                    sexp(al_sym("=="), al_sym("nw"), int64_t{-16})
                  )
                ),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("nw"), int64_t{0}),
                  sexp(al_sym("!="), al_sym("nw"), sexp(al_sym("+"), al_sym("ew"), int64_t{8}))
                )
              )
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("ep"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
                    int64_t{0}
                  ),
                  sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("th"), int64_t{1048575}), int64_t{6})
                )
              ),
              sexp(
                al_sym("at"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  al_sym("ep"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("lw"), int64_t{16}),
                    int64_t{56},
                    int64_t{48}
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("lw"), int64_t{16}),
                sexp(
                  al_sym(">"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{48}
                  ),
                  int64_t{-16}
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let-mv"),
              sexp(sexp(al_sym("seen"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
              sexp(
                al_sym("cas"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("at")),
                int64_t{0},
                al_sym("ew"),
                al_sym("nw")
              ),
              sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
              sexp(
                al_sym("ret"),
                sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("true")), sexp(nullptr))
              )
            )
          )
        )
      )
    )
  );
}

/// Emit the connect wait and IPv4 listen variants.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_listen_routines() {
  return xa_air_rt_tmpl_s3(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_connect_wait",
      sexp(
        sexp(al_sym("fd"), al_sym("i64")),
        sexp(al_sym("tmo_ms"), al_sym("i64")),
        sexp(al_sym("deadline"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("so_err"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
          ),
          sexp(
            al_sym("optlen"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
          ),
          sexp(
            al_sym("pfd"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
          ),
          sexp(
            al_sym("ts"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("wms"), al_sym("i64"), int64_t{-1})),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("left"),
                    al_sym("i64"),
                    sexp(al_sym("-"), al_sym("deadline"), sexp(al_sym("call"), "rt_acr_now_ns"))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<="), al_sym("left"), int64_t{0}),
                  sexp(al_sym("ret"), int64_t{0})
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("wms"),
                  sexp(
                    al_sym("sdiv"),
                    sexp(al_sym("+"), al_sym("left"), int64_t{999999}),
                    int64_t{1000000}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("wms"), int64_t{1}),
                  sexp(al_sym("set!"), al_sym("wms"), int64_t{1})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("<="),
                sexp(al_sym("call"), "rt_acr_reactor_wait_fd", al_sym("fd"), int64_t{4}, al_sym("wms")),
                int64_t{0}
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("so_err")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("optlen")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), int64_t{4})
            ),
            al_sym("$__0"),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("pfd")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              sexp(al_sym("i64->ptr"), al_sym("pfd")),
              int64_t{4},
              sexp(al_sym("trunc"), al_sym("i16"), int64_t{4})
            ),
            sexp(
              al_sym("store"),
              al_sym("i16"),
              sexp(al_sym("i64->ptr"), al_sym("pfd")),
              int64_t{6},
              sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ts")),
              int64_t{0},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ts")),
              int64_t{8},
              int64_t{0}
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym(">"),
                sexp(
                  al_sym("sys"),
                  al_sym("ppoll"),
                  al_sym("pfd"),
                  int64_t{1},
                  al_sym("ts"),
                  int64_t{0},
                  int64_t{8}
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("rev"),
                    al_sym("i64"),
                    sexp(
                      al_sym("zext"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i16"), sexp(al_sym("i64->ptr"), al_sym("pfd")), int64_t{6})
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("rev"), int64_t{24}), int64_t{0}),
                  sexp(al_sym("ret"), int64_t{0})
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("rev"), int64_t{4}), int64_t{0}),
                  sexp(al_sym("ret"), int64_t{1})
                )
              )
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_listen_publish",
      sexp(sexp(al_sym("lfd"), al_sym("i64")), sexp(al_sym("salen"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("sa_out_i"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
          ),
          sexp(
            al_sym("alen_i"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
          )
        ),
        sexp(
          al_sym("memset"),
          sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
          int64_t{0},
          int64_t{32}
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("alen_i")),
          int64_t{0},
          sexp(al_sym("trunc"), al_sym("i32"), al_sym("salen"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("<"),
            sexp(
              al_sym("call"),
              "rt_acr_sys_getsockname",
              al_sym("lfd"),
              al_sym("sa_out_i"),
              al_sym("alen_i")
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("sys-void"), al_sym("close"), al_sym("lfd")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("hi"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
                  int64_t{2}
                )
              )
            ),
            sexp(
              al_sym("lo"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
                  int64_t{3}
                )
              )
            ),
            sexp(
              al_sym("bport"),
              al_sym("i64"),
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("hi"), int64_t{8}), al_sym("lo"))
            ),
            sexp(
              al_sym("pub"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_acr_tcp_fd_publish", al_sym("lfd"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("pub")), int64_t{7}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("tailcall"),
            "rt_b_cons",
            al_sym("pub"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("bport"), int64_t{3}))
          )
        )
      )
    ),
    al_sym("$__1"),
    al_sym("$__2")
  ), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")), xa_acr_rn_so_err_chk(
    al_sym("fd"),
    al_sym("so_err"),
    al_sym("optlen"),
    sexp(
      al_sym("load"),
      al_sym("i32"),
      sexp(al_sym("i64->ptr"), al_sym("so_err")),
      int64_t{0}
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), xa_acr_rn_tcp_listen_routine("rt_acr_tcp_listen", nullptr, nullptr), xa_acr_rn_tcp_listen_routine("rt_acr_tcp_listen_reuseport", nullptr, true));
}

/// Emit IPv6 reuseport listen, accept, connect and the read entry point.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_accept_routines() {
  return xa_air_rt_tmpl_s3(sexp(
    al_sym("$__0"),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_accept",
      sexp(
        sexp(al_sym("lfd_val"), al_sym("val")),
        sexp(al_sym("timeout_ms_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lfd_val"))),
          sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
        ),
        al_sym("$__1"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("lh"), al_sym("i64"), sexp(al_sym("sar"), al_sym("lw"), int64_t{3})),
            sexp(
              al_sym("lfd"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("lh"))
            ),
            sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3})),
            sexp(
              al_sym("dp"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("lfd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("dp")),
            int64_t{0},
            int64_t{-1}
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("cfd"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_acr_upb_accept",
                  al_sym("lh"),
                  al_sym("lfd"),
                  al_sym("tmo_ms"),
                  al_sym("dp")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("cfd"), int64_t{-1000}),
              sexp(
                al_sym("set!"),
                al_sym("cfd"),
                sexp(
                  al_sym("call"),
                  "rt_acr_tcp_accept_poll",
                  al_sym("lh"),
                  al_sym("lfd"),
                  al_sym("tmo_ms"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("dp")), int64_t{0})
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("lh")),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("cfd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(al_sym("tailcall"), "rt_acr_tcp_accept_publish", al_sym("cfd"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_accept_poll",
      sexp(
        sexp(al_sym("lh"), al_sym("i64")),
        sexp(al_sym("lfd"), al_sym("i64")),
        sexp(al_sym("tmo_ms"), al_sym("i64")),
        sexp(al_sym("dl"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("deadline"), al_sym("i64"), al_sym("dl")),
          sexp(
            al_sym("act"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122888})
              ),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("act"), int64_t{0}),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("act")),
                  int64_t{192}
                ),
                int64_t{2}
              )
            ),
            sexp(al_sym("ret"), int64_t{-4})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_acr_tcp_fd_live_p", al_sym("lh")),
              int64_t{0}
            ),
            sexp(al_sym("ret"), int64_t{-9})
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("saved"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_upb_accept_saved", al_sym("lh"), int64_t{-1})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("saved"), int64_t{0}),
              sexp(
                al_sym("tailcall"),
                "rt_acr_upb_accept_result",
                al_sym("act"),
                al_sym("lh"),
                al_sym("lfd"),
                sexp(al_sym("+"), al_sym("saved"), int64_t{1})
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("epp"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                  int64_t{0},
                  sexp(al_sym("call"), "rt_acr_reactor_fdep_ptr", al_sym("lfd"))
                )
              ),
              sexp(
                al_sym("tok"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u<"), al_sym("lfd"), int64_t{1048576}),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("epp"), int64_t{0}),
                      int64_t{0},
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i32"),
                          sexp(al_sym("i64->ptr"), al_sym("epp")),
                          int64_t{0}
                        )
                      )
                    ),
                    int64_t{1}
                  ),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("accept4"),
                  al_sym("lfd"),
                  int64_t{0},
                  int64_t{0},
                  int64_t{526336}
                )
              ),
              sexp(al_sym("wdl"), al_sym("i64"), int64_t{-1})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
                sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0})
              ),
              sexp(al_sym("ret"), al_sym("rc"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("d2"), al_sym("i64")), sexp(al_sym("w2"), al_sym("i64"))),
                sexp(al_sym("call"), "rt_acr_net_wait_dl", al_sym("deadline"), al_sym("tmo_ms")),
                sexp(al_sym("set!"), al_sym("deadline"), al_sym("d2")),
                sexp(al_sym("set!"), al_sym("wdl"), al_sym("w2"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{0}),
                  sexp(al_sym("<"), al_sym("wdl"), int64_t{0})
                ),
                sexp(
                  al_sym("<="),
                  sexp(
                    al_sym("call"),
                    "rt_acr_reactor_wait_fd_tok",
                    al_sym("lfd"),
                    int64_t{1},
                    al_sym("wdl"),
                    sexp(al_sym("+"), al_sym("lh"), int64_t{1}),
                    al_sym("tok")
                  ),
                  int64_t{0}
                )
              ),
              sexp(al_sym("ret"), int64_t{-11})
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{-11})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_accept_publish",
      sexp(sexp(al_sym("cfd"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("one_i"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("one_i")),
          int64_t{0},
          sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
        ),
        sexp(
          al_sym("sys-void"),
          al_sym("setsockopt"),
          al_sym("cfd"),
          int64_t{6},
          int64_t{1},
          al_sym("one_i"),
          int64_t{4}
        ),
        sexp(al_sym("tailcall"), "rt_acr_tcp_fd_publish_stream", al_sym("cfd"))
      )
    ),
    al_sym("$__2")
  ), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")), xa_acr_rn_tcp_listen_routine("rt_acr_tcp6_listen_reuseport", true, true), xa_acr_rn_chk_tag(
    sexp(al_sym("lw"), al_sym("tw")),
    int64_t{0},
    "rt_err_not_num",
    sexp(al_sym("ret"), sexp(nullptr))
  ), xa_acr_rn_tcp_connect_routine("rt_acr_tcp_connect", nullptr));
}

/// Emit the TCP read entry point with direct worker-pinned fast dispatch.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_read_entry_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_read",
      sexp(
        sexp(al_sym("fd_val"), al_sym("val")),
        sexp(al_sym("max_bytes_val"), al_sym("val")),
        sexp(al_sym("timeout_ms_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cw"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
              ),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("cw"), int64_t{0}),
          sexp(
            al_sym("tailcall"),
            "rt_acr_tcp_read_stk",
            al_sym("fd_val"),
            al_sym("max_bytes_val"),
            al_sym("timeout_ms_val")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
            sexp(al_sym("mw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_bytes_val"))),
            sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("and"),
                sexp(al_sym("or"), sexp(al_sym("or"), al_sym("fw"), al_sym("mw")), al_sym("tw")),
                int64_t{7}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(al_sym("max_b"), al_sym("i64"), sexp(al_sym("sar"), al_sym("mw"), int64_t{3})),
                sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3}))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">"), al_sym("max_b"), int64_t{0}),
                  sexp(al_sym("<="), al_sym("max_b"), int64_t{65536}),
                  sexp(al_sym(">="), al_sym("th"), int64_t{1048576}),
                  sexp(al_sym("u<"), al_sym("th"), int64_t{1152921504606846976LL}),
                  sexp(
                    al_sym("=="),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_uring_pbuf_on")),
                      int64_t{0}
                    ),
                    int64_t{0}
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("pins"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load-acq"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins")),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("tbl_p"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load-acq"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("!="), al_sym("pins"), int64_t{0}),
                      sexp(al_sym("!="), al_sym("tbl_p"), int64_t{0})
                    ),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("st0"),
                          al_sym("i64"),
                          sexp(
                            al_sym("load-acq"),
                            al_sym("i64"),
                            sexp(
                              al_sym("i64->ptr"),
                              sexp(
                                al_sym("+"),
                                al_sym("tbl_p"),
                                sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("th"), int64_t{1048575}), int64_t{6})
                              )
                            ),
                            int64_t{8}
                          )
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st0"), int64_t{4194304}), int64_t{0}),
                          sexp(
                            al_sym("=="),
                            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st0"), int64_t{54}), int64_t{511}),
                            sexp(
                              al_sym("+"),
                              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cw")), int64_t{72}),
                              int64_t{1}
                            )
                          )
                        ),
                        sexp(
                          al_sym("progn"),
                          sexp(
                            al_sym("if"),
                            sexp(
                              al_sym("and"),
                              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
                              sexp(
                                al_sym("=="),
                                sexp(al_sym("and"), sexp(al_sym("tc-load"), al_sym("caps-mask")), int64_t{8}),
                                int64_t{0}
                              )
                            ),
                            sexp(al_sym("tailcall"), "rt_w2p_sb_cap_err_val")
                          ),
                          sexp(
                            al_sym("tailcall"),
                            "rt_acr_tcp_read_pinned",
                            al_sym("th"),
                            al_sym("max_b"),
                            sexp(al_sym("sar"), al_sym("tw"), int64_t{3}),
                            al_sym("pins")
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_acr_tcp_read_core",
          al_sym("fd_val"),
          al_sym("max_bytes_val"),
          al_sym("timeout_ms_val"),
          int64_t{0}
        )
      )
    )
  );
}

/// Emit TCP write, sendfile entry and transfer liveness and deadline helpers.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_write_routines() {
  return xa_air_rt_tmpl_s3(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_write_slow",
      sexp(
        sexp(al_sym("th"), al_sym("i64")),
        sexp(al_sym("data_str"), al_sym("val")),
        sexp(al_sym("tmo_ms"), al_sym("i64")),
        sexp(al_sym("off0"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("fd"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
          ),
          sexp(
            al_sym("slen"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2})
              ),
              int64_t{8}
            )
          ),
          sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
          sexp(al_sym("off"), al_sym("i64"), al_sym("off0")),
          sexp(al_sym("ok"), al_sym("i64"), int64_t{1})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("off"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("u"),
                al_sym("val"),
                sexp(
                  al_sym("call"),
                  "rt_acr_upb_write",
                  al_sym("th"),
                  al_sym("fd"),
                  al_sym("data_str"),
                  al_sym("tmo_ms")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("val->i64"), al_sym("u")), int64_t{-8}),
              sexp(al_sym("ret"), al_sym("u"))
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("off"), al_sym("slen")),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("p"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2}),
                    int64_t{16}
                  ),
                  al_sym("off")
                )
              ),
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("sendto"),
                  al_sym("fd"),
                  al_sym("p"),
                  sexp(al_sym("-"), al_sym("slen"), al_sym("off")),
                  int64_t{16448},
                  int64_t{0},
                  int64_t{0}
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
              sexp(al_sym("=="), al_sym("rc"), int64_t{-11}),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("wdl"), al_sym("i64"), int64_t{-1})),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                    sexp(al_sym("break"))
                  )
                ),
                sexp(al_sym("$@"), al_sym("$__0")),
                sexp(al_sym("continue"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("rc")))
          )
        ),
        sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("ok"), int64_t{0}),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("off"), int64_t{3})),
            sexp(nullptr)
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_write_pinned",
      sexp(
        sexp(al_sym("th"), al_sym("i64")),
        sexp(al_sym("data_str"), al_sym("val")),
        sexp(al_sym("tmo_ms"), al_sym("i64")),
        sexp(al_sym("pins"), al_sym("i64")),
        sexp(al_sym("cw"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("tbl"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tbl"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("wid"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cw")), int64_t{72})
            ),
            sexp(
              al_sym("ep"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                al_sym("tbl"),
                sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("th"), int64_t{1048575}), int64_t{6})
              )
            ),
            sexp(
              al_sym("ps"),
              al_sym("i64"),
              sexp(al_sym("+"), al_sym("pins"), sexp(al_sym("shl"), al_sym("wid"), int64_t{6}))
            )
          ),
          sexp(
            al_sym("store-rel"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ps")),
            int64_t{0},
            al_sym("th")
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("st"),
                al_sym("i64"),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ep")),
                  int64_t{8}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{0}),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("and"), al_sym("st"), int64_t{6291456}),
                  int64_t{4194304}
                ),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("st"), int64_t{54}), int64_t{511}),
                  sexp(al_sym("+"), al_sym("wid"), int64_t{1})
                ),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{0}
                  ),
                  sexp(al_sym("shr"), al_sym("th"), int64_t{20})
                ),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ep")),
                    int64_t{40}
                  ),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("slen"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(
                        al_sym("i64->ptr"),
                        sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2})
                      ),
                      int64_t{8}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("slen"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ps")),
                      int64_t{0},
                      int64_t{0}
                    ),
                    sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{0}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("fd"),
                      al_sym("i64"),
                      sexp(al_sym("-"), sexp(al_sym("and"), al_sym("st"), int64_t{2097151}), int64_t{1})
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
                        al_sym("sendto"),
                        al_sym("fd"),
                        sexp(
                          al_sym("+"),
                          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2}),
                          int64_t{16}
                        ),
                        al_sym("slen"),
                        int64_t{16448},
                        int64_t{0},
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("store-rel"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ps")),
                    int64_t{0},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), al_sym("slen")),
                    sexp(
                      al_sym("ret"),
                      sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("rc"), int64_t{-11}),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                      sexp(al_sym("ret"), sexp(nullptr)),
                      sexp(
                        al_sym("tailcall"),
                        "rt_acr_tcp_write_slow",
                        al_sym("th"),
                        al_sym("data_str"),
                        al_sym("tmo_ms"),
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("rc"), int64_t{0}),
                    sexp(
                      al_sym("tailcall"),
                      "rt_acr_tcp_write_slow",
                      al_sym("th"),
                      al_sym("data_str"),
                      al_sym("tmo_ms"),
                      al_sym("rc")
                    )
                  ),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store-rel"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ps")),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_acr_tcp_write_slow",
                  al_sym("th"),
                  al_sym("data_str"),
                  al_sym("tmo_ms"),
                  int64_t{0}
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_write_err",
      sexp(sexp(al_sym("kind"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("kind"), int64_t{0}),
        sexp(al_sym("call-void"), "rt_err_not_num"),
        sexp(al_sym("call-void"), "rt_err_not_str")
      ),
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_write",
      sexp(
        sexp(al_sym("fd_val"), al_sym("val")),
        sexp(al_sym("data_str"), al_sym("val")),
        sexp(al_sym("timeout_ms_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("=="),
            sexp(al_sym("and"), sexp(al_sym("tc-load"), al_sym("caps-mask")), int64_t{8}),
            int64_t{0}
          )
        ),
        sexp(al_sym("tailcall"), "rt_w2p_sb_cap_err_val")
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
          sexp(al_sym("dw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data_str"))),
          sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fw"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("tw"), int64_t{7}), int64_t{0})
          ),
          sexp(al_sym("tailcall"), "rt_acr_tcp_write_err", int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("dw"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("tailcall"),
            "rt_acr_tcp_xfer",
            al_sym("fd_val"),
            al_sym("data_str"),
            al_sym("timeout_ms_val"),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("dw"), int64_t{7}), int64_t{2}),
          sexp(al_sym("tailcall"), "rt_acr_tcp_write_err", int64_t{1})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
            sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3})),
            sexp(
              al_sym("pins"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_pins")),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("cw"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("pins"), int64_t{0}),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
                  ),
                  int64_t{0}
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("on"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_uring_pbuf_on")),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("dw"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("cw"), int64_t{0}),
              sexp(al_sym(">="), al_sym("th"), int64_t{1048576}),
              sexp(al_sym("u<"), al_sym("th"), int64_t{1152921504606846976LL}),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("on"), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("=="), sexp(al_sym("and"), al_sym("on"), int64_t{65536}), int64_t{0}),
                  sexp(al_sym("<="), al_sym("slen"), int64_t{65536}),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("<"), al_sym("slen"), int64_t{16384}),
                    sexp(
                      al_sym("=="),
                      sexp(
                        al_sym("and"),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_uring_p3_ok")),
                          int64_t{0}
                        ),
                        int64_t{4}
                      ),
                      int64_t{0}
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_acr_tcp_write_pinned",
              al_sym("th"),
              al_sym("data_str"),
              al_sym("tmo_ms"),
              al_sym("pins"),
              al_sym("cw")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_acr_tcp_write_slow",
            al_sym("th"),
            al_sym("data_str"),
            al_sym("tmo_ms"),
            int64_t{0}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_sendfile",
      sexp(
        sexp(al_sym("fd_val"), al_sym("val")),
        sexp(al_sym("spec"), al_sym("val")),
        sexp(al_sym("timeout_ms_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
          sexp(al_sym("sw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("spec"))),
          sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
        ),
        al_sym("$__1"),
        al_sym("$__2"),
        sexp(
          al_sym("tailcall"),
          "rt_acr_tcp_xfer",
          al_sym("fd_val"),
          al_sym("spec"),
          al_sym("timeout_ms_val"),
          int64_t{1}
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_xfer_live",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("deadline"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("act")),
            int64_t{192}
          ),
          int64_t{2}
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("deadline"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{1})
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_now_ns"))),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("now"), int64_t{0}),
              sexp(al_sym(">="), al_sym("now"), al_sym("deadline"))
            ),
            int64_t{0},
            int64_t{1}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_xfer_deadline",
      sexp(sexp(al_sym("tmo_ms"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("tmo_ms"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_now_ns"))),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("now"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("+"),
            al_sym("now"),
            sexp(
              al_sym("*"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("tmo_ms"), int64_t{86400000}),
                int64_t{86400000},
                al_sym("tmo_ms")
              ),
              int64_t{1000000}
            )
          )
        )
      )
    )
  ), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2")), xa_acr_rn_net_wait_dl_body(
    int64_t{4},
    sexp(
      al_sym("progn"),
      sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
      sexp(al_sym("break"))
    )
  ), xa_acr_rn_chk_tag(
    sexp(al_sym("fw"), al_sym("tw")),
    int64_t{0},
    "rt_err_not_num",
    sexp(al_sym("ret"), sexp(nullptr))
  ), xa_acr_rn_chk_tag(
    sexp(al_sym("sw")),
    int64_t{5},
    "rt_err_not_str",
    sexp(al_sym("ret"), sexp(nullptr))
  ));
}

/// Emit the shared non-blocking transfer loop.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_xfer_routines() {
  return xa_air_rt_tmpl_s1(sexp(sexp(al_sym("routine"), "rt_acr_tcp_xfer", sexp(
    sexp(al_sym("fd_val"), al_sym("val")),
    sexp(al_sym("spec"), al_sym("val")),
    sexp(al_sym("timeout_ms_val"), al_sym("val")),
    sexp(al_sym("allow_file"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let*"), sexp(
    sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
    sexp(al_sym("sw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("spec"))),
    sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val"))),
    sexp(al_sym("so"), al_sym("i64"), sexp(al_sym("-"), al_sym("sw"), int64_t{5}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{0}),
          int64_t{248}
        ),
        int64_t{104}
      ),
      sexp(
        al_sym("!="),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{8}),
        int64_t{5}
      )
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_str"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("e0"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{16})
    ),
    sexp(
      al_sym("e1"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{24})
    ),
    sexp(
      al_sym("e2"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{32})
    ),
    sexp(
      al_sym("e3"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{40})
    ),
    sexp(
      al_sym("e4"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{48})
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e0"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e1"), int64_t{7}), int64_t{2}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e2"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e3"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e4"), int64_t{7}), int64_t{2})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_num"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("op"), al_sym("i64"), sexp(al_sym("sar"), al_sym("e0"), int64_t{3})),
    sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
    sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3})),
    sexp(al_sym("a"), al_sym("i64"), sexp(al_sym("sar"), al_sym("e2"), int64_t{3})),
    sexp(al_sym("b"), al_sym("i64"), sexp(al_sym("sar"), al_sym("e3"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("op"), int64_t{1}), int64_t{1}, int64_t{0}),
      al_sym("allow_file")
    ),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{3}),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("fix-word"),
        sexp(al_sym("shl"), sexp(al_sym("call"), "rt_acr_uring_probe"), int64_t{3})
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{4}),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("fix-word"),
        sexp(al_sym("shl"), sexp(al_sym("call"), "rt_acr_uring_shards"), int64_t{3})
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{5}),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("fix-word"),
        sexp(
          al_sym("shl"),
          sexp(al_sym("call"), "rt_acr_upb_test_stat", al_sym("a")),
          int64_t{3}
        )
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{6}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(al_sym("sys"), al_sym("shutdown"), al_sym("fd"), int64_t{1})
          )
        ),
        sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
            sexp(nullptr),
            sexp(al_sym("fix-word"), int64_t{0})
          )
        )
      )
    )
  ), sexp(al_sym("if"), sexp(al_sym("=="), al_sym("op"), int64_t{1}), sexp(
    al_sym("progn"),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("po"),
          al_sym("i64"),
          sexp(
            al_sym("-"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("spec")), int64_t{5})
              ),
              int64_t{24}
            ),
            int64_t{2}
          )
        ),
        sexp(
          al_sym("plen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
        ),
        sexp(
          al_sym("pstack"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("a"), int64_t{0}),
          sexp(al_sym("<="), al_sym("plen"), int64_t{0}),
          sexp(al_sym(">="), al_sym("plen"), int64_t{4096})
        ),
        sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{-8}))
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("cpath"), al_sym("i64")), sexp(al_sym("_pcap"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_acr_dio_detach_cstr",
          sexp(al_sym("+"), al_sym("po"), int64_t{16}),
          al_sym("plen"),
          al_sym("pstack")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("cpath"), int64_t{0}),
          sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{-8}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("deadline"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_xfer_deadline", al_sym("tmo_ms"))
            ),
            sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("ffd"), al_sym("i64")), sexp(al_sym("rem"), al_sym("i64"))),
            sexp(al_sym("call"), "rt_acr_tcp_file_open", al_sym("cpath"), al_sym("a"), al_sym("b")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("xlen"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("-"), sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("spec")), int64_t{5})), int64_t{48}), int64_t{2})
                    ),
                    int64_t{8}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("ffd"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                  sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{-8}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym(">="),
                  sexp(al_sym("+"), al_sym("rem"), al_sym("xlen")),
                  int64_t{1152921504606846976LL}
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("ffd")),
                  sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                  sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{-8}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("call"), "rt_acr_xfer_live", al_sym("act"), al_sym("deadline")),
                  int64_t{0}
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("ffd")),
                  sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("off"), al_sym("i64"), int64_t{0}),
                  sexp(al_sym("ok"), al_sym("i64"), int64_t{1})
                ),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("<"), al_sym("off"), al_sym("xlen")),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("=="),
                      sexp(al_sym("call"), "rt_acr_xfer_live", al_sym("act"), al_sym("deadline")),
                      int64_t{0}
                    ),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                      sexp(al_sym("break"))
                    )
                  ),
                  sexp(
                    al_sym("let*"),
                    sexp(
                      sexp(al_sym("xs"), al_sym("i64"), sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("spec")), int64_t{5})), int64_t{48})),
                      sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("+"), sexp(al_sym("+"), sexp(al_sym("-"), al_sym("xs"), int64_t{2}), int64_t{16}), al_sym("off"))),
                      sexp(al_sym("left"), al_sym("i64"), sexp(al_sym("-"), al_sym("xlen"), al_sym("off"))),
                      sexp(al_sym("chunk"), al_sym("i64"), sexp(al_sym("if"), sexp(al_sym(">"), al_sym("left"), int64_t{262144}), int64_t{262144}, al_sym("left"))),
                      sexp(al_sym("rc"), al_sym("i64"), sexp(al_sym("sys"), al_sym("sendto"), al_sym("fd"), al_sym("p"), al_sym("chunk"), sexp(al_sym("if"), sexp(al_sym("or"), sexp(al_sym(">"), al_sym("rem"), int64_t{0}), sexp(al_sym("<"), al_sym("chunk"), al_sym("left"))), int64_t{49216}, int64_t{16448}), int64_t{0}, int64_t{0}))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
                      sexp(al_sym("continue"))
                    ),
                    sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{-11}), al_sym("$__0")),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
                      sexp(al_sym("progn"), sexp(al_sym("set!"), al_sym("ok"), int64_t{0}), sexp(al_sym("break")))
                    ),
                    sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("rc")))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("stp"),
                      al_sym("i64"),
                      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("stp")),
                    int64_t{0},
                    al_sym("a")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("stp")),
                    int64_t{8},
                    al_sym("deadline")
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("sent"), al_sym("i64"), sexp(al_sym("if"), sexp(al_sym("!="), al_sym("ok"), int64_t{0}), sexp(al_sym("call"), "rt_acr_tcp_sendfile_impl", al_sym("th"), al_sym("fd"), al_sym("ffd"), al_sym("rem"), al_sym("tmo_ms"), al_sym("stp")), int64_t{-1}))),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("ffd")),
                    sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                    sexp(
                      al_sym("ret"),
                      sexp(al_sym("if"), sexp(al_sym("<"), al_sym("sent"), int64_t{0}), sexp(nullptr), sexp(al_sym("fix-word"), sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("off"), al_sym("sent")), int64_t{3})))
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{2}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("fd"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("sfd"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("a"), al_sym("th")),
              int64_t{-1},
              sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("a"))
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("sfd"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("tot"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_acr_tcp_splice_impl",
                al_sym("th"),
                al_sym("fd"),
                al_sym("a"),
                al_sym("sfd"),
                al_sym("b"),
                al_sym("tmo_ms")
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("a")),
          sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("tot"), int64_t{0}),
              sexp(nullptr),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("tot"), int64_t{3}))
            )
          )
        )
      )
    )
  ), sexp(al_sym("ret"), sexp(nullptr))))))), al_sym("$__0"), xa_acr_rn_xfer_eagain_wait());
}

/// Emit sendfile file opening and transfer, the ring probe and TCP close.
// local
[[nodiscard]] AlVal xa_acr_reactor_tcp_sendfile_routines() {
  return xa_air_rt_tmpl_s2(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_file_open",
      sexp(
        sexp(al_sym("cpath"), al_sym("i64")),
        sexp(al_sym("off"), al_sym("i64")),
        sexp(al_sym("cnt"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("nofollow"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{0}),
              int64_t{131072},
              int64_t{32768}
            )
          ),
          sexp(
            al_sym("oflags"),
            al_sym("i64"),
            sexp(
              al_sym("or"),
              int64_t{526336},
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
                al_sym("nofollow"),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("ffd"),
            al_sym("i64"),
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
          sexp(al_sym("<"), al_sym("ffd"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{-1}, int64_t{0})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("st_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{48}))
            ),
            sexp(
              al_sym("src"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_dio_stat_fd", al_sym("ffd"), al_sym("st_i"))
            ),
            sexp(
              al_sym("mode"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("src"), int64_t{0}),
                int64_t{0},
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("st_i")),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("fsize"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("src"), int64_t{0}),
                int64_t{0},
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("st_i")),
                  int64_t{8}
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("src"), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("mode"), int64_t{61440}), int64_t{32768}),
              sexp(al_sym("<"), al_sym("fsize"), int64_t{0}),
              sexp(al_sym(">="), al_sym("fsize"), int64_t{1152921504606846976LL}),
              sexp(al_sym(">"), al_sym("off"), al_sym("fsize")),
              sexp(
                al_sym("and"),
                sexp(al_sym(">="), al_sym("cnt"), int64_t{0}),
                sexp(al_sym(">"), al_sym("cnt"), sexp(al_sym("-"), al_sym("fsize"), al_sym("off")))
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("ffd")),
              sexp(al_sym("ret"), int64_t{-1}, int64_t{0})
            )
          ),
          sexp(
            al_sym("ret"),
            al_sym("ffd"),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("cnt"), int64_t{0}),
              sexp(al_sym("-"), al_sym("fsize"), al_sym("off")),
              al_sym("cnt")
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_sendfile_impl",
      sexp(
        sexp(al_sym("th"), al_sym("i64")),
        sexp(al_sym("fd"), al_sym("i64")),
        sexp(al_sym("ffd"), al_sym("i64")),
        sexp(al_sym("rem0"), al_sym("i64")),
        sexp(al_sym("tmo_ms"), al_sym("i64")),
        sexp(al_sym("stp"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("offp"), al_sym("i64"), al_sym("stp")),
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(al_sym("rem"), al_sym("i64"), al_sym("rem0")),
          sexp(al_sym("tot"), al_sym("i64"), int64_t{0}),
          sexp(
            al_sym("deadline"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("stp")), int64_t{8})
          ),
          sexp(al_sym("ok"), al_sym("i64"), int64_t{1})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("rem"), int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_acr_xfer_live", al_sym("act"), al_sym("deadline")),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
              sexp(al_sym("break"))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_acr_sys_sendfile",
                  al_sym("fd"),
                  al_sym("ffd"),
                  al_sym("offp"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("rem"), int64_t{1048576}),
                    int64_t{1048576},
                    al_sym("rem")
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{-11}), al_sym("$__0")),
            sexp(al_sym("if"), sexp(al_sym("=="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("ok"), int64_t{0}),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("tot"), sexp(al_sym("+"), al_sym("tot"), al_sym("rc"))),
            sexp(al_sym("set!"), al_sym("rem"), sexp(al_sym("-"), al_sym("rem"), al_sym("rc")))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("ok"), int64_t{0}),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_acr_xfer_live", al_sym("act"), al_sym("deadline")),
              int64_t{0}
            )
          ),
          sexp(al_sym("set!"), al_sym("ok"), int64_t{0})
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("ok"), int64_t{0}),
            al_sym("tot"),
            int64_t{-1}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_uring_probe",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("android"), sexp(al_sym("ret"), int64_t{-38})),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("params"),
                al_sym("i64"),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
              ),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), int64_t{128}),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("params"), al_sym("i"))),
                int64_t{0},
                int64_t{0}
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("rfd"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_sys_io_uring_setup", int64_t{4}, al_sym("params"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rfd"), int64_t{0}),
                sexp(al_sym("ret"), al_sym("rfd"))
              ),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("rfd")),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("or"),
                  int64_t{1},
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("=="),
                      sexp(
                        al_sym("load-acq"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_reactor_inited")),
                        int64_t{0}
                      ),
                      int64_t{0}
                    ),
                    int64_t{0},
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_uring_p3_ok")),
                      int64_t{0}
                    )
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_tcp_close",
      sexp(sexp(al_sym("fd_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val")))),
        al_sym("$__1"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
            sexp(
              al_sym("fd"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_acr_tcp_fd_take", al_sym("th"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("call-void"),
            "rt_acr_reactor_cancel_key_fd",
            sexp(al_sym("+"), al_sym("th"), int64_t{1}),
            al_sym("fd")
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("call"), "rt_acr_upb_accept_close", al_sym("th"), al_sym("fd")),
              int64_t{0}
            ),
            sexp(al_sym("ret"), sexp(al_sym("true")))
          ),
          sexp(al_sym("sys-void"), al_sym("shutdown"), al_sym("fd"), int64_t{2}),
          sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        )
      )
    )
  ), sexp(al_sym("$__0"), al_sym("$__1")), xa_acr_rn_xfer_eagain_wait(), xa_acr_rn_chk_tag(
    sexp(al_sym("fw")),
    int64_t{0},
    "rt_err_not_num",
    sexp(al_sym("ret"), sexp(nullptr))
  ));
}

/// Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives.
[[nodiscard]] AlVal xa_acr_reactor_tcp_routines() {
  return xa_acr_reactor_concat(
    al_list(
      xa_acr_reactor_tcp_table_routines(),
      xa_acr_reactor_tcp_pin_routines(),
      xa_acr_reactor_tcp_ref_routines(),
      xa_acr_reactor_tcp_put_routines(),
      xa_acr_reactor_tcp_owner_routines(),
      xa_acr_reactor_tcp_listen_routines(),
      xa_acr_reactor_tcp_accept_routines(),
      xa_acr_reactor_tcp_read_entry_routines(),
      xa_acr_reactor_tcp_write_routines(),
      xa_acr_reactor_tcp_xfer_routines(),
      xa_acr_reactor_tcp_sendfile_routines()
    )
  );
}

/// Emit the IPv6 literal parser.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_parse_routines() {
  return sexp(sexp(al_sym("routine"), "rt_acr_parse_ipv6", sexp(
    sexp(al_sym("s_ptr"), al_sym("i64")),
    sexp(al_sym("slen"), al_sym("i64")),
    sexp(al_sym("out16"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("slen"), int64_t{9}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("lc"),
          al_sym("i64"),
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "acr_d_reactor_localhost"))
        ),
        sexp(al_sym("eq_p"), al_sym("i64"), int64_t{1}),
        sexp(al_sym("k"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), int64_t{9}),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                al_sym("k")
              )
            ),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("lc")), al_sym("k"))
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("eq_p"), int64_t{0}),
            sexp(al_sym("break"))
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("eq_p"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("out16")),
            int64_t{0},
            int64_t{16}
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), al_sym("out16")),
            int64_t{15},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{1})
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("slen"), int64_t{2}),
      sexp(al_sym(">"), al_sym("slen"), int64_t{45})
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("groups"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
      ),
      sexp(al_sym("ng"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("dc_idx"), al_sym("i64"), int64_t{-1}),
      sexp(al_sym("pos"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("memset"),
      sexp(al_sym("i64->ptr"), al_sym("groups")),
      int64_t{0},
      int64_t{16}
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("zext"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
            int64_t{0}
          )
        ),
        int64_t{58}
      ),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                int64_t{1}
              )
            ),
            int64_t{58}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("set!"), al_sym("dc_idx"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("pos"), int64_t{2})
      )
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("pos"), al_sym("slen")),
      sexp(
        al_sym("if"),
        sexp(al_sym(">="), al_sym("ng"), int64_t{8}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("gstart"), al_sym("i64"), al_sym("pos")),
          sexp(al_sym("gval"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("nd"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("pos"), al_sym("slen")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("c"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                    al_sym("pos")
                  )
                )
              ),
              sexp(al_sym("d"), al_sym("i64"), int64_t{-1})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">="), al_sym("c"), int64_t{48}),
                sexp(al_sym("<="), al_sym("c"), int64_t{57})
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("-"), al_sym("c"), int64_t{48})),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">="), al_sym("c"), int64_t{97}),
                  sexp(al_sym("<="), al_sym("c"), int64_t{102})
                ),
                sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("-"), al_sym("c"), int64_t{87})),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">="), al_sym("c"), int64_t{65}),
                    sexp(al_sym("<="), al_sym("c"), int64_t{70})
                  ),
                  sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("-"), al_sym("c"), int64_t{55}))
                )
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("<"), al_sym("d"), int64_t{0}), sexp(al_sym("break"))),
            sexp(
              al_sym("set!"),
              al_sym("gval"),
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("gval"), int64_t{4}), al_sym("d"))
            ),
            sexp(al_sym("set!"), al_sym("nd"), sexp(al_sym("+"), al_sym("nd"), int64_t{1})),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("nd"), int64_t{4}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("nd"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("pos"), al_sym("slen")),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                  al_sym("pos")
                )
              ),
              int64_t{46}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("=="), al_sym("ng"), int64_t{0}),
                  sexp(al_sym("<"), al_sym("dc_idx"), int64_t{0})
                ),
                sexp(al_sym(">"), al_sym("ng"), int64_t{6})
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("ip4"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_parse_ipv4",
                    sexp(al_sym("+"), al_sym("s_ptr"), al_sym("gstart")),
                    sexp(al_sym("-"), al_sym("slen"), al_sym("gstart"))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("ip4"), int64_t{0}),
                sexp(al_sym("ret"), int64_t{0})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                sexp(al_sym("*"), al_sym("ng"), int64_t{2}),
                sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("and"), al_sym("ip4"), int64_t{255}))
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                sexp(al_sym("+"), sexp(al_sym("*"), al_sym("ng"), int64_t{2}), int64_t{1}),
                sexp(
                  al_sym("trunc"),
                  al_sym("i8"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("ip4"), int64_t{8}), int64_t{255})
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                sexp(al_sym("+"), sexp(al_sym("*"), al_sym("ng"), int64_t{2}), int64_t{2}),
                sexp(
                  al_sym("trunc"),
                  al_sym("i8"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("ip4"), int64_t{16}), int64_t{255})
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                sexp(al_sym("+"), sexp(al_sym("*"), al_sym("ng"), int64_t{2}), int64_t{3}),
                sexp(
                  al_sym("trunc"),
                  al_sym("i8"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("ip4"), int64_t{24}), int64_t{255})
                )
              ),
              sexp(al_sym("set!"), al_sym("ng"), sexp(al_sym("+"), al_sym("ng"), int64_t{2})),
              sexp(al_sym("set!"), al_sym("pos"), al_sym("slen")),
              sexp(al_sym("break"))
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          sexp(al_sym("i64->ptr"), al_sym("groups")),
          sexp(al_sym("*"), al_sym("ng"), int64_t{2}),
          sexp(
            al_sym("trunc"),
            al_sym("i8"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("gval"), int64_t{8}), int64_t{255})
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          sexp(al_sym("i64->ptr"), al_sym("groups")),
          sexp(al_sym("+"), sexp(al_sym("*"), al_sym("ng"), int64_t{2}), int64_t{1}),
          sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("and"), al_sym("gval"), int64_t{255}))
        ),
        sexp(al_sym("set!"), al_sym("ng"), sexp(al_sym("+"), al_sym("ng"), int64_t{1})),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("pos"), al_sym("slen")),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                al_sym("pos")
              )
            ),
            int64_t{58}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1})),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("pos"), al_sym("slen")),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                al_sym("pos")
              )
            ),
            int64_t{58}
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("dc_idx"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("dc_idx"), al_sym("ng")),
            sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1})),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("pos"), al_sym("slen")),
              sexp(al_sym("break"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("memset"),
      sexp(al_sym("i64->ptr"), al_sym("out16")),
      int64_t{0},
      int64_t{16}
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("dc_idx"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("ng"), int64_t{8}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("i"), al_sym("i64"), int64_t{0})),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), int64_t{16}),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              sexp(al_sym("i64->ptr"), al_sym("out16")),
              al_sym("i"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                al_sym("i")
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        ),
        sexp(al_sym("ret"), int64_t{1})
      ),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("ng"), int64_t{8}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("head_b"), al_sym("i64"), sexp(al_sym("*"), al_sym("dc_idx"), int64_t{2})),
            sexp(
              al_sym("zero_b"),
              al_sym("i64"),
              sexp(al_sym("*"), sexp(al_sym("-"), int64_t{8}, al_sym("ng")), int64_t{2})
            ),
            sexp(
              al_sym("tail_b"),
              al_sym("i64"),
              sexp(al_sym("*"), sexp(al_sym("-"), al_sym("ng"), al_sym("dc_idx")), int64_t{2})
            ),
            sexp(al_sym("i"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("head_b")),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              sexp(al_sym("i64->ptr"), al_sym("out16")),
              al_sym("i"),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                al_sym("i")
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(al_sym("set!"), al_sym("i"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("tail_b")),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              sexp(al_sym("i64->ptr"), al_sym("out16")),
              sexp(al_sym("+"), sexp(al_sym("+"), al_sym("head_b"), al_sym("zero_b")), al_sym("i")),
              sexp(
                al_sym("load"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("groups")),
                sexp(al_sym("+"), al_sym("head_b"), al_sym("i"))
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    )
  )));
}

/// Emit IPv4/IPv6 address formatting and IPv6 TCP listen.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_fmt_routines() {
  return xa_air_rt_tmpl_s1(sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_fmt_ipv4",
      sexp(sexp(al_sym("ip_ptr"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("buf"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{24}))
          ),
          sexp(al_sym("pos"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("oct"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("oct"), int64_t{4}),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("oct"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                sexp(al_sym("i64->ptr"), al_sym("buf")),
                al_sym("pos"),
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{46})
              ),
              sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("v"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("ip_ptr")),
                    al_sym("oct")
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("v"), int64_t{100}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("d0"), al_sym("i64"), sexp(al_sym("sdiv"), al_sym("v"), int64_t{100})),
                  sexp(
                    al_sym("r0"),
                    al_sym("i64"),
                    sexp(al_sym("-"), al_sym("v"), sexp(al_sym("*"), al_sym("d0"), int64_t{100}))
                  ),
                  sexp(al_sym("d1"), al_sym("i64"), sexp(al_sym("sdiv"), al_sym("r0"), int64_t{10})),
                  sexp(
                    al_sym("d2"),
                    al_sym("i64"),
                    sexp(al_sym("-"), al_sym("r0"), sexp(al_sym("*"), al_sym("d1"), int64_t{10}))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  al_sym("pos"),
                  sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("d0")))
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  sexp(al_sym("+"), al_sym("pos"), int64_t{1}),
                  sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("d1")))
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  sexp(al_sym("+"), al_sym("pos"), int64_t{2}),
                  sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("d2")))
                ),
                sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{3}))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("v"), int64_t{10}),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(al_sym("d1"), al_sym("i64"), sexp(al_sym("sdiv"), al_sym("v"), int64_t{10})),
                    sexp(
                      al_sym("d2"),
                      al_sym("i64"),
                      sexp(al_sym("-"), al_sym("v"), sexp(al_sym("*"), al_sym("d1"), int64_t{10}))
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    al_sym("pos"),
                    sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("d1")))
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    sexp(al_sym("+"), al_sym("pos"), int64_t{1}),
                    sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("d2")))
                  ),
                  sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{2}))
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("buf")),
                    al_sym("pos"),
                    sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("+"), int64_t{48}, al_sym("v")))
                  ),
                  sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("oct"), sexp(al_sym("+"), al_sym("oct"), int64_t{1}))
        ),
        sexp(
          al_sym("ret"),
          sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("buf"), al_sym("pos"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_fmt_ipv6",
      sexp(sexp(al_sym("addr16"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("ws"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{64}))
          ),
          sexp(
            al_sym("buf"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{48}))
          ),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("best_pos"), al_sym("i64"), int64_t{-1}),
          sexp(al_sym("best_len"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("cur_pos"), al_sym("i64"), int64_t{-1}),
          sexp(al_sym("cur_len"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{8}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("hi"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("addr16")),
                    sexp(al_sym("*"), al_sym("i"), int64_t{2})
                  )
                )
              ),
              sexp(
                al_sym("lo"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("addr16")),
                    sexp(al_sym("+"), sexp(al_sym("*"), al_sym("i"), int64_t{2}), int64_t{1})
                  )
                )
              ),
              sexp(
                al_sym("w"),
                al_sym("i64"),
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("hi"), int64_t{8}), al_sym("lo"))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ws")),
              sexp(al_sym("*"), al_sym("i"), int64_t{8}),
              al_sym("w")
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("w"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("cur_pos"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("cur_pos"), al_sym("i"))
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("cur_len"),
                  sexp(al_sym("+"), al_sym("cur_len"), int64_t{1})
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">="), al_sym("cur_len"), int64_t{2}),
                    sexp(al_sym(">"), al_sym("cur_len"), al_sym("best_len"))
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("set!"), al_sym("best_pos"), al_sym("cur_pos")),
                    sexp(al_sym("set!"), al_sym("best_len"), al_sym("cur_len"))
                  )
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("cur_pos"), int64_t{-1}),
                sexp(al_sym("set!"), al_sym("cur_len"), int64_t{0})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("pos"), al_sym("i64"), int64_t{0})),
          sexp(al_sym("set!"), al_sym("i"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), int64_t{8}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">="), al_sym("best_len"), int64_t{2}),
                sexp(al_sym("=="), al_sym("i"), al_sym("best_pos"))
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  al_sym("pos"),
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{58})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  sexp(al_sym("+"), al_sym("pos"), int64_t{1}),
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{58})
                ),
                sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{2})),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("best_len"))),
                sexp(al_sym("continue"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">"), al_sym("i"), int64_t{0}),
                sexp(
                  al_sym("not"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">="), al_sym("best_len"), int64_t{2}),
                    sexp(
                      al_sym("=="),
                      al_sym("i"),
                      sexp(al_sym("+"), al_sym("best_pos"), al_sym("best_len"))
                    )
                  )
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), al_sym("buf")),
                  al_sym("pos"),
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{58})
                ),
                sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("w"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("ws")),
                    sexp(al_sym("*"), al_sym("i"), int64_t{8})
                  )
                ),
                sexp(al_sym("started"), al_sym("i64"), int64_t{0}),
                sexp(al_sym("sh"), al_sym("i64"), int64_t{12})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym(">="), al_sym("sh"), int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("nib"),
                      al_sym("i64"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), al_sym("sh")), int64_t{15})
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("!="), al_sym("nib"), int64_t{0}),
                      sexp(al_sym("!="), al_sym("started"), int64_t{0}),
                      sexp(al_sym("=="), al_sym("sh"), int64_t{0})
                    ),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("ch"),
                          al_sym("i64"),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym("<"), al_sym("nib"), int64_t{10}),
                            sexp(al_sym("+"), int64_t{48}, al_sym("nib")),
                            sexp(al_sym("+"), int64_t{87}, al_sym("nib"))
                          )
                        )
                      ),
                      sexp(
                        al_sym("store"),
                        al_sym("i8"),
                        sexp(al_sym("i64->ptr"), al_sym("buf")),
                        al_sym("pos"),
                        sexp(al_sym("trunc"), al_sym("i8"), al_sym("ch"))
                      ),
                      sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1})),
                      sexp(al_sym("set!"), al_sym("started"), int64_t{1})
                    )
                  )
                ),
                sexp(al_sym("set!"), al_sym("sh"), sexp(al_sym("-"), al_sym("sh"), int64_t{4}))
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("buf"), al_sym("pos"))
          )
        )
      )
    ),
    al_sym("$__0")
  ), al_sym("$__0"), xa_acr_rn_tcp_listen_routine("rt_acr_tcp6_listen", true, nullptr));
}

/// Emit IPv6 TCP connect and UDP bind.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_bind_routines() {
  return xa_air_rt_tmpl_subst(
    sexp(
      al_sym("$__0"),
      sexp(
        al_sym("routine"),
        "rt_acr_udp_bind",
        sexp(sexp(al_sym("host_str"), al_sym("val")), sexp(al_sym("port_val"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("host_str"))),
            sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val")))
          ),
          al_sym("$__1"),
          al_sym("$__2"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("ho"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw"), int64_t{2})),
              sexp(
                al_sym("hlen"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8})
              ),
              sexp(al_sym("port"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3}))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("port"), int64_t{0}),
                sexp(al_sym(">"), al_sym("port"), int64_t{65535})
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("sa_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
                ),
                sexp(
                  al_sym("sa_out_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
                ),
                sexp(
                  al_sym("alen_i"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
                ),
                sexp(al_sym("af"), al_sym("i64"), int64_t{0}),
                sexp(al_sym("salen"), al_sym("i64"), int64_t{0})
              ),
              sexp(
                al_sym("memset"),
                sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                int64_t{0},
                int64_t{28}
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("hlen"), int64_t{0}),
                al_sym("$__3"),
                al_sym("$__4")
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("fd"),
                    al_sym("i64"),
                    sexp(al_sym("sys"), al_sym("socket"), al_sym("af"), int64_t{526338}, int64_t{0})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
                  sexp(al_sym("ret"), sexp(nullptr))
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("<"),
                    sexp(al_sym("sys"), al_sym("bind"), al_sym("fd"), al_sym("sa_i"), al_sym("salen")),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("memset"),
                  sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
                  int64_t{0},
                  int64_t{28}
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i32"),
                  sexp(al_sym("i64->ptr"), al_sym("alen_i")),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i32"), int64_t{28})
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("<"),
                    sexp(
                      al_sym("call"),
                      "rt_acr_sys_getsockname",
                      al_sym("fd"),
                      al_sym("sa_out_i"),
                      al_sym("alen_i")
                    ),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("hi"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
                          int64_t{2}
                        )
                      )
                    ),
                    sexp(
                      al_sym("lo"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("sa_out_i")),
                          int64_t{3}
                        )
                      )
                    ),
                    sexp(
                      al_sym("bport"),
                      al_sym("i64"),
                      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("hi"), int64_t{8}), al_sym("lo"))
                    ),
                    sexp(
                      al_sym("pub"),
                      al_sym("val"),
                      sexp(al_sym("call"), "rt_acr_tcp_fd_publish_kind", al_sym("fd"), int64_t{2})
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("pub")), int64_t{7}),
                    sexp(al_sym("ret"), sexp(nullptr))
                  ),
                  sexp(
                    al_sym("tailcall"),
                    "rt_b_cons",
                    al_sym("pub"),
                    sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("bport"), int64_t{3}))
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3"), al_sym("$__4")),
    al_list(
      xa_acr_rn_tcp_connect_routine("rt_acr_tcp6_connect", true),
      xa_acr_rn_chk_tag(
        sexp(al_sym("hw")),
        int64_t{2},
        "rt_err_not_str",
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      xa_acr_rn_chk_tag(
        sexp(al_sym("pw")),
        int64_t{0},
        "rt_err_not_num",
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      xa_acr_rn_udp_sa_v4(int64_t{0}, true),
      xa_acr_rn_parse_udp_sa(sexp(al_sym("ret"), sexp(nullptr)), true)
    )
  );
}

/// Emit the UDP FIFO copy, drain and page reclaim shared by recvfrom and recvmmsg.
[[nodiscard]] AlVal xa_acr_reactor_udp_fifo_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_udp_copy_msg",
      sexp(
        sexp(al_sym("src"), al_sym("ptr")),
        sexp(al_sym("p"), al_sym("ptr")),
        sexp(al_sym("maxb"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("iov"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{16}))
          ),
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), al_sym("src"), int64_t{8})
            )
          ),
          sexp(
            al_sym("k"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("n"), al_sym("maxb")),
              al_sym("n"),
              al_sym("maxb")
            )
          )
        ),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{0})),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("ptr->i64"), al_sym("src")), int64_t{16})
          ),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("src"), int64_t{0})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("k"), int64_t{0}),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("load"), al_sym("i64"), al_sym("iov"), int64_t{0})),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("ptr->i64"), al_sym("src")), int64_t{44})
            ),
            al_sym("k")
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("p"),
          int64_t{56},
          sexp(al_sym("trunc"), al_sym("i32"), al_sym("k"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_udp_reclaim",
      sexp(sexp(al_sym("a"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("hi"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(al_sym("+"), al_sym("a"), int64_t{4096}),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{88})
            )
          ),
          sexp(al_sym("pg"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_pagesz"))
        ),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("pg"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("lo"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), al_sym("a"), int64_t{4096}),
                  sexp(al_sym("-"), al_sym("pg"), int64_t{1})
                ),
                sexp(al_sym("-"), int64_t{0}, al_sym("pg"))
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<="), al_sym("hi"), al_sym("lo")),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("call"),
                  "rt_acr_madvise",
                  al_sym("lo"),
                  sexp(al_sym("-"), al_sym("hi"), al_sym("lo")),
                  int64_t{4}
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("a")),
              int64_t{88},
              int64_t{0}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_udp_pop",
      sexp(
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("mvec"), al_sym("i64")),
        sexp(al_sym("cnt"), al_sym("i64")),
        sexp(al_sym("maxb"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("head"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{40})
          ),
          sexp(
            al_sym("tail"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{48})
          ),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("i"), al_sym("cnt")),
            sexp(al_sym("!="), al_sym("head"), al_sym("tail"))
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("src"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("+"), al_sym("a"), int64_t{4096}),
                    sexp(al_sym("*"), sexp(al_sym("and"), al_sym("head"), int64_t{63}), int64_t{69632})
                  )
                )
              ),
              sexp(
                al_sym("p"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("mvec"), sexp(al_sym("shl"), al_sym("i"), int64_t{6}))
                )
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_acr_udp_copy_msg",
              al_sym("src"),
              al_sym("p"),
              al_sym("maxb")
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
          sexp(al_sym("set!"), al_sym("head"), sexp(al_sym("+"), al_sym("head"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("i"), int64_t{0}),
            sexp(al_sym("=="), al_sym("head"), al_sym("tail"))
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_udp_reclaim", al_sym("a")),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("a")),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("a")),
              int64_t{48},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("a")),
            int64_t{40},
            al_sym("head")
          )
        ),
        sexp(al_sym("ret"), al_sym("i"))
      )
    )
  );
}

/// Emit UDP multishot receive routing, parking and retirement handoff.
[[nodiscard]] AlVal xa_acr_reactor_udp_mshot_routines() {
  return xa_air_rt_tmpl_s1(sexp(sexp(al_sym("routine"), "rt_acr_udp_mshot_recv", sexp(
    sexp(al_sym("th"), al_sym("i64")),
    sexp(al_sym("fd"), al_sym("i64")),
    sexp(al_sym("mvec"), al_sym("i64")),
    sexp(al_sym("cnt"), al_sym("i64")),
    sexp(al_sym("maxb"), al_sym("i64")),
    sexp(al_sym("tmo"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("i64"), al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("ep"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_tcp_fd_tbl")),
          int64_t{0}
        ),
        sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("th"), int64_t{1048575}), int64_t{6})
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{24}),
      int64_t{2}
    ),
    sexp(al_sym("ret"), int64_t{-1000}, int64_t{-1})
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ep")),
        int64_t{16}
      ),
      int64_t{0}
    ),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("call"),
        "rt_acr_udp_spill_take",
        al_sym("th"),
        al_sym("ep"),
        al_sym("mvec"),
        al_sym("cnt"),
        al_sym("maxb")
      ),
      int64_t{-1}
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("=="),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_reactor_inited")),
        int64_t{0}
      ),
      int64_t{0}
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_acr_parse_env_u64",
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "acr_d_env_uring")),
          int64_t{19},
          int64_t{0},
          int64_t{0},
          int64_t{1}
        ),
        int64_t{0}
      ),
      sexp(al_sym("ret"), int64_t{-1000}, int64_t{-1}),
      sexp(al_sym("call-void"), "rt_acr_reactor_ensure")
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("=="),
      sexp(
        al_sym("and"),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_uring_p3_ok")),
          int64_t{0}
        ),
        int64_t{2}
      ),
      int64_t{0}
    ),
    sexp(al_sym("ret"), int64_t{-1000}, int64_t{-1})
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
    sexp(
      al_sym("w"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{208}))
    ),
    sexp(al_sym("polled"), al_sym("i64"), int64_t{0})
  ), sexp(al_sym("while"), sexp(al_sym("=="), int64_t{1}, int64_t{1}), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("sb"),
        al_sym("i64"),
        sexp(al_sym("call"), "rt_acr_reactor_lock_route", al_sym("fd"), int64_t{1})
      ),
      sexp(
        al_sym("r"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("sb")), int64_t{64}),
            int64_t{0}
          ),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("sb")), int64_t{48})
        )
      ),
      sexp(
        al_sym("a"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("r"), int64_t{0}),
          int64_t{0},
          sexp(al_sym("call"), "rt_acr_udp_state", al_sym("r"), al_sym("fd"))
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(al_sym("call"), "rt_acr_tcp_fd_live_p", al_sym("th")),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
        sexp(al_sym("ret"), int64_t{-9}, al_sym("deadline"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ep")),
            int64_t{16}
          ),
          int64_t{0}
        ),
        sexp(al_sym("=="), al_sym("r"), int64_t{0}),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("and"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("r")), int64_t{240}),
            int64_t{8192}
          ),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("store-rel"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ep")),
          int64_t{16},
          int64_t{1}
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("call"),
            "rt_acr_udp_spill_take",
            al_sym("th"),
            al_sym("ep"),
            al_sym("mvec"),
            al_sym("cnt"),
            al_sym("maxb")
          ),
          al_sym("deadline")
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("=="), al_sym("a"), int64_t{0}),
        sexp(al_sym("!="), al_sym("tmo"), int64_t{0})
      ),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("a"),
          sexp(al_sym("call"), "rt_acr_udp_new", al_sym("r"), al_sym("fd"), al_sym("th"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("a"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("store-rel"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{16},
              int64_t{1}
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
            sexp(al_sym("ret"), int64_t{-1000}, al_sym("deadline"))
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), al_sym("a"), int64_t{0}),
        sexp(
          al_sym("!="),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{40}),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{48})
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(
              al_sym("call"),
              "rt_acr_udp_pop",
              al_sym("a"),
              al_sym("mvec"),
              al_sym("cnt"),
              al_sym("maxb")
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
        sexp(al_sym("ret"), al_sym("n"), al_sym("deadline"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("a"), int64_t{0}),
        sexp(
          al_sym("=="),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{24}),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("f"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("a"), int64_t{0}),
              int64_t{0},
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{32})
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("f"), int64_t{8}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("store-rel"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ep")),
              int64_t{16},
              int64_t{1}
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
            sexp(al_sym("ret"), int64_t{-1000}, al_sym("deadline"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("tmo"), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("f"), int64_t{16}), int64_t{0})
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("n"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_acr_sys_recvmmsg",
                  al_sym("fd"),
                  al_sym("mvec"),
                  al_sym("cnt"),
                  int64_t{64},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("n"), int64_t{-4}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
                sexp(al_sym("continue"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("tmo"), int64_t{0}),
                sexp(al_sym("!="), al_sym("n"), int64_t{-11})
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
                sexp(
                  al_sym("ret"),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym(">"), al_sym("n"), int64_t{0}),
                      sexp(al_sym("=="), al_sym("n"), int64_t{-11})
                    ),
                    al_sym("n"),
                    int64_t{-1000}
                  ),
                  al_sym("deadline")
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("tmo"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("polled"), int64_t{0}),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_acr_uring_local_p", al_sym("sb")),
              int64_t{0}
            )
          ),
          sexp(al_sym("ret"), int64_t{-11}, al_sym("deadline"))
        ),
        sexp(al_sym("set!"), al_sym("polled"), int64_t{1}),
        sexp(
          al_sym("call-void"),
          "rt_acr_reactor_poll_shard",
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122896})
            ),
            int64_t{0}
          ),
          int64_t{0},
          int64_t{0},
          int64_t{0},
          int64_t{0}
        ),
        sexp(al_sym("continue"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("call"),
          "rt_acr_udp_arm",
          al_sym("sb"),
          al_sym("r"),
          al_sym("a"),
          al_sym("fd")
        ),
        int64_t{0}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
        sexp(al_sym("ret"), int64_t{-1000}, al_sym("deadline"))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("dl"), al_sym("i64"), int64_t{0})),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("tmo"), int64_t{0}),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("d2"), al_sym("i64")), sexp(al_sym("w2"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_acr_net_wait_dl", al_sym("deadline"), al_sym("tmo")),
          sexp(al_sym("set!"), al_sym("deadline"), al_sym("d2")),
          sexp(al_sym("set!"), al_sym("dl"), al_sym("w2"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("dl"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_acr_udp_wait_cancelled", al_sym("sb"), al_sym("fd")),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("sb")),
          sexp(al_sym("ret"), int64_t{-11}, al_sym("deadline"))
        )
      ),
      sexp(
        al_sym("call-void"),
        "rt_acr_upb_fill",
        al_sym("w"),
        al_sym("fd"),
        al_sym("th"),
        int64_t{27},
        int64_t{0},
        al_sym("dl")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("w")),
        int64_t{112},
        int64_t{8}
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("w")),
        int64_t{168},
        al_sym("maxb")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("w")),
        int64_t{184},
        al_sym("mvec")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("w")),
        int64_t{192},
        al_sym("cnt")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_upb_park", al_sym("sb"), al_sym("w"), int64_t{0})
          ),
          sexp(
            al_sym("filled"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("w")), int64_t{176})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("filled"), int64_t{0}),
          sexp(al_sym("ret"), al_sym("filled"), al_sym("deadline"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
            sexp(al_sym("!="), al_sym("rc"), int64_t{-1000})
          ),
          sexp(al_sym("ret"), al_sym("rc"), al_sym("deadline"))
        )
      )
    )
  )), sexp(al_sym("ret"), int64_t{-11}, al_sym("deadline"))))), sexp(
    al_sym("routine"),
    "rt_acr_udp_spill_take",
    sexp(
      sexp(al_sym("th"), al_sym("i64")),
      sexp(al_sym("ep"), al_sym("i64")),
      sexp(al_sym("mvec"), al_sym("i64")),
      sexp(al_sym("cnt"), al_sym("i64")),
      sexp(al_sym("maxb"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ep")),
          int64_t{32}
        ),
        int64_t{0}
      ),
      sexp(al_sym("ret"), int64_t{-1000})
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("lk"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_acr_tcp_fd_lock_ptr", al_sym("th"))
        ),
        sexp(al_sym("n"), al_sym("i64"), int64_t{0})
      ),
      sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("a"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{32})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("a"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("n"),
            sexp(
              al_sym("call"),
              "rt_acr_udp_pop",
              al_sym("a"),
              al_sym("mvec"),
              al_sym("cnt"),
              al_sym("maxb")
            )
          )
        )
      ),
      sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          int64_t{-1000},
          al_sym("n")
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_acr_udp_arm",
    sexp(
      sexp(al_sym("sb"), al_sym("i64")),
      sexp(al_sym("r"), al_sym("i64")),
      sexp(al_sym("a"), al_sym("i64")),
      sexp(al_sym("fd"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("a")), int64_t{24}),
        int64_t{0}
      ),
      sexp(al_sym("ret"), int64_t{1})
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("id"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_acr_upb_token_locked", al_sym("r"), al_sym("fd"), int64_t{1})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("id"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("call"),
            "rt_acr_uring_enqueue_locked",
            al_sym("r"),
            al_sym("id"),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("a")),
        int64_t{24},
        al_sym("id")
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(al_sym("call"), "rt_acr_uring_local_p", al_sym("sb")),
          int64_t{0}
        ),
        sexp(al_sym("call-void"), "rt_acr_uring_kick", al_sym("sb"))
      ),
      sexp(al_sym("ret"), int64_t{1})
    )
  ), sexp(
    al_sym("routine"),
    "rt_acr_udp_mshot_one",
    sexp(
      sexp(al_sym("th"), al_sym("i64")),
      sexp(al_sym("fd"), al_sym("i64")),
      sexp(al_sym("buf"), al_sym("i64")),
      sexp(al_sym("sa"), al_sym("i64")),
      sexp(al_sym("maxb"), al_sym("i64")),
      sexp(al_sym("tmo"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64"), al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("m"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{64}))
        ),
        sexp(
          al_sym("iov"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
        )
      ),
      sexp(al_sym("memset"), sexp(al_sym("i64->ptr"), al_sym("m")), int64_t{0}, int64_t{64}),
      sexp(al_sym("$@"), al_sym("$__0")),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("iov")),
        int64_t{0},
        al_sym("buf")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("iov")),
        int64_t{8},
        al_sym("maxb")
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("rc"), al_sym("i64")), sexp(al_sym("dl"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_acr_udp_mshot_recv",
          al_sym("th"),
          al_sym("fd"),
          al_sym("m"),
          int64_t{1},
          al_sym("maxb"),
          al_sym("tmo")
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("rc"), int64_t{0}),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), al_sym("m")), int64_t{56})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
              int64_t{-11},
              al_sym("rc")
            )
          ),
          al_sym("dl")
        )
      )
    )
  )), al_sym("$__0"), xa_acr_rn_mhdr_stores(al_sym("m"), al_sym("sa"), int64_t{32}, al_sym("iov")));
}

/// Emit UDP send, receive and close.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_io_routines() {
  return xa_air_rt_tmpl_subst(sexp(sexp(
    al_sym("routine"),
    "rt_acr_udp_send_to",
    sexp(
      sexp(al_sym("fd_val"), al_sym("val")),
      sexp(al_sym("host_str"), al_sym("val")),
      sexp(al_sym("port_val"), al_sym("val")),
      sexp(al_sym("data_str"), al_sym("val")),
      sexp(al_sym("timeout_ms_val"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
        sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("host_str"))),
        sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val"))),
        sexp(al_sym("dw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data_str"))),
        sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
      ),
      al_sym("$__0"),
      al_sym("$__1"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("ho"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw"), int64_t{2})),
          sexp(
            al_sym("hlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8})
          ),
          sexp(al_sym("port"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3})),
          sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("port"), int64_t{1}),
            sexp(al_sym(">"), al_sym("port"), int64_t{65535})
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("sa_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
            ),
            sexp(al_sym("salen"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("sa_i")),
            int64_t{0},
            int64_t{28}
          ),
          al_sym("$__2"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
              sexp(
                al_sym("fd"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
              ),
              sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
              sexp(al_sym("rc"), al_sym("i64"), int64_t{-1})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), int64_t{1}, int64_t{1}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("doff"),
                    al_sym("i64"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2})
                  ),
                  sexp(
                    al_sym("slen"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("doff")),
                      int64_t{8}
                    )
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("rc"),
                  sexp(
                    al_sym("sys"),
                    al_sym("sendto"),
                    al_sym("fd"),
                    sexp(al_sym("+"), al_sym("doff"), int64_t{16}),
                    al_sym("slen"),
                    int64_t{16448},
                    al_sym("sa_i"),
                    al_sym("salen")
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
                sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
                sexp(al_sym("break"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                sexp(al_sym("break"))
              ),
              al_sym("$__3")
            ),
            sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
                sexp(nullptr),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
              )
            )
          )
        )
      )
    )
  ), sexp(al_sym("routine"), "rt_acr_udp_recv_from", sexp(
    sexp(al_sym("fd_val"), al_sym("val")),
    sexp(al_sym("max_bytes_val"), al_sym("val")),
    sexp(al_sym("timeout_ms_val"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
      sexp(al_sym("mw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_bytes_val"))),
      sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
    ),
    al_sym("$__4"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("max_b"), al_sym("i64"), sexp(al_sym("sar"), al_sym("mw"), int64_t{3})),
        sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("max_b"), int64_t{0}),
          sexp(al_sym(">"), al_sym("max_b"), int64_t{16777216})
        ),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
          sexp(
            al_sym("fd"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("sbuf"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
            ),
            sexp(
              al_sym("sa_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
            ),
            sexp(
              al_sym("alen_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
            ),
            sexp(al_sym("buf"), al_sym("i64"), int64_t{0}),
            sexp(al_sym("mcap"), al_sym("i64"), int64_t{0}),
            sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
            sexp(al_sym("rc"), al_sym("i64"), int64_t{-1})
          ),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("sa_i")),
            int64_t{0},
            int64_t{128}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("max_b"), int64_t{4096}),
            sexp(al_sym("set!"), al_sym("buf"), al_sym("sbuf")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("cap"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("+"), al_sym("max_b"), int64_t{4095}), int64_t{-4096})
                ),
                sexp(
                  al_sym("m"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sys"),
                    al_sym("mmap"),
                    int64_t{0},
                    al_sym("cap"),
                    int64_t{3},
                    int64_t{34},
                    int64_t{-1},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<="), al_sym("m"), int64_t{0}),
                  sexp(al_sym("u>"), al_sym("m"), int64_t{-4096})
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(al_sym("set!"), al_sym("buf"), al_sym("m")),
              sexp(al_sym("set!"), al_sym("mcap"), al_sym("cap"))
            )
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("nr"), al_sym("i64")), sexp(al_sym("dl"), al_sym("i64"))),
            sexp(
              al_sym("call"),
              "rt_acr_udp_mshot_one",
              al_sym("th"),
              al_sym("fd"),
              al_sym("buf"),
              al_sym("sa_i"),
              al_sym("max_b"),
              al_sym("tmo_ms")
            ),
            sexp(al_sym("set!"), al_sym("rc"), al_sym("nr")),
            sexp(al_sym("set!"), al_sym("deadline"), al_sym("dl"))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), al_sym("rc"), int64_t{-1000}),
            sexp(
              al_sym("memset"),
              sexp(al_sym("i64->ptr"), al_sym("sa_i")),
              int64_t{0},
              int64_t{128}
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("alen_i")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), int64_t{128})
            ),
            sexp(
              al_sym("set!"),
              al_sym("rc"),
              sexp(
                al_sym("sys"),
                al_sym("recvfrom"),
                al_sym("fd"),
                al_sym("buf"),
                al_sym("max_b"),
                int64_t{64},
                al_sym("sa_i"),
                al_sym("alen_i")
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("rc"), int64_t{-1000}),
                sexp(al_sym("continue"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
              sexp(al_sym("break"))
            ),
            al_sym("$__5"),
            sexp(al_sym("set!"), al_sym("rc"), int64_t{-1000})
          ),
          sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("mcap"), int64_t{0}),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("buf"), al_sym("mcap"))
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("payload"),
                al_sym("val"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
                  sexp(al_sym("data"), "acr_d_reactor_empty"),
                  sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("buf"), al_sym("rc"))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("mcap"), int64_t{0}),
              sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("buf"), al_sym("mcap"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("fam"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("zext"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i16"),
                        sexp(al_sym("i64->ptr"), al_sym("sa_i")),
                        int64_t{0}
                      )
                    ),
                    int64_t{65535}
                  )
                ),
                sexp(
                  al_sym("phi"),
                  al_sym("i64"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa_i")), int64_t{2})
                  )
                ),
                sexp(
                  al_sym("plo"),
                  al_sym("i64"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa_i")), int64_t{3})
                  )
                ),
                sexp(
                  al_sym("pport"),
                  al_sym("i64"),
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("phi"), int64_t{8}), al_sym("plo"))
                ),
                sexp(al_sym("peer_ip"), al_sym("val"), al_sym("$__6")),
                sexp(
                  al_sym("l2"),
                  al_sym("val"),
                  sexp(
                    al_sym("call"),
                    "rt_b_cons",
                    sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("pport"), int64_t{3})),
                    sexp(nullptr)
                  )
                ),
                sexp(
                  al_sym("l1"),
                  al_sym("val"),
                  sexp(al_sym("call"), "rt_b_cons", al_sym("peer_ip"), al_sym("l2"))
                )
              ),
              sexp(al_sym("tailcall"), "rt_b_cons", al_sym("payload"), al_sym("l1"))
            )
          )
        )
      )
    )
  )), sexp(
    al_sym("routine"),
    "rt_acr_udp_close",
    sexp(sexp(al_sym("fd_val"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("tailcall"), "rt_acr_tcp_close", al_sym("fd_val"))
  )), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5"),
    al_sym("$__6")
  ), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("pw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw"), al_sym("dw")),
      int64_t{2},
      "rt_err_not_str",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_parse_udp_sa(sexp(al_sym("ret"), sexp(nullptr)), nullptr),
    xa_acr_rn_net_wait_dl(int64_t{4}, sexp(al_sym("break"))),
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("mw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_net_wait_dl(int64_t{1}, sexp(al_sym("break"))),
    xa_acr_rn_peer_ip(al_sym("sa_i"))
  ));
}

/// Emit batched UDP receive routine using Linux recvmmsg(2) with non-blocking recvfrom fallback.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_recv_batch_routine() {
  return xa_air_rt_tmpl_subst(sexp(sexp(al_sym("routine"), "rt_acr_udp_recv_batch", sexp(
    sexp(al_sym("fd_val"), al_sym("val")),
    sexp(al_sym("max_bytes_val"), al_sym("val")),
    sexp(al_sym("max_count_val"), al_sym("val")),
    sexp(al_sym("timeout_ms_val"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(al_sym("let"), sexp(
    sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
    sexp(al_sym("mw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_bytes_val"))),
    sexp(al_sym("cw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_count_val"))),
    sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
  ), al_sym("$__0"), sexp(al_sym("let"), sexp(
    sexp(al_sym("max_b"), al_sym("i64"), sexp(al_sym("sar"), al_sym("mw"), int64_t{3})),
    sexp(al_sym("cnt"), al_sym("i64"), sexp(al_sym("sar"), al_sym("cw"), int64_t{3})),
    sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("max_b"), int64_t{0}),
      sexp(al_sym(">"), al_sym("max_b"), int64_t{65536}),
      sexp(al_sym("<="), al_sym("cnt"), int64_t{0})
    ),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(
    al_sym("if"),
    sexp(al_sym(">"), al_sym("cnt"), int64_t{64}),
    sexp(al_sym("set!"), al_sym("cnt"), int64_t{64})
  ), sexp(al_sym("let*"), sexp(
    sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
    sexp(
      al_sym("fd"),
      al_sym("i64"),
      sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("stride"),
      al_sym("i64"),
      sexp(al_sym("and"), sexp(al_sym("+"), al_sym("max_b"), int64_t{7}), int64_t{-8})
    ),
    sexp(al_sym("mvec_sz"), al_sym("i64"), sexp(al_sym("shl"), al_sym("cnt"), int64_t{6})),
    sexp(al_sym("iov_sz"), al_sym("i64"), sexp(al_sym("shl"), al_sym("cnt"), int64_t{4})),
    sexp(al_sym("sa_sz"), al_sym("i64"), sexp(al_sym("shl"), al_sym("cnt"), int64_t{5})),
    sexp(
      al_sym("tot"),
      al_sym("i64"),
      sexp(
        al_sym("+"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), al_sym("mvec_sz"), al_sym("iov_sz")),
          al_sym("sa_sz")
        ),
        sexp(
          al_sym("*"),
          al_sym("cnt"),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("stride"), int64_t{0}),
            al_sym("stride"),
            int64_t{8}
          )
        )
      )
    ),
    sexp(
      al_sym("cap"),
      al_sym("i64"),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("tot"), int64_t{69632}),
        int64_t{69632},
        sexp(al_sym("and"), sexp(al_sym("+"), al_sym("tot"), int64_t{4095}), int64_t{-4096})
      )
    ),
    sexp(al_sym("slab"), al_sym("i64"), int64_t{0})
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("cap"), int64_t{69632}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("cbase"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_udp_batch_cache")),
        sexp(al_sym("s"), al_sym("i64"), int64_t{0})
      ),
      al_sym("$__1")
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("slab"), int64_t{0}),
    sexp(
      al_sym("set!"),
      al_sym("slab"),
      sexp(
        al_sym("sys"),
        al_sym("mmap"),
        int64_t{0},
        al_sym("cap"),
        int64_t{3},
        int64_t{34},
        int64_t{-1},
        int64_t{0}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<="), al_sym("slab"), int64_t{0}),
      sexp(al_sym("u>"), al_sym("slab"), int64_t{-4096})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("mvec"), al_sym("i64"), al_sym("slab")),
      sexp(
        al_sym("iovs"),
        al_sym("i64"),
        sexp(al_sym("+"), al_sym("slab"), al_sym("mvec_sz"))
      ),
      sexp(
        al_sym("sas"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), al_sym("slab"), al_sym("mvec_sz")),
          al_sym("iov_sz")
        )
      ),
      sexp(
        al_sym("bufs"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("+"), al_sym("slab"), al_sym("mvec_sz")),
            al_sym("iov_sz")
          ),
          al_sym("sa_sz")
        )
      ),
      sexp(
        al_sym("bstride"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("stride"), int64_t{0}),
          al_sym("stride"),
          int64_t{8}
        )
      ),
      sexp(
        al_sym("alen_i"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
      ),
      sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
      sexp(al_sym("rc"), al_sym("i64"), int64_t{-1}),
      sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("try_mshot"), al_sym("i64"), int64_t{1})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("memset"),
        sexp(al_sym("i64->ptr"), al_sym("mvec")),
        int64_t{0},
        al_sym("mvec_sz")
      ),
      sexp(
        al_sym("memset"),
        sexp(al_sym("i64->ptr"), al_sym("sas")),
        int64_t{0},
        al_sym("sa_sz")
      ),
      sexp(al_sym("set!"), al_sym("i"), int64_t{0}),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("cnt")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("mp"),
              al_sym("i64"),
              sexp(al_sym("+"), al_sym("mvec"), sexp(al_sym("shl"), al_sym("i"), int64_t{6}))
            ),
            sexp(
              al_sym("ip"),
              al_sym("i64"),
              sexp(al_sym("+"), al_sym("iovs"), sexp(al_sym("shl"), al_sym("i"), int64_t{4}))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ip")),
            int64_t{0},
            sexp(al_sym("+"), al_sym("bufs"), sexp(al_sym("*"), al_sym("i"), al_sym("bstride")))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ip")),
            int64_t{8},
            al_sym("max_b")
          ),
          sexp(al_sym("$@"), al_sym("$__2"))
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("try_mshot"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("try_mshot"), int64_t{0}),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("nr"), al_sym("i64")), sexp(al_sym("dl"), al_sym("i64"))),
            sexp(
              al_sym("call"),
              "rt_acr_udp_mshot_recv",
              al_sym("th"),
              al_sym("fd"),
              al_sym("mvec"),
              al_sym("cnt"),
              al_sym("max_b"),
              al_sym("tmo_ms")
            ),
            sexp(al_sym("set!"), al_sym("rc"), al_sym("nr")),
            sexp(al_sym("set!"), al_sym("deadline"), al_sym("dl"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("rc"), int64_t{-1000}),
            sexp(al_sym("break"))
          )
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("rc"),
        sexp(
          al_sym("call"),
          "rt_acr_sys_recvmmsg",
          al_sym("fd"),
          al_sym("mvec"),
          al_sym("cnt"),
          int64_t{64},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("rc"), int64_t{-38}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
          sexp(al_sym("set!"), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("cnt")),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("alen_i")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), int64_t{32})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("r"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sys"),
                    al_sym("recvfrom"),
                    al_sym("fd"),
                    sexp(al_sym("+"), al_sym("bufs"), sexp(al_sym("*"), al_sym("k"), al_sym("bstride"))),
                    al_sym("max_b"),
                    int64_t{64},
                    sexp(al_sym("+"), al_sym("sas"), sexp(al_sym("shl"), al_sym("k"), int64_t{5})),
                    al_sym("alen_i")
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("r"), int64_t{-4}),
                sexp(al_sym("continue"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("r"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("k"), int64_t{0}),
                    sexp(al_sym("set!"), al_sym("rc"), al_sym("r"))
                  ),
                  sexp(al_sym("break"))
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("mvec"), sexp(al_sym("shl"), al_sym("k"), int64_t{6}))
                ),
                int64_t{56},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r"))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1})),
              sexp(al_sym("set!"), al_sym("rc"), al_sym("k"))
            )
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
        sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
        sexp(al_sym("break"))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
        sexp(al_sym("break"))
      ),
      al_sym("$__3")
    ),
    sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
    sexp(
      al_sym("if"),
      sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
      sexp(al_sym("progn"), al_sym("$__4"), sexp(al_sym("ret"), sexp(nullptr)))
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("acc"), al_sym("val"), sexp(nullptr)),
        sexp(al_sym("j"), al_sym("i64"), sexp(al_sym("-"), al_sym("rc"), int64_t{1}))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym(">="), al_sym("j"), int64_t{0}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("mvec"), sexp(al_sym("shl"), al_sym("j"), int64_t{6}))
                  ),
                  int64_t{56}
                )
              )
            ),
            sexp(
              al_sym("payload"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("n"), int64_t{0}),
                sexp(al_sym("data"), "acr_d_reactor_empty"),
                sexp(
                  al_sym("call"),
                  "rt_w1s_str_from_buf",
                  sexp(al_sym("+"), al_sym("bufs"), sexp(al_sym("*"), al_sym("j"), al_sym("bstride"))),
                  al_sym("n")
                )
              )
            ),
            sexp(
              al_sym("sa"),
              al_sym("i64"),
              sexp(al_sym("+"), al_sym("sas"), sexp(al_sym("shl"), al_sym("j"), int64_t{5}))
            ),
            sexp(
              al_sym("fam"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i16"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{0})
                ),
                int64_t{65535}
              )
            ),
            sexp(
              al_sym("pport"),
              al_sym("i64"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("shl"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{2})
                  ),
                  int64_t{8}
                ),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{3})
                )
              )
            ),
            sexp(al_sym("peer_ip"), al_sym("val"), al_sym("$__5")),
            sexp(
              al_sym("l2"),
              al_sym("val"),
              sexp(
                al_sym("call"),
                "rt_b_cons",
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("pport"), int64_t{3})),
                sexp(nullptr)
              )
            ),
            sexp(
              al_sym("l1"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("peer_ip"), al_sym("l2"))
            ),
            sexp(
              al_sym("item"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("payload"), al_sym("l1"))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(al_sym("call"), "rt_b_cons", al_sym("item"), al_sym("acc"))
          )
        ),
        sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("-"), al_sym("j"), int64_t{1}))
      ),
      al_sym("$__6"),
      sexp(al_sym("ret"), al_sym("acc"))
    )
  ))))))), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5"),
    al_sym("$__6")
  ), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("mw"), al_sym("cw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_udp_slab_pop_loop(),
    xa_acr_rn_mhdr_stores(
      al_sym("mp"),
      sexp(al_sym("+"), al_sym("sas"), sexp(al_sym("shl"), al_sym("i"), int64_t{5})),
      int64_t{32},
      al_sym("ip")
    ),
    xa_acr_rn_net_wait_dl(int64_t{1}, sexp(al_sym("break"))),
    xa_acr_rn_udp_slab_release(al_sym("cap"), al_sym("s"), nullptr),
    xa_acr_rn_peer_ip(al_sym("sa")),
    xa_acr_rn_udp_slab_release(al_sym("cap"), al_sym("s"), nullptr)
  ));
}

/// Emit batched UDP send routine using Linux sendmmsg(2) with non-blocking sendto fallback.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_send_batch_routine() {
  return xa_air_rt_tmpl_subst(sexp(sexp(al_sym("routine"), "rt_acr_udp_send_batch", sexp(
    sexp(al_sym("fd_val"), al_sym("val")),
    sexp(al_sym("host_str"), al_sym("val")),
    sexp(al_sym("port_val"), al_sym("val")),
    sexp(al_sym("pkts_val"), al_sym("val")),
    sexp(al_sym("timeout_ms_val"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(al_sym("let"), sexp(
    sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
    sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("host_str"))),
    sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val"))),
    sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
  ), al_sym("$__0"), al_sym("$__1"), sexp(al_sym("let*"), sexp(
    sexp(al_sym("ho"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw"), int64_t{2})),
    sexp(
      al_sym("hlen"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8})
    ),
    sexp(al_sym("port"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3})),
    sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("port"), int64_t{1}),
      sexp(al_sym(">"), al_sym("port"), int64_t{65535})
    ),
    sexp(
      al_sym("ret"),
      sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("sa_i"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
    ),
    sexp(al_sym("salen"), al_sym("i64"), int64_t{0})
  ), sexp(
    al_sym("memset"),
    sexp(al_sym("i64->ptr"), al_sym("sa_i")),
    int64_t{0},
    int64_t{28}
  ), al_sym("$__2"), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
      sexp(
        al_sym("fd"),
        al_sym("i64"),
        sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("mvec"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{2048}))
        ),
        sexp(
          al_sym("iovs"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{512}))
        ),
        sexp(al_sym("cur"), al_sym("val"), al_sym("pkts_val")),
        sexp(al_sym("total"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1})
      ),
      sexp(
        al_sym("while"),
        sexp(
          al_sym("=="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
          int64_t{1}
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("scan"), al_sym("val"), al_sym("cur")),
            sexp(al_sym("cnt"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("mvec")),
            int64_t{0},
            int64_t{2048}
          ),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("cnt"), int64_t{32}),
              sexp(
                al_sym("=="),
                sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("scan")), int64_t{7}),
                int64_t{1}
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("cell"),
                  al_sym("i64"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("scan")), int64_t{1})
                ),
                sexp(
                  al_sym("hd"),
                  al_sym("val"),
                  sexp(
                    al_sym("load"),
                    al_sym("val"),
                    sexp(al_sym("i64->ptr"), al_sym("cell")),
                    int64_t{8}
                  )
                ),
                sexp(al_sym("hw2"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hd")))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw2"), int64_t{7}), int64_t{2}),
                sexp(al_sym("break"))
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("doff"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw2"), int64_t{2})),
                  sexp(
                    al_sym("mp"),
                    al_sym("i64"),
                    sexp(al_sym("+"), al_sym("mvec"), sexp(al_sym("shl"), al_sym("cnt"), int64_t{6}))
                  ),
                  sexp(
                    al_sym("ip"),
                    al_sym("i64"),
                    sexp(al_sym("+"), al_sym("iovs"), sexp(al_sym("shl"), al_sym("cnt"), int64_t{4}))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ip")),
                  int64_t{0},
                  sexp(al_sym("+"), al_sym("doff"), int64_t{16})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("ip")),
                  int64_t{8},
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("doff")),
                    int64_t{8}
                  )
                ),
                sexp(al_sym("$@"), al_sym("$__3"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("scan"),
                sexp(
                  al_sym("load"),
                  al_sym("val"),
                  sexp(al_sym("i64->ptr"), al_sym("cell")),
                  int64_t{16}
                )
              ),
              sexp(al_sym("set!"), al_sym("cnt"), sexp(al_sym("+"), al_sym("cnt"), int64_t{1}))
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("cnt"), int64_t{0}), sexp(al_sym("break"))),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_acr_sys_sendmmsg",
                  al_sym("fd"),
                  al_sym("mvec"),
                  al_sym("cnt"),
                  int64_t{16448}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-38}),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
                sexp(al_sym("set!"), al_sym("rc"), int64_t{0}),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("<"), al_sym("k"), al_sym("cnt")),
                  sexp(
                    al_sym("let*"),
                    sexp(
                      sexp(
                        al_sym("ip"),
                        al_sym("i64"),
                        sexp(al_sym("+"), al_sym("iovs"), sexp(al_sym("shl"), al_sym("k"), int64_t{4}))
                      ),
                      sexp(
                        al_sym("r"),
                        al_sym("i64"),
                        sexp(al_sym("sys"), al_sym("sendto"), al_sym("fd"), sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ip")), int64_t{0}), sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ip")), int64_t{8}), int64_t{16448}, al_sym("sa_i"), al_sym("salen"))
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("r"), int64_t{-4}),
                      sexp(al_sym("continue"))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("r"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("k"), int64_t{0}), sexp(al_sym("set!"), al_sym("rc"), al_sym("r"))),
                        sexp(al_sym("break"))
                      )
                    ),
                    sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1})),
                    sexp(al_sym("set!"), al_sym("rc"), al_sym("k"))
                  )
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
              sexp(al_sym("=="), al_sym("rc"), int64_t{-11}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                  sexp(al_sym("break"))
                ),
                al_sym("$__4"),
                sexp(al_sym("continue"))
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("<="), al_sym("rc"), int64_t{0}), sexp(al_sym("break"))),
            sexp(al_sym("set!"), al_sym("total"), sexp(al_sym("+"), al_sym("total"), al_sym("rc"))),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("adv"), al_sym("i64"), int64_t{0})),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("adv"), al_sym("rc")),
                sexp(
                  al_sym("set!"),
                  al_sym("cur"),
                  sexp(
                    al_sym("load"),
                    al_sym("val"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{1})
                    ),
                    int64_t{16}
                  )
                ),
                sexp(al_sym("set!"), al_sym("adv"), sexp(al_sym("+"), al_sym("adv"), int64_t{1}))
              )
            )
          )
        )
      ),
      sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("total"), int64_t{3}))
      )
    )
  )))))), sexp(al_sym("$__0"), al_sym("$__1"), al_sym("$__2"), al_sym("$__3"), al_sym("$__4")), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("pw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      )
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw")),
      int64_t{2},
      "rt_err_not_str",
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      )
    ),
    xa_acr_rn_parse_udp_sa(
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      ),
      nullptr
    ),
    xa_acr_rn_mhdr_stores(al_sym("mp"), al_sym("sa_i"), al_sym("salen"), al_sym("ip")),
    xa_acr_rn_net_wait_dl(int64_t{4}, sexp(al_sym("break")))
  ));
}

/// Emit Linux UDP_GRO setsockopt and UDP_SEGMENT (GSO) sendmsg routines with negative-errno fallback.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_gso_routines() {
  return xa_air_rt_tmpl_subst(sexp(sexp(
    al_sym("routine"),
    "rt_acr_udp_set_gro",
    sexp(sexp(al_sym("fd_val"), al_sym("val")), sexp(al_sym("enable_val"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val")))),
      al_sym("$__0"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
          sexp(
            al_sym("fd"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("opt_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            sexp(al_sym("i64->ptr"), al_sym("opt_i")),
            int64_t{0},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("enable_val")), int64_t{7}),
                int64_t{0},
                int64_t{1}
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("setsockopt"),
                  al_sym("fd"),
                  int64_t{17},
                  int64_t{104},
                  al_sym("opt_i"),
                  int64_t{4}
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
                sexp(al_sym("true")),
                sexp(nullptr)
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_acr_udp_send_gso",
    sexp(
      sexp(al_sym("fd_val"), al_sym("val")),
      sexp(al_sym("host_str"), al_sym("val")),
      sexp(al_sym("port_val"), al_sym("val")),
      sexp(al_sym("data_str"), al_sym("val")),
      sexp(al_sym("seg_val"), al_sym("val")),
      sexp(al_sym("timeout_ms_val"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
        sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("host_str"))),
        sexp(al_sym("pw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("port_val"))),
        sexp(al_sym("dw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data_str"))),
        sexp(al_sym("sw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("seg_val"))),
        sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
      ),
      al_sym("$__1"),
      al_sym("$__2"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("ho"), al_sym("i64"), sexp(al_sym("-"), al_sym("hw"), int64_t{2})),
          sexp(
            al_sym("hlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8})
          ),
          sexp(al_sym("port"), al_sym("i64"), sexp(al_sym("sar"), al_sym("pw"), int64_t{3})),
          sexp(al_sym("seg_sz"), al_sym("i64"), sexp(al_sym("sar"), al_sym("sw"), int64_t{3})),
          sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("port"), int64_t{1}),
            sexp(al_sym(">"), al_sym("port"), int64_t{65535}),
            sexp(al_sym("<"), al_sym("seg_sz"), int64_t{1}),
            sexp(al_sym(">"), al_sym("seg_sz"), int64_t{65507})
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-22}, int64_t{3}))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("sa_i"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
            ),
            sexp(al_sym("salen"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("memset"),
            sexp(al_sym("i64->ptr"), al_sym("sa_i")),
            int64_t{0},
            int64_t{28}
          ),
          al_sym("$__3"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
              sexp(
                al_sym("fd"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("mh"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{64}))
                ),
                sexp(
                  al_sym("iov"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
                ),
                sexp(
                  al_sym("cmsg"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
                ),
                sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
                sexp(al_sym("rc"), al_sym("i64"), int64_t{-1})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("doff"),
                      al_sym("i64"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data_str")), int64_t{2})
                    ),
                    sexp(
                      al_sym("dlen"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("doff")),
                        int64_t{8}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<="), al_sym("dlen"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("set!"), al_sym("rc"), int64_t{0}),
                      sexp(al_sym("break"))
                    )
                  ),
                  sexp(al_sym("memset"), sexp(al_sym("i64->ptr"), al_sym("mh")), int64_t{0}, int64_t{56}),
                  sexp(
                    al_sym("memset"),
                    sexp(al_sym("i64->ptr"), al_sym("cmsg")),
                    int64_t{0},
                    int64_t{24}
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("iov")),
                    int64_t{0},
                    sexp(al_sym("+"), al_sym("doff"), int64_t{16})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("iov")),
                    int64_t{8},
                    al_sym("dlen")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cmsg")),
                    int64_t{0},
                    int64_t{18}
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), al_sym("cmsg")),
                    int64_t{8},
                    sexp(al_sym("trunc"), al_sym("i32"), int64_t{17})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i32"),
                    sexp(al_sym("i64->ptr"), al_sym("cmsg")),
                    int64_t{12},
                    sexp(al_sym("trunc"), al_sym("i32"), int64_t{103})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i16"),
                    sexp(al_sym("i64->ptr"), al_sym("cmsg")),
                    int64_t{16},
                    sexp(al_sym("trunc"), al_sym("i16"), al_sym("seg_sz"))
                  ),
                  sexp(al_sym("$@"), al_sym("$__4")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("mh")),
                    int64_t{32},
                    al_sym("cmsg")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("mh")),
                    int64_t{40},
                    int64_t{24}
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("rc"),
                    sexp(al_sym("call"), "rt_acr_sys_sendmsg", al_sym("fd"), al_sym("mh"), int64_t{16448})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
                  sexp(al_sym("continue"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
                  sexp(al_sym("break"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
                  sexp(al_sym("break"))
                ),
                al_sym("$__5")
              ),
              sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("rc"), int64_t{3}))
              )
            )
          )
        )
      )
    )
  )), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5")
  ), al_list(
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("pw"), al_sym("sw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      )
    ),
    xa_acr_rn_chk_tag(
      sexp(al_sym("hw"), al_sym("dw")),
      int64_t{2},
      "rt_err_not_str",
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-1}, int64_t{3}))
      )
    ),
    xa_acr_rn_parse_udp_sa(
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-22}, int64_t{3}))
      ),
      nullptr
    ),
    xa_acr_rn_mhdr_stores(al_sym("mh"), al_sym("sa_i"), al_sym("salen"), al_sym("iov")),
    xa_acr_rn_net_wait_dl(int64_t{4}, sexp(al_sym("break")))
  ));
}

/// Emit Linux UDP_GRO recvmsg routine and segment-splitting helper sharing the 64 KiB slab cache.
// local
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_gro_routines() {
  return xa_air_rt_tmpl_subst(sexp(sexp(
    al_sym("routine"),
    "rt_acr_udp_gro_split",
    sexp(
      sexp(al_sym("buf"), al_sym("i64")),
      sexp(al_sym("n"), al_sym("i64")),
      sexp(al_sym("gso"), al_sym("i64")),
      sexp(al_sym("sa"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("fam"),
          al_sym("i64"),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i16"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{0})
            ),
            int64_t{65535}
          )
        ),
        sexp(
          al_sym("pport"),
          al_sym("i64"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{2})
              ),
              int64_t{8}
            ),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{3})
            )
          )
        ),
        sexp(al_sym("peer_ip"), al_sym("val"), al_sym("$__0")),
        sexp(
          al_sym("tail"),
          al_sym("val"),
          sexp(
            al_sym("call"),
            "rt_b_cons",
            al_sym("peer_ip"),
            sexp(
              al_sym("call"),
              "rt_b_cons",
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("pport"), int64_t{3})),
              sexp(nullptr)
            )
          )
        ),
        sexp(
          al_sym("seg"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("gso"), int64_t{0}),
              sexp(al_sym("<"), al_sym("gso"), al_sym("n"))
            ),
            al_sym("gso"),
            al_sym("n")
          )
        ),
        sexp(
          al_sym("nsegs"),
          al_sym("i64"),
          sexp(
            al_sym("sdiv"),
            sexp(al_sym("+"), al_sym("n"), sexp(al_sym("-"), al_sym("seg"), int64_t{1})),
            al_sym("seg")
          )
        ),
        sexp(al_sym("idx"), al_sym("i64"), sexp(al_sym("-"), al_sym("nsegs"), int64_t{1})),
        sexp(al_sym("acc"), al_sym("val"), sexp(nullptr))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym(">="), al_sym("idx"), int64_t{0}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("off"), al_sym("i64"), sexp(al_sym("*"), al_sym("idx"), al_sym("seg"))),
            sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("-"), al_sym("n"), al_sym("off"))),
            sexp(
              al_sym("slen"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rem"), al_sym("seg")),
                al_sym("rem"),
                al_sym("seg")
              )
            ),
            sexp(
              al_sym("payload"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("slen"), int64_t{0}),
                sexp(al_sym("data"), "acr_d_reactor_empty"),
                sexp(
                  al_sym("call"),
                  "rt_w1s_str_from_buf",
                  sexp(al_sym("+"), al_sym("buf"), al_sym("off")),
                  al_sym("slen")
                )
              )
            ),
            sexp(
              al_sym("item"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("payload"), al_sym("tail"))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(al_sym("call"), "rt_b_cons", al_sym("item"), al_sym("acc"))
          )
        ),
        sexp(al_sym("set!"), al_sym("idx"), sexp(al_sym("-"), al_sym("idx"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("acc"))
    )
  ), sexp(al_sym("routine"), "rt_acr_udp_recv_gro", sexp(
    sexp(al_sym("fd_val"), al_sym("val")),
    sexp(al_sym("max_bytes_val"), al_sym("val")),
    sexp(al_sym("timeout_ms_val"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(al_sym("let"), sexp(
    sexp(al_sym("fw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fd_val"))),
    sexp(al_sym("mw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_bytes_val"))),
    sexp(al_sym("tw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("timeout_ms_val")))
  ), al_sym("$__1"), sexp(al_sym("let"), sexp(
    sexp(al_sym("max_b"), al_sym("i64"), sexp(al_sym("sar"), al_sym("mw"), int64_t{3})),
    sexp(al_sym("tmo_ms"), al_sym("i64"), sexp(al_sym("sar"), al_sym("tw"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<="), al_sym("max_b"), int64_t{0}),
      sexp(al_sym(">"), al_sym("max_b"), int64_t{65535})
    ),
    sexp(
      al_sym("set!"),
      al_sym("max_b"),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("max_b"), int64_t{0}),
        int64_t{0},
        int64_t{65535}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("max_b"), int64_t{0}),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(al_sym("let*"), sexp(
    sexp(al_sym("th"), al_sym("i64"), sexp(al_sym("sar"), al_sym("fw"), int64_t{3})),
    sexp(
      al_sym("fd"),
      al_sym("i64"),
      sexp(al_sym("call"), "rt_acr_tcp_fd_get", al_sym("th"))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("slab"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("cbase"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_udp_batch_cache")),
      sexp(al_sym("s"), al_sym("i64"), int64_t{0})
    ),
    al_sym("$__2"),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("slab"), int64_t{0}),
      sexp(
        al_sym("set!"),
        al_sym("slab"),
        sexp(
          al_sym("sys"),
          al_sym("mmap"),
          int64_t{0},
          int64_t{69632},
          int64_t{3},
          int64_t{34},
          int64_t{-1},
          int64_t{0}
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<="), al_sym("slab"), int64_t{0}),
        sexp(al_sym("u>"), al_sym("slab"), int64_t{-4096})
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("mh"), al_sym("i64"), al_sym("slab")),
        sexp(al_sym("iov"), al_sym("i64"), sexp(al_sym("+"), al_sym("slab"), int64_t{64})),
        sexp(al_sym("sa"), al_sym("i64"), sexp(al_sym("+"), al_sym("slab"), int64_t{80})),
        sexp(al_sym("cmsg"), al_sym("i64"), sexp(al_sym("+"), al_sym("slab"), int64_t{112})),
        sexp(al_sym("buf"), al_sym("i64"), sexp(al_sym("+"), al_sym("slab"), int64_t{256})),
        sexp(
          al_sym("alen_i"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8}))
        ),
        sexp(al_sym("deadline"), al_sym("i64"), int64_t{-1}),
        sexp(al_sym("rc"), al_sym("i64"), int64_t{-1})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(al_sym("memset"), sexp(al_sym("i64->ptr"), al_sym("mh")), int64_t{0}, int64_t{56}),
        sexp(al_sym("memset"), sexp(al_sym("i64->ptr"), al_sym("sa")), int64_t{0}, int64_t{32}),
        sexp(
          al_sym("memset"),
          sexp(al_sym("i64->ptr"), al_sym("cmsg")),
          int64_t{0},
          int64_t{128}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("iov")),
          int64_t{0},
          al_sym("buf")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("iov")),
          int64_t{8},
          al_sym("max_b")
        ),
        sexp(al_sym("$@"), al_sym("$__3")),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("mh")),
          int64_t{32},
          al_sym("cmsg")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("mh")),
          int64_t{40},
          int64_t{128}
        ),
        sexp(
          al_sym("set!"),
          al_sym("rc"),
          sexp(al_sym("call"), "rt_acr_sys_recvmsg", al_sym("fd"), al_sym("mh"), int64_t{64})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("rc"), int64_t{-38}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("alen_i")),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), int64_t{32})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("mh")),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("set!"),
              al_sym("rc"),
              sexp(
                al_sym("sys"),
                al_sym("recvfrom"),
                al_sym("fd"),
                al_sym("buf"),
                al_sym("max_b"),
                int64_t{64},
                al_sym("sa"),
                al_sym("alen_i")
              )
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
          sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("tmo_ms"), int64_t{0}),
          sexp(al_sym("break"))
        ),
        al_sym("$__4")
      ),
      sexp(al_sym("call-void"), "rt_acr_tcp_fd_put", al_sym("th")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("res"), al_sym("val"), sexp(nullptr))),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("rc"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("clen"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("mh")), int64_t{40})
              ),
              sexp(
                al_sym("mflags"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), al_sym("mh")), int64_t{48})
                )
              ),
              sexp(al_sym("pos"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("gso"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("eff_rc"), al_sym("i64"), al_sym("rc"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("clen"), int64_t{128}),
              sexp(al_sym("set!"), al_sym("clen"), int64_t{128})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("pos"), int64_t{16}), al_sym("clen")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("cl"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cmsg"), al_sym("pos"))),
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("<"), al_sym("cl"), int64_t{16}),
                    sexp(al_sym(">"), sexp(al_sym("+"), al_sym("pos"), al_sym("cl")), al_sym("clen"))
                  ),
                  sexp(al_sym("break"))
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("lvl"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cmsg"), al_sym("pos"))), int64_t{8})
                      )
                    ),
                    sexp(
                      al_sym("typ"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cmsg"), al_sym("pos"))), int64_t{12})
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), al_sym("lvl"), int64_t{17}),
                      sexp(al_sym("=="), al_sym("typ"), int64_t{104}),
                      sexp(al_sym(">="), al_sym("cl"), int64_t{18})
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("gso"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("zext"), al_sym("i64"), sexp(al_sym("load"), al_sym("i16"), sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cmsg"), al_sym("pos"))), int64_t{16})),
                        int64_t{65535}
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("pos"),
                  sexp(
                    al_sym("+"),
                    al_sym("pos"),
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("cl"), int64_t{7}), int64_t{-8})
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("mflags"), int64_t{32}), int64_t{0}),
              sexp(
                al_sym("set!"),
                al_sym("eff_rc"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("gso"), int64_t{0}),
                  sexp(al_sym("*"), sexp(al_sym("sdiv"), al_sym("rc"), al_sym("gso")), al_sym("gso")),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("eff_rc"), int64_t{0}),
              sexp(
                al_sym("set!"),
                al_sym("res"),
                sexp(
                  al_sym("call"),
                  "rt_acr_udp_gro_split",
                  al_sym("buf"),
                  al_sym("eff_rc"),
                  al_sym("gso"),
                  al_sym("sa")
                )
              )
            )
          )
        ),
        al_sym("$__5"),
        sexp(al_sym("ret"), al_sym("res"))
      )
    )
  )))))), sexp(
    al_sym("$__0"),
    al_sym("$__1"),
    al_sym("$__2"),
    al_sym("$__3"),
    al_sym("$__4"),
    al_sym("$__5")
  ), al_list(
    xa_acr_rn_peer_ip(al_sym("sa")),
    xa_acr_rn_chk_tag(
      sexp(al_sym("fw"), al_sym("mw"), al_sym("tw")),
      int64_t{0},
      "rt_err_not_num",
      sexp(al_sym("ret"), sexp(nullptr))
    ),
    xa_acr_rn_udp_slab_pop_loop(),
    xa_acr_rn_mhdr_stores(al_sym("mh"), al_sym("sa"), int64_t{32}, al_sym("iov")),
    xa_acr_rn_net_wait_dl(int64_t{1}, sexp(al_sym("break"))),
    xa_acr_rn_udp_slab_release(int64_t{69632}, al_sym("k"), true)
  ));
}

/// Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP.
[[nodiscard]] AlVal xa_acr_reactor_v6_udp_routines() {
  return xa_acr_reactor_concat(
    al_list(
      xa_acr_reactor_v6_parse_routines(),
      xa_acr_reactor_v6_fmt_routines(),
      xa_acr_reactor_v6_udp_bind_routines(),
      xa_acr_reactor_v6_udp_io_routines(),
      xa_acr_reactor_v6_udp_recv_batch_routine(),
      xa_acr_reactor_v6_udp_send_batch_routine(),
      xa_acr_reactor_v6_udp_gso_routines(),
      xa_acr_reactor_v6_udp_gro_routines()
    )
  );
}

